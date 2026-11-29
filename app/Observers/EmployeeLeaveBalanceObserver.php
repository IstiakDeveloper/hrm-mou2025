<?php

namespace App\Observers;

use App\Models\Employee;
use App\Services\LeaveBalanceAllocationService;
use App\Support\CachedSchema;

class EmployeeLeaveBalanceObserver
{
    public function __construct(private readonly LeaveBalanceAllocationService $allocation) {}

    public function created(Employee $employee): void
    {
        if (CachedSchema::hasTable('leave_types') && CachedSchema::hasTable('leave_balances')) {
            $this->allocation->allocateForNewEmployee($employee);
        }
    }
}
