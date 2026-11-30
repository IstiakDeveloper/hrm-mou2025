<?php

use App\Models\Attendance;
use App\Models\AttendanceSetting;
use App\Models\Branch;
use App\Models\Department;
use App\Models\Designation;
use App\Models\Employee;
use App\Models\Movement;
use App\Models\MovementPenalty;
use App\Services\MovementPenaltySyncService;
use App\Services\MovementAttendancePolicy;
use App\Services\Mobile\MobileMovementService;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

beforeEach(function () {
    Schema::dropAllTables();
    buildMultiDayMovementSchema();
    (require database_path('migrations/2026_11_30_120000_add_movement_attendance_policy.php'))->up();

    $this->hoBranch = Branch::create([
        'name' => 'Head Office',
        'branch_code' => 'HO',
        'is_head_office' => true,
        'allow_multi_day_movement' => true,
    ]);

    $this->branchA = Branch::create([
        'name' => 'Branch Chittagong',
        'branch_code' => 'CTG',
        'is_head_office' => false,
        'allow_multi_day_movement' => false,
    ]);

    $this->department = Department::create(['name' => 'General']);
    $this->designation = Designation::create(['name' => 'Officer']);

    $this->employee = Employee::withoutEvents(fn () => Employee::create([
        'employee_id' => 'EMP-001',
        'name' => 'Rahim Uddin',
        'name_en' => 'Rahim Uddin',
        'branch_id' => $this->hoBranch->id,
        'current_branch_id' => $this->hoBranch->id,
        'department_id' => $this->department->id,
        'designation_id' => $this->designation->id,
        'status' => 'active',
    ]));
});

afterEach(function () {
    Carbon::setTestNow();
});

function buildMultiDayMovementSchema(): void
{
    Schema::create('branches', function (Blueprint $table) {
        $table->id();
        $table->string('name');
        $table->string('branch_code')->nullable();
        $table->boolean('is_head_office')->default(false);
        $table->boolean('allow_multi_day_movement')->default(false);
        $table->softDeletes();
        $table->timestamps();
    });

    Schema::create('users', function (Blueprint $table) {
        $table->id();
        $table->unsignedBigInteger('employee_id')->nullable();
        $table->string('name')->nullable();
        $table->string('email')->nullable();
        $table->timestamps();
    });

    Schema::create('attendance_settings', function (Blueprint $table) {
        $table->id();
        $table->unsignedBigInteger('branch_id')->nullable();
        $table->boolean('allow_multi_day_movement')->default(false);
        $table->timestamps();
    });

    Schema::create('departments', function (Blueprint $table) {
        $table->id();
        $table->string('name');
        $table->timestamps();
    });

    Schema::create('designations', function (Blueprint $table) {
        $table->id();
        $table->string('name');
        $table->timestamps();
    });

    foreach (['zones' => 'zone_manager_employee_id', 'regional_offices' => 'regional_manager_employee_id'] as $name => $manager) {
        Schema::create($name, function (Blueprint $table) use ($manager) {
            $table->id();
            $table->unsignedBigInteger($manager);
            $table->boolean('is_active')->default(true);
            $table->softDeletes();
        });
    }

    Schema::create('employees', function (Blueprint $table) {
        $table->id();
        $table->string('employee_id')->unique();
        $table->string('name_bn')->nullable();
        $table->string('pin')->nullable();
        $table->unsignedBigInteger('project_id')->nullable();
        $table->string('name')->nullable();
        $table->string('name_en')->nullable();
        $table->unsignedBigInteger('branch_id')->nullable();
        $table->unsignedBigInteger('current_branch_id')->nullable();
        $table->unsignedBigInteger('department_id')->nullable();
        $table->unsignedBigInteger('designation_id')->nullable();
        $table->string('status')->default('active');
        $table->timestamps();
    });

    Schema::create('attendances', function (Blueprint $table) {
        $table->id();
        $table->unsignedBigInteger('employee_id');
        $table->date('date');
        $table->time('check_in')->nullable();
        $table->time('check_out')->nullable();
        $table->string('status')->default('present');
        $table->string('remarks')->nullable();
        $table->unsignedBigInteger('movement_id')->nullable();
        $table->unsignedBigInteger('branch_id')->nullable();
        $table->timestamps();
    });

    Schema::create('movements', function (Blueprint $table) {
        $table->id();
        $table->unsignedBigInteger('employee_id');
        $table->string('movement_type')->default('official');
        $table->dateTime('from_datetime');
        $table->dateTime('to_datetime');
        $table->dateTime('actual_return_datetime')->nullable();
        $table->boolean('is_returned')->default(false);
        $table->text('remarks')->nullable();
        $table->text('work_result')->nullable();
        $table->string('purpose')->nullable();
        $table->string('destination')->nullable();
        $table->string('status')->default('active');
        $table->boolean('is_multi_day')->default(false);
        $table->timestamps();
    });

    Schema::create('employee_attendance_times', function (Blueprint $table) {
        $table->id();
        $table->unsignedBigInteger('employee_id');
        $table->boolean('is_active')->default(true);
        $table->timestamps();
    });

    Schema::create('movement_penalties', function (Blueprint $table) {
        $table->id();
        $table->unsignedBigInteger('movement_id');
        $table->unsignedBigInteger('employee_id');
        $table->unsignedBigInteger('user_id')->nullable();
        $table->integer('overdue_days')->default(1);
        $table->decimal('fine_per_day', 10, 2)->default(20.00);
        $table->decimal('total_fine', 10, 2)->default(20.00);
        $table->string('status')->default('unpaid');
        $table->text('reason')->nullable();
        $table->timestamps();
    });
}

test('multi-day permission checks Head Office and branch settings correctly', function () {
    // HO branch allows multi day
    expect(AttendanceSetting::isMultiDayAllowedForBranch($this->hoBranch->id))->toBeTrue();

    // Branch A does not allow multi day initially
    expect(AttendanceSetting::isMultiDayAllowedForBranch($this->branchA->id))->toBeFalse();

    // Toggle permission for Branch A
    $this->branchA->update(['allow_multi_day_movement' => true]);
    expect(AttendanceSetting::isMultiDayAllowedForBranch($this->branchA->id))->toBeTrue();
});

function officialVisit(Employee $employee, array $changes = []): Movement
{
    return Movement::create(array_merge([
        'employee_id' => $employee->id, 'movement_type' => 'official', 'status' => 'active',
        'from_datetime' => '2026-10-12 10:00', 'to_datetime' => '2026-10-12 17:00',
        'destination' => 'Branch', 'purpose' => 'Visit',
    ], $changes));
}

test('branch defaults use the manager designation or active organogram appointment', function (string $title, bool $enabled) {
    Employee::whereKey($this->employee)->update(['current_branch_id' => $this->branchA->id]);
    $this->designation->update(['name' => $title]);
    expect(MovementAttendancePolicy::enabledFor($this->employee->id))->toBe($enabled);
    DB::table('regional_offices')->insert(['regional_manager_employee_id' => $this->employee->id]);
    expect(MovementAttendancePolicy::enabledFor($this->employee->id))->toBeTrue();
    DB::table('regional_offices')->update(['is_active' => false]);
    expect(MovementAttendancePolicy::enabledFor($this->employee->id))->toBe($enabled);
    DB::table('zones')->insert(['zone_manager_employee_id' => $this->employee->id]);
    expect(MovementAttendancePolicy::enabledFor($this->employee->id))->toBeTrue();
})->with([['Officer', false], ['Branch Manager', false], ['Assistant Regional Manager', false], ['Regional Manager', true], ['Zonal Manager', true]]);

test('assignment is snapshotted across start and return and both attendance queries', function () {
    Employee::whereKey($this->employee)->update(['current_branch_id' => $this->branchA->id]);
    $off = officialVisit($this->employee);
    Employee::whereKey($this->employee)->update(['movement_attendance_override' => true]);
    $off->update(['status' => 'completed', 'actual_return_datetime' => '2026-10-12 11:00']);
    expect(Attendance::count())->toBe(0)
        ->and($off->coversAttendanceDate('2026-10-12'))->toBeFalse()
        ->and(Movement::coveringAttendanceDate('2026-10-12')->exists())->toBeFalse();

    $on = officialVisit($this->employee);
    Employee::whereKey($this->employee)->update(['movement_attendance_override' => false]);
    $on->update(['status' => 'completed', 'actual_return_datetime' => '2026-10-12 16:45']);
    $row = Attendance::sole();
    expect($row->check_in->format('H:i'))->toBe('10:00')
        ->and($row->check_out->format('H:i'))->toBe('16:45')
        ->and(Movement::overlappingAttendancePeriod('2026-10-01', '2026-10-31')->pluck('id')->all())->toBe([$on->id]);
});

test('overlapping movements can be edited or withdrawn without losing original punches', function () {
    Attendance::create(['employee_id' => $this->employee->id, 'date' => '2026-10-12',
        'check_in' => '10:15', 'check_out' => '15:30', 'remarks' => 'Office punch']);
    $first = officialVisit($this->employee, ['status' => 'completed', 'actual_return_datetime' => '2026-10-12 17:00']);
    $second = officialVisit($this->employee, ['from_datetime' => '2026-10-12 12:00', 'status' => 'completed', 'actual_return_datetime' => '2026-10-12 18:00']);
    expect(Attendance::sole()->check_in->format('H:i'))->toBe('10:15')
        ->and(Attendance::sole()->check_out->format('H:i'))->toBe('18:00');
    $second->update(['actual_return_datetime' => '2026-10-12 16:00']);
    expect(Attendance::sole()->check_out->format('H:i'))->toBe('17:00');
    $first->update(['status' => 'cancelled']);
    expect(Attendance::sole()->check_out->format('H:i'))->toBe('16:00');
    $second->delete();
    $row = Attendance::sole();
    expect($row->movement_id)->toBeNull()->and($row->check_out->format('H:i'))->toBe('15:30')
        ->and($row->remarks)->toBe('Office punch');
});

test('personal and weekend days do not create punches and a late single-day close stays on its start date', function () {
    officialVisit($this->employee, ['movement_type' => 'personal']);
    officialVisit($this->employee, ['from_datetime' => '2026-10-16 10:00', 'to_datetime' => '2026-10-16 18:00']);
    expect(Attendance::count())->toBe(0);
    $visit = officialVisit($this->employee);
    $visit->update(['status' => 'completed', 'actual_return_datetime' => '2026-10-13 10:00']);
    expect(Attendance::sole()->check_out)->toBeNull()
        ->and(Movement::coveringAttendanceDate('2026-10-13')->exists())->toBeFalse();
    $visit->update(['movement_type' => 'personal']);
    expect(Attendance::sole()->check_in)->toBeNull()->and(Attendance::sole()->status)->toBe('absent');
});

test('completed historical movements retain their original report eligibility after an employee opt-out', function () {
    Employee::whereKey($this->employee)->update(['movement_attendance_override' => false]);
    $id = DB::table('movements')->insertGetId(['employee_id' => $this->employee->id,
        'from_datetime' => '2026-10-12 10:00', 'to_datetime' => '2026-10-12 18:00', 'status' => 'completed']);
    $visit = Movement::findOrFail($id);
    $visit->update(['status' => 'completed', 'actual_return_datetime' => '2026-10-12 16:00']);
    expect($visit->auto_attendance_enabled)->toBeNull()
        ->and(Movement::coveringAttendanceDate('2026-10-12')->sole()->id)->toBe($id);
});

test('web close respects the branch officer rule for an already open movement', function (bool $legacy, ?bool $assignment, ?string $expectedOut) {
    Carbon::setTestNow('2026-10-12 16:30:00');
    Employee::whereKey($this->employee)->update(['current_branch_id' => $this->branchA->id, 'movement_attendance_override' => $assignment]);
    Schema::create('movement_log_books', function (Blueprint $table) {
        $table->id();
        $table->unsignedBigInteger('employee_id');
        $table->unsignedBigInteger('movement_id')->nullable();
        $table->date('date');
        $table->time('return_time')->nullable();
        $table->decimal('end_meter_reading')->nullable();
    });
    DB::table('attendances')->insert(['employee_id' => $this->employee->id, 'date' => '2026-10-12', 'check_in' => '08:30:00']);
    $visit = $legacy ? Movement::findOrFail(DB::table('movements')->insertGetId([
        'employee_id' => $this->employee->id, 'status' => 'active', 'movement_type' => 'official',
        'from_datetime' => '2026-10-12 10:00', 'to_datetime' => '2026-10-12 17:00',
    ])) : officialVisit($this->employee);
    $user = (new User)->forceFill(['employee_id' => $this->employee->id])
        ->setRelation('employee', $this->employee)->setRelation('role', new \App\Models\Role(['name' => 'Super Admin']))
        ->setRelation('roles', collect());
    $this->actingAs($user);
    $request = Request::create('/', 'POST', ['create_log_book' => false, 'work_result' => 'Visit completed']);
    app(\App\Http\Controllers\Movement\MovementController::class)->complete($request, $visit);
    expect($visit->fresh()->status)->toBe('completed')
        ->and(Attendance::sole()->check_in->format('H:i'))->toBe('08:30')
        ->and(Attendance::sole()->check_out?->format('H:i'))->toBe($expectedOut);
})->with([
    'open before deployment, default off' => [true, null, null],
    'open before deployment, individually enabled' => [true, true, '16:30'],
    'new movement, default off' => [false, null, null],
    'new movement, individually enabled' => [false, true, '16:30'],
]);

test('approving a penalty leaves attendance alone for an ineligible officer', function (bool $legacy) {
    Carbon::setTestNow('2026-10-12 16:30');
    Employee::whereKey($this->employee)->update(['current_branch_id' => $this->branchA->id]);
    $visit = $legacy ? Movement::findOrFail(DB::table('movements')->insertGetId([
        'employee_id' => $this->employee->id, 'from_datetime' => '2026-10-12 10:00', 'to_datetime' => '2026-10-12 17:00',
    ])) : officialVisit($this->employee);
    Schema::table('movement_penalties', function (Blueprint $table) {
        foreach (['payment_method', 'sender_number', 'transaction_id', 'admin_remarks'] as $column) {
            $table->string($column)->nullable();
        }
        $table->unsignedBigInteger('approved_by')->nullable();
        $table->timestamp('payment_submitted_at')->nullable();
        $table->timestamp('approved_at')->nullable();
    });
    $penalty = MovementPenalty::create(['movement_id' => $visit->id, 'employee_id' => $this->employee->id, 'status' => 'pending_verification']);
    $admin = (new User)->forceFill(['id' => 1])->setRelation('role', new \App\Models\Role(['name' => 'Super Admin']))
        ->setRelation('roles', collect());
    $this->actingAs($admin);
    $request = Request::create('/', 'POST', ['action_type' => 'paid']);
    $request->setUserResolver(fn () => $admin);
    app(\App\Http\Controllers\Movement\MovementPenaltyController::class)->approvePenalty($request, $penalty->id);
    expect($penalty->fresh()->status)->toBe('approved')->and(Attendance::count())->toBe(0);
})->with([true, false]);

test('backfilling a legacy linked attendance cannot synthesize punches for a branch officer', function () {
    Employee::whereKey($this->employee)->update(['current_branch_id' => $this->branchA->id]);
    $id = DB::table('movements')->insertGetId(['employee_id' => $this->employee->id,
        'from_datetime' => '2026-10-12 10:00', 'to_datetime' => '2026-10-12 17:00', 'status' => 'completed',
        'actual_return_datetime' => '2026-10-12 16:30']);
    DB::table('attendances')->insert(['employee_id' => $this->employee->id, 'date' => '2026-10-12',
        'movement_id' => $id, 'check_in' => '08:30:00']);
    $this->artisan('movement:backfill-attendance-times')->assertSuccessful();
    expect(Attendance::sole()->check_in->format('H:i'))->toBe('08:30')->and(Attendance::sole()->check_out)->toBeNull();
});

test('moving an official visit to another employee uses their policy and removes the previous automatic punch', function () {
    $visit = officialVisit($this->employee);
    $officer = Employee::withoutEvents(fn () => Employee::create([
        'employee_id' => 'EMP-002', 'current_branch_id' => $this->branchA->id, 'designation_id' => $this->designation->id,
    ]));
    $visit->update(['employee_id' => $officer->id]);
    expect($visit->fresh()->auto_attendance_enabled)->toBeFalse()
        ->and(Attendance::sole()->employee_id)->toBe($this->employee->id)
        ->and(Attendance::sole()->check_in)->toBeNull()
        ->and(Movement::coveringAttendanceDate('2026-10-12')->exists())->toBeFalse();
});

test('the monthly report includes a qualifying visit from the previous month only through actual return', function () {
    $visit = officialVisit($this->employee, ['is_multi_day' => true, 'from_datetime' => '2026-09-30 09:00',
        'to_datetime' => '2026-10-07 18:00', 'actual_return_datetime' => '2026-10-04 11:00', 'status' => 'completed']);
    $visits = Movement::forAttendanceReportPeriod('2026-10-01', '2026-10-31')->get()->groupBy('employee_id');
    $result = \App\Support\MonthlyAttendanceCalculator::compute([$this->employee], Carbon::parse('2026-10-01'),
        31, null, [], $visits->toArray(), [], [], []);
    $days = $result['dailyStatusByEmployee'][$this->employee->id];
    expect($visits->first()->sole()->id)->toBe($visit->id)
        ->and($days[1]['status'])->toBe('on_duty')->and($days[4]['status'])->toBe('on_duty')->and($days[5]['status'])->toBe('absent');
});

test('settings can enable, disable and restore the default with an audit of each change', function () {
    (require database_path('migrations/2026_09_30_131058_create_activity_log_table.php'))->up();
    $admin = User::withoutEvents(fn () => User::create(['name' => 'Attendance Admin', 'email' => 'admin@example.test']));
    $controller = app(\App\Http\Controllers\Attendance\AttendanceSettingController::class);
    $route = app('router')->getRoutes()->getByName('attendance.settings.movement-auto-attendance.update');
    expect($route->gatherMiddleware())->toContain('permission:attendance.admin');
    foreach (['disabled' => false, 'enabled' => true, 'default' => null] as $mode => $expected) {
        $request = Request::create('/', 'PUT', ['mode' => $mode]);
        $request->setUserResolver(fn () => $admin);
        $controller->updateMovementAttendance($request, $this->employee);
        expect($this->employee->fresh()->movement_attendance_override)->toBe($expected);
    }
    expect(DB::table('activity_log')->where('causer_id', $admin->id)->where('subject_id', $this->employee->id)
        ->where('description', 'Updated movement auto attendance assignment')->count())->toBe(3);
});

test('a repeated device punch survives cancellation and report eligibility follows the snapshot', function (bool $enabled) {
    Schema::table('attendances', fn (Blueprint $table) => $table->unsignedBigInteger('device_id')->nullable());
    Schema::create('leave_applications', function (Blueprint $table) {
        $table->id();
        $table->unsignedBigInteger('employee_id');
        $table->string('status');
        $table->date('start_date');
        $table->date('end_date');
    });
    Employee::whereKey($this->employee)->update(['movement_attendance_override' => $enabled]);
    $visit = officialVisit($this->employee);
    $device = (new \App\Models\AttendanceDevice)->forceFill(['id' => 1]);
    $guard = Mockery::mock(\App\Services\GuardShiftService::class);
    $guard->shouldReceive('applyDevicePunch')->andReturn(false);
    cache()->put('attendance:holiday-backfill:from-2026', true);
    $service = new \App\Services\ZktecoAttendanceIngestService($guard);
    foreach (['11:00', '11:00', '17:30'] as $time) {
        $service->ingestPunch($device, $this->employee->employee_id, '2026-10-12 '.$time);
    }
    expect(Attendance::sole()->check_in->format('H:i'))->toBe($enabled ? '10:00' : '11:00');
    $visit->update(['status' => 'cancelled']);
    $row = Attendance::sole();
    expect($row->check_in->format('H:i'))->toBe('11:00')->and($row->check_out->format('H:i'))->toBe('17:30')
        ->and($row->movement_id)->toBeNull()->and(Movement::coveringAttendanceDate('2026-10-12')->exists())->toBeFalse();
})->with([true, false]);

test('mobile movement start and close apply the employee setting', function (bool $enabled) {
    Carbon::setTestNow('2026-10-12 10:00');
    Employee::whereKey($this->employee)->update(['movement_attendance_override' => $enabled]);
    $user = (new User)->forceFill(['employee_id' => $this->employee->id])->setRelation('employee', $this->employee);
    $mobile = app(MobileMovementService::class);
    $created = $mobile->create($user, Request::create('/', 'POST', [
        'from_datetime' => '2026-10-12 10:00', 'to_datetime' => '2026-10-12 17:00',
        'movement_type' => 'official', 'purpose' => 'Visit', 'destination' => 'Office',
    ]));
    $movement = Movement::findOrFail($created['movement']['id']);
    Carbon::setTestNow('2026-10-12 16:00');
    $mobile->complete($user, $movement, Request::create('/', 'POST', ['work_result' => 'Visit completed']));
    expect($movement->fresh()->status)->toBe('completed')->and(Attendance::count())->toBe((int) $enabled);
    if ($enabled) {
        expect(Attendance::sole()->check_out->format('H:i'))->toBe('16:00');
    }
})->with([true, false]);

test('multi-day movement covers full range and single-day only covers single date', function () {
    $singleDay = Movement::create([
        'employee_id' => $this->employee->id,
        'movement_type' => 'official',
        'from_datetime' => '2026-10-12 10:00:00',
        'to_datetime' => '2026-10-12 18:00:00',
        'is_multi_day' => false,
        'status' => 'active',
    ]);

    expect($singleDay->coversAttendanceDate('2026-10-12'))->toBeTrue();
    expect($singleDay->coversAttendanceDate('2026-10-13'))->toBeFalse();

    $multiDay = Movement::create([
        'employee_id' => $this->employee->id,
        'movement_type' => 'official',
        'from_datetime' => '2026-10-12 10:00:00',
        'to_datetime' => '2026-10-15 17:00:00',
        'is_multi_day' => true,
        'status' => 'active',
    ]);

    expect($multiDay->coversAttendanceDate('2026-10-12'))->toBeTrue();
    expect($multiDay->coversAttendanceDate('2026-10-13'))->toBeTrue();
    expect($multiDay->coversAttendanceDate('2026-10-14'))->toBeTrue();
    expect($multiDay->coversAttendanceDate('2026-10-15'))->toBeTrue();
    expect($multiDay->coversAttendanceDate('2026-10-16'))->toBeFalse();
});

test('penalty is not applied before close date 11:59 PM but starts the day after', function () {
    $service = new MovementPenaltySyncService;

    // Multi-day scheduled Oct 12 to Oct 14
    $movement = Movement::create([
        'employee_id' => $this->employee->id,
        'movement_type' => 'official',
        'from_datetime' => '2026-10-12 10:00:00',
        'to_datetime' => '2026-10-14 18:00:00',
        'is_multi_day' => true,
        'status' => 'active',
    ]);

    // On Oct 13, still during movement, no penalty
    Carbon::setTestNow('2026-10-13 15:00:00');
    $service->sync();
    expect(MovementPenalty::count())->toBe(0);

    // On Oct 14 at 23:30 (before midnight of close date), no penalty
    Carbon::setTestNow('2026-10-14 23:30:00');
    $service->sync();
    expect(MovementPenalty::count())->toBe(0);

    // On Oct 15 at 08:00 AM (after Oct 14 11:59 PM), penalty starts: 1 overdue day = 20 BDT
    Carbon::setTestNow('2026-10-15 08:00:00');
    $service->sync();
    expect(MovementPenalty::count())->toBe(1);
    $penalty = MovementPenalty::first();
    expect($penalty->overdue_days)->toBe(1);
    expect((float) $penalty->total_fine)->toBe(20.00);

    // On Oct 16 at 08:00 AM, 2 overdue days = 40 BDT
    Carbon::setTestNow('2026-10-16 08:00:00');
    $service->sync();
    $penalty->refresh();
    expect($penalty->overdue_days)->toBe(2);
    expect((float) $penalty->total_fine)->toBe(40.00);
});

test('multi-day movement generates on_duty attendance without check-in/out times', function () {
    // Oct 12 is Monday, Oct 13 is Tuesday, Oct 14 is Wednesday
    $movement = Movement::create([
        'employee_id' => $this->employee->id,
        'movement_type' => 'official',
        'from_datetime' => '2026-10-12 10:00:00',
        'to_datetime' => '2026-10-14 18:00:00',
        'destination' => 'Sylhet Field Visit',
        'purpose' => 'Branch Audit',
        'is_multi_day' => true,
        'status' => 'active',
    ]);

    $attendances = Attendance::where('employee_id', $this->employee->id)->orderBy('date')->get();
    expect($attendances)->toHaveCount(3);

    foreach ($attendances as $att) {
        expect($att->status)->toBe('on_duty');
        expect($att->check_in)->toBeNull();
        expect($att->check_out)->toBeNull();
        expect($att->movement_id)->toBe($movement->id);
        expect($att->remarks)->toContain('Branch Audit');
    }
});

test('early close of multi-day movement unlinks future days', function () {
    // Scheduled Oct 12 to Oct 15
    $movement = Movement::create([
        'employee_id' => $this->employee->id,
        'movement_type' => 'official',
        'from_datetime' => '2026-10-12 10:00:00',
        'to_datetime' => '2026-10-15 18:00:00',
        'destination' => 'Khulna Branch',
        'purpose' => 'Inspection',
        'is_multi_day' => true,
        'status' => 'active',
    ]);

    expect(Attendance::where('movement_id', $movement->id)->count())->toBe(4);

    // Completed early on Oct 13
    $returnTime = Carbon::parse('2026-10-13 17:00:00');
    $movement->update([
        'status' => 'completed',
        'actual_return_datetime' => $returnTime,
    ]);

    // Oct 12 and Oct 13 should remain linked; Oct 14 and Oct 15 should be unlinked
    $linkedAttendances = Attendance::where('movement_id', $movement->id)
        ->get()
        ->map(fn ($a) => Carbon::parse($a->date)->format('Y-m-d'))
        ->toArray();
    expect($linkedAttendances)->toContain('2026-10-12');
    expect($linkedAttendances)->toContain('2026-10-13');
    expect($linkedAttendances)->not->toContain('2026-10-14');
    expect($linkedAttendances)->not->toContain('2026-10-15');
});
