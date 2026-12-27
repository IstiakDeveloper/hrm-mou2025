<?php

namespace App\Console\Commands;

use App\Models\Employee;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;

class AuditUnconfirmedProbationEmployees extends Command
{
    protected $signature = 'employees:audit-unconfirmed-dates {--apply : Clear auto-populated confirmation_date for unconfirmed probation employees}';

    protected $description = 'Find (and optionally clear) auto-populated confirmation_date on probationary employees who have never been confirmed.';

    public function handle(): int
    {
        $apply = (bool) $this->option('apply');

        $candidates = Employee::query()
            ->whereNotNull('confirmation_date')
            ->whereHas('employeeType', fn ($q) => $q->where('probation_months', '>', 0))
            ->whereNotExists(function ($q) {
                $q->select(DB::raw(1))
                    ->from('confirmations')
                    ->whereColumn('confirmations.employee_id', 'employees.id')
                    ->where('confirmations.status', 'completed');
            })
            ->whereNotExists(function ($q) {
                $q->select(DB::raw(1))
                    ->from('confirmation_histories')
                    ->whereColumn('confirmation_histories.employee_id', 'employees.id');
            })
            ->whereNotExists(function ($q) {
                $q->select(DB::raw(1))
                    ->from('employee_job_histories')
                    ->whereColumn('employee_job_histories.employee_id', 'employees.id')
                    ->where('employee_job_histories.event_type', 'confirmation');
            })
            ->with('employeeType:id,name,probation_months')
            ->orderBy('id')
            ->get(['id', 'pin', 'name_en', 'employee_type_id', 'joining_date', 'confirmation_date']);

        if ($candidates->isEmpty()) {
            $this->info('No unconfirmed probationary employees found with an auto-populated confirmation_date.');

            return self::SUCCESS;
        }

        $this->table(
            ['ID', 'PIN', 'Name', 'Type', 'Joining Date', 'Auto Confirmation Date'],
            $candidates->map(fn (Employee $e) => [
                $e->id,
                $e->pin,
                $e->name_en,
                $e->employeeType?->name ?? 'N/A',
                $e->joining_date?->format('Y-m-d') ?? '-',
                $e->confirmation_date?->format('Y-m-d') ?? '-',
            ])->all()
        );

        $this->warn("Found {$candidates->count()} probationary employee(s) with confirmation_date set but no confirmation record.");

        if (! $apply) {
            $this->line('Dry run only. Run with --apply to clear confirmation_date on these records.');

            return self::SUCCESS;
        }

        $ids = $candidates->pluck('id')->all();
        $updated = Employee::query()
            ->whereIn('id', $ids)
            ->update(['confirmation_date' => null]);

        $this->info("Cleared confirmation_date for {$updated} employee(s).");

        return self::SUCCESS;
    }
}
