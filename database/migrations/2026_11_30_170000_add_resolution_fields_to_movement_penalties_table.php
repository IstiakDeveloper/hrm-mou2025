<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('movement_penalties', function (Blueprint $table) {
            $table->string('resolution_status', 20)->default('none')->after('status');
            $table->string('resolution_type', 30)->nullable()->after('resolution_status');
            $table->timestamp('resolved_at')->nullable()->after('resolution_type');
            $table->text('resolution_notes')->nullable()->after('resolved_at');

            $table->index(['employee_id', 'penalty_type', 'status', 'resolution_status'], 'movement_penalties_resolution_idx');
        });
    }

    public function down(): void
    {
        Schema::table('movement_penalties', function (Blueprint $table) {
            $table->dropIndex('movement_penalties_resolution_idx');
            $table->dropColumn(['resolution_status', 'resolution_type', 'resolved_at', 'resolution_notes']);
        });
    }
};
