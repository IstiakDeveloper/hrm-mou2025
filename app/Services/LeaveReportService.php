<?php

namespace App\Services;

use App\Models\Branch;
use App\Models\Department;
use App\Models\Employee;
use App\Models\LeaveApplication;
use App\Models\LeaveType;
use App\Models\Project;
use App\Models\User;
use Carbon\CarbonImmutable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Pagination\LengthAwarePaginator;
use Illuminate\Support\Collection;

class LeaveReportService
{
    private const POSTING_FILTERS = [
        'branch_id' => 'current_branch_id',
        'project_id' => 'project_id',
        'department_id' => 'department_id',
    ];

    private const EMPTY_TOTALS = ['paid' => 0, 'unpaid' => 0, 'approved' => 0, 'available' => null];

    public function filterOptions(User $user): array
    {
        $employees = $this->visibleEmployees($user);

        return [
            'branches' => Branch::query()->whereIn('id', (clone $employees)->select('current_branch_id'))
                ->orderBy('branch_code')->orderBy('name')->get(['id', 'name', 'branch_code']),
            'projects' => Project::query()->whereIn('id', (clone $employees)->select('project_id'))->orderBy('name')->get(['id', 'name']),
            'departments' => Department::query()->whereIn('id', (clone $employees)->select('department_id'))->orderBy('name')->get(['id', 'name']),
            'leaveTypes' => LeaveType::query()->orderBy('name')->get(['id', 'name']),
        ];
    }

    public function employeeOption(User $user, ?int $id): ?array
    {
        $employee = $id ? $this->visibleEmployees($user)->find($id) : null;

        return $employee ? $this->employeeIdentity($employee) : null;
    }

    public function employeeOptions(User $user, array $filters, string $search): Collection
    {
        $employees = $this->visibleEmployees($user);
        $this->filterPosting($employees, $filters);

        return $employees->when($search !== '', fn (Builder $query) => $query->where(function (Builder $query) use ($search) {
            $pattern = '%'.$search.'%';
            $query->where('name_en', 'like', $pattern)->orWhere('name_bn', 'like', $pattern)
                ->orWhere('employee_id', 'like', $pattern)->orWhere('pin', 'like', $pattern);
        }))
            ->orderBy('name_en')->orderBy('id')->limit(30)
            ->get(['id', 'employee_id', 'name_en', 'name_bn', 'pin'])
            ->map(fn (Employee $employee) => $this->employeeIdentity($employee));
    }

    public function summary(User $user, array $filters, ?int $page = null, bool $includeLedger = false): array
    {
        $start = CarbonImmutable::parse($filters['start_date']);
        $end = CarbonImmutable::parse($filters['end_date']);
        $pageSize = 25;
        $rowCount = 0;
        $rows = [];
        $branches = [];
        $totals = self::EMPTY_TOTALS;
        $ledgerDates = [];

        $this->reportEmployees($user, $filters)
            ->with([
                'currentBranch:id,name', 'department:id,name', 'project:id,name', 'designation:id,name',
                'leaveApplications' => fn ($query) => $this->filterApplications($query->getQuery(), $filters)->with('leaveType:id,name,is_paid')->orderBy('start_date')->orderBy('id'),
            ])
            ->orderBy(Branch::query()->select('name')->whereColumn('branches.id', 'employees.current_branch_id'))
            ->orderBy('current_branch_id')->orderBy('name_en')->orderBy('id')
            ->chunk(250, function (Collection $employees) use ($start, $end, $page, $pageSize, $includeLedger, &$rowCount, &$rows, &$branches, &$totals, &$ledgerDates) {
                foreach ($employees as $employee) {
                    $period = $this->periodUsage($employee->leaveApplications, $start, $end, $includeLedger);
                    $usage = $period['totals'];
                    $usage['available'] = $employee->available_paid_days;

                    $row = $this->employeeRow($employee) + $usage + ['number' => ++$rowCount];
                    $branch = $row['branch_key'];
                    $branches[$branch] ??= ['totals' => self::EMPTY_TOTALS, 'last_number' => 0];
                    $this->addTotals($branches[$branch]['totals'], $usage);
                    $this->addTotals($totals, $usage);
                    $branches[$branch]['last_number'] = $rowCount;

                    if ($page === null || ($rowCount > ($page - 1) * $pageSize && $rowCount <= $page * $pageSize)) {
                        $rows[] = $row;
                    }
                    if ($includeLedger) {
                        $ledgerDates[$employee->id] = $period['dates'];
                    }
                }
            });

        return [
            'rows' => $page === null ? $rows : new LengthAwarePaginator($rows, $rowCount, $pageSize, $page),
            'branches' => $branches,
            'totals' => $totals,
            'ledgerDates' => $ledgerDates,
        ];
    }

    public function ledger(User $user, array $filters): array
    {
        $employee = $this->reportEmployees($user, $filters)->with(['currentBranch', 'department', 'project', 'designation'])->firstOrFail();
        $start = CarbonImmutable::parse($filters['start_date']);
        $end = CarbonImmutable::parse($filters['end_date']);
        $applications = $this->filterApplications(LeaveApplication::query()->where('employee_id', $employee->id), $filters)
            ->with('leaveType:id,name,is_paid')->orderBy('start_date')->orderBy('id')->get();
        $period = $this->periodUsage($applications, $start, $end, true);
        $period['totals']['available'] = $employee->available_paid_days;

        return ['employee' => $this->employeeRow($employee)] + $period;
    }

    private function visibleEmployees(User $user): Builder
    {
        $query = Employee::query();
        // Keep the employee and balance queries in the same scope as existing Leave Applications.
        if ($user->isBranchAccount()) {
            return $user->branch_id ? $query->where('current_branch_id', $user->branch_id) : $query->whereRaw('1 = 0');
        }
        if (OrganogramAccessService::hasUnrestrictedLeaveApplicationAccess($user)) {
            return $query;
        }
        if ($user->hasPermission('leave-applications.view') || $user->hasPermission('leave-applications.approve')) {
            OrganogramAccessService::constrainVisibleEmployees($query, $user);

            return $query;
        }

        return $query->whereKey($user->employee_id ?? 0);
    }

    private function filterPosting(Builder $query, array $filters): void
    {
        foreach (self::POSTING_FILTERS as $key => $column) {
            $query->when($filters[$key] ?? null, fn (Builder $query, $id) => $query->where($column, $id));
        }
    }

    private function reportEmployees(User $user, array $filters): Builder
    {
        $query = $this->visibleEmployees($user);
        $this->filterPosting($query, $filters);
        $inPeriod = fn (Builder $applications) => $this->filterApplications($applications, $filters);
        $balanceYear = CarbonImmutable::parse($filters['end_date'])->year;

        return $query->select(['id', 'employee_id', 'pin', 'name_en', 'name_bn', 'current_branch_id', 'department_id', 'project_id', 'designation_id'])
            ->withSum([
                'leaveBalances as available_paid_days' => fn (Builder $balances) => $balances->where('year', $balanceYear)
                    ->when($filters['leave_type_id'], fn (Builder $balances, $type) => $balances->where('leave_type_id', $type))
                    ->whereHas('leaveType', fn (Builder $type) => $type->where('is_paid', true)),
            ], 'remaining_days')
            ->withCasts(['available_paid_days' => 'integer'])
            ->when($filters['employee_id'], fn (Builder $query, $id) => $query->whereKey($id))
            ->when(
                $filters['leave_usage'] === 'used',
                fn (Builder $query) => $query->whereHas('leaveApplications', $inPeriod),
                fn (Builder $query) => $query->where(fn (Builder $query) => $query
                    ->where(fn (Builder $active) => $active->whereIn('status', ['active', 'on_leave'])->employedAsOf($filters['end_date']))
                    ->orWhereHas('leaveApplications', $inPeriod)),
            );
    }

    private function filterApplications(Builder $query, array $filters): Builder
    {
        // The charged days are consecutive calendar days. Derive their last date from the
        // saved count so legacy end-date errors cannot lose or add charged days.
        $chargedEnd = match ($query->getConnection()->getDriverName()) {
            'sqlite' => "date(start_date, (days - 1) || ' days')",
            'pgsql' => '(start_date + (days - 1))',
            'sqlsrv' => 'DATEADD(day, days - 1, start_date)',
            default => 'DATE_ADD(start_date, INTERVAL (days - 1) DAY)',
        };

        $dayAfterEnd = CarbonImmutable::parse($filters['end_date'])->addDay()->toDateString();

        return $query->where('status', 'approved')->where('days', '>', 0)
            ->where('start_date', '<', $dayAfterEnd)->whereRaw($chargedEnd.' >= ?', [$filters['start_date']])
            ->when($filters['leave_type_id'], fn (Builder $query, $type) => $query->where('leave_type_id', $type));
    }

    private function periodUsage(Collection $applications, CarbonImmutable $start, CarbonImmutable $end, bool $includeDates): array
    {
        $totals = self::EMPTY_TOTALS;
        $dates = [];
        foreach ($applications as $application) {
            $leaveStart = CarbonImmutable::instance($application->start_date);
            $first = $leaveStart->max($start);
            $last = $leaveStart->addDays((int) $application->days - 1)->min($end);
            $days = (int) $first->diffInDays($last) + 1;
            $paid = (bool) $application->leaveType->is_paid;
            $totals[$paid ? 'paid' : 'unpaid'] += $days;
            $totals['approved'] += $days;

            if ($includeDates) {
                for ($date = $first; $date <= $last; $date = $date->addDay()) {
                    $dates[] = [
                        'date' => $date->toDateString(), 'type' => $application->leaveType->name,
                        'paid' => $paid, 'days' => 1,
                        'application_id' => $application->id,
                    ];
                }
            }
        }
        usort($dates, fn (array $left, array $right) => [$left['date'], $left['application_id']] <=> [$right['date'], $right['application_id']]);

        return ['totals' => $totals, 'dates' => $dates];
    }

    private function employeeIdentity(Employee $employee): array
    {
        return [
            'id' => $employee->id, 'employee_code' => $employee->employee_id ?: $employee->pin,
            'name' => $employee->full_name_en ?: (trim((string) $employee->name_bn) ?: 'Employee #'.$employee->id),
        ];
    }

    private function employeeRow(Employee $employee): array
    {
        return $this->employeeIdentity($employee) + [
            'designation' => $employee->designation?->name,
            'branch_key' => 'branch-'.($employee->current_branch_id ?? 'none'),
            'branch' => $employee->currentBranch?->name ?? 'No branch assigned',
            'project' => $employee->project?->name,
            'department' => $employee->department?->name,
        ];
    }

    private function addTotals(array &$totals, array $row): void
    {
        foreach (['paid', 'unpaid', 'approved', 'available'] as $column) {
            if ($row[$column] !== null) {
                $totals[$column] = ($totals[$column] ?? 0) + $row[$column];
            }
        }
    }
}
