<?php

use App\Models\Employee;
use App\Models\FinalClearance;
use App\Models\FinalClearanceSignature;
use App\Models\Separation;
use App\Models\SeparationFinalPayment;
use App\Models\User;
use App\Services\Appraisal\FinalClearanceVisibility as Visibility;
use App\Services\FinalClearanceService;
use Carbon\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Schema;

beforeEach(function () {
    expect(DB::connection()->getDriverName())->toBe('sqlite');
    expect(config('database.connections.sqlite.database'))->toBe(':memory:');
    Event::fake();
    Schema::dropAllTables();

    Schema::create('users', function ($table) {
        $table->id();
        $table->string('name')->nullable();
        $table->string('email')->nullable();
        $table->string('password')->nullable();
        $table->unsignedBigInteger('employee_id')->nullable();
        $table->boolean('is_super_admin')->default(false);
        $table->string('role')->nullable();
        $table->timestamps();
    });
    Schema::create('roles', function ($table) {
        $table->id();
        $table->string('name');
        $table->string('slug')->nullable();
        $table->timestamps();
    });
    Schema::create('role_user', function ($table) {
        $table->unsignedBigInteger('user_id');
        $table->unsignedBigInteger('role_id');
    });
    Schema::create('permissions', function ($table) {
        $table->id();
        $table->string('name');
        $table->string('slug')->nullable();
        $table->timestamps();
    });
    Schema::create('permission_role', function ($table) {
        $table->unsignedBigInteger('permission_id');
        $table->unsignedBigInteger('role_id');
    });
    Schema::create('permission_user', function ($table) {
        $table->unsignedBigInteger('permission_id');
        $table->unsignedBigInteger('user_id');
    });
    Schema::create('employees', function ($table) {
        $table->id();
        $table->string('employee_id')->nullable();
        $table->string('pin')->nullable();
        $table->string('name_en')->nullable();
        $table->string('status')->default('active');
        $table->date('joining_date')->nullable();
        $table->date('confirmation_date')->nullable();
        $table->date('dropout_date')->nullable();
        $table->date('resignation_date')->nullable();
        $table->date('final_payment_date')->nullable();
        $table->decimal('final_payment_amount', 14, 2)->nullable();
        $table->decimal('pf_balance', 14, 2)->default(0);
        $table->boolean('pf_enrolled')->default(false);
        $table->decimal('basic_salary', 14, 2)->default(0);
        $table->unsignedBigInteger('department_id')->nullable();
        $table->unsignedBigInteger('current_branch_id')->nullable();
        $table->timestamps();
        $table->softDeletes();
    });
    Schema::create('separations', function ($table) {
        $table->id();
        $table->unsignedBigInteger('employee_id');
        $table->date('separation_date')->nullable();
        $table->string('reason')->nullable();
        $table->string('status')->default('completed');
        $table->date('final_payment_date')->nullable();
        $table->unsignedBigInteger('approved_by')->nullable();
        $table->timestamps();
    });
    Schema::create('separation_final_payments', function ($table) {
        $table->id();
        $table->unsignedBigInteger('separation_id');
        $table->unsignedBigInteger('employee_id');
        $table->string('status')->default('pending');
        $table->decimal('pf_balance', 14, 2)->default(0);
        $table->unsignedBigInteger('security_fund_account_id')->nullable();
        $table->decimal('security_principal', 14, 2)->default(0);
        $table->decimal('security_interest', 14, 2)->default(0);
        $table->date('security_interest_as_of')->nullable();
        $table->decimal('gratuity_amount', 14, 2)->default(0);
        $table->boolean('gratuity_eligible')->default(false);
        $table->decimal('loan_outstanding', 14, 2)->default(0);
        $table->decimal('net_payable', 14, 2)->default(0);
        $table->json('breakdown')->nullable();
        $table->date('payment_date')->nullable();
        $table->unsignedBigInteger('paid_by')->nullable();
        $table->unsignedBigInteger('created_by')->nullable();
        $table->text('notes')->nullable();
        $table->json('settlement_refs')->nullable();
        $table->timestamp('settlement_applied_at')->nullable();
        $table->timestamps();
    });
    Schema::create('employee_loans', function ($table) {
        $table->id();
        $table->unsignedBigInteger('employee_id');
        $table->string('loan_number')->nullable();
        $table->string('loan_type')->default('other');
        $table->string('status')->default('active');
        $table->decimal('outstanding_balance', 14, 2)->default(0);
        $table->timestamps();
    });
    Schema::create('employee_gratuity_payments', function ($table) {
        $table->id();
        $table->unsignedBigInteger('employee_id');
        $table->string('status')->default('pending');
        $table->timestamps();
    });
    Schema::create('employee_security_fund_accounts', function ($table) {
        $table->id();
        $table->unsignedBigInteger('employee_id');
        $table->decimal('principal_balance', 14, 2)->default(0);
        $table->string('status')->default('active');
        $table->timestamps();
    });
    Schema::create('final_clearances', function ($table) {
        $table->id();
        $table->unsignedBigInteger('employee_id');
        $table->unsignedBigInteger('initiator_id');
        $table->string('status', 40)->default('draft');
        $table->date('dropout_date')->nullable();
        $table->decimal('unpaid_salary', 14, 2)->default(0);
        $table->decimal('pf_amount', 14, 2)->default(0);
        $table->decimal('gratuity_amount', 14, 2)->default(0);
        $table->decimal('staff_security', 14, 2)->default(0);
        $table->decimal('staff_security_interest', 14, 2)->default(0);
        $table->date('security_interest_as_of')->nullable();
        $table->json('security_fund_snapshot')->nullable();
        $table->decimal('other_payable', 14, 2)->default(0);
        $table->decimal('pf_loan', 14, 2)->default(0);
        $table->decimal('motorcycle_loan', 14, 2)->default(0);
        $table->decimal('laptop_loan', 14, 2)->default(0);
        $table->decimal('other_loan', 14, 2)->default(0);
        $table->decimal('advance_received', 14, 2)->default(0);
        $table->decimal('total_payable', 14, 2)->default(0);
        $table->decimal('total_adjustable', 14, 2)->default(0);
        $table->decimal('net_payable', 14, 2)->default(0);
        $table->unsignedBigInteger('separation_final_payment_id')->nullable();
        $table->date('disbursement_date')->nullable();
        $table->timestamps();
    });
    Schema::create('final_clearance_signatures', function ($table) {
        $table->id();
        $table->unsignedBigInteger('final_clearance_id');
        $table->unsignedBigInteger('user_id')->nullable();
        $table->string('stage', 40);
        $table->string('action', 40);
        $table->text('comments')->nullable();
        $table->timestamp('signed_at')->nullable();
        $table->timestamps();
    });
});

test('disbursement signature is visible to accounts and above, hidden from field and hr', function () {
    $signatures = collect([
        new FinalClearanceSignature(['user_id' => 10, 'stage' => 'field', 'action' => 'submitted']),
        new FinalClearanceSignature(['user_id' => 30, 'stage' => 'disbursement', 'action' => 'disbursed']),
    ]);

    expect(Visibility::filter($signatures, 0, 10, true)->pluck('stage')->all())->toBe(['field']);
    expect(Visibility::filter($signatures, 1, 20, false)->pluck('stage')->all())->toBe(['field']);
    expect(Visibility::filter($signatures, 2, 31, false)->pluck('stage')->all())->toBe(['field', 'disbursement']);
});

test('pending_disbursement stage label and permissions belong to accounts', function () {
    $service = app(FinalClearanceService::class);

    expect($service->stageLabel(FinalClearance::STATUS_PENDING_DISBURSEMENT))
        ->toBe('Pending Disbursement (Accounts)');

    $accountsUser = User::query()->create(['name' => 'Accounts User']);
    DB::table('roles')->insert(['id' => 1, 'name' => 'Accountant', 'slug' => 'accountant']);
    DB::table('role_user')->insert(['user_id' => $accountsUser->id, 'role_id' => 1]);

    $otherUser = User::query()->create(['name' => 'Other User']);
    $clearance = new FinalClearance(['status' => FinalClearance::STATUS_PENDING_DISBURSEMENT]);

    expect($service->canAct($accountsUser->fresh(), $clearance))->toBeTrue();
    expect($service->canAct($otherUser, $clearance))->toBeFalse();
});

test('ED approval moves clearance to pending_disbursement and Accounts disburse pays on given date', function () {
    Carbon::setTestNow(Carbon::parse('2026-12-13', 'Asia/Dhaka'));
    $service = app(FinalClearanceService::class);
    $edUser = User::query()->create(['name' => 'ED User']);
    $accountsUser = User::query()->create(['name' => 'Accounts User']);

    $employee = Employee::query()->create([
        'name_en' => 'Test Staff',
        'status' => 'inactive',
        'dropout_date' => '2026-12-01',
        'pf_balance' => 0,
        'pf_enrolled' => false,
    ]);

    Separation::query()->create([
        'employee_id' => $employee->id,
        'separation_date' => '2026-12-01',
        'reason' => 'Resignation',
        'status' => 'completed',
    ]);

    $clearance = FinalClearance::query()->create([
        'employee_id' => $employee->id,
        'initiator_id' => $edUser->id,
        'status' => FinalClearance::STATUS_ED,
        'dropout_date' => '2026-12-01',
    ]);

    $afterEd = $service->approve($clearance, $edUser, 'ED approved');

    expect($afterEd->status)->toBe(FinalClearance::STATUS_PENDING_DISBURSEMENT);
    expect($afterEd->separation_final_payment_id)->toBeNull();
    expect($employee->fresh()->final_payment_date)->toBeNull();

    $disbursementDate = Carbon::parse('2026-12-10');
    $afterDisburse = $service->disburse($afterEd, $accountsUser, $disbursementDate, 'Paid via bank');

    expect($afterDisburse->status)->toBe(FinalClearance::STATUS_APPROVED);
    expect($afterDisburse->disbursement_date?->toDateString())->toBe('2026-12-10');
    expect($afterDisburse->separation_final_payment_id)->not->toBeNull();

    $payment = SeparationFinalPayment::query()->findOrFail($afterDisburse->separation_final_payment_id);
    expect($payment->status)->toBe(SeparationFinalPayment::STATUS_PAID);
    expect(Carbon::parse($payment->payment_date)->toDateString())->toBe('2026-12-10');
    expect(Carbon::parse($employee->fresh()->final_payment_date)->toDateString())->toBe('2026-12-10');
    Carbon::setTestNow();
});
