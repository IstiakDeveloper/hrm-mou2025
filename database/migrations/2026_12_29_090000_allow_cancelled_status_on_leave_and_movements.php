<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

/**
 * The cancel actions save "cancelled", but neither enum allowed it, so MySQL rejected the update.
 */
return new class extends Migration
{
    public function up(): void
    {
        if (! in_array(DB::getDriverName(), ['mysql', 'mariadb'], true)) {
            return;
        }

        DB::statement("ALTER TABLE leave_applications MODIFY status ENUM('pending', 'approved', 'rejected', 'cancelled') NOT NULL DEFAULT 'pending'");
        DB::statement("ALTER TABLE movements MODIFY status ENUM('active', 'completed', 'cancelled') NOT NULL DEFAULT 'active'");
    }

    public function down(): void
    {
        // Kept on purpose: narrowing the enum would destroy cancelled records.
    }
};
