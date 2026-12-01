<?php

namespace App\Console\Commands;

use App\Services\AbsentPenaltySyncService;
use App\Services\MovementPenaltySyncService;
use Illuminate\Console\Command;

class CheckOverdueMovements extends Command
{
    /**
     * The name and signature of the console command.
     *
     * @var string
     */
    protected $signature = 'movements:check-overdue';

    /**
     * The console command description.
     *
     * @var string
     */
    protected $description = 'Sync penalties for overdue movements and attendance absences';

    /**
     * Execute the console command.
     */
    public function handle(MovementPenaltySyncService $syncService, AbsentPenaltySyncService $absentSyncService): int
    {
        $count = $syncService->sync();
        $absentCount = $absentSyncService->sync();

        $this->info("Successfully processed {$count} overdue movements for fine calculation.");
        $this->info("Absent attendance penalties created: {$absentCount}");

        return Command::SUCCESS;
    }
}
