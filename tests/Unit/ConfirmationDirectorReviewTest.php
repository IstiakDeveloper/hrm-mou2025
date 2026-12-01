<?php

use App\Models\ConfirmationEvaluation;
use App\Models\Role;
use App\Models\User;
use App\Services\ConfirmationEvaluationWorkflowService;
use Illuminate\Database\Eloquent\Collection;

it('requires the director role at the confirmation microfinance director stage', function (string $roleName, bool $canReview) {
    $user = new User;
    $user->id = 5;
    $user->setRelation('role', null);
    $user->setRelation('roles', new Collection([new Role(['name' => $roleName])]));
    $user->setRelation('employee', null);
    $evaluation = new ConfirmationEvaluation(['status' => 'submitted_to_director', 'initiator_id' => 1]);
    $evaluation->setRelation('signatures', new Collection);

    expect(app(ConfirmationEvaluationWorkflowService::class)->canUserReview($user, $evaluation))->toBe($canReview);
})->with([
    ['Assistant Director (Microfinance)', false],
    ['Director (Microfinance)', true],
]);
