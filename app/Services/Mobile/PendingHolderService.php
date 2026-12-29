<?php

namespace App\Services\Mobile;

use App\Http\Controllers\Leave\LeaveApplicationController;
use App\Models\AssetDisposal;
use App\Models\Confirmation;
use App\Models\ConfirmationEvaluation;
use App\Models\Demotion;
use App\Models\Employee;
use App\Models\FinalClearance;
use App\Models\LeaveApplication;
use App\Models\LoanApplication;
use App\Models\MovementLogBookPayment;
use App\Models\MovementPenalty;
use App\Models\ProbationIncrementEvaluation;
use App\Models\Promotion;
use App\Models\PromotionEvaluation;
use App\Models\ResignationApplication;
use App\Models\Separation;
use App\Models\TraineeEvaluation;
use App\Models\Transfer;
use App\Models\User;
use App\Services\ConfirmationEvaluationWorkflowService;
use App\Services\FinalClearanceService;
use App\Services\LogBookPaymentWorkflowService;
use App\Services\MotorcycleLoanApplicationService;
use App\Services\OrganogramAccessService;
use App\Services\ProbationIncrementWorkflowService;
use App\Services\PromotionEvaluationWorkflowService;
use App\Services\ResignationWorkflowService;
use App\Services\TraineeWorkflowService;
use Closure;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Collection;

/**
 * Tells who a pending record is waiting for.
 *
 * Likely people come from the stage; the workflow's own can-act check then decides,
 * so the name shown is always someone who can really take the next step.
 */
class PendingHolderService
{
    private const MAX_IDS = 60;

    private const HR = ['HR Manager', 'HR Admin', 'Assistant Director (HR)'];

    private const DIRECTORS = [
        'Director (Microfinance)', 'Assistant Director (Microfinance)',
        'Director Finance and Accounts', 'Director Finance and Account', 'Director (Finance & Accounts)',
    ];

    private const LABELS = [
        'supervisor' => 'Supervisor', 'bm' => 'Branch Manager', 'rm' => 'Regional Manager', 'zm' => 'Zonal Manager',
        'department_head' => 'Department Head', 'director' => 'Director', 'director_fa' => 'Director (Finance & Accounts)',
        'hr' => 'HR', 'accounts' => 'Accounts', 'pending_disbursement' => 'Accounts', 'ed' => 'Executive Director',
    ];

    private const LIFECYCLE = [
        'transfers' => Transfer::class,
        'promotions' => Promotion::class,
        'demotions' => Demotion::class,
        'confirmations' => Confirmation::class,
        'separations' => Separation::class,
    ];

    /** @var array<string, Collection<int, User>> */
    private array $people = [];

    /**
     * @param  list<int>  $ids
     * @return array<int, array{role: ?string, names: list<string>, more: int}>
     */
    public function for(User $viewer, string $type, array $ids): array
    {
        $ids = array_slice(array_values(array_unique(array_map('intval', $ids))), 0, self::MAX_IDS);
        $resolver = $this->resolver($type);
        if ($resolver === null || $ids === []) {
            return [];
        }

        [$model, $describe] = $resolver;
        $result = [];

        foreach ($model::query()->whereKey($ids)->get() as $record) {
            if (! $this->mayKnow($viewer, $record)) {
                continue;
            }
            $holder = $describe($record);
            if ($holder !== null) {
                $result[(int) $record->getKey()] = $holder;
            }
        }

        return $result;
    }

    /** @return array{0: class-string<Model>, 1: Closure}|null */
    private function resolver(string $type): ?array
    {
        if (isset(self::LIFECYCLE[$type])) {
            return [self::LIFECYCLE[$type], fn (Model $row) => $row->status === 'pending'
                ? $this->permitted($type.'.approve', $row)
                : null];
        }

        return match ($type) {
            'leave/applications' => [LeaveApplication::class, $this->leave(...)],
            'movement-log-book-payments' => [MovementLogBookPayment::class, $this->logBook(...)],
            'promotion-evaluations' => [PromotionEvaluation::class, $this->reviewed(PromotionEvaluationWorkflowService::class)],
            'confirmation-evaluations' => [ConfirmationEvaluation::class, $this->reviewed(ConfirmationEvaluationWorkflowService::class)],
            'probation-increment-evaluations' => [ProbationIncrementEvaluation::class, $this->reviewed(ProbationIncrementWorkflowService::class)],
            'trainee-evaluations' => [TraineeEvaluation::class, $this->reviewed(TraineeWorkflowService::class)],
            'resignation-applications' => [ResignationApplication::class, $this->reviewed(ResignationWorkflowService::class)],
            'final-clearances' => [FinalClearance::class, $this->clearance(...)],
            'employee/loan/applications', 'employee/loan/recommendations', 'loan-applications', 'loan-approval' => [LoanApplication::class, $this->loan(...)],
            'movement-penalties' => [MovementPenalty::class, fn (MovementPenalty $row) => $row->status === 'pending_verification' ? $this->permitted('movements.approve', $row) : null],
            'fixed-asset/disposal/requests' => [AssetDisposal::class, fn (AssetDisposal $row) => $row->status === AssetDisposal::STATUS_PENDING ? $this->permitted('fixed-assets.delete', $row) : null],
            default => null,
        };
    }

    /** The same people who may see the applicant, plus anyone already involved. */
    private function mayKnow(User $viewer, Model $record): bool
    {
        $employeeId = (int) $record->getAttribute('employee_id');

        return $viewer->isSuperAdmin()
            || ($employeeId > 0 && $employeeId === (int) $viewer->employee_id)
            || (int) $record->getAttribute('initiator_id') === (int) $viewer->id
            || ($employeeId > 0 && OrganogramAccessService::userCanSeeEmployee($viewer, $employeeId))
            || ($employeeId === 0 && $viewer->hasPermission('fixed-assets.view') && $record instanceof AssetDisposal);
    }

    private function leave(LeaveApplication $row): ?array
    {
        if ($row->status !== 'pending') {
            return null;
        }
        $display = app(LeaveApplicationController::class)->approverDisplayForIndex($row);

        return $display['title'] || $display['name']
            ? ['role' => $display['title'], 'names' => $display['name'] ? [$display['name']] : [], 'more' => 0]
            : null;
    }

    private function logBook(MovementLogBookPayment $row): ?array
    {
        if (! in_array($row->status, ['pending', 'recommended'], true)) {
            return null;
        }
        $workflow = app(LogBookPaymentWorkflowService::class);
        $row->loadMissing('employee.department', 'employee.branch.regionalOffice.zone', 'employee.designation');
        $people = $this->candidates(['bm', 'rm', 'zm', 'department_head', 'director', 'ed'], $row->employee)
            ->filter(fn (User $user) => $workflow->userCanRecommend($user, $row) || $workflow->userCanApprove($user, $row));

        // "Awaiting Branch Manager recommendation" -> "Branch Manager"
        $label = preg_replace('/^Awaiting | (recommendation|approval)( \(.*\))?$/', '', (string) $workflow->nextActionLabel($row));

        return $this->holder($label ?: null, $people);
    }

    /** @param  class-string  $service */
    private function reviewed(string $service): Closure
    {
        return function (Model $row) use ($service): ?array {
            if (! str_starts_with((string) $row->status, 'submitted_to_')) {
                return null;
            }
            $stage = substr((string) $row->status, strlen('submitted_to_'));
            $workflow = app($service);
            $employee = $row->employee_id ? Employee::query()->with('branch.regionalOffice.zone', 'department')->find($row->employee_id) : null;
            $people = $this->candidates($stage === 'supervisor' ? ['bm', 'department_head', 'supervisor'] : [$stage], $employee)
                ->filter(fn (User $user) => $workflow->canUserReview($user, $row));

            return $this->holder(self::LABELS[$stage] ?? null, $people);
        };
    }

    private function clearance(FinalClearance $row): ?array
    {
        $stage = match ($row->status) {
            FinalClearance::STATUS_HR => 'hr',
            FinalClearance::STATUS_ACCOUNTS, FinalClearance::STATUS_PENDING_DISBURSEMENT => 'accounts',
            FinalClearance::STATUS_DIRECTOR_FA => 'director_fa',
            FinalClearance::STATUS_ED => 'ed',
            default => null,
        };
        if ($stage === null) {
            return null;
        }

        return $this->holder(self::LABELS[$stage], $this->candidates([$stage], null)
            ->filter(fn (User $user) => app(FinalClearanceService::class)->canAct($user, $row)));
    }

    private function loan(LoanApplication $row): ?array
    {
        if (! in_array($row->status, ['in_review', 'pending', 'approved'], true)) {
            return null;
        }
        $stage = (string) $row->workflow_stage;
        if ($row->status !== 'in_review' || ! isset(self::LABELS[$stage])) {
            return $this->holder($row->status === 'approved' ? 'Accounts (disbursement)' : (self::LABELS[$stage] ?? 'Accounts'), collect());
        }
        $employee = Employee::query()->with('branch.regionalOffice.zone', 'department')->find($row->employee_id);

        return $this->holder(self::LABELS[$stage], $this->candidates([$stage], $employee)
            ->filter(fn (User $user) => app(MotorcycleLoanApplicationService::class)->canReview($user, $row)));
    }

    private function permitted(string $permission, Model $row): array
    {
        $people = $this->candidates(['hr', 'director', 'ed', 'accounts'], null)
            ->filter(fn (User $user) => $user->hasPermission($permission) && (int) $user->employee_id !== (int) $row->getAttribute('employee_id'));

        return $this->holder($people->isEmpty() ? 'Head Office' : null, $people);
    }

    /**
     * @param  list<string>  $stages
     * @return Collection<int, User>
     */
    private function candidates(array $stages, ?Employee $employee): Collection
    {
        return collect($stages)->flatMap(fn (string $stage) => match ($stage) {
            'supervisor' => $this->employees([$employee?->reporting_to]),
            'bm' => $employee?->current_branch_id
                ? $this->employees([$employee->branch?->head_employee_id])->concat($this->office('Branch Manager', 'current_branch_id', (int) $employee->current_branch_id))
                : collect(),
            'rm' => $this->employees([$employee?->branch?->regionalOffice?->regional_manager_employee_id]),
            'zm' => $this->employees([$employee?->branch?->regionalOffice?->zone?->zone_manager_employee_id]),
            'department_head' => $this->employees([$employee?->department?->head_employee_id]),
            'hr' => $this->roles(self::HR),
            'director', 'director_fa', 'director_mf' => $this->roles(self::DIRECTORS)->concat($this->employees([$employee?->department?->head_employee_id])),
            'accounts' => $this->roles(['Accountant', 'Accounts Manager']),
            'ed' => $this->roles(['Executive Director']),
            default => collect(),
        })->unique('id')->values();
    }

    /** @param  array<int, int|null>  $ids */
    private function employees(array $ids): Collection
    {
        $ids = array_values(array_filter($ids));

        return $ids === [] ? collect() : $this->remember('e'.implode(',', $ids), fn (Builder $q) => $q->whereIn('employee_id', $ids));
    }

    /** @param  list<string>  $names */
    private function roles(array $names): Collection
    {
        return $this->remember('r'.implode(',', $names), fn (Builder $q) => $q->where(fn (Builder $w) => $w
            ->whereHas('roles', fn ($r) => $r->whereIn('name', $names))
            ->orWhereHas('role', fn ($r) => $r->whereIn('name', $names))));
    }

    private function office(string $role, string $column, int $id): Collection
    {
        return $this->remember("o{$role}{$column}{$id}", fn (Builder $q) => $q
            ->whereHas('employee', fn ($e) => $e->where($column, $id))
            ->where(fn (Builder $w) => $w
                ->whereHas('roles', fn ($r) => $r->where('name', $role))
                ->orWhereHas('role', fn ($r) => $r->where('name', $role))));
    }

    /** Only people who still work here and can sign in. */
    private function remember(string $key, Closure $scope): Collection
    {
        return $this->people[$key] ??= User::query()
            ->where('active_status', true)
            ->whereHas('employee', fn ($e) => $e->where('status', 'active'))
            ->tap($scope)
            ->with(['employee.designation:id,name', 'roles', 'role'])
            ->limit(40)
            ->get()
            ->reject(fn (User $user) => $user->isSuperAdmin())
            ->values();
    }

    /** @param  Collection<int, User>  $people */
    private function holder(?string $role, Collection $people): array
    {
        $names = $people->map(function (User $user): string {
            $name = trim((string) ($user->employee?->name_en ?: $user->employee?->name_bn ?: $user->name));
            $designation = $user->employee?->designation?->name;

            return $designation ? "{$name}, {$designation}" : $name;
        })->filter()->unique()->values();

        // A name already carries its designation; the stage is shown when nobody is assigned.
        return ['role' => $names->isEmpty() ? $role : null, 'names' => $names->take(2)->all(), 'more' => max(0, $names->count() - 2)];
    }
}
