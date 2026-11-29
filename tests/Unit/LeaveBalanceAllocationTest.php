<?php

use App\Models\Employee;
use App\Models\LeaveApplication;
use App\Models\LeaveApproval;
use App\Models\LeaveBalance;
use App\Models\LeaveType;
use App\Services\EmployeeAssignmentHistoryService;
use App\Services\LeaveBalanceAllocationService;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

beforeEach(function () {
    config(['database.connections.leave_allocation_test' => ['driver' => 'sqlite', 'database' => ':memory:', 'foreign_key_constraints' => true]]);
    DB::setDefaultConnection('leave_allocation_test');
    $this->travelTo(now()->setDate(2026, 7, 15)->setTime(9, 0));

    $this->mock(EmployeeAssignmentHistoryService::class, function ($history) {
        $history->shouldReceive('isRecordingSuppressed')->andReturn(true);
    });

    Schema::create('employees', function (Blueprint $table) {
        $table->id();
        $table->string('name_en')->nullable();
        $table->string('gender')->nullable();
        $table->string('status')->default('active');
        $table->date('joining_date')->nullable();
        $table->timestamps();
    });
    Schema::create('users', function (Blueprint $table) {
        $table->id();
        $table->string('name');
    });
    foreach ([
        '2025_03_04_040556_create_leave_types_table.php',
        '2025_03_04_040631_create_leave_balances_table.php',
        '2025_03_04_040657_create_leave_applications_table.php',
        '2025_03_04_040734_create_leave_approvals_table.php',
    ] as $migration) {
        (require database_path('migrations/'.$migration))->up();
    }

    $this->annual = LeaveType::query()->create(['name' => 'Annual Leave', 'days_allowed' => 20, 'is_paid' => true]);
    $this->custom = LeaveType::query()->create(['name' => 'Study Leave', 'days_allowed' => 12, 'is_paid' => true]);
    $this->maternity = LeaveType::query()->create(['name' => 'Maternity Leave (Paid)', 'days_allowed' => 112, 'is_paid' => true]);
    $this->paternity = LeaveType::query()->create(['name' => 'Paternity Leave', 'days_allowed' => 5, 'is_paid' => true]);
    $this->unpaid = LeaveType::query()->create(['name' => 'Unpaid Leave', 'days_allowed' => 6, 'is_paid' => false]);
});

test('creating an active employee provisions every applicable configured leave type', function () {
    $employee = Employee::query()->create(['name_en' => 'New employee', 'gender' => 'female', 'joining_date' => '2026-05-10']);
    $balances = $employee->leaveBalances()->get()->keyBy('leave_type_id');

    expect($balances)->toHaveCount(4)
        ->and($balances[$this->annual->id]->year)->toBe(2026)
        ->and($balances[$this->annual->id]->remaining_days)->toBe(20)
        ->and($balances[$this->custom->id]->allocated_days)->toBe(12)
        ->and($balances[$this->maternity->id]->allocated_days)->toBe(112)
        ->and($balances->has($this->paternity->id))->toBeFalse()
        ->and($balances[$this->unpaid->id]->allocated_days)->toBe(0)
        ->and($balances[$this->unpaid->id]->used_days)->toBe(0);

    $futureEmployee = Employee::query()->create(['gender' => 'male', 'joining_date' => '2027-01-15']);
    expect($futureEmployee->leaveBalances()->pluck('year')->unique()->values()->all())->toBe([2027])
        ->and($futureEmployee->leaveBalances()->where('leave_type_id', $this->paternity->id)->value('remaining_days'))->toBe(5);

    $inactive = Employee::query()->create(['gender' => 'female', 'status' => 'inactive']);
    expect($inactive->leaveBalances()->count())->toBe(0);
});

test('backfill previews and creates missing balances with historical usage without replacing existing records', function () {
    [$employee, $inactive, $future] = Employee::withoutEvents(fn () => [
        Employee::query()->create(['gender' => 'female', 'joining_date' => '2024-08-01']),
        Employee::query()->create(['status' => 'inactive', 'gender' => 'male']),
        Employee::query()->create(['gender' => 'male', 'joining_date' => '2027-01-01']),
    ]);
    $existing = $employee->leaveBalances()->create([
        'year' => 2026, 'leave_type_id' => $this->annual->id, 'allocated_days' => 15, 'used_days' => 3, 'remaining_days' => 12,
    ]);
    $existingAttributes = $existing->refresh()->getAttributes();
    $approverId = DB::table('users')->insertGetId(['name' => 'Test approver']);
    foreach ([
        [$this->custom, 4, 'approved', '2026-01-01 00:05:00'],
        [$this->custom, 5, 'approved', '2025-12-31 23:55:00'],
        [$this->custom, 3, 'pending', null],
        [$this->unpaid, 2, 'approved', null],
    ] as [$type, $days, $status, $approvedAt]) {
        $application = LeaveApplication::query()->create([
            'employee_id' => $employee->id, 'leave_type_id' => $type->id,
            'start_date' => '2026-07-01', 'end_date' => '2026-07-'.sprintf('%02d', $days), 'days' => $days, 'status' => $status,
        ]);
        if ($approvedAt) {
            LeaveApproval::query()->create([
                'leave_application_id' => $application->id, 'approved_by' => $approverId, 'status' => 'approved', 'approved_at' => $approvedAt,
            ]);
        }
    }

    $this->artisan('leave:backfill-balances', ['--dry-run' => true])
        ->expectsOutput('Missing eligible balances: 3')->expectsOutput('Dry run: no balances were saved.')->assertSuccessful();
    expect(LeaveBalance::query()->count())->toBe(1);

    $this->travel(1)->day();
    $this->artisan('leave:backfill-balances', ['--year' => '2026'])->expectsOutput('Balances created: 3')->assertSuccessful();
    $balances = $employee->leaveBalances()->get()->keyBy('leave_type_id');
    expect($balances)->toHaveCount(4)
        ->and($balances[$this->custom->id]->used_days)->toBe(4)
        ->and($balances[$this->custom->id]->remaining_days)->toBe(8)
        ->and($balances[$this->unpaid->id]->used_days)->toBe(2)
        ->and($balances[$this->unpaid->id]->remaining_days)->toBe(0)
        ->and($existing->fresh()->getAttributes())->toBe($existingAttributes)
        ->and($inactive->leaveBalances()->count())->toBe(0)
        ->and($future->leaveBalances()->count())->toBe(0);

    $this->artisan('leave:backfill-balances', ['--year' => '2026'])->expectsOutput('Balances created: 0')->assertSuccessful();
    $this->artisan('leave:backfill-balances', ['--year' => 'invalid'])->assertExitCode(2);
});

test('automatic balances roll back with the new employee and a repeated allocation preserves usage', function () {
    $connection = DB::connection();
    $connection->beginTransaction();
    $rolledBack = Employee::query()->create(['gender' => 'male']);
    expect($rolledBack->leaveBalances()->count())->toBe(4);
    $connection->rollBack();
    expect(Employee::query()->count())->toBe(0)->and(LeaveBalance::query()->count())->toBe(0);

    $employee = Employee::query()->create(['gender' => 'male']);
    $balance = $employee->leaveBalances()->where('leave_type_id', $this->annual->id)->firstOrFail();
    $balance->applyUsage(2);
    $balance->saveQuietly();

    app(LeaveBalanceAllocationService::class)->allocateForNewEmployee($employee);
    expect($employee->leaveBalances()->count())->toBe(4)
        ->and($balance->fresh()->used_days)->toBe(2)
        ->and($balance->fresh()->remaining_days)->toBe(18);
});
