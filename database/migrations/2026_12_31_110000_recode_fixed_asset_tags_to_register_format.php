<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasTable('fixed_assets')) {
            return;
        }

        // Deploy runs migrate before config:cache, so do not rely on a cached config having this file.
        config(['fixed_asset_codes' => require config_path('fixed_asset_codes.php')]);

        $exitCode = Artisan::call('fixed-assets:recode-tags', ['--force' => true]);
        if ($exitCode !== 0) {
            throw new RuntimeException('Fixed asset recode failed: '.Artisan::output());
        }
    }

    public function down(): void
    {
        // Restore with: php artisan fixed-assets:recode-tags --rollback=storage/logs/fixed_asset_recode_<time>.csv
    }
};
