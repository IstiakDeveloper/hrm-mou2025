<?php

namespace Tests\Unit;

use App\Models\Branch;
use App\Models\Department;
use App\Models\Designation;
use App\Models\Employee;
use App\Models\MovementLogBook;
use App\Models\MovementLogBookPayment;
use App\Models\Role;
use App\Models\User;
use App\Services\LogBookPaymentWorkflowService;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;
use Tests\TestCase;

class LogBookPaymentHeadOfficeDepartmentHeadTest extends TestCase
{
    protected function setUp(): void
    {
        parent::setUp();

        Schema::dropAllTables();

        Schema::create('activity_log', function (Blueprint $table) {
            $table->id();
            $table->string('log_name')->nullable();
            $table->text('description');
            $table->nullableMorphs('subject', 'subject');
            $table->string('event')->nullable();
            $table->nullableMorphs('causer', 'causer');
            $table->json('properties')->nullable();
            $table->uuid('batch_uuid')->nullable();
            $table->timestamps();
        });

        Schema::create('roles', function (Blueprint $table) {
            $table->id();
            $table->string('name')->unique();
            $table->string('description')->nullable();
            $table->json('permissions')->nullable();
            $table->json('blocked_sections')->nullable();
            $table->boolean('block_payroll_module')->default(false);
            $table->timestamps();
        });

        Schema::create('users', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->string('username')->nullable()->unique();
            $table->string('email')->unique();
            $table->string('password');
            $table->unsignedBigInteger('branch_id')->nullable();
            $table->unsignedBigInteger('employee_id')->nullable();
            $table->string('account_type', 20)->default('staff');
            $table->boolean('active_status')->default(true);
            $table->unsignedBigInteger('role_id')->nullable();
            $table->string('signature')->nullable();
            $table->rememberToken();
            $table->timestamps();
        });

        Schema::create('role_user', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('role_id');
            $table->unsignedBigInteger('user_id');
            $table->timestamps();
        });

        Schema::create('zones', function (Blueprint $table) {
            $table->id();
            $table->string('name')->nullable();
            $table->unsignedBigInteger('zone_manager_employee_id')->nullable();
            $table->softDeletes();
            $table->timestamps();
        });

        Schema::create('regional_offices', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('zone_id')->nullable();
            $table->string('name')->nullable();
            $table->unsignedBigInteger('regional_manager_employee_id')->nullable();
            $table->softDeletes();
            $table->timestamps();
        });

        Schema::create('branches', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('regional_office_id')->nullable();
            $table->string('name');
            $table->string('branch_code')->nullable();
            $table->boolean('is_head_office')->default(false);
            $table->unsignedBigInteger('branch_head_designation_id')->nullable();
            $table->unsignedBigInteger('head_employee_id')->nullable();
            $table->softDeletes();
            $table->timestamps();
        });

        Schema::create('departments', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->unsignedBigInteger('head_employee_id')->nullable();
            $table->string('status')->default('active');
            $table->timestamps();
        });

        Schema::create('designations', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->string('status')->default('active');
            $table->timestamps();
        });

        Schema::create('employees', function (Blueprint $table) {
            $table->id();
            $table->string('employee_id')->nullable();
            $table->string('pin')->nullable();
            $table->string('name_en');
            $table->unsignedBigInteger('current_branch_id')->nullable();
            $table->unsignedBigInteger('department_id')->nullable();
            $table->unsignedBigInteger('designation_id')->nullable();
            $table->string('status')->default('active');
            $table->string('signature')->nullable();
            $table->timestamps();
        });

        Schema::create('employee_assignment_histories', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('employee_id');
            $table->date('effective_from')->nullable();
            $table->unsignedBigInteger('branch_id')->nullable();
            $table->unsignedBigInteger('department_id')->nullable();
            $table->unsignedBigInteger('designation_id')->nullable();
            $table->unsignedBigInteger('program_id')->nullable();
            $table->unsignedBigInteger('project_id')->nullable();
            $table->unsignedBigInteger('employee_type_id')->nullable();
            $table->unsignedBigInteger('payscale_id')->nullable();
            $table->unsignedBigInteger('salary_grade_id')->nullable();
            $table->unsignedBigInteger('salary_step_id')->nullable();
            $table->decimal('basic_salary', 12, 2)->nullable();
            $table->decimal('fixed_salary', 12, 2)->nullable();
            $table->decimal('probation_salary', 12, 2)->nullable();
            $table->timestamp('custom_salary_assigned_at')->nullable();
            $table->string('status')->nullable();
            $table->string('source_type')->nullable();
            $table->unsignedBigInteger('source_id')->nullable();
            $table->unsignedBigInteger('created_by')->nullable();
            $table->text('notes')->nullable();
            $table->timestamps();
        });

        Schema::create('push_subscriptions', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('user_id');
            $table->string('endpoint')->nullable();
            $table->timestamps();
        });

        Schema::create('movement_penalties', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('user_id')->nullable();
            $table->unsignedBigInteger('employee_id')->nullable();
            $table->string('status')->default('paid');
            $table->timestamps();
        });

        Schema::create('movements', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('employee_id');
            $table->string('movement_type')->nullable();
            $table->timestamp('from_datetime')->nullable();
            $table->timestamp('to_datetime')->nullable();
            $table->string('destination')->nullable();
            $table->string('status')->default('active');
            $table->timestamps();
        });

        Schema::create('movement_log_books', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('employee_id');
            $table->unsignedBigInteger('movement_id')->nullable();
            $table->date('date');
            $table->string('start_time')->nullable();
            $table->decimal('distance_km', 10, 2)->default(0);
            $table->decimal('personal_km', 10, 2)->default(0);
            $table->decimal('official_km', 10, 2)->default(0);
            $table->string('payment_status')->default('unpaid');
            $table->unsignedBigInteger('log_book_payment_id')->nullable();
            $table->timestamps();
        });

        Schema::create('movement_log_book_payments', function (Blueprint $table) {
            $table->id();
            $table->string('voucher_no')->nullable();
            $table->unsignedBigInteger('employee_id');
            $table->unsignedInteger('period_year');
            $table->unsignedInteger('period_month');
            $table->decimal('total_official_km', 10, 2)->default(0);
            $table->decimal('km_limit', 10, 2)->nullable();
            $table->decimal('billed_official_km', 10, 2)->default(0);
            $table->decimal('rate_per_km', 10, 2)->default(5);
            $table->decimal('total_amount', 12, 2)->default(0);
            $table->unsignedInteger('entry_count')->default(0);
            $table->string('approval_scope')->default('branch');
            $table->string('submitter_tier')->default('staff');
            $table->boolean('needs_recommendation')->default(true);
            $table->string('status')->default('pending');
            $table->unsignedBigInteger('processed_by')->nullable();
            $table->timestamp('processed_at')->nullable();
            $table->unsignedBigInteger('recommended_by')->nullable();
            $table->timestamp('recommended_at')->nullable();
            $table->text('recommendation_remarks')->nullable();
            $table->unsignedBigInteger('approved_by')->nullable();
            $table->timestamp('approved_at')->nullable();
            $table->text('approval_remarks')->nullable();
            $table->timestamps();
        });
    }

    private function createHeadOfficeFixture(): array
    {
        $branch = Branch::create([
            'name' => 'Head Office',
            'is_head_office' => true,
        ]);

        $department = Department::create([
            'name' => 'MIS',
            'status' => 'active',
        ]);

        $deptHeadDesignation = Designation::create([
            'name' => 'Senior Manager',
            'status' => 'active',
        ]);

        $staffDesignation = Designation::create([
            'name' => 'Senior Officer',
            'status' => 'active',
        ]);

        $edDesignation = Designation::create([
            'name' => 'Executive Director',
            'status' => 'active',
        ]);

        $deptHeadEmployee = Employee::create([
            'employee_id' => 'EMP-HO-HEAD',
            'pin' => '1001',
            'name_en' => 'Dept Head User',
            'current_branch_id' => $branch->id,
            'department_id' => $department->id,
            'designation_id' => $deptHeadDesignation->id,
            'status' => 'active',
        ]);

        $department->update(['head_employee_id' => $deptHeadEmployee->id]);

        $staffEmployee = Employee::create([
            'employee_id' => 'EMP-HO-STAFF',
            'pin' => '1002',
            'name_en' => 'HO Staff User',
            'current_branch_id' => $branch->id,
            'department_id' => $department->id,
            'designation_id' => $staffDesignation->id,
            'status' => 'active',
        ]);

        $edEmployee = Employee::create([
            'employee_id' => 'EMP-HO-ED',
            'pin' => '1000',
            'name_en' => 'ED User',
            'current_branch_id' => $branch->id,
            'department_id' => $department->id,
            'designation_id' => $edDesignation->id,
            'status' => 'active',
        ]);

        $staffRole = Role::create([
            'name' => 'HO Staff',
            'permissions' => ['movements.view'],
        ]);

        $edRole = Role::create([
            'name' => 'Executive Director',
            'permissions' => ['movements.view', 'organogram.executive_director'],
        ]);

        $deptHeadUser = User::factory()->create([
            'employee_id' => $deptHeadEmployee->id,
            'role_id' => $staffRole->id,
            'active_status' => true,
            'signature' => 'signatures/head.png',
        ]);

        $staffUser = User::factory()->create([
            'employee_id' => $staffEmployee->id,
            'role_id' => $staffRole->id,
            'active_status' => true,
            'signature' => 'signatures/staff.png',
        ]);

        $edUser = User::factory()->create([
            'employee_id' => $edEmployee->id,
            'role_id' => $edRole->id,
            'active_status' => true,
            'signature' => 'signatures/ed.png',
        ]);

        return compact(
            'branch',
            'department',
            'deptHeadEmployee',
            'staffEmployee',
            'edEmployee',
            'deptHeadUser',
            'staffUser',
            'edUser'
        );
    }

    public function test_head_office_department_head_log_book_payment_goes_directly_to_executive_director(): void
    {
        $fx = $this->createHeadOfficeFixture();

        $entry = MovementLogBook::create([
            'employee_id' => $fx['deptHeadEmployee']->id,
            'date' => '2026-12-10',
            'distance_km' => 40,
            'personal_km' => 0,
            'official_km' => 40,
            'payment_status' => 'unpaid',
        ]);

        $this->withoutMiddleware(\App\Http\Middleware\HandleInertiaRequests::class);

        $response = $this->actingAs($fx['deptHeadUser'])
            ->post(route('movement-log-book-payments.process'), [
                'period_year' => 2026,
                'period_month' => 12,
            ]);

        $response->assertRedirect();
        $this->assertNull(session('error'), (string) session('error'));
        $response->assertSessionHasNoErrors();

        $payment = MovementLogBookPayment::where('employee_id', $fx['deptHeadEmployee']->id)->firstOrFail();

        $this->assertSame('head_office', $payment->approval_scope);
        $this->assertSame(LogBookPaymentWorkflowService::TIER_DEPARTMENT_HEAD, $payment->submitter_tier);
        $this->assertFalse($payment->needs_recommendation);
        $this->assertSame('pending', $payment->status);

        $workflow = app(LogBookPaymentWorkflowService::class);

        $this->assertFalse($workflow->userCanRecommend($fx['deptHeadUser'], $payment));
        $this->assertFalse($workflow->userCanRecommend($fx['edUser'], $payment));
        $this->assertTrue($workflow->userCanApprove($fx['edUser'], $payment));
        $this->assertSame('Awaiting Executive Director approval', $workflow->nextActionLabel($payment));

        $this->actingAs($fx['edUser'])
            ->post(route('movement-log-book-payments.approve', $payment), [
                'approval_remarks' => 'Approved directly by ED',
            ])
            ->assertRedirect();

        $payment->refresh();
        $entry->refresh();

        $this->assertSame('approved', $payment->status);
        $this->assertSame($fx['edUser']->id, $payment->approved_by);
        $this->assertNull($payment->recommended_by);
        $this->assertSame('paid', $entry->payment_status);
    }

    public function test_regular_head_office_staff_log_book_payment_still_requires_department_head_recommendation(): void
    {
        $fx = $this->createHeadOfficeFixture();

        MovementLogBook::create([
            'employee_id' => $fx['staffEmployee']->id,
            'date' => '2026-12-10',
            'distance_km' => 30,
            'personal_km' => 0,
            'official_km' => 30,
            'payment_status' => 'unpaid',
        ]);

        $this->withoutMiddleware(\App\Http\Middleware\HandleInertiaRequests::class);

        $this->actingAs($fx['staffUser'])
            ->post(route('movement-log-book-payments.process'), [
                'period_year' => 2026,
                'period_month' => 12,
            ])
            ->assertRedirect();

        $payment = MovementLogBookPayment::where('employee_id', $fx['staffEmployee']->id)->firstOrFail();
        $workflow = app(LogBookPaymentWorkflowService::class);

        $this->assertSame(LogBookPaymentWorkflowService::TIER_HEAD_OFFICE, $payment->submitter_tier);
        $this->assertTrue($payment->needs_recommendation);
        $this->assertTrue($workflow->userCanRecommend($fx['deptHeadUser'], $payment));
        $this->assertFalse($workflow->userCanApprove($fx['edUser'], $payment));
        $this->assertSame('Awaiting Department Head recommendation', $workflow->nextActionLabel($payment));
    }

    public function test_legacy_pending_head_office_payments_can_be_approved_by_ed_super_admin_or_hr_head(): void
    {
        $fx = $this->createHeadOfficeFixture();

        $superAdminRole = Role::create([
            'name' => 'Super Admin',
            'permissions' => ['movements.view'],
        ]);
        $superAdminUser = User::factory()->create([
            'role_id' => $superAdminRole->id,
            'active_status' => true,
            'signature' => 'signatures/sa.png',
        ]);

        $hrRole = Role::create([
            'name' => 'HR Head',
            'permissions' => ['movements.view', 'employees.admin'],
        ]);
        $hrHeadEmployee = Employee::create([
            'employee_id' => 'EMP-HR-HEAD',
            'pin' => '1003',
            'name_en' => 'HR Head User',
            'current_branch_id' => $fx['branch']->id,
            'department_id' => $fx['department']->id,
            'status' => 'active',
        ]);
        $hrHeadUser = User::factory()->create([
            'employee_id' => $hrHeadEmployee->id,
            'role_id' => $hrRole->id,
            'active_status' => true,
            'signature' => 'signatures/hr.png',
        ]);

        // Legacy Head Office Department Head payment stored before this change (tier=head_office, needs_recommendation=1)
        $legacyDeptHeadPayment = MovementLogBookPayment::create([
            'employee_id' => $fx['deptHeadEmployee']->id,
            'period_year' => 2026,
            'period_month' => 11,
            'total_official_km' => 25,
            'billed_official_km' => 25,
            'rate_per_km' => 5,
            'total_amount' => 125,
            'entry_count' => 1,
            'approval_scope' => 'head_office',
            'submitter_tier' => LogBookPaymentWorkflowService::TIER_HEAD_OFFICE,
            'needs_recommendation' => true,
            'status' => 'pending',
        ]);

        // Legacy regular Head Office staff payment still pending recommendation
        $legacyStaffPayment = MovementLogBookPayment::create([
            'employee_id' => $fx['staffEmployee']->id,
            'period_year' => 2026,
            'period_month' => 11,
            'total_official_km' => 20,
            'billed_official_km' => 20,
            'rate_per_km' => 5,
            'total_amount' => 100,
            'entry_count' => 1,
            'approval_scope' => 'head_office',
            'submitter_tier' => LogBookPaymentWorkflowService::TIER_HEAD_OFFICE,
            'needs_recommendation' => true,
            'status' => 'pending',
        ]);

        $workflow = app(LogBookPaymentWorkflowService::class);

        $this->assertFalse($legacyDeptHeadPayment->needs_recommendation);
        $this->assertSame('Awaiting Executive Director approval', $workflow->nextActionLabel($legacyDeptHeadPayment));
        $this->assertTrue($workflow->userCanApprove($fx['edUser'], $legacyDeptHeadPayment));
        $this->assertTrue($workflow->userCanApprove($superAdminUser, $legacyDeptHeadPayment));
        $this->assertTrue($workflow->userCanApprove($hrHeadUser, $legacyDeptHeadPayment));

        $this->assertTrue($workflow->userCanApprove($superAdminUser, $legacyStaffPayment));
        $this->assertTrue($workflow->userCanApprove($hrHeadUser, $legacyStaffPayment));

        $this->withoutMiddleware(\App\Http\Middleware\HandleInertiaRequests::class);

        $this->actingAs($fx['edUser'])
            ->post(route('movement-log-book-payments.approve', $legacyDeptHeadPayment), [
                'approval_remarks' => 'Approved legacy dept head payment',
            ])
            ->assertRedirect();

        $this->assertSame('approved', $legacyDeptHeadPayment->fresh()->status);

        $this->actingAs($hrHeadUser)
            ->post(route('movement-log-book-payments.approve', $legacyStaffPayment), [
                'approval_remarks' => 'Approved legacy pending payment by HR Head',
            ])
            ->assertRedirect();

        $this->assertSame('approved', $legacyStaffPayment->fresh()->status);
    }

    public function test_audit_and_monitoring_employees_have_800_km_limit(): void
    {
        $branch = Branch::create([
            'name' => 'Field Branch',
            'is_head_office' => false,
        ]);

        $auditDept = Department::create([
            'name' => 'Audit and Monitoring',
            'status' => 'active',
        ]);

        $generalDept = Department::create([
            'name' => 'Operations',
            'status' => 'active',
        ]);

        $accountantDesig = Designation::create(['name' => 'Accountant', 'status' => 'active']);
        $officerDesig = Designation::create(['name' => 'Field Officer', 'status' => 'active']);
        $monitoringDesig = Designation::create(['name' => 'Monitoring Officer', 'status' => 'active']);

        $auditAccountant = Employee::create([
            'employee_id' => 'EMP-AUD-1',
            'name_en' => 'Audit Accountant',
            'current_branch_id' => $branch->id,
            'department_id' => $auditDept->id,
            'designation_id' => $accountantDesig->id,
            'status' => 'active',
        ]);

        $auditOfficer = Employee::create([
            'employee_id' => 'EMP-AUD-2',
            'name_en' => 'Audit Officer',
            'current_branch_id' => $branch->id,
            'department_id' => $auditDept->id,
            'designation_id' => $officerDesig->id,
            'status' => 'active',
        ]);

        $monitoringOfficer = Employee::create([
            'employee_id' => 'EMP-MON-1',
            'name_en' => 'Monitoring Officer',
            'current_branch_id' => $branch->id,
            'department_id' => $generalDept->id,
            'designation_id' => $monitoringDesig->id,
            'status' => 'active',
        ]);

        $workflow = app(LogBookPaymentWorkflowService::class);

        foreach ([$auditAccountant, $auditOfficer, $monitoringOfficer] as $emp) {
            $limit = $workflow->resolveKmLimit($emp);
            $this->assertTrue($limit['eligible']);
            $this->assertSame(800.0, $limit['km_limit']);
        }
    }
}
