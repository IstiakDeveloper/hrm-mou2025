<?php

namespace App\Console\Commands;

use App\Models\Employee;
use App\Models\FinalClearance;
use App\Services\FinalClearanceService;
use Illuminate\Console\Command;

class RevertFinalClearanceDisbursementCommand extends Command
{
    protected $signature = 'final-clearance:revert-disbursement
                            {pin : Employee PIN}
                            {--apply : Apply the reversal (runs as a dry-run preview without this flag)}';

    protected $description = 'Revert a disbursed Final Clearance back to pending_disbursement (keeps ED approval intact)';

    public function handle(FinalClearanceService $clearances): int
    {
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

        if (! $clearance) {
            $this->error("No final clearance found for PIN '{$pin}' ({$employee->name_en}).");

            return self::FAILURE;
        }

        if ($clearance->status === FinalClearance::STATUS_PENDING_DISBURSEMENT) {
            $this->info("Clearance #{$clearance->id} for PIN {$pin} ({$employee->name_en}) is already at pending_disbursement.");

            return self::SUCCESS;
        }

        if ($clearance->status !== FinalClearance::STATUS_APPROVED) {
            $this->error("Clearance #{$clearance->id} for PIN {$pin} ({$employee->name_en}) is '{$clearance->status}', not disbursed (approved).");

            return self::FAILURE;
        }

        $this->table(
            ['Clearance ID', 'PIN', 'Employee', 'Status', 'Disbursement Date', 'Final Payment ID', 'Net Payable'],
            [[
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
}
