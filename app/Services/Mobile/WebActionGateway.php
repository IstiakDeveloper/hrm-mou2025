<?php

namespace App\Services\Mobile;

use App\Http\Middleware\HandleInertiaRequests;
use App\Models\User;
use App\Support\ApiError;
use App\Support\InertiaNavBadges;
use App\Support\InertiaShellCache;
use Illuminate\Contracts\Http\Kernel;
use Illuminate\Cookie\CookieValuePrefix;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Session\Store;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Facade;
use Laravel\Sanctum\PersonalAccessToken;
use Symfony\Component\HttpFoundation\Response;

/**
 * Runs an existing web route for a token-authenticated mobile user and turns the
 * outcome into JSON. The web middleware, controller, permission checks, validation
 * and workflow services all run unchanged, so web and app cannot drift apart.
 *
 * GET page        → { type: "page", component, props }
 * JSON endpoint   → { type: "data", data }
 * Write           → { ok: true, message, location }
 * Failure         → { error: { code, message, details } }
 * File            → passed through
 */
class WebActionGateway
{
    private const MAX_REDIRECTS = 3;

    /** Shared layout props the app gets from /bootstrap instead. */
    private const SHELL_PROPS = [
        'auth', 'csrf_token', 'name', 'quote', 'flash', 'errors', 'activeMovement', 'push', 'assetFinancialYear',
        'pendingLeaveCount', 'pendingAppraisalCounts', 'pendingFinalClearanceCount', 'pendingMotorcycleLoanCount',
        'canIssueSecondMotorcycleLoan', 'pendingLogBookPaymentCount', 'officeOpenDates', 'ziggy',
    ];

    /** Not part of the mobile app: reports, server commands, session login and device integrations. */
    private const EXCLUDED = [
        '#(^|/)(reports?|sheet-report)(/|$)#',
        '#^(api|iclock|horizon|zkteco|sanctum|storage|error|up|_[a-z]+)(/|$)#',
        '#^admin/(artisan-commands|utils)(/|$)#',
        '#^admin/roles/(fix-permissions|permissions-api)$#',
        '#^(login|logout|register|forgot-password|reset-password)(/|$)#',
    ];

    private const FLASH_KEYS = ['success', 'error', 'warning', 'info', 'message', 'status', 'errors', 'import_summary', 'import_row_errors', '_old_input'];

    public function forward(Request $request, string $path): Response
    {
        $path = $this->normalise($path);
        if ($path === null) {
            return ApiError::make('not_found', 'This feature is not available in the app.', 404);
        }

        return $this->run($request, $request->method(), $path, $request->query->all(), $request->request->all() ?: $request->json()->all(), $request->allFiles());
    }

    /**
     * Call one web action from another mobile endpoint.
     *
     * @param  array<string, mixed>  $input
     */
    public function call(Request $request, string $method, string $path, array $input = [], array $files = []): Response
    {
        return $this->run($request, $method, $path, $method === 'GET' ? $input : [], $method === 'GET' ? [] : $input, $files);
    }

    private function normalise(string $path): ?string
    {
        $path = trim($path, '/');
        $decoded = rawurldecode($path);

        if ($decoded !== $path && rawurldecode($decoded) !== $decoded) {
            return null;
        }
        if ($decoded === '' || preg_match('#(^|/)\.{1,2}(/|$)|//|\\\\|[\x00-\x1f?\#]#', $decoded)) {
            return null;
        }
        foreach (self::EXCLUDED as $pattern) {
            if (preg_match($pattern, strtolower($decoded))) {
                return null;
            }
        }

        return $path;
    }

    /**
     * @param  array<string, mixed>  $query
     * @param  array<string, mixed>  $input
     * @param  array<string, mixed>  $files
     */
    private function run(Request $outer, string $method, string $path, array $query, array $input, array $files): Response
    {
        /** @var User $user */
        $user = $outer->user();
        $session = $this->openSession($outer, $user);
        $previousGuard = Auth::getDefaultDriver();

        try {
            // Inertia answers a streamed file with a redirect back, so downloads run without its header.
            $asFile = $outer->headers->has('X-Gateway-File');
            for ($hop = 0; ; $hop++) {
                $inner = $this->buildRequest($outer, $session, $method, $path, $query, $input, $files, $asFile);
                Auth::shouldUse('web');
                Auth::guard('web')->setUser($user);

                $response = app(Kernel::class)->handle($inner);
                $result = $this->translate($inner, $response, $session, $path);

                if ($result instanceof Response) {
                    return $result;
                }
                if ($hop >= self::MAX_REDIRECTS || $this->normalise($result['path']) === null) {
                    return ApiError::make('not_found', 'This feature is not available in the app.', 404);
                }

                $asFile = $asFile || $result['path'] === $path;
                [$path, $query] = [$result['path'], $result['query']];
            }
        } finally {
            foreach (self::FLASH_KEYS as $key) {
                $session->forget($key);
            }
            $session->put('_flash', ['old' => [], 'new' => []]);
            $session->save();

            app()->instance('request', $outer);
            Facade::clearResolvedInstance('request');
            Auth::shouldUse($previousGuard);

            if (! in_array($method, ['GET', 'HEAD'], true)) {
                InertiaNavBadges::forget((int) $user->id);
                InertiaShellCache::forget((int) $user->id);
            }
        }
    }

    /**
     * Multi-step web screens (PF interest preview, imports) keep state in the session,
     * so each access token gets its own stable one.
     */
    private function openSession(Request $outer, User $user): Store
    {
        $token = $user->currentAccessToken();
        $identity = $token instanceof PersonalAccessToken ? 'token:'.$token->getKey() : 'user:'.$user->getKey();

        /** @var Store $session */
        $session = app('session')->driver();
        $session->flush();
        $session->setId(substr(hash_hmac('sha256', 'mobile-gateway:'.$identity, (string) config('app.key')), 0, 40));
        $session->start();
        if ($user->isBranchAccount()) {
            $session->put(['branch_login' => true, 'branch_context_id' => $user->branch_id]);
        }
        $session->save();

        return $session;
    }

    /**
     * @param  array<string, mixed>  $query
     * @param  array<string, mixed>  $input
     * @param  array<string, mixed>  $files
     */
    private function buildRequest(Request $outer, Store $session, string $method, string $path, array $query, array $input, array $files, bool $asFile): Request
    {
        $cookie = (string) config('session.cookie');
        $encrypter = app('encrypter');
        $uri = $outer->getSchemeAndHttpHost().'/'.$path.($query !== [] ? '?'.http_build_query($query) : '');

        $inner = Request::create(
            $uri,
            $method,
            $method === 'GET' ? $query : $input,
            [$cookie => $encrypter->encrypt(CookieValuePrefix::create($cookie, $encrypter->getKey()).$session->getId(), false)],
            $files,
            [
                'REMOTE_ADDR' => $outer->server('REMOTE_ADDR'),
                'HTTP_USER_AGENT' => (string) $outer->userAgent(),
                'HTTP_REFERER' => $uri,
                'HTTP_X_REQUESTED_WITH' => 'XMLHttpRequest',
                'HTTP_X_INERTIA' => 'true',
                'HTTP_X_CSRF_TOKEN' => $session->token(),
                // Lookups that validate return field errors as JSON when the app asks for data.
                'HTTP_ACCEPT' => $outer->header('X-Gateway-Accept') === 'json' ? 'application/json' : 'text/html, application/xhtml+xml',
            ],
        );
        if ($asFile) {
            $inner->headers->remove('X-Inertia');
        } else {
            $inner->headers->set('X-Inertia-Version', (string) app(HandleInertiaRequests::class)->version($inner));
        }

        return $inner;
    }

    /**
     * @return Response|array{path: string, query: array<string, mixed>}
     */
    private function translate(Request $inner, Response $response, Store $session, string $path): Response|array
    {
        if ($response instanceof RedirectResponse || $response->isRedirect()) {
            return $this->translateRedirect($inner, $response, $session);
        }

        $status = $response->getStatusCode();

        if ($status === 409 && $response->headers->has('X-Inertia-Location')) {
            return $this->success($session, (string) $response->headers->get('X-Inertia-Location'));
        }

        if ($response->headers->has('X-Inertia') && $response instanceof JsonResponse) {
            $page = $response->getData(true);
            $props = $page['props'] ?? [];

            if ($status >= 400) {
                return $this->failure($status, (string) ($props['reason'] ?? $props['title'] ?? 'Request failed.'), ['suggestion' => $props['suggestion'] ?? null]);
            }

            return response()->json([
                'type' => 'page',
                'component' => $page['component'] ?? null,
                'path' => $path,
                'props' => (object) array_diff_key($props, array_flip(self::SHELL_PROPS)),
            ]);
        }

        if ($response instanceof JsonResponse) {
            $data = $response->getData(true);
            if ($status >= 400) {
                $details = is_array($data) && isset($data['errors']) ? ['errors' => $data['errors']] : (is_array($data) ? $data : []);

                return $this->failure($status, (string) (is_array($data) ? ($data['message'] ?? $data['error'] ?? 'Request failed.') : 'Request failed.'), $details);
            }

            return response()->json(['type' => 'data', 'ok' => true, 'message' => is_array($data) && is_string($data['message'] ?? null) ? $data['message'] : null, 'data' => $data], $status);
        }

        return $status >= 400 ? $this->failure($status, 'Request failed.') : $response;
    }

    /**
     * @return Response|array{path: string, query: array<string, mixed>}
     */
    private function translateRedirect(Request $inner, Response $response, Store $session): Response|array
    {
        $location = (string) $response->headers->get('Location');
        $target = trim((string) parse_url($location, PHP_URL_PATH), '/');
        parse_str((string) parse_url($location, PHP_URL_QUERY), $query);

        $errors = $session->get('errors');
        if ($errors && $errors->any()) {
            $messages = $errors->getBag('default')->getMessages() ?: collect($errors->getBags())->map->getMessages()->first();

            return ApiError::make('validation_error', (string) (collect($messages)->flatten()->first() ?? 'The given data was invalid.'), 422, ['errors' => $messages]);
        }
        if ($target === 'error/403') {
            return $this->failure(403, 'You do not have permission to perform this action.', ['permission' => $query['permission'] ?? null, 'reason' => $query['reason'] ?? null]);
        }
        if ($target === 'login') {
            return $this->failure(401, 'Authentication required.');
        }
        if ($target === 'movement/penalty-payment' && $inner->path() !== $target) {
            return ApiError::make('movement_fine_locked', 'An unpaid movement or attendance absent penalty must be resolved before continuing.', 423, ['next' => $target]);
        }
        if ($target === 'movement/absent-resolution' && $inner->path() !== $target) {
            return ApiError::make('absent_resolution_required', 'Please resolve the absent day before continuing.', 423, ['next' => $target]);
        }
        if (is_string($error = $session->get('error')) && $error !== '') {
            return ApiError::make('action_failed', $error, 422);
        }

        return $inner->isMethod('GET') ? ['path' => $target, 'query' => $query] : $this->success($session, $location);
    }

    private function success(Store $session, string $location): JsonResponse
    {
        $message = collect(['success', 'message', 'status', 'info', 'warning'])->map(fn (string $key) => $session->get($key))->first(fn ($value) => is_string($value) && $value !== '');

        return response()->json(array_filter([
            'ok' => true,
            'message' => $message,
            'warning' => $session->get('warning'),
            'location' => trim((string) parse_url($location, PHP_URL_PATH), '/'),
            'import_summary' => $session->get('import_summary'),
            'import_row_errors' => $session->get('import_row_errors'),
        ], fn ($value) => $value !== null));
    }

    /** @param array<string, mixed> $details */
    private function failure(int $status, string $message, array $details = []): JsonResponse
    {
        $code = match ($status) {
            401 => 'unauthenticated',
            403 => 'forbidden',
            404 => 'not_found',
            409 => 'conflict',
            419, 422 => isset($details['errors']) ? 'validation_error' : 'action_failed',
            429 => 'too_many_requests',
            default => $status >= 500 ? 'server_error' : 'http_error',
        };

        return ApiError::make($code, $message, $status, $details, in_array($status, [429, 502, 503], true));
    }
}
