<?php

namespace App\Services;

use App\Models\Employee;
use App\Models\LeaveApplication;
use App\Models\LeaveBalance;
use App\Models\LeaveType;
use App\Support\BangladeshDate;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Collection;

class LeaveBalanceAllocationService
{
    public function allocateForNewEmployee(Employee $employee): void
    {
        if (($employee->status ?? 'active') !== 'active') {
            return;
        }

        $currentYear = BangladeshDate::now()->year;
        $year = max($currentYear, $employee->joining_date?->year ?? $currentYear);

        foreach (LeaveType::query()->get() as $type) {
            if ($type->appliesToGender($employee->gender)) {
                $this->createBalance($employee->id, $type, $year, 0);
            }
        }
    }

    /** @return array{employees: int, leave_types: int, missing: int, created: int} */
    public function backfill(int $year, bool $dryRun = false): array
    {
        $types = LeaveType::query()->get();
        $stats = ['employees' => 0, 'leave_types' => $types->count(), 'missing' => 0, 'created' => 0];

        if ($types->isEmpty()) {
            return $stats;
        }

        Employee::query()->where('status', 'active')->employedAsOf($year.'-12-31')
            ->select(['id', 'gender'])
            ->with(['leaveBalances' => fn ($balances) => $balances->where('year', $year)->select(['employee_id', 'leave_type_id'])])
            ->chunkById(200, function (Collection $employees) use ($types, $year, $dryRun, &$stats) {
                $stats['employees'] += $employees->count();
                $missing = [];
                foreach ($employees as $employee) {
                    $existing = $employee->leaveBalances->keyBy('leave_type_id');
                    foreach ($types as $type) {
                        if (! $existing->has($type->id) && $type->appliesToGender($employee->gender)) {
                            $missing[$employee->id][$type->id] = $type;
                            $stats['missing']++;
                        }
                    }
                }

                if ($dryRun || $missing === []) {
                    return;
                }

                $usage = $this->approvedUsage($missing, $year);
                foreach ($missing as $employeeId => $missingTypes) {
                    foreach ($missingTypes as $typeId => $type) {
                        $created = $this->createBalance($employeeId, $type, $year, $usage[$employeeId][$typeId] ?? 0);
                        $stats['created'] += (int) $created;
                    }
                }
            });

        return $stats;
    }

    /**
     * Leave approval charges the balance for the approval year. For legacy rows
     * without an approval timestamp, the application update is the closest record.
     */
    private function approvedUsage(array $missing, int $year): array
    {
        $applications = LeaveApplication::query()->whereIn('employee_id', array_keys($missing))
            ->where('status', 'approved')
            ->select(['employee_id', 'leave_type_id', 'days', 'updated_at', 'applied_at', 'start_date'])
            ->withMax(['approvals as approved_at' => fn (Builder $approvals) => $approvals->where('status', 'approved')], 'approved_at')
            ->cursor();

        $usage = [];
        foreach ($applications as $application) {
            $employeeId = $application->employee_id;
            $typeId = $application->leave_type_id;
            if (! isset($missing[$employeeId][$typeId])) {
                continue;
            }

            $approvalDate = $application->approved_at ?? $application->updated_at ?? $application->applied_at ?? $application->start_date;
            if (BangladeshDate::parseStartOfDay($approvalDate)->year === $year) {
                $usage[$employeeId][$typeId] = ($usage[$employeeId][$typeId] ?? 0) + max(0, (int) $application->days);
            }
        }

        return $usage;
    }

    private function createBalance(int $employeeId, LeaveType $type, int $year, int $usedDays): bool
    {
        $allocated = $type->is_paid ? (int) $type->days_allowed : 0;

        return LeaveBalance::query()->createOrFirst([
            'employee_id' => $employeeId,
            'leave_type_id' => $type->id,
            'year' => $year,
        ], [
            'allocated_days' => $allocated,
            'used_days' => $usedDays,
            'remaining_days' => $type->is_paid ? $allocated - $usedDays : 0,
        ])->wasRecentlyCreated;
    }
}
