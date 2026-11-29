<?php

namespace App\Console\Commands;

use App\Services\LeaveBalanceAllocationService;
use App\Support\BangladeshDate;
use Illuminate\Console\Command;

class BackfillLeaveBalancesCommand extends Command
{
    protected $signature = 'leave:backfill-balances
                            {--year= : Leave balance year (defaults to the current year in Bangladesh)}
                            {--dry-run : Count missing leave balances without saving}';

    protected $description = 'Create missing leave balances for active employees using the configured leave types';

    public function handle(LeaveBalanceAllocationService $allocation): int
    {
        $year = filter_var($this->option('year') ?? BangladeshDate::now()->year, FILTER_VALIDATE_INT, [
            'options' => ['min_range' => 2000, 'max_range' => 2100],
        ]);
        if ($year === false) {
            $this->error('The year must be an integer between 2000 and 2100.');

            return self::INVALID;
        }

        $dryRun = (bool) $this->option('dry-run');
        $stats = $allocation->backfill($year, $dryRun);
        if ($stats['leave_types'] === 0) {
            $this->warn('There are no configured leave types to allocate.');

            return self::SUCCESS;
        }

        $this->info("Leave balance year: {$year}");
        $this->line("Active employees checked: {$stats['employees']}");
        $this->line("Configured leave types: {$stats['leave_types']}");
        $this->line("Missing eligible balances: {$stats['missing']}");
        $this->line($dryRun ? 'Dry run: no balances were saved.' : "Balances created: {$stats['created']}");

        return self::SUCCESS;
    }
}
