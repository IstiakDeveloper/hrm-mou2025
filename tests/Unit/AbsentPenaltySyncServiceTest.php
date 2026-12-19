<?php

use App\Models\Attendance;
use App\Models\AttendanceSetting;
use App\Models\Branch;
use App\Models\Employee;
use App\Models\Holiday;
use App\Models\LeaveApplication;
use App\Models\MovementPenalty;
use App\Models\OfficeOpenDate;
use App\Models\User;
use App\Services\AbsentPenaltySyncService;
use App\Services\HolidayAttendanceSyncService;
use App\Support\BangladeshDate;
use App\Support\MovementFineGate;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

beforeEach(function () {
    Schema::dropAllTables();

    Schema::create('branches', function (Blueprint $table) {
        $table->id();
        $table->string('name');
        $table->boolean('is_head_office')->default(false);
        $table->boolean('is_active')->default(true);
        $table->softDeletes();
        $table->timestamps();
    });

    Schema::create('attendance_settings', function (Blueprint $table) {
        $table->id();
        $table->unsignedBigInteger('branch_id')->nullable();
        $table->string('work_start_time')->default('09:00:00');
        $table->string('work_end_time')->default('17:00:00');
        $table->integer('late_threshold_minutes')->default(15);
        $table->decimal('half_day_hours', 4, 2)->default(4);
        $table->json('weekend_days')->nullable();
        $table->timestamps();
    });

    Schema::create('office_open_dates', function (Blueprint $table) {
        $table->id();
        $table->date('date');
        $table->string('note')->nullable();
        $table->timestamps();
    });

    Schema::create('holidays', function (Blueprint $table) {
        $table->id();
        $table->string('name')->nullable();
        $table->date('date');
        $table->boolean('is_recurring')->default(false);
        $table->json('applicable_branches')->nullable();
        $table->timestamps();
    });

    Schema::create('employees', function (Blueprint $table) {
        $table->id();
        $table->string('employee_id');
        $table->string('name_en')->nullable();
        $table->unsignedBigInteger('current_branch_id')->nullable();
        $table->string('status')->default('active');
        $table->timestamps();
    });

    Schema::create('users', function (Blueprint $table) {
        $table->id();
        $table->string('name');
        $table->string('email')->unique();
        $table->string('password');
        $table->unsignedBigInteger('employee_id')->nullable();
        $table->timestamps();
    });

    Schema::create('attendances', function (Blueprint $table) {
        $table->id();
        $table->unsignedBigInteger('employee_id');
        $table->date('date');
        $table->time('check_in')->nullable();
        $table->time('check_out')->nullable();
        $table->string('status')->default('absent');
        $table->timestamps();
    });

    Schema::create('leave_applications', function (Blueprint $table) {
        $table->id();
        $table->unsignedBigInteger('employee_id');
        $table->date('start_date');
        $table->date('end_date');
        $table->string('status')->default('pending');
        $table->timestamps();
    });

    Schema::create('movements', function (Blueprint $table) {
        $table->id();
        $table->unsignedBigInteger('employee_id');
        $table->string('movement_type')->default('official');
        $table->string('status')->default('active');
        $table->boolean('is_multi_day')->default(false);
        $table->boolean('auto_attendance_enabled')->nullable();
        $table->dateTime('from_datetime');
        $table->dateTime('to_datetime')->nullable();
        $table->dateTime('actual_return_datetime')->nullable();
        $table->timestamps();
    });

    Schema::create('movement_penalties', function (Blueprint $table) {
        $table->id();
        $table->string('penalty_type', 30)->default('movement_overdue');
        $table->unsignedBigInteger('movement_id')->nullable();
        $table->unsignedBigInteger('attendance_id')->nullable();
        $table->date('absent_date')->nullable();
        $table->unsignedBigInteger('employee_id');
        $table->unsignedBigInteger('user_id')->nullable();
        $table->integer('overdue_days')->default(1);
        $table->decimal('fine_per_day', 8, 2)->default(20.00);
        $table->decimal('total_fine', 8, 2)->default(20.00);
        $table->string('payment_method')->nullable();
        $table->string('sender_number')->nullable();
        $table->string('transaction_id')->nullable();
        $table->timestamp('payment_submitted_at')->nullable();
        $table->string('status')->default('unpaid');
        $table->string('resolution_status', 20)->default('none');
        $table->string('resolution_type', 30)->nullable();
        $table->timestamp('resolved_at')->nullable();
        $table->text('resolution_notes')->nullable();
        $table->text('admin_remarks')->nullable();
        $table->unsignedBigInteger('approved_by')->nullable();
        $table->timestamp('approved_at')->nullable();
        $table->timestamps();
    });
});

it('creates a 30 taka penalty and locks the user account the next day when absent on a working day', function () {
    $yesterday = BangladeshDate::now()->subDay()->toDateString();
    $nonWeekendDay = ((int) BangladeshDate::now()->subDay()->dayOfWeek + 2) % 7;

    $branch = Branch::create(['name' => 'Branch A']);
    AttendanceSetting::create([
        'branch_id' => $branch->id,
        'weekend_days' => [$nonWeekendDay],
    ]);

    $emp = Employee::withoutEvents(fn () => Employee::create([
        'employee_id' => 'EMP-100',
        'name_en' => 'Absent Staff',
        'current_branch_id' => $branch->id,
        'status' => 'active',
    ]));

    $user = User::create([
        'name' => 'Absent Staff',
        'email' => 'absent@example.com',
        'password' => bcrypt('secret'),
        'employee_id' => $emp->id,
    ]);

    Attendance::withoutEvents(fn () => Attendance::create([
        'employee_id' => $emp->id,
        'date' => $yesterday,
        'status' => 'absent',
        'check_in' => null,
    ]));

    expect(MovementFineGate::blockingPenaltyId($user))->toBeNull();

    $this->artisan('movements:check-overdue')
        ->expectsOutput('Absent attendance penalties created: 1')
        ->assertSuccessful();

    $penalty = MovementPenalty::first();
    expect($penalty)->not->toBeNull();
    expect($penalty->penalty_type)->toBe(MovementPenalty::TYPE_ATTENDANCE_ABSENT);
    expect((float) $penalty->total_fine)->toBe(30.0);
    expect($penalty->status)->toBe('unpaid');
    expect(MovementFineGate::blockingPenaltyId($user))->toBe($penalty->id);

    // Re-running sync for the same date must not create duplicates.
    expect(app(AbsentPenaltySyncService::class)->sync())->toBe(0);
    expect(MovementPenalty::count())->toBe(1);

    // Approving unlocks the fine gate, and activates post-unlock absent resolution gate until resolved.
    $penalty->update(['status' => 'approved']);
    expect(MovementFineGate::blockingPenaltyId($user))->toBeNull();
    expect(MovementFineGate::pendingResolutionPenaltyId($user))->toBe($penalty->id);

    // Submitting a leave covering that absent date resolves the post-unlock gate.
    LeaveApplication::create([
        'employee_id' => $emp->id,
        'start_date' => $yesterday,
        'end_date' => $yesterday,
        'status' => 'pending',
    ]);
    expect(MovementFineGate::pendingResolutionPenaltyId($user))->toBeNull();
    expect($penalty->fresh()->resolution_type)->toBe('leave');
});

it('skips absent penalty when employee is on approved leave or holiday', function () {
    $branch = Branch::create(['name' => 'Branch B']);
    AttendanceSetting::create([
        'branch_id' => $branch->id,
        'weekend_days' => [],
    ]);

    $leaveEmp = Employee::withoutEvents(fn () => Employee::create([
        'employee_id' => 'EMP-L',
        'name_en' => 'Leave Staff',
        'current_branch_id' => $branch->id,
        'status' => 'active',
    ]));

    $yesterday = BangladeshDate::now()->subDay()->toDateString();

    Attendance::withoutEvents(fn () => Attendance::create([
        'employee_id' => $leaveEmp->id,
        'date' => $yesterday,
        'status' => 'absent',
    ]));

    LeaveApplication::create([
        'employee_id' => $leaveEmp->id,
        'start_date' => $yesterday,
        'end_date' => $yesterday,
        'status' => 'approved',
    ]);

    expect(app(AbsentPenaltySyncService::class)->sync())->toBe(0);

    // Also verify holiday skip
    $holidayEmp = Employee::withoutEvents(fn () => Employee::create([
        'employee_id' => 'EMP-H',
        'name_en' => 'Holiday Staff',
        'current_branch_id' => $branch->id,
        'status' => 'active',
    ]));
    Attendance::withoutEvents(fn () => Attendance::create([
        'employee_id' => $holidayEmp->id,
        'date' => $yesterday,
        'status' => 'absent',
    ]));
    Holiday::create([
        'name' => 'Test Holiday',
        'date' => $yesterday,
        'is_recurring' => false,
    ]);

    expect(app(AbsentPenaltySyncService::class)->sync())->toBe(0);
});

it('skips absent penalty for branch-specific integer applicable_branches holidays and recurring holidays', function () {
    $branchA = Branch::create(['name' => 'Branch A']);
    $branchB = Branch::create(['name' => 'Branch B']);
    $nonWeekendDay = ((int) BangladeshDate::now()->subDay()->dayOfWeek + 2) % 7;

    AttendanceSetting::create([
        'branch_id' => $branchA->id,
        'weekend_days' => [$nonWeekendDay],
    ]);
    AttendanceSetting::create([
        'branch_id' => $branchB->id,
        'weekend_days' => [$nonWeekendDay],
    ]);

    $empA = Employee::withoutEvents(fn () => Employee::create([
        'employee_id' => 'EMP-BA',
        'name_en' => 'Branch A Staff',
        'current_branch_id' => $branchA->id,
        'status' => 'active',
    ]));
    $empB = Employee::withoutEvents(fn () => Employee::create([
        'employee_id' => 'EMP-BB',
        'name_en' => 'Branch B Staff',
        'current_branch_id' => $branchB->id,
        'status' => 'active',
    ]));

    $yesterday = BangladeshDate::now()->subDay()->toDateString();

    Attendance::withoutEvents(fn () => Attendance::create([
        'employee_id' => $empA->id,
        'date' => $yesterday,
        'status' => 'absent',
    ]));
    Attendance::withoutEvents(fn () => Attendance::create([
        'employee_id' => $empB->id,
        'date' => $yesterday,
        'status' => 'absent',
    ]));

    // Integer branch ID in applicable_branches should skip Branch A, but still penalize Branch B
    Holiday::create([
        'name' => 'Branch A Holiday',
        'date' => $yesterday,
        'is_recurring' => false,
        'applicable_branches' => [(int) $branchA->id],
    ]);

    expect(app(AbsentPenaltySyncService::class)->sync())->toBe(1);
    expect(MovementPenalty::where('employee_id', $empA->id)->exists())->toBeFalse();
    expect(MovementPenalty::where('employee_id', $empB->id)->exists())->toBeTrue();

    // Recurring holiday from previous year should skip Branch B on another date
    $twoDaysAgo = BangladeshDate::now()->subDays(2);
    $empC = Employee::withoutEvents(fn () => Employee::create([
        'employee_id' => 'EMP-REC',
        'name_en' => 'Recurring Holiday Staff',
        'current_branch_id' => $branchB->id,
        'status' => 'active',
    ]));
    Attendance::withoutEvents(fn () => Attendance::create([
        'employee_id' => $empC->id,
        'date' => $twoDaysAgo->toDateString(),
        'status' => 'absent',
    ]));
    Holiday::create([
        'name' => 'Recurring Holiday',
        'date' => $twoDaysAgo->copy()->subYear()->toDateString(),
        'is_recurring' => true,
        'applicable_branches' => null,
    ]);

    expect(app(AbsentPenaltySyncService::class)->sync())->toBe(0);
});

it('skips weekend absent penalties unless marked office-open, and cleans up invalid unpaid penalties', function () {
    $branch = Branch::create(['name' => 'Branch W']);
    $yesterday = BangladeshDate::now()->subDay()->startOfDay();
    $yesterdayDow = (int) $yesterday->dayOfWeek;

    AttendanceSetting::create([
        'branch_id' => $branch->id,
        'weekend_days' => [$yesterdayDow],
    ]);

    $emp = Employee::withoutEvents(fn () => Employee::create([
        'employee_id' => 'EMP-W',
        'name_en' => 'Weekend Staff',
        'current_branch_id' => $branch->id,
        'status' => 'active',
    ]));
    $user = User::create([
        'name' => 'Weekend Staff',
        'email' => 'weekend@example.com',
        'password' => bcrypt('secret'),
        'employee_id' => $emp->id,
    ]);

    $att = Attendance::withoutEvents(fn () => Attendance::create([
        'employee_id' => $emp->id,
        'date' => $yesterday->toDateString(),
        'status' => 'absent',
    ]));

    // Pre-existing invalid unpaid penalty on a weekend should be cleaned up by sync()
    MovementPenalty::create([
        'penalty_type' => MovementPenalty::TYPE_ATTENDANCE_ABSENT,
        'attendance_id' => $att->id,
        'absent_date' => $yesterday->toDateString(),
        'employee_id' => $emp->id,
        'user_id' => $user->id,
        'overdue_days' => 1,
        'fine_per_day' => 30.00,
        'total_fine' => 30.00,
        'status' => 'unpaid',
        'resolution_status' => 'pending',
    ]);

    expect(app(AbsentPenaltySyncService::class)->sync())->toBe(0);
    expect(MovementPenalty::count())->toBe(0);
    expect(MovementFineGate::blockingPenaltyId($user))->toBeNull();

    // If marked office-open, weekend override allows penalty creation
    OfficeOpenDate::create(['date' => $yesterday->toDateString()]);
    expect(app(AbsentPenaltySyncService::class)->sync())->toBe(1);
    expect(MovementPenalty::count())->toBe(1);

    // If a holiday is then synced for that date, HolidayAttendanceSyncService clears the unpaid penalty
    $holiday = Holiday::create([
        'name' => 'Emergency Holiday',
        'date' => $yesterday->toDateString(),
        'is_recurring' => false,
        'applicable_branches' => [(int) $branch->id],
    ]);
    app(HolidayAttendanceSyncService::class)->syncForHoliday($holiday);

    expect(MovementPenalty::count())->toBe(0);
    expect($att->fresh()->status)->toBe('holiday');
});
