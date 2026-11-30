<?php

use App\Models\Branch;
use App\Models\Department;
use App\Models\Designation;
use App\Models\Employee;
use App\Models\MovementAttendanceRule;
use App\Models\Project;
use App\Services\MovementAttendancePolicy;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

beforeEach(function () {
    Schema::dropAllTables();

    Schema::create('branches', function (Blueprint $table) {
        $table->id();
        $table->string('name');
        $table->string('branch_code')->nullable();
        $table->boolean('is_head_office')->default(false);
        $table->boolean('is_active')->default(true);
        $table->softDeletes();
        $table->timestamps();
    });

    Schema::create('designations', function (Blueprint $table) {
        $table->id();
        $table->string('name');
        $table->timestamps();
    });

    Schema::create('departments', function (Blueprint $table) {
        $table->id();
        $table->string('name');
        $table->timestamps();
    });

    Schema::create('projects', function (Blueprint $table) {
        $table->id();
        $table->string('name');
        $table->string('code')->nullable();
        $table->boolean('is_active')->default(true);
        $table->timestamps();
    });

    Schema::create('regional_offices', function (Blueprint $table) {
        $table->id();
        $table->string('name');
        $table->boolean('is_active')->default(true);
        $table->unsignedBigInteger('regional_manager_employee_id')->nullable();
        $table->softDeletes();
        $table->timestamps();
    });

    Schema::create('zones', function (Blueprint $table) {
        $table->id();
        $table->string('name');
        $table->boolean('is_active')->default(true);
        $table->unsignedBigInteger('zone_manager_employee_id')->nullable();
        $table->softDeletes();
        $table->timestamps();
    });

    Schema::create('employees', function (Blueprint $table) {
        $table->id();
        $table->string('employee_id');
        $table->string('pin')->nullable();
        $table->string('name_en')->nullable();
        $table->string('name_bn')->nullable();
        $table->unsignedBigInteger('current_branch_id')->nullable();
        $table->unsignedBigInteger('designation_id')->nullable();
        $table->unsignedBigInteger('department_id')->nullable();
        $table->unsignedBigInteger('project_id')->nullable();
        $table->boolean('movement_attendance_override')->nullable();
        $table->string('status')->default('active');
        $table->timestamps();
    });

    Schema::create('movement_attendance_rules', function (Blueprint $table) {
        $table->id();
        $table->string('scope_type', 20);
        $table->unsignedBigInteger('scope_id');
        $table->boolean('is_enabled')->default(true);
        $table->unsignedBigInteger('created_by')->nullable();
        $table->unsignedBigInteger('updated_by')->nullable();
        $table->timestamps();
        $table->unique(['scope_type', 'scope_id']);
    });
});

it('enables movement auto attendance by default for head office and RM/ZM only', function () {
    $ho = Branch::create(['name' => 'Head Office', 'is_head_office' => true]);
    $branch = Branch::create(['name' => 'Branch A', 'is_head_office' => false]);
    $officer = Designation::create(['name' => 'Field Officer']);
    $rm = Designation::create(['name' => 'Regional Manager']);
    $asstRm = Designation::create(['name' => 'Assistant Regional Manager']);

    $hoEmp = Employee::withoutEvents(fn () => Employee::create([
        'employee_id' => 'EMP-HO',
        'name_en' => 'HO Staff',
        'current_branch_id' => $ho->id,
        'designation_id' => $officer->id,
    ]));
    $rmEmp = Employee::withoutEvents(fn () => Employee::create([
        'employee_id' => 'EMP-RM',
        'name_en' => 'RM Staff',
        'current_branch_id' => $branch->id,
        'designation_id' => $rm->id,
    ]));
    $belowRmEmp = Employee::withoutEvents(fn () => Employee::create([
        'employee_id' => 'EMP-FO',
        'name_en' => 'Field Staff',
        'current_branch_id' => $branch->id,
        'designation_id' => $asstRm->id,
    ]));

    expect(MovementAttendancePolicy::enabledFor($hoEmp->id))->toBeTrue();
    expect(MovementAttendancePolicy::enabledFor($rmEmp->id))->toBeTrue();
    expect(MovementAttendancePolicy::enabledFor($belowRmEmp->id))->toBeFalse();
});

it('resolves scoped rules with precedence: employee > department > project > branch > default', function () {
    $branch = Branch::create(['name' => 'Branch B', 'is_head_office' => false]);
    $project = Project::create(['name' => 'ECCCP', 'code' => 'EC']);
    $department = Department::create(['name' => 'Monitoring']);
    $officer = Designation::create(['name' => 'Field Officer']);

    $emp = Employee::withoutEvents(fn () => Employee::create([
        'employee_id' => 'EMP-1',
        'name_en' => 'Test Staff',
        'current_branch_id' => $branch->id,
        'project_id' => $project->id,
        'department_id' => $department->id,
        'designation_id' => $officer->id,
    ]));

    expect(MovementAttendancePolicy::enabledFor($emp->id))->toBeFalse();

    MovementAttendanceRule::create([
        'scope_type' => MovementAttendanceRule::SCOPE_BRANCH,
        'scope_id' => $branch->id,
        'is_enabled' => true,
    ]);
    expect(MovementAttendancePolicy::enabledFor($emp->id))->toBeTrue();

    MovementAttendanceRule::create([
        'scope_type' => MovementAttendanceRule::SCOPE_PROJECT,
        'scope_id' => $project->id,
        'is_enabled' => false,
    ]);
    expect(MovementAttendancePolicy::enabledFor($emp->id))->toBeFalse();

    MovementAttendanceRule::create([
        'scope_type' => MovementAttendanceRule::SCOPE_DEPARTMENT,
        'scope_id' => $department->id,
        'is_enabled' => true,
    ]);
    expect(MovementAttendancePolicy::enabledFor($emp->id))->toBeTrue();

    $emp->movement_attendance_override = false;
    $emp->saveQuietly();
    expect(MovementAttendancePolicy::enabledFor($emp->id))->toBeFalse();
});
