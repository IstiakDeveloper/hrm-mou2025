<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class BlockVisitorMutations
{
    /**
     * Allow read-only HTTP methods and logout for Visitor users; block all mutations.
     *
     * @param  Closure(Request): (Response)  $next
     */
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();

        if (! $user || ! method_exists($user, 'isVisitor') || ! $user->isVisitor()) {
            return $next($request);
        }

        if (in_array($request->method(), ['GET', 'HEAD', 'OPTIONS'], true)) {
            return $next($request);
        }

        if ($request->routeIs('logout') || $request->is('logout', 'api/v1/auth/logout')) {
            return $next($request);
        }

        if ($request->expectsJson() || $request->is('api/*')) {
            return response()->json([
                'message' => 'Visitor accounts have read-only access and cannot create, edit, or delete data.',
            ], 403);
        }

        return redirect()->route('error.403', [
            'reason' => 'visitor_read_only',
        ]);
    }
}
