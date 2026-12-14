<?php

use App\Models\Branch;
use App\Models\Department;
use App\Models\Designation;
use App\Models\Employee;
use App\Models\PromotionEvaluation;
use App\Models\RegionalOffice;
use App\Models\Role;
use App\Models\User;
use App\Models\Zone;
use App\Services\PromotionEvaluationWorkflowService;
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

test('when zonal manager creates promotion evaluation for regional manager it submits to director microfinance', function () {
    $service = app(PromotionEvaluationWorkflowService::class);
    $token = strtoupper(substr(str_replace('.', '', uniqid('', true)), -8));

    $dept = Department::create(['name' => 'Microfinance '.$token]);
    $zone = Zone::create(['name' => 'Zone '.$token, 'code' => $token]);
    $ro = RegionalOffice::create(['zone_id' => $zone->id, 'name' => 'Region '.$token, 'code' => substr($token, 0, 20)]);
    $branch = Branch::create(['name' => 'Branch '.$token, 'branch_code' => substr($token, 0, 20), 'regional_office_id' => $ro->id]);

    $zmDesig = Designation::create(['name' => 'Zonal Manager '.$token, 'department_id' => $dept->id]);
    $rmDesig = Designation::create(['name' => 'Regional Manager '.$token, 'department_id' => $dept->id]);

    // Zonal Manager
    $zmPin = strtoupper(substr(str_replace('.', '', uniqid('', true)), -8));
    $zmEmp = Employee::create([
        'employee_id' => $zmPin,
        'pin' => $zmPin,
        'name_en' => 'ZM Employee',
        'email' => $zmPin.'@example.test',
        'designation_id' => $zmDesig->id,
        'department_id' => $dept->id,
        'current_branch_id' => $branch->id,
        'joining_date' => '2026-01-01',
        'status' => 'active',
    ]);
    $zmRole = Role::firstOrCreate(['name' => 'Zonal Manager'], ['permissions' => []]);
    $zmUser = User::factory()->create([
        'name' => 'ZM User',
        'employee_id' => $zmEmp->id,
        'role_id' => $zmRole->id,
    ]);
    $zmUser->roles()->attach($zmRole->id);

    // Regional Manager (candidate)
    $rmPin = strtoupper(substr(str_replace('.', '', uniqid('', true)), -8));
    $rmEmp = Employee::create([
        'employee_id' => $rmPin,
        'pin' => $rmPin,
        'name_en' => 'RM Candidate',
        'email' => $rmPin.'@example.test',
        'designation_id' => $rmDesig->id,
        'department_id' => $dept->id,
        'current_branch_id' => $branch->id,
        'joining_date' => '2026-01-01',
        'status' => 'active',
    ]);

    // Form type for RM must be bm_and_above
    $formType = $service->determineFormType($rmEmp);
    expect($formType)->toBe('bm_and_above');

    $eval = PromotionEvaluation::create([
        'employee_id' => $rmEmp->id,
        'initiator_id' => $zmUser->id,
        'branch_id' => $branch->id,
        'regional_office_id' => $ro->id,
        'zone_id' => $zone->id,
        'form_type' => $formType,
        'total_score' => 85,
        'calculated_grade' => 'very_good',
        'recommendation_status' => 'recommended',
        'status' => 'draft',
    ]);

    // When ZM submits the draft, next status must be submitted_to_director
    $nextStatus = $service->determineNextStatus($eval, 'draft');
    expect($nextStatus)->toBe('submitted_to_director');

    // Update evaluation to submitted_to_director
    $eval->status = 'submitted_to_director';
    $eval->save();

    // ZM (creator) must NOT review his own evaluation
    expect($service->canUserReview($zmUser, $eval))->toBeFalse();

    // Director Microfinance CAN review and approve
    $dmfRole = Role::firstOrCreate(['name' => 'Director (Microfinance)'], ['permissions' => []]);
    $dmfUser = User::factory()->create(['name' => 'Director MF', 'role_id' => $dmfRole->id]);
    $dmfUser->roles()->attach($dmfRole->id);

    expect($service->canUserReview($dmfUser, $eval))->toBeTrue();
});

test('branch manager promotion evaluation saves partial progress as draft and requires completion before forward', function () {
    $controller = app(\App\Http\Controllers\PromotionEvaluationController::class);
    $token = strtoupper(substr(str_replace('.', '', uniqid('', true)), -8));

    $dept = Department::create(['name' => 'Microfinance '.$token]);
    $zone = Zone::create(['name' => 'Zone '.$token, 'code' => $token]);
    $ro = RegionalOffice::create(['zone_id' => $zone->id, 'name' => 'Region '.$token, 'code' => substr($token, 0, 20)]);
    $branch = Branch::create(['name' => 'Branch '.$token, 'branch_code' => substr($token, 0, 20), 'regional_office_id' => $ro->id]);

    $rmDesig = Designation::create(['name' => 'Regional Manager '.$token, 'department_id' => $dept->id]);
    $bmDesig = Designation::create(['name' => 'Branch Manager '.$token, 'department_id' => $dept->id]);

    $rmPin = strtoupper(substr(str_replace('.', '', uniqid('', true)), -8));
    $rmEmp = Employee::create([
        'employee_id' => $rmPin,
        'pin' => $rmPin,
        'name_en' => 'RM Initiator',
        'email' => $rmPin.'@example.test',
        'designation_id' => $rmDesig->id,
        'department_id' => $dept->id,
        'current_branch_id' => $branch->id,
        'joining_date' => '2025-01-01',
        'status' => 'active',
    ]);
    $rmRole = Role::firstOrCreate(['name' => 'Regional Manager'], ['permissions' => []]);
    $rmUser = User::factory()->create([
        'name' => 'RM User',
        'employee_id' => $rmEmp->id,
        'role_id' => $rmRole->id,
        'signature' => 'signatures/test.png',
    ]);
    $rmUser->roles()->attach($rmRole->id);

    $bmPin = strtoupper(substr(str_replace('.', '', uniqid('', true)), -8));
    $bmEmp = Employee::create([
        'employee_id' => $bmPin,
        'pin' => $bmPin,
        'name_en' => 'BM Candidate',
        'email' => $bmPin.'@example.test',
        'designation_id' => $bmDesig->id,
        'department_id' => $dept->id,
        'current_branch_id' => $branch->id,
        'joining_date' => '2025-01-01',
        'status' => 'active',
    ]);

    $this->actingAs($rmUser);

    $request = \Illuminate\Http\Request::create('/promotion-evaluations', 'POST', [
        'employee_id' => $bmEmp->id,
        'current_station_joining_date' => '15/02/2025',
        'education_at_joining' => 'MBA',
        'scores' => [
            [
                'section_key' => 'A',
                'section_name' => 'A. Loan Recovery',
                'criteria_key' => 'bm_regular_installment_recovery',
                'criteria_name' => '1. Regular collection',
                'max_score' => 3,
                'obtained_score' => 2.5,
                'raw_input' => '2.5',
                'entered' => true,
            ],
            [
                'section_key' => 'A',
                'section_name' => 'A. Loan Recovery',
                'criteria_key' => 'bm_overdue_identify_control',
                'criteria_name' => '2. Overdue control',
                'max_score' => 3,
                'obtained_score' => 0,
                'raw_input' => '',
                'entered' => false,
            ],
        ],
    ]);
    $request->setUserResolver(fn () => $rmUser);

    $response = $controller->store($request);
    expect($response->isRedirect())->toBeTrue();
    expect(session('warning'))->not->toBeEmpty();

    $evaluation = PromotionEvaluation::where('employee_id', $bmEmp->id)->first();
    expect($evaluation)->not->toBeNull();
    expect($evaluation->status)->toBe('draft');
    expect($evaluation->form_type)->toBe('bm_and_above');
    expect($evaluation->current_station_joining_date)->toBe('2025-02-15');

    $scores = $evaluation->scores->keyBy('criteria_key');
    expect($scores['bm_regular_installment_recovery']->obtained_score)->toBe(2.5);
    expect($scores['bm_overdue_identify_control']->obtained_score)->toBeNull();

    // Forwarding an incomplete draft must still throw ValidationException
    $forwardReq = \Illuminate\Http\Request::create("/promotion-evaluations/{$evaluation->id}/forward", 'POST', []);
    $forwardReq->setUserResolver(fn () => $rmUser);
    expect(fn () => $controller->forward($forwardReq, $evaluation))
        ->toThrow(\Illuminate\Validation\ValidationException::class);
});
