<?php

use App\Http\Middleware\ActivateScheduledHrActions;
use App\Http\Middleware\BlockVisitorMutations;
use App\Http\Middleware\CheckApiPermission;
use App\Http\Middleware\CheckPermission;
use App\Http\Middleware\EndRevokedAppSession;
use App\Http\Middleware\EnsureMovementFinePaid;
use App\Http\Middleware\EnsureUserIsActive;
use App\Http\Middleware\HandleInertiaRequests;
use App\Http\Middleware\VerifyZktecoApiKey;
use App\Support\ApiError;
use Illuminate\Auth\AuthenticationException;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Middleware\AddLinkHeadersForPreloadedAssets;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\HttpExceptionInterface;
use Illuminate\Support\Facades\Route;
use Illuminate\Support\Str;
use Inertia\Inertia;
use Symfony\Component\HttpFoundation\Response;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
        then: function () {
            require base_path('routes/iclock.php');

            Route::middleware('api')
                ->prefix('api')
                ->group(base_path('routes/api_v1.php'));
        },
    )
    ->withMiddleware(function (Middleware $middleware) {
        $middleware->validateCsrfTokens(except: [
            'iclock/*',
        ]);

        // Web middleware
        $middleware->web(append: [
            EndRevokedAppSession::class,
            EnsureUserIsActive::class,
            HandleInertiaRequests::class,
            AddLinkHeadersForPreloadedAssets::class,
            EnsureMovementFinePaid::class,
            ActivateScheduledHrActions::class,
            BlockVisitorMutations::class,
        ]);

        // API middleware
        $middleware->api(append: [
            BlockVisitorMutations::class,
        ]);

        // Alias middleware
        $middleware->alias([
            'permission' => CheckPermission::class,
            'api.permission' => CheckApiPermission::class,
            'movement.fine' => EnsureMovementFinePaid::class,
            'zkteco.api' => VerifyZktecoApiKey::class,
        ]);
    })
    ->withExceptions(function (Exceptions $exceptions) {
        $exceptions->render(function (AuthenticationException $e, Request $request) {
            if ($request->is('api/v1/*') || $request->expectsJson()) {
                return ApiError::make('unauthenticated', 'Authentication required.', 401);
            }

            return null;
        });

        $exceptions->render(function (ValidationException $e, Request $request) {
            if ($request->is('api/v1/*')) {
                return ApiError::make(
                    'validation_error',
                    'The given data was invalid.',
                    422,
                    ['errors' => $e->errors()],
                );
            }

            return null;
        });

        $exceptions->render(function (HttpExceptionInterface $e, Request $request) {
            if (! $request->is('api/v1/*')) {
                return null;
            }

            $status = $e->getStatusCode();
            $code = match ($status) {
                403 => 'forbidden',
                404 => 'not_found',
                409 => 'conflict',
                423 => 'locked',
                429 => 'too_many_requests',
                503 => 'service_unavailable',
                default => 'http_error',
            };

            return ApiError::make(
                $code,
                $e->getMessage() !== '' ? $e->getMessage() : 'Request failed.',
                $status,
                retryable: in_array($status, [429, 503], true),
            );
        });

        $exceptions->respond(function (Response $response, Throwable $exception, Request $request) {
            if ($request->is('api/*', 'iclock/*') || ($request->expectsJson() && ! $request->header('X-Inertia'))) {
                return $response;
            }

            $status = $response->getStatusCode();
            if (! in_array($status, [401, 403, 404, 419, 429, 500, 502, 503], true)) {
                return $response;
            }

            $rawMessage = trim($exception->getMessage());
            $meta = match ($status) {
                401 => [
                    'title' => 'Authentication Required',
                    'title_bn' => 'লগইন করা প্রয়োজন।',
                    'reason' => $rawMessage !== '' ? $rawMessage : 'Your account is not signed in or your session has ended.',
                    'suggestion' => 'অনুগ্রহ করে পুনরায় লগইন করে চেষ্টা করুন।',
                ],
                403 => [
                    'title' => 'Access Denied',
                    'title_bn' => 'আপনার এই পেজ বা অ্যাকশনে প্রবেশের অনুমতি নেই।',
                    'reason' => $rawMessage !== '' ? $rawMessage : 'You do not have the required role or permission for this action.',
                    'suggestion' => 'প্রয়োজনে অ্যাডমিনিস্ট্রেটরের সাথে যোগাযোগ করে পারমিশন নিন।',
                ],
                404 => [
                    'title' => 'Page Not Found',
                    'title_bn' => 'অনুরোধ করা পেজ বা তথ্য পাওয়া যায়নি।',
                    'reason' => 'The requested page or record could not be found (it may have been moved or deleted).',
                    'suggestion' => 'URL-টি সঠিক কিনা যাচাই করুন অথবা ড্যাশবোর্ডে ফিরে যান।',
                ],
                419 => [
                    'title' => 'Page Expired',
                    'title_bn' => 'সেশন বা নিরাপত্তা টোকেনের মেয়াদ শেষ হয়েছে।',
                    'reason' => 'The page was open for too long or your CSRF security token expired.',
                    'suggestion' => 'পেজটি রিলোড করে আবার ফর্মটি সাবমিট করুন।',
                ],
                429 => [
                    'title' => 'Too Many Requests',
                    'title_bn' => 'স্বল্প সময়ে অতিরিক্ত রিকোয়েস্ট পাঠানো হয়েছে।',
                    'reason' => 'Rate limit exceeded due to too many rapid requests.',
                    'suggestion' => 'কিছুক্ষণ অপেক্ষা করে আবার চেষ্টা করুন।',
                ],
                502 => [
                    'title' => 'Bad Gateway',
                    'title_bn' => 'সার্ভার সংযোগে সাময়িক সমস্যা হয়েছে।',
                    'reason' => 'An upstream service returned an invalid response.',
                    'suggestion' => 'কিছুক্ষণ পর পেজটি রিলোড করুন।',
                ],
                503 => [
                    'title' => 'Service Unavailable',
                    'title_bn' => 'সার্ভার রক্ষণাবেক্ষণ বা সাময়িকভাবে বন্ধ রয়েছে।',
                    'reason' => $rawMessage !== '' ? $rawMessage : 'The application is currently in maintenance mode or temporarily overloaded.',
                    'suggestion' => 'অনুগ্রহ করে কিছুক্ষণ পর পুনরায় চেষ্টা করুন।',
                ],
                default => [
                    'title' => 'Server Error',
                    'title_bn' => 'সার্ভারে একটি অপ্রত্যাশিত ত্রুটি ঘটেছে।',
                    'reason' => 'An unexpected internal error occurred while processing your request.',
                    'suggestion' => 'পেজটি রিলোড করে দেখুন; সমস্যা চলতে থাকলে Ref কোডসহ অ্যাডমিনকে জানান।',
                ],
            };

            $canSeeDebug = config('app.debug') || ($request->user()?->isSuperAdmin() ?? false);
            $debug = null;
            if ($canSeeDebug && $status >= 400) {
                $debug = [
                    'exception' => get_class($exception),
                    'message' => $rawMessage,
                    'location' => str_replace(base_path().DIRECTORY_SEPARATOR, '', $exception->getFile()).':'.$exception->getLine(),
                ];
            }

            try {
                return Inertia::render('Errors/ErrorPage', [
                    'status' => $status,
                    'title' => $meta['title'],
                    'title_bn' => $meta['title_bn'],
                    'reason' => $meta['reason'],
                    'suggestion' => $meta['suggestion'],
                    'path' => $request->path(),
                    'error_id' => $status >= 500 ? 'ERR-'.strtoupper(Str::random(6)) : null,
                    'debug' => $debug,
                ])->toResponse($request)->setStatusCode($status);
            } catch (\Throwable) {
                return $response;
            }
        });
    })
    ->create();
