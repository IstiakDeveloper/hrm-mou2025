<?php

use App\Http\Middleware\EnsureMovementFinePaid;
use App\Models\Branch;
use App\Models\Department;
use App\Models\Employee;
use App\Models\LeaveApplication;
use App\Models\LeaveBalance;
use App\Models\LeaveType;
use App\Models\Project;
use App\Models\Role;
use App\Models\User;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Inertia\Testing\AssertableInertia as Assert;

beforeEach(function () {
    // Isolate the report from unrelated MySQL-only migrations in the full test schema.
    config(['database.connections.leave_report_test' => ['driver' => 'sqlite', 'database' => ':memory:', 'prefix' => '']]);
    DB::setDefaultConnection('leave_report_test');
    $this->withoutMiddleware(EnsureMovementFinePaid::class);

    Schema::create('roles', function (Blueprint $table) {
        $table->id();
        $table->string('name');
        $table->json('permissions');
        $table->timestamps();
    });
    Schema::create('users', function (Blueprint $table) {
        $table->id();
        foreach (['name', 'username', 'email', 'password', 'account_type', 'remember_token'] as $column) {
            $table->string($column)->nullable();
        }
        $table->timestamp('email_verified_at')->nullable();
        foreach (['role_id', 'employee_id', 'branch_id'] as $column) {
            $table->unsignedBigInteger($column)->nullable();
        }
        $table->timestamps();
    });
    Schema::create('employees', function (Blueprint $table) {
        $table->id();
        foreach (['employee_id', 'pin', 'name_en', 'name_bn', 'status'] as $column) {
            $table->string($column)->nullable();
        }
        foreach (['current_branch_id', 'department_id', 'project_id', 'designation_id'] as $column) {
            $table->unsignedBigInteger($column)->nullable();
        }
        $table->date('joining_date')->nullable();
        $table->timestamps();
    });
    Schema::create('branches', function (Blueprint $table) {
        $table->id();
        $table->string('name');
        $table->string('branch_code');
        $table->softDeletes();
        $table->timestamps();
    });
    foreach (['departments', 'projects', 'designations'] as $name) {
        Schema::create($name, function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->string('code')->nullable();
            $table->timestamps();
        });
    }

    foreach ([
        '2025_03_04_035940_role_user.php',
        '2025_03_04_040556_create_leave_types_table.php',
        '2025_03_04_040631_create_leave_balances_table.php',
        '2025_03_04_040657_create_leave_applications_table.php',
        '2026_04_19_140000_create_push_subscriptions_table.php',
    ] as $migration) {
        (require database_path('migrations/'.$migration))->up();
    }
});

function leaveReportEmployee(array $attributes): Employee
{
    return Employee::withoutEvents(fn () => Employee::query()->create($attributes + [
        'status' => 'active', 'joining_date' => '2023-01-01',
    ]));
}

function leaveReportApplication(Employee $employee, LeaveType $type, string $start, string $end, int $days, string $status = 'approved'): LeaveApplication
{
    return LeaveApplication::query()->create([
        'employee_id' => $employee->id, 'leave_type_id' => $type->id, 'start_date' => $start,
        'end_date' => $end, 'days' => $days, 'status' => $status,
    ]);
}

function leaveReportUser(array $permissions, array $attributes = []): User
{
    $role = Role::query()->create(['name' => 'Leave report test role', 'permissions' => $permissions]);

    return User::factory()->create($attributes + ['role_id' => $role->id]);
}

test('summary and ledger reconcile across the selected days and the usage filter', function () {
    $branch = Branch::query()->create(['name' => 'North Branch', 'branch_code' => 'LEAVE-N']);
    $department = Department::query()->create(['name' => 'Leave Report Department']);
    $project = Project::query()->create(['name' => 'Leave Report Project', 'code' => 'LEAVE-P']);
    $posting = ['current_branch_id' => $branch->id, 'department_id' => $department->id, 'project_id' => $project->id];
    $employee = leaveReportEmployee(['employee_id' => '0007', 'name_en' => 'Employee A'] + $posting);
    $zero = leaveReportEmployee(['employee_id' => '0008', 'name_en' => 'Employee B'] + $posting);
    $former = leaveReportEmployee(['employee_id' => '0009', 'name_en' => 'Employee C', 'status' => 'inactive'] + $posting);
    $other = leaveReportEmployee(['employee_id' => '0010', 'name_en' => 'Different Posting', 'current_branch_id' => $branch->id]);
    $paid = LeaveType::query()->create(['name' => 'Report Paid Leave', 'days_allowed' => 20, 'is_paid' => true]);
    $unpaid = LeaveType::query()->create(['name' => 'Report Unpaid Leave', 'days_allowed' => 0, 'is_paid' => false]);
    $crossYear = leaveReportApplication($employee, $paid, '2025-12-29', '2025-12-29', 5);
    leaveReportApplication($employee, $unpaid, '2026-01-03', '2026-01-03', 1);
    leaveReportApplication($employee, $paid, '2026-01-04', '2026-01-04', 1, 'pending');
    leaveReportApplication($zero, $paid, '2026-01-04', '2026-01-04', 1, 'pending');
    leaveReportApplication($zero, $paid, '2026-01-06', '2026-01-06', 1);
    leaveReportApplication($former, $paid, '2026-01-05', '2026-01-08', 1);
    leaveReportApplication($other, $paid, '2025-12-31', '2025-12-31', 1);
    foreach ([[$employee, 2025, 12], [$employee, 2026, 7], [$zero, 2026, 0]] as [$person, $year, $remaining]) {
        LeaveBalance::query()->create([
            'employee_id' => $person->id, 'leave_type_id' => $paid->id, 'year' => $year,
            'allocated_days' => 20, 'used_days' => 20 - $remaining, 'remaining_days' => $remaining,
        ]);
    }

    $this->actingAs(leaveReportUser(['reports.view', 'reports.export', 'leave-applications.edit']));
    $filters = ['start_date' => '2025-12-31', 'end_date' => '2026-01-05', 'branch_id' => $branch->id, 'department_id' => $department->id, 'project_id' => $project->id];
    $this->get(route('leave.applications.report', $filters))->assertOk()->assertInertia(fn (Assert $page) => $page
        ->component('leave/applications/report')
        ->where('metadata.period', '31/12/2025 – 05/01/2026')
        ->where('filterOptions.branches.0.branch_code', 'LEAVE-N')->where('metadata.filterLabels.Branch', 'North Branch (LEAVE-N)')
        ->where('filters.leave_usage', 'all')
        ->where('rows.total', 3)->where('rows.data.0.approved', 4)->where('rows.data.0.available', 7)
        ->where('rows.data.1.approved', 0)->where('rows.data.1.available', 0)
        ->where('rows.data.2.approved', 1)->where('rows.data.2.available', null)
        ->where('branches.branch-'.$branch->id.'.totals.approved', 5)
        ->where('totals.paid', 4)->where('totals.unpaid', 1)->where('totals.available', 7));

    $ledgerFilters = $filters + ['ledger_employee_id' => $employee->id];
    $this->getJson(route('leave.applications.report.ledger', $ledgerFilters))->assertOk()
        ->assertJsonCount(4, 'dates')->assertJsonPath('dates.0.date', '2025-12-31')->assertJsonPath('dates.0.application_id', $crossYear->id)
        ->assertJsonPath('dates.1.date', '2026-01-01')->assertJsonPath('dates.2.date', '2026-01-02')->assertJsonPath('dates.3.date', '2026-01-03')
        ->assertJsonPath('totals.approved', 4)->assertJsonPath('totals.available', 7)->assertJsonMissingPath('balances');

    $usedFilters = $filters + ['leave_usage' => 'used'];
    $this->get(route('leave.applications.report', $usedFilters))->assertOk()->assertInertia(fn (Assert $page) => $page
        ->where('filters.leave_usage', 'used')->where('rows.total', 2)->where('rows.data.1.id', $former->id)->where('totals.approved', 5));
    $this->get(route('leave.applications.report', $usedFilters + ['leave_type_id' => $unpaid->id]))->assertOk()->assertInertia(fn (Assert $page) => $page
        ->where('rows.total', 1)->where('rows.data.0.approved', 1)->where('rows.data.0.available', null));
    $this->getJson(route('leave.applications.report.ledger', $usedFilters + ['ledger_employee_id' => $zero->id]))->assertNotFound();

    $this->get(route('leave.applications.report.print', $filters))->assertOk()->assertSee('Grand Total')->assertSee('Employee C')->assertDontSee('Different Posting');
    $this->get(route('leave.applications.report.print', $usedFilters))->assertOk()->assertSee('Took approved leave')->assertDontSee('Employee B');
    $this->get(route('leave.applications.report.print', $ledgerFilters))->assertOk()
        ->assertSeeInOrder(['31/12/2025 – 05/01/2026', 'Approved Leave Dates', '31/12/2025', '03/01/2026', 'Total Approved Days'])
        ->assertDontSee('Allocated Days');
    $ledgerPdf = $this->get(route('leave.applications.report.pdf', $ledgerFilters + ['leave_usage' => 'used']))->assertOk();
    expect(preg_match_all('/\/Type \/Page\b/', $ledgerPdf->getContent()))->toBe(1);
    $this->getJson(route('leave.applications.report.ledger', array_replace($ledgerFilters, ['end_date' => '2025-12-30'])))->assertUnprocessable();
});

test('print and downloads include employees beyond the preview page', function () {
    $employee = leaveReportEmployee(['employee_id' => '00042', 'name_bn' => 'বাংলা কর্মী']);
    $paid = LeaveType::query()->create(['name' => 'Report Paid Leave', 'days_allowed' => 10, 'is_paid' => true]);
    leaveReportApplication($employee, $paid, '2025-06-14', '2025-06-14', 1);
    for ($i = 1; $i <= 26; $i++) {
        leaveReportEmployee(['employee_id' => 'EMP-'.$i, 'name_en' => sprintf('Report Employee %02d', $i)]);
    }
    $this->actingAs(leaveReportUser(['reports.view', 'reports.export', 'leave-applications.edit']));
    $filters = ['start_date' => '2025-06-01', 'end_date' => '2025-06-30'];

    $this->get(route('leave.applications.report', $filters))->assertOk()->assertInertia(fn (Assert $page) => $page
        ->where('rows.total', 27)->has('rows.data', 25)->where('totals.approved', 1));
    $this->get(route('leave.applications.report.print', $filters))->assertOk()->assertSee('Report Employee 26');
    $pdf = $this->get(route('leave.applications.report.pdf', $filters))->assertOk()->assertHeader('Content-Type', 'application/pdf');
    expect($pdf->getContent())->toStartWith('%PDF-');

    $xlsx = tempnam(sys_get_temp_dir(), 'leave-report-');
    try {
        foreach (['all', 'used'] as $usage) {
            $excel = $this->get(route('leave.applications.report.excel', $filters + ['leave_usage' => $usage]))->assertOk()
                ->assertHeader('Content-Type', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
            file_put_contents($xlsx, $excel->getContent());
            $zip = new ZipArchive;
            expect($zip->open($xlsx))->toBeTrue();
            $strings = $zip->getFromName('xl/sharedStrings.xml');
            expect($zip->getFromName('xl/workbook.xml'))->toContain('Summary', 'Leave Ledger');
            expect($strings)->toContain('00042', 'বাংলা কর্মী');
            expect(str_contains($strings, 'Report Employee 26'))->toBe($usage === 'all');
            expect($strings)->toContain('01/06/2025 – 30/06/2025');
            expect($zip->getFromName('xl/styles.xml'))->toContain('formatCode="dd/mm/yyyy"');
            $ledgerSheet = $zip->getFromName('xl/worksheets/sheet2.xml');
            expect($ledgerSheet)->toMatch('/<c r="D7" s="\d+"><v>45822<\/v><\/c>/')->toContain('<c r="G7"><v>1</v></c>');
            $zip->close();
        }
    } finally {
        unlink($xlsx);
    }
});

test('branch scope applies to lookup, preview, ledger and export URLs', function () {
    $allowedBranch = Branch::query()->create(['name' => 'Visible Branch', 'branch_code' => 'LEAVE-V']);
    $otherBranch = Branch::query()->create(['name' => 'Restricted Branch', 'branch_code' => 'LEAVE-R']);
    $visible = leaveReportEmployee(['name_en' => 'Visible Employee', 'current_branch_id' => $allowedBranch->id]);
    $restricted = leaveReportEmployee(['name_en' => 'Restricted Employee', 'current_branch_id' => $otherBranch->id]);
    $this->actingAs(leaveReportUser(['reports.view'], ['account_type' => 'branch', 'branch_id' => $allowedBranch->id]));
    $filters = ['start_date' => '2026-01-01', 'end_date' => '2026-01-31'];

    $this->get(route('leave.applications.report', $filters))->assertOk()->assertInertia(fn (Assert $page) => $page
        ->has('filterOptions.branches', 1)->has('rows.data', 1)->where('rows.data.0.id', $visible->id)->where('urls.pdf', null));
    $this->getJson(route('leave.applications.report.employees', ['search' => 'Restricted']))->assertOk()->assertExactJson([]);
    $this->getJson(route('leave.applications.report.ledger', $filters + ['ledger_employee_id' => $restricted->id]))->assertNotFound();
    $this->get(route('leave.applications.report.print', $filters + ['ledger_employee_id' => $restricted->id]))->assertNotFound();
    $this->get(route('leave.applications.report.excel', $filters))->assertRedirectContains('/error/403');
});
