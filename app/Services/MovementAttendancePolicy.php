<?php

namespace App\Services;

use App\Models\Employee;
use App\Models\RegionalOffice;
use App\Models\Zone;
use App\Support\BranchOrganogram;
use Illuminate\Database\Eloquent\Builder;

class MovementAttendancePolicy
{
    public static function employees(): Builder
    {
        return Employee::query()->select(['id', 'employee_id', 'pin', 'name_en', 'name_bn', 'current_branch_id',
            'designation_id', 'project_id', 'movement_attendance_override'])
            ->with(['branch:id,name,branch_code,is_head_office', 'designation:id,name'])
            ->addSelect([
                'assigned_region' => RegionalOffice::select('id')->where('is_active', true)
                    ->whereColumn('regional_manager_employee_id', 'employees.id')->limit(1),
                'assigned_zone' => Zone::select('id')->where('is_active', true)
                    ->whereColumn('zone_manager_employee_id', 'employees.id')->limit(1),
            ]);
    }

    public static function defaultReason(Employee $employee): ?string
    {
        if ($employee->branch?->is_head_office) {
            return 'Head Office';
        }
        if ($employee->assigned_zone) {
            return 'Zonal Manager';
        }
        if ($employee->assigned_region) {
            return 'Regional Manager';
        }

        $title = $employee->designation?->name;
        $role = BranchOrganogram::lineManagerRoleName($title);
        if (in_array($role, ['Regional Manager', 'Zonal Manager'], true)
            && ! preg_match('/\b(assistant|asst|deputy|trainee)\b/i', $title)) {
            return $role;
        }

        return null;
    }

    public static function enabledFor(int $employeeId): bool
    {
        $employee = self::employees()->findOrFail($employeeId);

        return $employee->movement_attendance_override ?? (self::defaultReason($employee) !== null);
    }
}
