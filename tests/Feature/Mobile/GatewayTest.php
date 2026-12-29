<?php

use App\Models\Department;
use App\Models\Employee;
use App\Models\LeaveApplication;
use App\Models\LeaveType;
use App\Models\Movement;
use App\Models\MovementPenalty;
use App\Models\User;
use Database\Seeders\MobileDemoSeeder;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;

beforeEach(function () {
    Storage::fake('public');
    $this->seed(MobileDemoSeeder::class);
});

function demo(string $key): User
{
    $user = User::query()->where('username', 'demo_'.$key)->firstOrFail();
    app('auth')->forgetGuards();
    Sanctum::actingAs($user, ['mobile']);

    return $user;
}

function staffLeave(string $employeeKey = 'staff', int $days = 2): LeaveApplication
{
    $user = User::query()->where('username', 'demo_'.$employeeKey)->firstOrFail();
    $start = now()->addDays(10);

    return LeaveApplication::query()->create([
        'employee_id' => $user->employee_id,
        'leave_type_id' => LeaveType::query()->where('name', 'Casual Leave')->value('id'),
        'start_date' => $start->toDateString(),
        'end_date' => $start->copy()->addDays($days - 1)->toDateString(),
        'days' => $days,
        'reason' => 'Family work',
        'status' => 'pending',
        'applied_at' => now(),
    ]);
}

it('rejects guests', function () {
    $this->getJson('/api/v1/app/departments')->assertStatus(401)->assertJsonPath('error.code', 'unauthenticated');
});

it('returns a web page as props without the shared shell', function () {
    demo('admin');

    $this->getJson('/api/v1/app/departments')
        ->assertOk()
        ->assertJsonPath('type', 'page')
        ->assertJsonPath('component', 'department/index')
        ->assertJsonMissingPath('props.auth')
        ->assertJsonMissingPath('props.csrf_token');
});

it('enforces the web permission', function () {
    demo('staff');

    $this->getJson('/api/v1/app/departments')
        ->assertStatus(403)
        ->assertJsonPath('error.code', 'forbidden')
        ->assertJsonPath('error.details.permission', 'departments.view');
});

it('runs a web write and reports the message', function () {
    demo('admin');

    $this->postJson('/api/v1/app/departments', ['name' => 'Gateway Department'])
        ->assertOk()
        ->assertJsonPath('ok', true);

    expect(Department::query()->where('name', 'Gateway Department')->exists())->toBeTrue();
});

it('returns web validation errors by field', function () {
    demo('admin');

    $this->postJson('/api/v1/app/departments', [])
        ->assertStatus(422)
        ->assertJsonPath('error.code', 'validation_error')
        ->assertJsonStructure(['error' => ['details' => ['errors' => ['name']]]]);
});

it('does not leak a flash message into the next request', function () {
    demo('admin');
    $this->postJson('/api/v1/app/departments', ['name' => 'Flash Department'])->assertOk();

    $this->getJson('/api/v1/app/departments')->assertOk()->assertJsonMissingPath('props.flash');
});

it('replays an idempotent write once', function () {
    demo('admin');
    $headers = ['Idempotency-Key' => (string) Str::uuid()];
    $this->postJson('/api/v1/app/departments', ['name' => 'Once Department'], $headers)->assertOk();
    $this->postJson('/api/v1/app/departments', ['name' => 'Once Department'], $headers)->assertOk()->assertHeader('Idempotent-Replayed', 'true');

    expect(Department::query()->where('name', 'Once Department')->count())->toBe(1);
});

it('keeps reports, commands and login out of the app', function (string $path) {
    demo('admin');
    $this->getJson('/api/v1/app/'.$path)->assertStatus(404);
})->with(['reports', 'payroll/reports', 'attendance/sheet-report', 'admin/artisan-commands', 'login', 'zkteco', 'api/user', 'admin/roles/fix-permissions', '%61dmin/artisan-commands', './reports', 'x/../reports']);

it('lets only the tier approver decide a leave', function () {
    $leave = staffLeave(days: 2);

    demo('rm');
    $this->postJson("/api/v1/app/leave/applications/{$leave->id}/approve")->assertStatus(422);
    expect($leave->fresh()->status)->toBe('pending');

    demo('bm');
    $this->postJson("/api/v1/app/leave/applications/{$leave->id}/approve")->assertOk();
    expect($leave->fresh()->status)->toBe('approved');
});

it('applies the same leave tier rule on the older endpoint', function () {
    $leave = staffLeave(days: 2);

    demo('rm');
    $this->postJson("/api/v1/leave/applications/{$leave->id}/approve")->assertStatus(403);
    expect($leave->fresh()->status)->toBe('pending');

    demo('bm');
    $this->postJson("/api/v1/leave/applications/{$leave->id}/approve")->assertOk()->assertJsonPath('application.status', 'approved');
});

it('cancels an own pending leave', function () {
    $leave = staffLeave();
    demo('staff');

    $this->postJson("/api/v1/leave/applications/{$leave->id}/cancel")->assertOk();
    expect($leave->fresh()->status)->toBe('cancelled');
});

it('blocks visitors from writing', function () {
    demo('visitor');
    $this->postJson('/api/v1/app/departments', ['name' => 'Visitor Department'])->assertStatus(403);
});

it('hides employees outside the scope', function () {
    $south = User::query()->where('username', 'demo_south_staff')->value('employee_id');
    $north = User::query()->where('username', 'demo_staff')->value('employee_id');

    demo('bm');
    $this->getJson("/api/v1/employees/{$south}")->assertStatus(403);
    $this->getJson("/api/v1/employees/{$north}")->assertOk();
});

it('hides movements outside the scope', function () {
    $south = User::query()->where('username', 'demo_south_staff')->value('employee_id');
    $movement = Movement::query()->create(['employee_id' => $south, 'movement_type' => 'official', 'from_datetime' => now(), 'to_datetime' => now()->addHour(), 'purpose' => 'Visit', 'destination' => 'Field', 'status' => 'active']);

    demo('bm');
    $this->getJson("/api/v1/movements/{$movement->id}")->assertStatus(403);
});

it('writes the log book when a movement is completed with meters', function () {
    $user = demo('staff');
    $movement = Movement::query()->create(['employee_id' => $user->employee_id, 'movement_type' => 'official', 'from_datetime' => now()->subHour(), 'to_datetime' => now()->addHour(), 'purpose' => 'Visit', 'destination' => 'Field', 'status' => 'active']);

    $this->postJson("/api/v1/app/movements/{$movement->id}/complete", ['work_result' => 'Visited members', 'start_meter_reading' => 100, 'end_meter_reading' => 112])->assertOk();

    expect($movement->fresh()->status)->toBe('completed');
    $this->assertDatabaseHas('movement_log_books', ['movement_id' => $movement->id, 'distance_km' => 12]);
});

it('locks the app for a rejected penalty in bootstrap and in requests', function () {
    $user = demo('staff');
    MovementPenalty::query()->create(['employee_id' => $user->employee_id, 'user_id' => $user->id, 'overdue_days' => 1, 'fine_per_day' => 50, 'total_fine' => 50, 'status' => 'rejected']);

    $this->getJson('/api/v1/bootstrap')->assertOk()
        ->assertJsonPath('bootstrap.locks.movement_fine.locked', true)
        ->assertJsonPath('bootstrap.locks.movement_fine.amount', '50.00');
    $this->getJson('/api/v1/app/my-notices')->assertStatus(423)->assertJsonPath('error.code', 'movement_fine_locked');
});

it('asks for the absent day after an absent fine is approved', function () {
    $user = demo('staff');
    MovementPenalty::query()->create(['employee_id' => $user->employee_id, 'user_id' => $user->id, 'penalty_type' => MovementPenalty::TYPE_ATTENDANCE_ABSENT, 'absent_date' => now()->subDay()->toDateString(), 'overdue_days' => 1, 'fine_per_day' => 50, 'total_fine' => 50, 'status' => 'approved', 'resolution_status' => 'pending']);

    $this->getJson('/api/v1/bootstrap')->assertOk()->assertJsonPath('bootstrap.locks.absent_resolution.locked', true);
    $this->getJson('/api/v1/app/my-notices')->assertStatus(423)->assertJsonPath('error.code', 'absent_resolution_required');
});

it('streams a file from a web download', function () {
    demo('staff');
    $id = \Illuminate\Support\Facades\DB::table('documents')->where('title', 'Demo Leave Policy')->value('id');

    $response = $this->get("/api/v1/app/documents/{$id}/download", ['Accept' => 'application/json']);
    $response->assertOk();
    expect($response->streamedContent())->toContain('Demo leave policy');
});

it('opens every module index for a super admin', function (string $path) {
    demo('admin');
    $this->getJson('/api/v1/app/'.$path)->assertOk()->assertJsonPath('type', 'page');
})->with([
    'sections', 'employees', 'attendance/devices/biometric-ids', 'branches', 'zones', 'regional-offices', 'departments', 'designations', 'employee-types', 'programs', 'projects',
    'attendance', 'attendance/monthly', 'attendance/daily-branch-summary', 'attendance/devices', 'attendance/settings', 'leave/applications', 'leave/balances', 'leave/types',
    'leave/settings', 'movements', 'movement-log-books', 'movement-log-book-payments', 'movement-penalties', 'transfers', 'promotions', 'demotions', 'redesignations',
    'confirmations', 'separations', 'salary-increments', 'promotion-evaluations', 'confirmation-evaluations', 'probation-increment-evaluations', 'trainee-evaluations',
    'resignation-applications', 'final-clearances', 'holidays', 'disciplinary-actions', 'employee-loans', 'loan-applications', 'loan-approval', 'loan-disburse',
    'loan-collection', 'loan-policies', 'loan-committees', 'loan-transfer', 'loan-migration', 'loan-rollback', 'payscales', 'salary-grades', 'salary-steps', 'salary-heads',
    'salary-structures', 'salary-process', 'salary-post', 'salary-rollback', 'salary-withheld', 'salary-arrear', 'salary-head-modifications', 'fixed-salary', 'probation-salary',
    'bonus-types', 'bonus-configurations', 'bonus-calculation', 'bonus-post', 'branch-payroll-banks', 'provident-fund', 'gratuity', 'security-fund', 'final-payments',
    'fixed-assets', 'fixed-asset/purchases', 'fixed-asset/stock/category-wise', 'asset-assignments', 'asset-maintenances', 'asset-transfers', 'asset-disposals', 'asset-depreciation',
    'asset-categories', 'inventory/products', 'inventory/stock-in', 'inventory/disburse', 'inventory/operations', 'sections/documents', 'admin/users', 'admin/roles', 'admin/sessions',
    'admin/activity-logs', 'admin/notices', 'organization-structure', 'organization-chart', 'office-map',
]);

it('lists an approval only for the person who may decide it', function () {
    $leave = staffLeave(days: 2);

    demo('bm');
    $this->getJson('/api/v1/approvals')->assertOk()->assertJsonPath('data.0.module', 'leave')->assertJsonPath('data.0.path', "leave/applications/{$leave->id}");
    foreach (['rm', 'south_bm', 'staff'] as $key) {
        demo($key);
        $this->getJson('/api/v1/approvals')->assertOk()->assertJsonPath('total', 0);
    }
});

it('builds the approval inbox for every role', function (string $key) {
    demo($key);
    $this->getJson('/api/v1/approvals')->assertOk()->assertJsonStructure(['data', 'counts', 'total']);
})->with(['admin', 'ed', 'director', 'ad', 'hr', 'accounts', 'zm', 'rm', 'bm', 'dept_head', 'visitor']);

it('lists pending transfers for approvers', function () {
    $employee = Employee::query()->where('pin', '9110')->firstOrFail();
    $transfer = \App\Models\Transfer::query()->create(['employee_id' => $employee->id, 'from_branch_id' => $employee->current_branch_id, 'to_branch_id' => \App\Models\Branch::query()->where('branch_code', '9002')->value('id'), 'effective_date' => now()->addMonth()->toDateString(), 'transfer_order_no' => 'T-1', 'reason' => 'Need', 'status' => 'pending']);

    demo('hr');
    $this->getJson('/api/v1/approvals')->assertOk()->assertJsonFragment(['path' => "transfers/{$transfer->id}"]);
    $this->postJson("/api/v1/app/transfers/{$transfer->id}/approve")->assertOk();
    expect($transfer->fresh()->status)->toBe('approved');
});

it('keeps web session state between requests of one token', function () {
    $user = User::query()->where('username', 'demo_admin')->firstOrFail();
    $token = $user->createToken('phone', ['mobile'])->plainTextToken;
    $this->withToken($token)->getJson('/api/v1/app/departments?per_page=100')->assertOk();
    $this->withToken($token)->getJson('/api/v1/app/departments')->assertOk();
});

it('applies the employee attendance setting when a movement starts and closes in the app', function (bool $enabled) {
    $this->travelTo(now()->startOfWeek()->addWeek()->setTime(10, 0));
    $user = demo('staff');
    Employee::query()->whereKey($user->employee_id)->update(['movement_attendance_override' => $enabled]);

    $id = $this->postJson('/api/v1/movements', [
        'from_datetime' => now()->format('Y-m-d H:i'), 'to_datetime' => now()->setTime(17, 0)->format('Y-m-d H:i'),
        'movement_type' => 'official', 'purpose' => 'Visit', 'destination' => 'Office',
    ])->assertSuccessful()->json('movement.id');
    $this->travelTo(now()->setTime(16, 0));
    $this->postJson("/api/v1/movements/{$id}/complete", ['work_result' => 'Visit completed'])->assertOk();

    $attendance = \App\Models\Attendance::query()->where('employee_id', $user->employee_id)->get();
    expect($attendance)->toHaveCount((int) $enabled);
    if ($enabled) {
        expect($attendance->first()->check_out->format('H:i'))->toBe('16:00');
    }
})->with([true, false]);

it('filters and searches salary head changes', function () {
    demo('admin');
    $this->getJson('/api/v1/app/salary-head-modifications?branch_id=1')->assertOk();
    $this->getJson('/api/v1/app/salary-head-modifications?search=demo')->assertOk();
});

it('returns the summary its callers read from batch disposal and depreciation rollback', function () {
    $reason = \App\Models\AssetDisposalReason::query()->where('is_active', true)->first()
        ?? \App\Models\AssetDisposalReason::query()->create(['name' => 'Broken', 'is_active' => true]);

    expect(app(\App\Services\AssetDisposalService::class)->disposeBatch([], ['asset_disposal_reason_id' => $reason->id], null))
        ->toHaveKeys(['disposed', 'skipped', 'errors', 'batch_reference']);
    expect(app(\App\Services\FixedAssetDepreciationService::class)->rollbackForPeriod(2026, 1, null, null))
        ->toHaveKeys(['rolled_back', 'errors']);
});

it('lists employees for the asset custodian picker', function () {
    $request = \Illuminate\Http\Request::create('/');
    $request->setUserResolver(fn () => demo('admin'));
    $controller = app(\App\Http\Controllers\FixedAsset\AssetCustodianController::class);
    $method = collect((new ReflectionClass($controller))->getMethods())->first(fn ($m) => str_contains(strtolower($m->getName()), 'employee') && $m->isPublic());

    expect($method)->not->toBeNull()
        ->and($method->invoke($controller, $request)->getData(true)['employees'])->not->toBeEmpty();
});

it('opens an employee only when the list also shows them', function (string $key) {
    $user = demo($key);
    $visible = Employee::query();
    \App\Services\OrganogramAccessService::constrainVisibleEmployees($visible, $user);
    $ids = $visible->pluck('id')->push($user->employee_id);

    foreach (Employee::query()->pluck('id') as $id) {
        $status = $this->getJson("/api/v1/app/employees/{$id}")->status();
        expect($status)->toBe($ids->contains($id) ? 200 : 403, "{$key} employee {$id}");
    }
})->with(['bm', 'south_bm', 'rm', 'zm', 'hr', 'ed', 'visitor']);

it('keeps the records of another branch closed', function () {
    $south = User::query()->where('username', 'demo_south_staff')->value('employee_id');
    $movement = Movement::query()->create(['employee_id' => $south, 'movement_type' => 'official', 'from_datetime' => now(), 'to_datetime' => now()->addHour(), 'purpose' => 'Visit', 'destination' => 'Field', 'status' => 'active']);

    demo('bm');
    foreach (["employees/{$south}/edit", "employees/{$south}/leaves", "employees/{$south}/movements", "employees/{$south}/documents", "movements/{$movement->id}", "movements/{$movement->id}/details"] as $path) {
        $this->getJson('/api/v1/app/'.$path)->assertStatus(403);
    }
});

it('needs the matching permission to change employees', function (string $key) {
    $north = User::query()->where('username', 'demo_staff')->value('employee_id');
    demo($key);
    $this->getJson('/api/v1/app/employees/create')->assertStatus(403);
    $this->getJson("/api/v1/app/employees/{$north}/edit")->assertStatus(403);
    $this->putJson("/api/v1/app/employees/{$north}", ['name_en' => 'Changed'])->assertStatus(403);
    $this->deleteJson("/api/v1/app/employees/{$north}")->assertStatus(403);
    expect(Employee::query()->find($north)->name_en)->toBe('Demo Field Officer');
})->with(['bm', 'visitor']);

it('still lets HR create and edit employees', function () {
    $north = User::query()->where('username', 'demo_staff')->value('employee_id');
    demo('hr');
    $this->getJson('/api/v1/app/employees/create')->assertOk();
    $this->getJson("/api/v1/app/employees/{$north}/edit")->assertOk();
});

it('protects resignation applications', function () {
    $id = fn (string $key) => User::query()->where('username', 'demo_'.$key)->value('employee_id');
    $body = ['application_date' => now()->toDateString(), 'reason_category' => 'better_job'];

    demo('staff');
    $this->postJson('/api/v1/app/resignation-applications', [...$body, 'employee_id' => $id('south_staff')])->assertStatus(422);
    $this->postJson('/api/v1/app/resignation-applications', [...$body, 'employee_id' => $id('staff')])->assertOk();
    $application = \App\Models\ResignationApplication::query()->sole();

    foreach (['staff' => 200, 'bm' => 200, 'hr' => 200, 'ed' => 200, 'south_staff' => 403, 'south_bm' => 403] as $key => $status) {
        demo($key);
        $this->getJson("/api/v1/app/resignation-applications/{$application->id}")->assertStatus($status);
        $this->getJson('/api/v1/app/resignation-applications')->assertOk();
    }
    demo('hr');
    $this->getJson('/api/v1/app/resignation-applications/create')->assertOk();
});

it('opens a holiday tied to branches and the employee PDFs', function () {
    demo('admin');
    $holiday = \App\Models\Holiday::query()->firstOrFail();
    $holiday->forceFill(['applicable_branches' => [\App\Models\Branch::query()->value('id')]])->save();
    $this->getJson("/api/v1/app/holidays/{$holiday->id}/edit")->assertOk();

    $north = User::query()->where('username', 'demo_staff')->value('employee_id');
    foreach (['leaves', 'movements'] as $kind) {
        $this->get("/api/v1/app/employees/{$north}/{$kind}/download", ['Accept' => 'application/json', 'X-Gateway-File' => '1'])
            ->assertOk()->assertHeader('content-type', 'application/pdf');
    }
});

it('names who a pending leave is waiting for, only to people who may see it', function () {
    $leave = staffLeave(days: 2);
    $url = "/api/v1/approvals/holders?type=leave/applications&ids={$leave->id}";

    demo('staff');
    expect(json_encode($this->getJson($url)->assertOk()->json("data.{$leave->id}")))->toContain('Demo Branch Manager');
    demo('south_staff');
    $this->getJson($url)->assertOk()->assertJsonMissingPath("data.{$leave->id}");
});

it('follows a resignation from holder to holder', function () {
    $user = demo('staff');
    $this->postJson('/api/v1/app/resignation-applications', ['employee_id' => $user->employee_id, 'application_date' => now()->toDateString(), 'reason_category' => 'better_job'])->assertOk();
    $row = \App\Models\ResignationApplication::query()->sole();
    $expected = ['submitted_to_supervisor' => 'Demo Branch Manager, Branch Manager', 'submitted_to_rm' => 'Demo Regional, Regional Manager', 'submitted_to_zm' => 'Demo Zonal, Zonal Manager', 'submitted_to_hr' => 'Demo HR Admin, Senior Officer (HR)', 'submitted_to_ed' => 'Demo Executive, Executive Director'];

    foreach ($expected as $status => $name) {
        $row->forceFill(['status' => $status])->save();
        $this->getJson("/api/v1/approvals/holders?type=resignation-applications&ids={$row->id}")->assertOk()->assertJsonPath("data.{$row->id}.names.0", $name);
    }
    $row->forceFill(['status' => 'approved'])->save();
    $this->getJson("/api/v1/approvals/holders?type=resignation-applications&ids={$row->id}")->assertOk()->assertJsonMissingPath("data.{$row->id}");
});

it('shows the applicant position in the approval inbox', function () {
    staffLeave(days: 2);
    demo('bm');
    $this->getJson('/api/v1/approvals')->assertOk()->assertJsonPath('data.0.position', 'Field Officer · Demo North Branch');
});

function titled(string $key, string $designation): User
{
    $user = User::query()->where('username', 'demo_'.$key)->firstOrFail();
    $id = \App\Models\Designation::query()->firstOrCreate(['name' => $designation], ['department_id' => $user->employee->department_id])->id;
    $user->employee->forceFill(['designation_id' => $id])->save();

    return demo($key);
}

function appraisalIn(string $employeeKey, string $model = \App\Models\PromotionEvaluation::class): \Illuminate\Database\Eloquent\Model
{
    $employee = User::query()->where('username', 'demo_'.$employeeKey)->firstOrFail()->employee->load('branch.regionalOffice');
    $row = (new $model)->forceFill([
        'employee_id' => $employee->id,
        'initiator_id' => User::query()->where('username', 'demo_admin')->value('id'),
        'branch_id' => $employee->current_branch_id,
        'regional_office_id' => $employee->branch->regional_office_id,
        'zone_id' => $employee->branch->regionalOffice?->zone_id,
        'form_type' => 'officer_abm',
        'status' => 'submitted_to_hr',
    ]);
    $row->saveQuietly();

    return $row;
}

const APPRAISALS = ['promotion-evaluations', 'confirmation-evaluations', 'probation-increment-evaluations', 'trainee-evaluations'];

it('keeps appraisals away from staff whose title only contains manager', function (string $title) {
    appraisalIn('south_staff');
    titled('staff', $title);

    $granted = $this->getJson('/api/v1/bootstrap')->assertOk()->json('bootstrap.permissions');
    foreach (APPRAISALS as $path) {
        expect($granted)->not->toContain($path.'.view');
        $this->getJson("/api/v1/app/{$path}")->assertForbidden();
    }
})->with(['Asst. Manager (IT)', 'Manager Audit', 'Senior Manager (Accounts)']);

it('shows a line manager only the appraisals of their own office', function (string $key) {
    $north = appraisalIn('staff');
    $south = appraisalIn('south_staff');
    $key === 'staff' ? titled('staff', 'Branch Manager') : demo($key);

    $ids = collect($this->getJson('/api/v1/app/promotion-evaluations')->assertOk()->json('props.evaluations.data'))->pluck('id');
    expect($ids->all())->toBe([$north->id]);
    $this->getJson("/api/v1/app/promotion-evaluations/{$north->id}")->assertOk();
    $this->getJson("/api/v1/app/promotion-evaluations/{$south->id}")->assertForbidden();
    $this->getJson("/api/v1/app/promotion-evaluations/{$south->id}/print")->assertForbidden();
})->with(['bm', 'staff']);

it('still shows every appraisal to the reviewers at Head Office', function (string $key) {
    $rows = [appraisalIn('staff'), appraisalIn('south_staff')];
    demo($key);
    foreach ($rows as $row) {
        $this->getJson("/api/v1/app/promotion-evaluations/{$row->id}")->assertOk();
    }
})->with(['admin', 'hr', 'ed', 'director', 'ad']);
