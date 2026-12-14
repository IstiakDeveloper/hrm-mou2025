<?php

use App\Services\PfLoanApplicationService;
use App\Support\BanglaTaka;
use Carbon\Carbon;

test('bangla taka spells whole amounts', function () {
    expect(BanglaTaka::taka(1))->toBe('এক টাকা মাত্র');
    expect(BanglaTaka::taka(21))->toBe('একুশ টাকা মাত্র');
    expect(BanglaTaka::taka(100))->toBe('একশত টাকা মাত্র');
    expect(BanglaTaka::taka(101))->toBe('একশত এক টাকা মাত্র');
    expect(BanglaTaka::taka(1000))->toBe('এক হাজার টাকা মাত্র');
    expect(BanglaTaka::taka(25000))->toBe('পঁচিশ হাজার টাকা মাত্র');
    expect(BanglaTaka::taka(90000))->toBe('নব্বই হাজার টাকা মাত্র');
    expect(BanglaTaka::taka(100000))->toBe('এক লাখ টাকা মাত্র');
    expect(BanglaTaka::taka(125000))->toBe('এক লাখ পঁচিশ হাজার টাকা মাত্র');
    expect(BanglaTaka::taka(10000000))->toBe('এক কোটি টাকা মাত্র');
    expect(BanglaTaka::taka(0))->toBe('');
});

test('pf self service cap is ninety percent of balance rounded down', function () {
    config([
        'employee_loans.pf_self_service.max_balance_percent' => 90,
    ]);

    $service = app(PfLoanApplicationService::class);

    expect($service->maxAmount(100000))->toBe(90000.0);
    expect($service->maxAmount(111))->toBe(99.0);
    expect($service->maxAmount(0))->toBe(0.0);
    expect($service->maxAmount(1317246))->toBe(1185521.0);
});

test('pf self service requires two full years from confirmation', function () {
    config([
        'employee_loans.pf_self_service.min_years_from_confirmation' => 2,
    ]);

    $service = app(PfLoanApplicationService::class);
    $confirmed = Carbon::parse('2024-10-25');

    expect($service->hasRequiredService(null, Carbon::parse('2026-10-25')))->toBeFalse();
    expect($service->hasRequiredService($confirmed, Carbon::parse('2026-10-24')))->toBeFalse();
    expect($service->hasRequiredService($confirmed, Carbon::parse('2026-10-25')))->toBeTrue();
    expect($service->eligibleFrom($confirmed)?->toDateString())->toBe('2026-10-25');
});

test('pf loan timeline goes from hr approval directly to disburse for employee applications', function () {
    $service = app(\App\Services\MotorcycleLoanApplicationService::class);

    $policy = new \App\Models\LoanPolicy(['loan_type' => 'pf_loan']);
    $hrUser = new \App\Models\User(['name' => 'HR Officer']);
    $hrRec = new \App\Models\LoanApplicationRecommendation([
        'stage' => 'hr',
        'action' => 'recommended',
        'comments' => 'Approved by HR',
    ]);
    $hrRec->setRelation('user', $hrUser);

    $application = new \App\Models\LoanApplication([
        'status' => 'approved',
        'workflow_stage' => null,
        'channel' => 'employee',
    ]);
    $application->setRelation('policy', $policy);
    $application->setRelation('recommendations', new \Illuminate\Database\Eloquent\Collection([$hrRec]));
    $application->setRelation('employee', new \App\Models\Employee(['name_en' => 'Test Staff', 'pin' => '1001']));

    $timeline = $service->timeline($application);
    $keys = array_column($timeline, 'key');
    $states = array_column($timeline, 'state', 'key');

    expect($keys)->toBe(['applicant', 'hr', 'disburse']);
    expect($states['applicant'])->toBe('done');
    expect($states['hr'])->toBe('done');
    expect($states['disburse'])->toBe('current');
});

test('pf loan cannot be reviewed at accounts stage even by super admin', function () {
    $service = app(\App\Services\MotorcycleLoanApplicationService::class);
    $superAdmin = new \App\Models\User;
    $role = new \App\Models\Role;
    $role->name = 'Super Admin';
    $superAdmin->setRelation('role', $role);
    $superAdmin->setRelation('roles', new \Illuminate\Database\Eloquent\Collection([$role]));

    $policy = new \App\Models\LoanPolicy(['loan_type' => 'pf_loan']);
    $employee = new \App\Models\Employee(['id' => 999]);

    $atAccounts = new \App\Models\LoanApplication([
        'employee_id' => 999,
        'status' => 'pending',
        'workflow_stage' => 'accounts',
    ]);
    $atAccounts->setRelation('policy', $policy);
    $atAccounts->setRelation('employee', $employee);

    $atHr = new \App\Models\LoanApplication([
        'employee_id' => 999,
        'status' => 'in_review',
        'workflow_stage' => 'hr',
    ]);
    $atHr->setRelation('policy', $policy);
    $atHr->setRelation('employee', $employee);

    expect($service->canReview($superAdmin, $atAccounts))->toBeFalse();
    expect($service->canReview($superAdmin, $atHr))->toBeTrue();
});
