<?php

use App\Models\Branch;
use App\Models\Department;
use App\Models\Designation;
use App\Models\Employee;
use App\Models\ProbationIncrementEvaluation;
use App\Models\RegionalOffice;
use App\Models\Role;
use App\Models\User;
use App\Models\Zone;
use App\Services\ProbationIncrementWorkflowService;
use Illuminate\Support\Facades\DB;

beforeEach(function () {
    config([
        'database.default' => 'mysql',
        'database.connections.mysql' => [
            'driver' => 'mysql',
            'host' => '127.0.0.1',
            'port' => '3306',
            'database' => 'hrm_mou',
            'username' => 'root',
            'password' => '',
            'charset' => 'utf8mb4',
            'collation' => 'utf8mb4_unicode_ci',
            'prefix' => '',
            'prefix_indexes' => true,
            'strict' => true,
            'engine' => null,
        ],
    ]);

    DB::purge('mysql');
    DB::reconnect('mysql');
    DB::beginTransaction();
});

afterEach(function () {
    DB::rollBack();
});

function superAdminTestToken(): string
{
    return strtoupper(substr(str_replace('.', '', uniqid('', true)), -8));
}

function createProbationTestContext(): array
{
    $token = superAdminTestToken();
    $department = Department::query()->create(['name' => 'Microfinance '.$token]);
    $zone = Zone::query()->create(['name' => 'Zone '.$token, 'code' => $token]);
    $office = RegionalOffice::query()->create([
        'zone_id' => $zone->id,
        'name' => 'Office '.$token,
        'code' => substr($token, 0, 20),
    ]);
    $branch = Branch::query()->create([
        'name' => 'Branch '.$token,
        'branch_code' => substr($token, 0, 20),
        'regional_office_id' => $office->id,
    ]);

    $officerDesignation = Designation::query()->create(['name' => 'Probationary Officer '.$token]);
    $hrDesignation = Designation::query()->create(['name' => 'HR Manager '.$token]);

    $subjectPin = superAdminTestToken();
    $subject = Employee::query()->create([
        'employee_id' => $subjectPin,
        'pin' => $subjectPin,
        'name_en' => 'Subject '.$token,
        'email' => $subjectPin.'@example.test',
        'joining_date' => '2026-01-01',
        'department_id' => $department->id,
        'designation_id' => $officerDesignation->id,
        'current_branch_id' => $branch->id,
        'status' => 'active',
    ]);

    $initiatorPin = superAdminTestToken();
    $initiatorEmployee = Employee::query()->create([
        'employee_id' => $initiatorPin,
        'pin' => $initiatorPin,
        'name_en' => 'Initiator '.$token,
        'email' => $initiatorPin.'@example.test',
        'joining_date' => '2025-01-01',
        'department_id' => $department->id,
        'designation_id' => $officerDesignation->id,
        'current_branch_id' => $branch->id,
        'status' => 'active',
    ]);

    $hrPin = superAdminTestToken();
    $hrEmployee = Employee::query()->create([
        'employee_id' => $hrPin,
        'pin' => $hrPin,
        'name_en' => 'HR Manager '.$token,
        'email' => $hrPin.'@example.test',
        'joining_date' => '2024-01-01',
        'department_id' => $department->id,
        'designation_id' => $hrDesignation->id,
        'current_branch_id' => $branch->id,
        'status' => 'active',
    ]);

    $bmRole = Role::query()->firstOrCreate(['name' => 'Branch Manager'], ['permissions' => []]);
    $hrRole = Role::query()->firstOrCreate(['name' => 'HR Manager'], ['permissions' => []]);
    $superAdminRole = Role::query()->firstOrCreate(['name' => 'Super Admin'], ['permissions' => []]);

    $initiator = User::factory()->create([
        'name' => $initiatorEmployee->name_en,
        'employee_id' => $initiatorEmployee->id,
        'branch_id' => $branch->id,
        'role_id' => $bmRole->id,
        'signature' => 'signatures/test.png',
    ]);
    $initiator->roles()->attach($bmRole->id);

    $hrSuperAdmin = User::factory()->create([
        'name' => $hrEmployee->name_en,
        'employee_id' => $hrEmployee->id,
        'branch_id' => $branch->id,
        'role_id' => $hrRole->id,
        'signature' => 'signatures/test.png',
    ]);
    $hrSuperAdmin->roles()->attach([$hrRole->id, $superAdminRole->id]);

    $regularHr = User::factory()->create([
        'name' => 'Regular HR '.$token,
        'employee_id' => null,
        'branch_id' => $branch->id,
        'role_id' => $hrRole->id,
        'signature' => 'signatures/test.png',
    ]);
    $regularHr->roles()->attach($hrRole->id);

    $evaluation = ProbationIncrementEvaluation::query()->create([
        'employee_id' => $subject->id,
        'initiator_id' => $initiator->id,
        'branch_id' => $branch->id,
        'regional_office_id' => $office->id,
        'zone_id' => $zone->id,
        'form_type' => 'officer_abm',
        'status' => 'submitted_to_zm',
        'total_score' => 75,
        'recommendation_status' => 'recommend_increment',
    ]);

    return compact('evaluation', 'hrSuperAdmin', 'regularHr', 'initiator');
}

it('allows a super admin hr manager to review and approve all subsequent stages even after approving zm stage', function () {
    ['evaluation' => $evaluation, 'hrSuperAdmin' => $hrSuperAdmin] = createProbationTestContext();
    $service = app(ProbationIncrementWorkflowService::class);

    // Super Admin HR Manager reviews and forwards ZM stage
    expect($service->canUserReview($hrSuperAdmin, $evaluation))->toBeTrue();
    $service->forward($evaluation, $hrSuperAdmin, 'ZM approved by Super Admin', 'recommend_increment');
    $evaluation->refresh()->load('signatures');
    expect($evaluation->status)->toBe('submitted_to_director');

    // Super Admin HR Manager can still review Director stage despite having signed ZM stage
    expect($service->canUserReview($hrSuperAdmin, $evaluation))->toBeTrue();
    $service->forward($evaluation, $hrSuperAdmin, 'Director approved by Super Admin', 'recommend_increment');
    $evaluation->refresh()->load('signatures');
    expect($evaluation->status)->toBe('submitted_to_hr');

    // Super Admin HR Manager can still review HR stage
    expect($service->canUserReview($hrSuperAdmin, $evaluation))->toBeTrue();
    $service->hrVerify($evaluation, $hrSuperAdmin, [
        'hr_financial_irregularity' => false,
        'hr_disciplinary_action' => false,
        'hr_audit_objection' => false,
        'hr_leave_without_pay' => false,
    ], 'HR verified by Super Admin');
    $evaluation->refresh()->load('signatures');
    expect($evaluation->status)->toBe('submitted_to_ed');

    // Super Admin HR Manager can still review and finally approve ED stage
    expect($service->canUserReview($hrSuperAdmin, $evaluation))->toBeTrue();
    $service->edApprove($evaluation, $hrSuperAdmin, 'Final approval by Super Admin', true);
    $evaluation->refresh()->load('signatures');
    expect($evaluation->status)->toBe('approved')
        ->and($evaluation->signatures()->where('user_id', $hrSuperAdmin->id)->count())->toBe(4);

    // Once approved, no further review is allowed
    expect($service->canUserReview($hrSuperAdmin, $evaluation))->toBeFalse();
});

it('keeps non-super-admin hr manager restricted from reviewing stages they already signed or do not own', function () {
    ['evaluation' => $evaluation, 'regularHr' => $regularHr] = createProbationTestContext();
    $service = app(ProbationIncrementWorkflowService::class);

    // Regular HR Manager cannot review ZM stage
    expect($service->canUserReview($regularHr, $evaluation))->toBeFalse();

    // Even if Regular HR somehow signed an earlier stage, they cannot sign HR stage again
    $evaluation->update(['status' => 'submitted_to_hr']);
    $evaluation->signatures()->create([
        'user_id' => $regularHr->id,
        'stage' => 'zm',
        'action' => 'forwarded',
        'comments' => 'Earlier signature',
        'signed_at' => now(),
    ]);
    $evaluation->load('signatures');

    expect($service->canUserReview($regularHr, $evaluation))->toBeFalse();
});
