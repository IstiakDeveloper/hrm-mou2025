<?php

namespace App\Support;

use App\Models\RegionalOffice;
use App\Models\User;
use App\Models\Zone;
use App\Services\OrganogramAccessService;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;

/**
 * Which appraisals a user may read.
 *
 * Head Office reviewers and roles with the permission read all of them, line managers
 * read their own office, and anyone else only what they started or signed.
 */
final class EvaluationVisibility
{
    private const MODULES = ['promotion', 'confirmation', 'probation-increment', 'trainee'];

    private const HEAD_OFFICE_ROLES = [
        'Executive Director', 'Director (Microfinance)', 'Assistant Director (Microfinance)',
        'Director Finance and Accounts', 'Director Finance and Account', 'Director (Finance & Accounts)',
        'HR Manager', 'HR Admin', 'Assistant Director (HR)',
    ];

    /** Department whose staff verify appraisals, as in the workflow services. */
    private const HR_DEPARTMENT_ID = 5;

    /** @param  Builder<Model>  $query */
    public static function constrain(Builder $query, User $user): void
    {
        $scope = self::scope($user);
        if ($scope === null) {
            return;
        }

        $query->where(function (Builder $own) use ($scope, $user) {
            $own->where('initiator_id', $user->id)
                ->orWhereHas('signatures', fn ($signature) => $signature->where('user_id', $user->id));
            if ($scope['ids'] !== []) {
                $own->orWhereIn($scope['column'], $scope['ids']);
            }
        });
    }

    public static function canSee(User $user, Model $evaluation): bool
    {
        $scope = self::scope($user);

        return $scope === null
            || (int) $evaluation->getAttribute('initiator_id') === (int) $user->id
            || in_array((int) $evaluation->getAttribute($scope['column']), $scope['ids'], true)
            || $evaluation->signatures()->where('user_id', $user->id)->exists();
    }

    /** A "manager" title alone, such as Asst. Manager (IT), does not make someone a reviewer. */
    public static function titleGrantsAccess(User $user): bool
    {
        return self::hasDirectorTitle($user)
            || self::isHrStaffWithManagerTitle($user)
            || BranchOrganogram::lineManagerRoleName(self::title($user)) !== null;
    }

    /** @return array{column: string, ids: list<int>}|null Null means no limit. */
    private static function scope(User $user): ?array
    {
        $roles = OrganogramAccessService::mergedRoleNames($user);
        if ($user->isSuperAdmin() || array_intersect(self::HEAD_OFFICE_ROLES, $roles) !== [] || OrganogramAccessService::isExecutiveDirector($user)) {
            return null;
        }

        $line = match (true) {
            in_array('Branch Manager', $roles, true) || $user->hasDirectPermission('branch_manager') => 'Branch Manager',
            in_array('Regional Manager', $roles, true) || $user->hasDirectPermission('organogram.regional_manager') => 'Regional Manager',
            in_array('Zonal Manager', $roles, true) || $user->hasDirectPermission('organogram.zonal_manager') => 'Zonal Manager',
            default => null,
        };

        if ($line === null) {
            $granted = collect(self::MODULES)->contains(fn (string $module) => $user->hasDirectPermission($module.'-evaluations.view'));
            if ($granted || OrganogramAccessService::hasOrganogramLineRole($user) || self::hasDirectorTitle($user) || self::isHrStaffWithManagerTitle($user)) {
                return null;
            }
            $line = BranchOrganogram::lineManagerRoleName(self::title($user));
        }

        $employee = $user->employee;
        $employeeId = (int) $user->employee_id;

        [$column, $ids] = match ($line) {
            'Branch Manager' => ['branch_id', [$employee?->current_branch_id ?? $user->branch_id]],
            'Regional Manager' => ['regional_office_id', [
                $employee?->branch?->regional_office_id,
                ...($employeeId > 0 ? RegionalOffice::query()->where('regional_manager_employee_id', $employeeId)->pluck('id') : []),
            ]],
            'Zonal Manager' => ['zone_id', [
                $employee?->branch?->regionalOffice?->zone_id,
                ...($employeeId > 0 ? Zone::query()->where('zone_manager_employee_id', $employeeId)->pluck('id') : []),
            ]],
            default => ['branch_id', []],
        };

        return ['column' => $column, 'ids' => array_values(array_unique(array_map('intval', array_filter($ids))))];
    }

    private static function title(User $user): string
    {
        $user->loadMissing('employee.designation');

        return mb_strtolower(trim((string) $user->employee?->designation?->name));
    }

    private static function hasDirectorTitle(User $user): bool
    {
        return str_contains(self::title($user), 'director') || str_contains(self::title($user), 'পরিচালক');
    }

    private static function isHrStaffWithManagerTitle(User $user): bool
    {
        $title = self::title($user);

        return (int) $user->employee?->department_id === self::HR_DEPARTMENT_ID
            && (str_contains($title, 'manager') || str_contains($title, 'ব্যবস্থাপক'));
    }
}
