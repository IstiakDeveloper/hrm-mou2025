<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('movement_penalties', function (Blueprint $table) {
            $table->unsignedBigInteger('movement_id')->nullable()->change();
            $table->unsignedBigInteger('user_id')->nullable()->change();
            $table->string('penalty_type', 30)->default('movement_overdue')->after('id');
            $table->foreignId('attendance_id')->nullable()->after('movement_id')->constrained('attendances')->nullOnDelete();
            $table->date('absent_date')->nullable()->after('attendance_id');

            $table->index(['penalty_type', 'status'], 'movement_penalties_type_status_idx');
            $table->index(['employee_id', 'absent_date', 'penalty_type'], 'movement_penalties_emp_absent_idx');
        });
    }

    public function down(): void
    {
        Schema::table('movement_penalties', function (Blueprint $table) {
            $table->dropIndex('movement_penalties_type_status_idx');
            $table->dropIndex('movement_penalties_emp_absent_idx');
            $table->dropConstrainedForeignId('attendance_id');
            $table->dropColumn(['penalty_type', 'absent_date']);
        });
    }
};
