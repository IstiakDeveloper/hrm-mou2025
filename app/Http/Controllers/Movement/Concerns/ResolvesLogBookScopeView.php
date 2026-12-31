<?php

namespace App\Http\Controllers\Movement\Concerns;

use App\Models\Branch;
use App\Models\Employee;
use App\Models\RegionalOffice;
use App\Models\User;
use App\Models\Zone;
use App\Services\OrganogramAccessService;
use Illuminate\Http\Request;

trait ResolvesLogBookScopeView
{
    private function userHasPersonalLogBookView(User $user): bool
    {
        return (int) $user->employee_id > 0;
    }

    private function userCanSeeTeamLogBooks(User $user): bool
    {
        if ($user->isSuperAdmin() || $user->hasPermission('employees.admin') || $user->hasPermission('movements.edit')) {
            return true;
        }

        if (! $user->hasPermission('movements.view')) {
            return false;
        }

        $query = Employee::query()->where('status', 'active');
        OrganogramAccessService::constrainVisibleEmployees($query, $user);

        if ($user->employee_id) {
            $query->where('id', '!=', (int) $user->employee_id);
        }

        return $query->exists();
    }

    /**
     * @return array{view: string, canMine: bool, canTeam: bool, showTabs: bool}
     */
    private function resolveLogBookScopeView(Request $request, User $user): array
    {
        $canMine = $this->userHasPersonalLogBookView($user);
        $canTeam = $this->userCanSeeTeamLogBooks($user);
        $showTabs = $canMine && $canTeam;

        if ($showTabs) {
            $view = (string) $request->input('view', 'team');
            $view = in_array($view, ['mine', 'team'], true) ? $view : 'team';
        } elseif ($canMine) {
            $view = 'mine';
        } else {
            $view = 'team';
        }

        return [
            'view' => $view,
            'canMine' => $canMine,
            'canTeam' => $canTeam,
            'showTabs' => $showTabs,
        ];
    }

    private function applyLogBookScopeView($query, User $user, string $view, bool $showTabs): void
    {
        $employeeId = (int) $user->employee_id;

        if ($view === 'mine' && $employeeId > 0) {
            $query->where('employee_id', $employeeId);

            return;
        }

        if ($view === 'team' && $showTabs && $employeeId > 0) {
            $query->where('employee_id', '!=', $employeeId);
        }
    }

    /**
     * Zone, regional office and branch options, limited to the branches the user can access.
     *
     * @return array{zones: \Illuminate\Support\Collection, regionalOffices: \Illuminate\Support\Collection, branches: \Illuminate\Support\Collection}
     */
    private function getOrganizationFilters(User $user, bool $allBranches = false): array
    {
        $branchIds = $allBranches ? null : OrganogramAccessService::accessibleBranchIdList($user);

        if ($branchIds === []) {
            return ['zones' => collect(), 'regionalOffices' => collect(), 'branches' => collect()];
        }

        $branchesQuery = Branch::query()->where('is_active', true)->orderBy('branch_code')->orderBy('name')
            ->select(['id', 'name', 'branch_code', 'regional_office_id']);

        if ($branchIds !== null) {
            $branchesQuery->whereIn('id', $branchIds);
        }

        $branches = $branchesQuery->get();
        $roIds = $branches->pluck('regional_office_id')->filter()->unique()->values();

        $regionalOffices = $roIds->isEmpty() ? collect()
            : RegionalOffice::query()->whereIn('id', $roIds)->where('is_active', true)
                ->orderBy('code')->orderBy('name')->get(['id', 'name', 'code', 'zone_id']);

        $zoneIds = $regionalOffices->pluck('zone_id')->filter()->unique()->values();

        $zones = $zoneIds->isEmpty() ? collect()
            : Zone::query()->whereIn('id', $zoneIds)->where('is_active', true)
                ->orderBy('code')->orderBy('name')->get(['id', 'name', 'code']);

        return ['zones' => $zones, 'regionalOffices' => $regionalOffices, 'branches' => $branches];
    }

    /**
     * Filter by the employee's current branch. The narrowest selected level wins.
     */
    private function applyOrganizationFilters($query, Request $request): void
    {
        $selected = function (string $key) use ($request): ?int {
            $value = $request->input($key);

            return is_numeric($value) ? (int) $value : null;
        };

        if ($branchId = $selected('branch_id')) {
            $query->whereHas('employee', fn ($q) => $q->where('current_branch_id', $branchId));
        } elseif ($regionalOfficeId = $selected('regional_office_id')) {
            $query->whereHas('employee.branch', fn ($q) => $q->where('regional_office_id', $regionalOfficeId));
        } elseif ($zoneId = $selected('zone_id')) {
            $query->whereHas('employee.branch.regionalOffice', fn ($q) => $q->where('zone_id', $zoneId));
        }
    }
}
