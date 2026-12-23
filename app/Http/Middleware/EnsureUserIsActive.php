<?php

namespace App\Http\Middleware;

use App\Models\User;
use App\Support\ApiError;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Laravel\Sanctum\PersonalAccessToken;
use Symfony\Component\HttpFoundation\Response;

class EnsureUserIsActive
{
    private const INACTIVE_MESSAGE = 'This account is inactive. Please contact your administrator.';

    /**
     * Reject or log out authenticated users whose account or linked employee is inactive/closed.
     *
     * @param  Closure(Request): (Response)  $next
     */
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user() ?? Auth::user();

        if (! $user instanceof User) {
            return $next($request);
        }

        if ($user->isAccountActive()) {
            return $next($request);
        }

        $token = method_exists($user, 'currentAccessToken') ? $user->currentAccessToken() : null;
        if ($token instanceof PersonalAccessToken) {
            $token->delete();
        }

        if (Auth::guard('web')->check()) {
            Auth::guard('web')->logout();
        }

        if ($request->hasSession()) {
            $request->session()->invalidate();
            $request->session()->regenerateToken();
            $request->session()->flash('error', self::INACTIVE_MESSAGE);
        }

        if ($request->is('api/v1/*')) {
            return ApiError::make('account_inactive', self::INACTIVE_MESSAGE, 401);
        }

        if ($request->is('api/*') || ($request->expectsJson() && ! $request->header('X-Inertia'))) {
            return response()->json(['message' => self::INACTIVE_MESSAGE], 401);
        }

        if ($request->header('X-Inertia')) {
            return response('', 409, [
                'X-Inertia-Location' => route('login'),
            ]);
        }

        return redirect()->route('login');
    }
}
