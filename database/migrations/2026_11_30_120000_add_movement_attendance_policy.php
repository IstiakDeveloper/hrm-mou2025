<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('employees', function (Blueprint $table) {
            $table->boolean('movement_attendance_override')->nullable();
        });
        Schema::table('movements', function (Blueprint $table) {
            // NULL identifies movements started before this policy was introduced.
            $table->boolean('auto_attendance_enabled')->nullable();
        });
        Schema::table('attendances', function (Blueprint $table) {
            // Independent punches and status to restore when a movement is edited or cancelled.
            $table->json('attendance_before_movement')->nullable();
        });
    }

    public function down(): void
    {
        Schema::table('attendances', fn (Blueprint $table) => $table->dropColumn('attendance_before_movement'));
        Schema::table('movements', fn (Blueprint $table) => $table->dropColumn('auto_attendance_enabled'));
        Schema::table('employees', fn (Blueprint $table) => $table->dropColumn('movement_attendance_override'));
    }
};
