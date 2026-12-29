<?php

namespace App\Http\Middleware;

use App\Services\Mobile\WebSessionLink;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Laravel\Sanctum\PersonalAccessToken;
use Symfony\Component\HttpFoundation\Response;

/** A website session opened by the app ends when the app signs out. Other sessions are untouched. */
class EndRevokedAppSession
{
    public function handle(Request $request, Closure $next): Response
    {
        $tokenId = $request->hasSession() ? $request->session()->get(WebSessionLink::SESSION_TOKEN) : null;

        if ($tokenId !== null && ! WebSessionLink::usable(PersonalAccessToken::query()->find($tokenId))) {
            Auth::guard('web')->logout();
            $request->session()->invalidate();
            $request->session()->regenerateToken();

            return $request->header('X-Inertia')
                ? response('', 409, ['X-Inertia-Location' => route('login')])
                : redirect()->route('login');
        }

        return $next($request);
    }
}
