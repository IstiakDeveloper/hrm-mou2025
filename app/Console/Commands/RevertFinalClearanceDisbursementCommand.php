<?php

namespace App\Console\Commands;

use App\Models\Employee;
use App\Models\FinalClearance;
use App\Models\SeparationFinalPayment;
use App\Services\FinalClearanceService;
use App\Services\FinalPaymentSettlementService;
use Illuminate\Console\Command;

class RevertFinalClearanceDisbursementCommand extends Command
{
    protected $signature = 'final-clearance:revert-disbursement
                            {pin : Employee PIN}
                            {--apply : Apply the reversal (runs as a dry-run preview without this flag)}';

    protected $description = 'Revert a disbursed Final Clearance (or standalone Final Payment) back to disburse pending';

    public function handle(
        FinalClearanceService $clearances,
        FinalPaymentSettlementService $settlements,
    ): int {
        $pin = trim((string) $this->argument('pin'));
        $employee = Employee::query()->where('pin', $pin)->first();

        if (! $employee) {
            $this->error("No employee found with PIN '{$pin}'.");

            return self::FAILURE;
        }

        $clearance = FinalClearance::query()
            ->where('employee_id', $employee->id)
            ->orderByDesc('id')
            ->first();

        if ($clearance) {
            return $this->handleClearance($clearance, $employee, $clearances);
        }

        $payment = SeparationFinalPayment::query()
            ->where('employee_id', $employee->id)
            ->orderByDesc('id')
            ->first();

        if (! $payment) {
            $this->error("No final clearance or final payment found for PIN '{$pin}' ({$employee->name_en}).");

            return self::FAILURE;
        }

        return $this->handleStandalonePayment($payment, $employee, $settlements);
    }

    private function handleClearance(
        FinalClearance $clearance,
        Employee $employee,
        FinalClearanceService $clearances,
    ): int {
        if ($clearance->status === FinalClearance::STATUS_PENDING_DISBURSEMENT) {
            $this->info("Clearance #{$clearance->id} for PIN {$employee->pin} ({$employee->name_en}) is already at pending_disbursement.");

            return self::SUCCESS;
        }

        if ($clearance->status !== FinalClearance::STATUS_APPROVED) {
            $this->error("Clearance #{$clearance->id} for PIN {$employee->pin} ({$employee->name_en}) is '{$clearance->status}', not disbursed (approved).");

            return self::FAILURE;
        }

        $this->table(
            ['Type', 'Clearance ID', 'PIN', 'Employee', 'Status', 'Disbursement Date', 'Final Payment ID', 'Net Payable'],
            [[
                'Final Clearance',
                $clearance->id,
                $employee->pin,
                $employee->name_en,
                $clearance->status,
                $clearance->disbursement_date?->toDateString() ?? '—',
                $clearance->separation_final_payment_id ?? '—',
                $clearance->net_payable,
            ]]
        );

        if (! $this->option('apply')) {
            $this->comment("Dry-run complete. Re-run with --apply to revert clearance #{$clearance->id} back to pending_disbursement.");

            return self::SUCCESS;
        }

        $reverted = $clearances->revertDisbursement($clearance);

        $this->info("Reverted clearance #{$reverted->id} for PIN {$employee->pin} ({$employee->name_en}) back to '{$reverted->status}'.");

        return self::SUCCESS;
    }

    private function handleStandalonePayment(
        SeparationFinalPayment $payment,
        Employee $employee,
        FinalPaymentSettlementService $settlements,
    ): int {
        if ($payment->isPending()) {
            $this->info("Final payment #{$payment->id} for PIN {$employee->pin} ({$employee->name_en}) is already pending (disburse pending).");

            return self::SUCCESS;
        }

        $this->table(
            ['Type', 'Payment ID', 'PIN', 'Employee', 'Status', 'Payment Date', 'Net Payable'],
            [[
                'Final Payment (Manual Clearance)',
                $payment->id,
                $employee->pin,
                $employee->name_en,
                $payment->status,
                $payment->payment_date?->toDateString() ?? '—',
                $payment->net_payable,
            ]]
        );

        if (! $this->option('apply')) {
            $this->comment("Dry-run complete. Re-run with --apply to revert final payment #{$payment->id} back to pending.");

            return self::SUCCESS;
        }

        $reverted = $settlements->revertToPending($payment);

        $this->info("Reverted final payment #{$reverted->id} for PIN {$employee->pin} ({$employee->name_en}) back to '{$reverted->status}'.");

        return self::SUCCESS;
    }
}
