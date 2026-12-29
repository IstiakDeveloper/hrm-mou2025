<?php

namespace App\Services\Mobile;

use App\Models\AssetDisposal;
use App\Models\Confirmation;
use App\Models\Demotion;
use App\Models\Employee;
use App\Models\FinalClearance;
use App\Models\LoanApplication;
use App\Models\MovementPenalty;
use App\Models\Promotion;
use App\Models\ResignationApplication;
use App\Models\Separation;
use App\Models\Transfer;
use App\Models\User;
use App\Services\Appraisal\AppraisalPendingCountService;
use App\Services\FinalClearanceService;
use App\Services\LogBookPaymentWorkflowService;
use App\Services\MotorcycleLoanApplicationService;
use App\Services\ResignationWorkflowService;
use Illuminate\Database\Eloquent\Model;

/**
 * Everything waiting on this user, across every approval workflow.
 * Each workflow service decides who may act; this class only lists and labels.
 * "path" is the web record the app opens through the gateway.
 */
class MobileApprovalInboxService
{
    private const LIMIT = 60;

    private const EVALUATION_PATHS = [
        'promotion' => 'promotion-evaluations',
        'confirmation' => 'confirmation-evaluations',
        'probation_increment' => 'probation-increment-evaluations',
        'trainee' => 'trainee-evaluations',
    ];

    public function __construct(
        private readonly MobileLeaveService $leave,
        private readonly LogBookPaymentWorkflowService $logBooks,
        private readonly AppraisalPendingCountService $appraisals,
        private readonly MotorcycleLoanApplicationService $loanReviews,
        private readonly ResignationWorkflowService $resignations,
        private readonly FinalClearanceService $clearances,
    ) {}

    /** @return list<array<string, mixed>> */
    public function for(User $user): array
    {
        return $this->withPosition([
            ...$this->leaves($user),
            ...$this->logBookPayments($user),
            ...$this->evaluations($user),
            ...$this->loans($user),
            ...$this->resignationRows($user),
            ...$this->clearanceRows($user),
            ...$this->lifecycle($user),
            ...$this->penalties($user),
            ...$this->disposals($user),
        ]);
    }

    /**
     * Adds the applicant's designation and branch, so people with one name can be told apart.
     *
     * @param  list<array<string, mixed>>  $rows
     * @return list<array<string, mixed>>
     */
    private function withPosition(array $rows): array
    {
        $employees = Employee::query()->with(['designation:id,name', 'branch:id,name'])
            ->whereIn('id', collect($rows)->pluck('employee_id')->filter()->unique())
            ->get(['id', 'designation_id', 'current_branch_id'])->keyBy('id');

        return array_map(function (array $row) use ($employees): array {
            $employee = $employees->get($row['employee_id'] ?? 0);

            return [...$row, 'position' => $employee ? implode(' · ', array_filter([$employee->designation?->name, $employee->branch?->name])) : null];
        }, $rows);
    }

    /** @return list<array<string, mixed>> */
    private function leaves(User $user): array
    {
        if (! $user->hasPermission('leave-applications.approve') || ! $user->canAccessSection('leave')) {
            return [];
        }

        return array_map(fn (array $row) => $this->row('leave', $row['id'], (string) $row['leave_type_name'], $row['employee_name'], $row['status'], "leave/applications/{$row['id']}", [
            'summary' => $row['start_date'].' to '.$row['end_date'].' · '.(int) $row['days'].((int) $row['days'] === 1 ? ' day' : ' days'),
            'submitted_at' => $row['applied_at'],
            'employee_id' => $row['employee_id'],
        ]), $this->leave->listPendingForReview($user)['data']);
    }

    /** @return list<array<string, mixed>> */
    private function logBookPayments(User $user): array
    {
        return $this->logBooks->pendingActionablePayments($user)->map(fn ($payment) => $this->row(
            'logbook', $payment->id, 'Log book payment', $this->person($payment->employee), $payment->status, "movement-log-book-payments/{$payment->id}",
            ['summary' => $payment->periodLabel(), 'amount' => (string) $payment->total_amount, 'submitted_at' => $payment->processed_at?->toIso8601String(), 'employee_id' => $payment->employee_id],
        ))->values()->all();
    }

    /** @return list<array<string, mixed>> */
    private function evaluations(User $user): array
    {
        return collect($this->appraisals->pendingItems($user))
            ->reject(fn (array $item) => ($item['status'] ?? '') === 'draft')
            ->map(fn (array $item) => $this->row(
                'appraisal', $item['id'], (string) $item['title'], (string) $item['subtitle'], $item['status'],
                (self::EVALUATION_PATHS[$item['kind']] ?? 'promotion-evaluations').'/'.$item['id'], ['kind' => $item['kind'], 'employee_id' => $item['employee_id'] ?? null],
            ))->values()->all();
    }

    /** @return list<array<string, mixed>> */
    private function loans(User $user): array
    {
        if (! $user->canAccessSection('employee-loan')) {
            return [];
        }

        $reviews = $this->loanReviews->inbox($user);
        $rows = $reviews->map(fn (LoanApplication $loan) => $this->row(
            'loan', $loan->id, (string) $loan->policy?->name, $this->person($loan->employee), $loan->status, "employee/loan/recommendations/{$loan->id}",
            ['kind' => 'recommendation', 'stage' => $loan->workflow_stage, 'amount' => (string) $loan->applied_amount, 'employee_id' => $loan->employee_id, 'submitted_at' => $loan->created_at?->toIso8601String()],
        ));

        if ($user->hasPermission('employee-loan.edit')) {
            $rows = $rows->merge(LoanApplication::query()
                ->with(['employee:id,pin,name_en,name_bn', 'policy:id,name'])
                ->where('status', 'pending')
                ->whereNotIn('id', $reviews->modelKeys())
                ->when($user->employee_id, fn ($q) => $q->where('employee_id', '!=', $user->employee_id))
                ->latest('id')->limit(self::LIMIT)->get()
                ->map(fn (LoanApplication $loan) => $this->row(
                    'loan', $loan->id, (string) $loan->policy?->name, $this->person($loan->employee), $loan->status, "loan-applications/{$loan->id}",
                    ['kind' => 'approval', 'amount' => (string) $loan->applied_amount, 'employee_id' => $loan->employee_id, 'submitted_at' => $loan->created_at?->toIso8601String()],
                )));
        }

        return $rows->values()->all();
    }

    /** @return list<array<string, mixed>> */
    private function resignationRows(User $user): array
    {
        return ResignationApplication::query()
            ->with(['employee.designation', 'employee.branch', 'branch', 'department'])
            ->where('status', 'like', 'submitted_to_%')
            ->latest('id')->limit(200)->get()
            ->filter(fn (ResignationApplication $row) => $this->resignations->canUserReview($user, $row))
            ->take(self::LIMIT)
            ->map(fn (ResignationApplication $row) => $this->row('resignation', $row->id, 'Resignation', $this->person($row->employee), $row->status, "resignation-applications/{$row->id}", [
                'submitted_at' => $row->created_at?->toIso8601String(),
                'employee_id' => $row->employee_id,
            ]))->values()->all();
    }

    /** @return list<array<string, mixed>> */
    private function clearanceRows(User $user): array
    {
        if (! $this->clearances->canViewModule($user)) {
            return [];
        }

        return $this->clearances->visibleQuery($user)
            ->whereNotIn('status', [FinalClearance::STATUS_DRAFT, FinalClearance::STATUS_APPROVED, FinalClearance::STATUS_REJECTED])
            ->latest('id')->limit(200)->get()
            ->filter(fn (FinalClearance $row) => $this->clearances->canAct($user, $row))
            ->take(self::LIMIT)
            ->map(fn (FinalClearance $row) => $this->row('clearance', $row->id, 'Final clearance', $this->person($row->employee), $row->status, "final-clearances/{$row->id}", [
                'submitted_at' => $row->created_at?->toIso8601String(),
                'employee_id' => $row->employee_id,
            ]))->values()->all();
    }

    /** @return list<array<string, mixed>> */
    private function lifecycle(User $user): array
    {
        if (! $user->canAccessSection('human-resources')) {
            return [];
        }

        $rows = [];
        foreach ([
            'transfers' => [Transfer::class, 'Transfer', 'effective_date'],
            'promotions' => [Promotion::class, 'Promotion', 'effective_date'],
            'demotions' => [Demotion::class, 'Demotion', 'effective_date'],
            'confirmations' => [Confirmation::class, 'Confirmation', 'confirmation_date'],
            'separations' => [Separation::class, 'Separation', 'separation_date'],
        ] as $path => [$model, $title, $dateColumn]) {
            if (! $user->hasPermission($path.'.view') || ! $user->hasPermission($path.'.approve')) {
                continue;
            }

            /** @var Model $record */
            foreach ($model::query()->with('employee:id,pin,name_en,name_bn')->where('status', 'pending')->latest('id')->limit(self::LIMIT)->get() as $record) {
                $date = $record->getAttribute($dateColumn);
                $rows[] = $this->row('hr', $record->getKey(), $title, $this->person($record->employee), 'pending', $path.'/'.$record->getKey(), [
                    'kind' => $path,
                    'employee_id' => $record->employee_id,
                    'summary' => $date ? \Carbon\Carbon::parse($date)->toDateString() : null,
                    'submitted_at' => $record->created_at?->toIso8601String(),
                ]);
            }
        }

        return $rows;
    }

    /** @return list<array<string, mixed>> */
    private function penalties(User $user): array
    {
        if (! $user->hasPermission('movements.approve') && ! $user->hasPermission('movements.edit')) {
            return [];
        }

        $query = MovementPenalty::query()->with('employee:id,pin,name_en,name_bn')->where('status', 'pending_verification');
        \App\Services\OrganogramAccessService::constrainViaEmployeeRelation($query, $user);

        return $query->latest('id')->limit(self::LIMIT)->get()
            ->map(fn (MovementPenalty $row) => $this->row('penalty', $row->id, 'Penalty payment', $this->person($row->employee), $row->status, "movement-penalties/{$row->id}", [
                'amount' => (string) $row->total_fine,
                'employee_id' => $row->employee_id,
                'summary' => trim($row->payment_method.' '.$row->sender_number.' '.$row->transaction_id),
                'submitted_at' => $row->payment_submitted_at ? \Carbon\Carbon::parse($row->payment_submitted_at)->toIso8601String() : null,
            ]))->values()->all();
    }

    /** @return list<array<string, mixed>> */
    private function disposals(User $user): array
    {
        if (! $user->canAccessSection('fixed-asset') || ! $user->hasPermission('fixed-assets.delete')) {
            return [];
        }

        return AssetDisposal::query()->with('fixedAsset:id,name,asset_tag')->where('status', AssetDisposal::STATUS_PENDING)
            ->latest('id')->limit(self::LIMIT)->get()
            ->map(fn (AssetDisposal $row) => $this->row('disposal', $row->id, 'Asset disposal', trim(($row->fixedAsset?->asset_tag ?? '').' '.($row->fixedAsset?->name ?? '')), 'pending', 'fixed-asset/disposal/requests', [
                'submitted_at' => $row->created_at?->toIso8601String(),
                'employee_id' => $row->employee_id,
            ]))->values()->all();
    }

    private function person(?Employee $employee): string
    {
        return $employee ? trim(($employee->name_en ?: $employee->name_bn).($employee->pin ? ' · '.$employee->pin : '')) : '';
    }

    /**
     * @param  array<string, mixed>  $extra
     * @return array<string, mixed>
     */
    private function row(string $module, int|string $id, string $title, ?string $subtitle, ?string $status, string $path, array $extra = []): array
    {
        return ['module' => $module, 'id' => (int) $id, 'title' => $title, 'subtitle' => (string) $subtitle, 'status' => $status, 'path' => $path, ...$extra];
    }
}
