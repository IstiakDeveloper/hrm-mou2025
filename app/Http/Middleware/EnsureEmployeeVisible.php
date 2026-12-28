<?php

namespace App\Http\Middleware;

use App\Models\Employee;
use App\Models\Movement;
use App\Services\OrganogramAccessService;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/**
 * Lists are already limited to the employees a user may see. This applies the same
 * limit when a single employee or movement is opened directly by its id.
 */
class EnsureEmployeeVisible
{
    public function handle(Request $request, Closure $next): Response
    {
        $employee = $request->route('employee');
        $movement = $request->route('movement');

        $employeeId = match (true) {
            $employee instanceof Employee => (int) $employee->getKey(),
            $employee !== null => (int) $employee,
            $movement instanceof Movement => (int) $movement->employee_id,
            $movement !== null => (int) Movement::query()->whereKey($movement)->value('employee_id'),
            default => null,
        };

        if ($employeeId !== null && ! OrganogramAccessService::userCanSeeEmployee($request->user(), $employeeId)) {
            return redirect()->route('error.403', ['reason' => 'out_of_scope']);
        }

        return $next($request);
    }
}
