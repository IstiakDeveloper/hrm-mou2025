<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('movement_attendance_rules', function (Blueprint $table) {
            $table->id();
            $table->string('scope_type', 20);
            $table->unsignedBigInteger('scope_id');
            $table->boolean('is_enabled')->default(true);
            $table->unsignedBigInteger('created_by')->nullable();
            $table->unsignedBigInteger('updated_by')->nullable();
            $table->timestamps();

            $table->unique(['scope_type', 'scope_id'], 'movement_attendance_rules_scope_unique');
            $table->index(['scope_type', 'is_enabled'], 'movement_attendance_rules_type_enabled_idx');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('movement_attendance_rules');
    }
};
