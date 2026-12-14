<?php

use App\Models\Branch;
use App\Models\Designation;
use App\Models\Employee;
use App\Models\Role;
use App\Models\User;
use App\Services\MotorcycleLoanApplicationService;
use Illuminate\Support\Collection;

function motorcycleEmployee(string $designation): Employee
{
    $employee = new Employee;
    $title = new Designation;
    $title->name = $designation;
    $employee->setRelation('designation', $title);

    return $employee;
}

test('motorcycle cap is 150000 for officer and accountant and 200000 from abm upward', function () {
    config([
        'employee_loans.motorcycle_self_service.standard_max_amount' => 150000,
        'employee_loans.motorcycle_self_service.senior_max_amount' => 200000,
    ]);

    $service = app(MotorcycleLoanApplicationService::class);

    expect($service->maxAmountFor(motorcycleEmployee('Officer')))->toBe(150000.0);
    expect($service->maxAmountFor(motorcycleEmployee('Accountant')))->toBe(150000.0);
    expect($service->maxAmountFor(motorcycleEmployee('Senior Officer')))->toBe(150000.0);
    expect($service->maxAmountFor(motorcycleEmployee('Assistant Branch Manager')))->toBe(200000.0);
    expect($service->maxAmountFor(motorcycleEmployee('Branch Manager')))->toBe(200000.0);
    expect($service->maxAmountFor(motorcycleEmployee('Regional Manager')))->toBe(200000.0);
    expect($service->maxAmountFor(motorcycleEmployee('Zonal Manager')))->toBe(200000.0);
});

test('motorcycle recommendation skips the applicant own seat', function () {
    $service = app(MotorcycleLoanApplicationService::class);

    expect($service->stagesFor(motorcycleEmployee('Officer')))->toBe(['bm', 'rm', 'zm', 'hr', 'ed', 'accounts']);
    expect($service->stagesFor(motorcycleEmployee('Accountant')))->toBe(['bm', 'rm', 'zm', 'hr', 'ed', 'accounts']);
    expect($service->stagesFor(motorcycleEmployee('Assistant Branch Manager')))->toBe(['bm', 'rm', 'zm', 'hr', 'ed', 'accounts']);
    expect($service->stagesFor(motorcycleEmployee('Branch Manager')))->toBe(['rm', 'zm', 'hr', 'ed', 'accounts']);
    expect($service->stagesFor(motorcycleEmployee('Regional Manager')))->toBe(['zm', 'hr', 'ed', 'accounts']);
    expect($service->stagesFor(motorcycleEmployee('Zonal Manager')))->toBe(['hr', 'ed', 'accounts']);
    expect($service->stagesFor(motorcycleEmployee('Executive Director')))->toBe(['hr', 'ed', 'accounts']);
});

test('head office motorcycle application uses the department head unless the applicant is the head', function () {
    $service = app(MotorcycleLoanApplicationService::class);
    $branch = new Branch;
    $branch->is_head_office = true;

    $staff = motorcycleEmployee('Officer');
    $staff->setRelation('branch', $branch);

    expect($service->stagesFor($staff))->toBe(['department_head', 'hr', 'ed', 'accounts']);
});

test('hr reviewer authorization matches hr roles and excludes executive director', function () {
    $service = app(MotorcycleLoanApplicationService::class);

    expect($service->isHrReviewer(userWithRole('HR Manager')))->toBeTrue();
    expect($service->isHrReviewer(userWithRole('HR Admin')))->toBeTrue();
    expect($service->isHrReviewer(userWithRole('Assistant Director (HR)')))->toBeTrue();
    expect($service->isHrReviewer(userWithRole('Executive Director')))->toBeFalse();
    expect($service->isHrReviewer(userWithRole('Employee')))->toBeFalse();
});

test('second motorcycle loan is limited to accounts and super admin', function () {
    $service = app(MotorcycleLoanApplicationService::class);

    expect($service->canIssueSecondLoan(userWithRole('Super Admin')))->toBeTrue();
    expect($service->canIssueSecondLoan(userWithRole('Accountant')))->toBeTrue();
    expect($service->canIssueSecondLoan(userWithRole('Director Finance and Accounts')))->toBeTrue();
    expect($service->canIssueSecondLoan(userWithRole('HR Admin')))->toBeFalse();
    expect($service->canIssueSecondLoan(userWithRole('Employee')))->toBeFalse();
});

function userWithRole(string $name): User
{
    $user = new User;
    $role = new Role;
    $role->name = $name;
    $user->setRelation('role', $role);
    $user->setRelation('roles', new Collection([$role]));

    return $user;
}

test('motorcycle recommendation is blocked when seal and signature file is missing', function () {
    $service = app(MotorcycleLoanApplicationService::class);
    $user = new User;

    expect($service->hasSealAndSignature($user))->toBeFalse();
});

test('workflow reset requires super admin and rejects draft or disbursed applications', function () {
    $service = app(MotorcycleLoanApplicationService::class);

    $regularUser = userWithRole('HR Admin');
    $superAdmin = userWithRole('Super Admin');

    $inReview = new \App\Models\LoanApplication(['status' => 'in_review', 'workflow_stage' => 'hr']);
    $draft = new \App\Models\LoanApplication(['status' => 'draft']);
    $disbursed = new \App\Models\LoanApplication(['status' => 'disbursed', 'employee_loan_id' => 10]);

    expect(fn () => $service->resetWorkflow($inReview, $regularUser, 'Mistake'))
        ->toThrow(InvalidArgumentException::class);
    expect(fn () => $service->resetWorkflow($draft, $superAdmin, 'Mistake'))
        ->toThrow(InvalidArgumentException::class);
    expect(fn () => $service->resetWorkflow($disbursed, $superAdmin, 'Mistake'))
        ->toThrow(InvalidArgumentException::class);
});
