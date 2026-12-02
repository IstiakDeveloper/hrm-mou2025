<?php

namespace App\Http\Middleware;

use App\Support\MovementFineGate;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Symfony\Component\HttpFoundation\Response;

class EnsureMovementFinePaid
{
    /**
     * Handle an incoming request.
     *
     * @param  Closure(Request): (Response)  $next
     */
    public function handle(Request $request, Closure $next): Response
    {
        $user = Auth::user();

        if (! $user) {
            return $next($request);
        }

        // Super Admin and Visitor users bypass lock
        if ($user->isSuperAdmin() || $user->isVisitor()) {
            return $next($request);
        }

        // JSON bell polling must stay cheap; overdue fines are calculated by the daily scheduler.
        if ($request->is('notifications', 'notifications/*')) {
            return $next($request);
        }

        // Allowed routes when locked for fine payment
        $allowedRouteNames = [
            'movement.penalty.payment',
            'movement.penalty.status',
            'movement.penalty.submit',
            'logout',
        ];

        $routeName = $request->route()?->getName();

        if (! in_array($routeName, $allowedRouteNames, true) && MovementFineGate::blockingPenaltyId($user)) {
            // Redirect to the movement fine payment page
            return redirect()->route('movement.penalty.payment');
        }

        // Post-unlock step: resolve absent day(s) via Present (In/Out), Leave, Movement, or Confirm Absent.
        $resolutionAllowedRoutes = [
            'movement.penalty.resolve',
            'movement.penalty.resolve.submit',
            'movement.penalty.payment',
            'movement.penalty.status',
            'leave.applications.create',
            'leave.applications.store',
            'movements.create',
            'movements.store',
            'logout',
        ];

        if (! in_array($routeName, $resolutionAllowedRoutes, true) && MovementFineGate::pendingResolutionPenaltyId($user)) {
            return redirect()->route('movement.penalty.resolve');
        }

        return $next($request);
    }
}
