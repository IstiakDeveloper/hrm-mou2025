<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    public function up(): void
    {
        $pfPolicyIds = DB::table('loan_policies')
            ->where('loan_type', 'pf_loan')
            ->pluck('id');

        if ($pfPolicyIds->isEmpty()) {
            return;
        }

        $stuckIds = DB::table('loan_applications')
            ->where('channel', 'employee')
            ->where('status', 'pending')
            ->whereIn('loan_policy_id', $pfPolicyIds)
            ->where(function ($query) {
                $query->where('workflow_stage', 'accounts')
                    ->orWhereExists(function ($sub) {
                        $sub->select(DB::raw(1))
                            ->from('loan_application_recommendations')
                            ->whereColumn('loan_application_recommendations.loan_application_id', 'loan_applications.id')
                            ->where('stage', 'hr')
                            ->where('action', 'recommended');
                    });
            })
            ->pluck('id');

        foreach ($stuckIds as $id) {
            $hrRec = DB::table('loan_application_recommendations')
                ->where('loan_application_id', $id)
                ->where('stage', 'hr')
                ->where('action', 'recommended')
                ->orderByDesc('id')
                ->first(['user_id', 'signed_at', 'created_at']);

            if (! $hrRec) {
                continue;
            }

            DB::table('loan_applications')
                ->where('id', $id)
                ->update([
                    'status' => 'approved',
                    'workflow_stage' => null,
                    'approved_by' => $hrRec->user_id,
                    'approved_at' => $hrRec->signed_at ?? $hrRec->created_at ?? now(),
                    'rejection_reason' => null,
                    'updated_at' => now(),
                ]);
        }
    }

    public function down(): void
    {
        // One-time data transition for HR-approved PF loan applications.
    }
};
