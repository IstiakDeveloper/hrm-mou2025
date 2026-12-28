<?php

use App\Models\Branch;
use App\Services\BranchAccountService;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasTable('branches') || ! Schema::hasTable('users') || ! Schema::hasTable('roles')) {
            return;
        }

        $branchAccounts = app(BranchAccountService::class);

        Branch::query()
            ->with('branchUser')
            ->orderBy('id')
            ->chunkById(100, function ($branches) use ($branchAccounts): void {
                foreach ($branches as $branch) {
                    if ($branch->branch_user_id && $branch->branchUser && $branch->hasLoginPin()) {
                        continue;
                    }

                    $branchAccounts->ensureForBranch($branch);
                }
            });
    }

    public function down(): void
    {
        // Data backfill migration: keep created branch accounts and default PINs on rollback.
    }
};
