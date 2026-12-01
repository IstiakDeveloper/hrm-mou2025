<?php

namespace App\Console\Commands;

use App\Models\ConfirmationEvaluation;
use App\Services\ConfirmationEvaluationWorkflowService;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;

class RepairConfirmationDirectorStage extends Command
{
    protected $signature = 'confirmation:repair-director-stage {evaluation} {pin} {--apply : Save the correction}';

    protected $description = 'Restore director review after an evaluation signed by the ZM was resubmitted by a reviewer';

    public function handle(ConfirmationEvaluationWorkflowService $workflow): int
    {
        return DB::transaction(function () use ($workflow) {
            $evaluation = ConfirmationEvaluation::whereKey($this->argument('evaluation'))
                ->whereHas('employee', fn ($q) => $q->where('pin', $this->argument('pin')))
                ->lockForUpdate()
                ->first();

            if (! $evaluation) {
                $this->error('No evaluation matches this ID and employee PIN.');

                return self::FAILURE;
            }

            $target = $workflow->determineNextStatus($evaluation, 'submitted_to_zm');
            if ($evaluation->status === $target) {
                $this->info("Already at {$target}.");

                return self::SUCCESS;
            }

            $history = $evaluation->signatures()->reorder('id', 'desc')->limit(2)->lockForUpdate()->get();
            $submission = $history->get(0);
            $zm = $history->get(1);
            if ($evaluation->status !== 'submitted_to_zm'
                || $zm?->stage !== 'zm' || $zm->action !== 'forwarded'
                || $submission?->stage !== 'initiator' || $submission->action !== 'submitted'
                || (int) $submission->user_id === (int) $evaluation->initiator_id) {
                $this->error('Status or signature history does not match a reviewer resubmission after ZM approval.');

                return self::FAILURE;
            }

            $evaluation->status = $target;
            if (! $this->option('apply')) {
                $this->info("Preview: evaluation #{$evaluation->id} would move from submitted_to_zm to {$target}.");

                return self::SUCCESS;
            }

            $evaluation->save();
            activity()->performedOn($evaluation)->event('workflow_repaired')
                ->withProperties([
                    'old' => ['status' => 'submitted_to_zm'],
                    'attributes' => ['status' => $target],
                    'zm_signature_id' => $zm->id,
                    'reviewer_resubmission_id' => $submission->id,
                ])->log('Restored director review after an incorrect resubmission.');
            DB::afterCommit(fn () => $workflow->notifyStakeholders($evaluation, 'forwarded'));
            $this->info("Restored evaluation #{$evaluation->id} to {$target}.");

            return self::SUCCESS;
        });
    }
}
