<?php

namespace App\Services;

use App\Models\Employee;
use App\Models\MovementAttendanceRule;
use App\Models\RegionalOffice;
use App\Models\Zone;
use App\Support\BranchOrganogram;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Facades\Schema;

class MovementAttendancePolicy
{
    public static function employees(): Builder
    {
        return Employee::query()->select([
            'id',
            'employee_id',
            'pin',
            'name_en',
            'name_bn',
            'current_branch_id',
            'designation_id',
            'department_id',
            'project_id',
            'movement_attendance_override',
        ])
            ->with([
                'branch:id,name,branch_code,is_head_office',
                'designation:id,name',
                'department:id,name',
                'project:id,name,code',
            ])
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
            && ! preg_match('/\b(assistant|asst|deputy|trainee)\b/i', (string) $title)) {
            return $role;
        }

        return null;
    }

    /**
     * Load all branch, project, and department rules keyed by scope type and ID.
     *
     * @return array<string, array<int, bool>>
     */
    public static function ruleMap(): array
    {
        $map = [
            MovementAttendanceRule::SCOPE_BRANCH => [],
            MovementAttendanceRule::SCOPE_PROJECT => [],
            MovementAttendanceRule::SCOPE_DEPARTMENT => [],
        ];

        if (! Schema::hasTable('movement_attendance_rules')) {
            return $map;
        }

        foreach (MovementAttendanceRule::query()->get(['scope_type', 'scope_id', 'is_enabled']) as $rule) {
            $map[$rule->scope_type][(int) $rule->scope_id] = (bool) $rule->is_enabled;
        }

        return $map;
    }

    /**
     * Resolve effective movement auto-attendance decision and its source.
     * Precedence: Employee override > Department > Project > Branch > System Default.
     *
     * @param  array<string, array<int, bool>>|null  $ruleMap
     * @return array{enabled: bool, source: string, reason: string}
     */
    public static function resolveForEmployee(Employee $employee, ?array $ruleMap = null): array
    {
        if ($employee->movement_attendance_override !== null) {
            return [
                'enabled' => (bool) $employee->movement_attendance_override,
                'source' => 'employee',
                'reason' => 'Employee assignment',
            ];
        }

        $rules = $ruleMap ?? self::ruleMap();

        if ($employee->department_id && array_key_exists((int) $employee->department_id, $rules[MovementAttendanceRule::SCOPE_DEPARTMENT] ?? [])) {
            return [
                'enabled' => $rules[MovementAttendanceRule::SCOPE_DEPARTMENT][(int) $employee->department_id],
                'source' => MovementAttendanceRule::SCOPE_DEPARTMENT,
                'reason' => 'Department rule',
            ];
        }

        if ($employee->project_id && array_key_exists((int) $employee->project_id, $rules[MovementAttendanceRule::SCOPE_PROJECT] ?? [])) {
            return [
                'enabled' => $rules[MovementAttendanceRule::SCOPE_PROJECT][(int) $employee->project_id],
                'source' => MovementAttendanceRule::SCOPE_PROJECT,
                'reason' => 'Project rule',
            ];
        }

        if ($employee->current_branch_id && array_key_exists((int) $employee->current_branch_id, $rules[MovementAttendanceRule::SCOPE_BRANCH] ?? [])) {
            return [
                'enabled' => $rules[MovementAttendanceRule::SCOPE_BRANCH][(int) $employee->current_branch_id],
                'source' => MovementAttendanceRule::SCOPE_BRANCH,
                'reason' => 'Branch rule',
            ];
        }

        $defaultReason = self::defaultReason($employee);

        return [
            'enabled' => $defaultReason !== null,
            'source' => 'default',
            'reason' => $defaultReason ?? 'Branch staff (below RM)',
        ];
    }

    public static function enabledFor(int $employeeId): bool
    {
        $employee = self::employees()->findOrFail($employeeId);

        return self::resolveForEmployee($employee)['enabled'];
    }
}
