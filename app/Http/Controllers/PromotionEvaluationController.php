<?php

namespace App\Http\Controllers;

use App\Http\Controllers\Concerns\CorrectsWorkflowComments;
use App\Http\Controllers\Concerns\ResetsAppraisalWorkflow;
use App\Models\Employee;
use App\Models\PromotionEvaluation;
use App\Models\PromotionEvaluationSignature;
use App\Services\Appraisal\AppraisalEmployeeLookup;
use App\Services\Appraisal\AppraisalListQuery;
use App\Services\Appraisal\AppraisalTemplateCache;
use App\Services\OrganogramAccessService;
use App\Services\PromotionEvaluationWorkflowService;
use App\Support\EvaluationVisibility;
use App\Support\AppraisalRequiredFields;
use App\Support\MonthlyListFilters;
use Carbon\Carbon;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;
use Inertia\Inertia;

class PromotionEvaluationController extends Controller
{
    use CorrectsWorkflowComments;
    use ResetsAppraisalWorkflow;

    public function __construct(private readonly PromotionEvaluationWorkflowService $workflowService) {}

    public function index(Request $request)
    {
        $user = $request->user();

        $query = PromotionEvaluation::with(array_merge([
            'employee:id,pin,name_en,name_bn,designation_id,current_branch_id',
            'employee.designation:id,name',
            'employee.branch:id,name',
        ], AppraisalListQuery::listSignatures($user, 'promotion_evaluation_id')));

        $roleNames = OrganogramAccessService::mergedRoleNames($user);
        $branchId = $user->employee?->current_branch_id ?? $user->branch_id;

        // Super Admin sees all evaluations across the organisation
        if ($user->isSuperAdmin()) {
            // No scoping applied for Super Admin
        } elseif ($user->hasDirectPermission('branch_manager') || in_array('Branch Manager', $roleNames, true)) {
            if (! $user->employee && ! $user->branch_id) {
                return redirect()->back()->with('error', 'Only Branch Managers with an assigned branch can access this.');
            }
            $query->where('branch_id', $branchId);
        } elseif ($user->hasDirectPermission('organogram.regional_manager') || in_array('Regional Manager', $roleNames, true)) {
            $regOfficeId = $user->employee?->branch?->regional_office_id;
            if (! $regOfficeId) {
                return redirect()->back()->with('error', 'Only Regional Managers with a linked regional office profile can access this.');
            }
            $query->where('regional_office_id', $regOfficeId);
        } elseif ($user->hasDirectPermission('organogram.zonal_manager') || in_array('Zonal Manager', $roleNames, true)) {
            $zoneId = $user->employee?->branch?->regionalOffice?->zone_id;
            if (! $zoneId) {
                return redirect()->back()->with('error', 'Only Zonal Managers with a linked zone profile can access this.');
            }
            $query->where('zone_id', $zoneId);
        }

        // HR & ED can see all

        EvaluationVisibility::constrain($query, $user);

        MonthlyListFilters::apply($request, $query, 'promotions.evaluations.index', ['search', 'status', 'form_type', 'per_page']);

        $metrics = AppraisalListQuery::summarize(clone $query, [
            'pending' => "status NOT IN ('approved', 'rejected')",
            'approved' => "status = 'approved'",
            'high_performers' => "calculated_grade IN ('excellent', 'very_good')",
        ]);

        if ($request->filled('search')) {
            $search = trim($request->input('search'));
            $query->whereHas('employee', function ($q) use ($search) {
                $q->where('pin', 'like', "%{$search}%")
                    ->orWhere('name_en', 'like', "%{$search}%")
                    ->orWhere('name_bn', 'like', "%{$search}%");
            });
        }

        if ($request->filled('status') && $request->input('status') !== 'all') {
            $query->where('status', $request->input('status'));
        }

        if ($request->filled('form_type') && $request->input('form_type') !== 'all') {
            $query->where('form_type', $request->input('form_type'));
        }

        $perPage = (int) $request->input('per_page', 15);
        if (! in_array($perPage, [10, 15, 25, 50, 100], true)) {
            $perPage = 15;
        }

        $evaluations = $query->latest()->paginate($perPage)->withQueryString();

        $evaluations->getCollection()->transform(function ($ev) use ($user) {
            $hasSigned = $ev->signatures->where('user_id', $user->id)->whereIn('action', ['forwarded', 'submitted', 'approved'])->isNotEmpty();
            $canReview = ! $hasSigned && $this->workflowService->canUserReview($user, $ev);
            $sentBackSig = $ev->signatures->where('action', 'sent_back')->last();

            $isInitiator = (int) $ev->initiator_id === (int) $user->id;
            $isStuckAtRm = $this->workflowService->initiatorMayResubmitPastRm($user, $ev);

            $ev->can_approve = $canReview && ! in_array($ev->status, ['draft', 'approved', 'rejected']);
            $ev->can_edit = (($ev->status === 'draft' || $isStuckAtRm) && $isInitiator) || ($canReview && ! in_array($ev->status, ['approved', 'rejected'])) || $user->isSuperAdmin();
            $ev->can_send_back = $canReview && ! in_array($ev->status, ['draft', 'approved', 'rejected']);
            $ev->can_delete = ($ev->status === 'draft' && $isInitiator) || $user->isSuperAdmin();
            $ev->can_submit = ($ev->status === 'draft' || $isStuckAtRm) && $isInitiator;
            $ev->has_user_signed = $hasSigned;
            $ev->sent_back_reason = $sentBackSig?->comments;
            $ev->current_stage_label = $this->workflowService->getStageLabel($ev->status);
            $ev->unsetRelation('signatures');
            AppraisalListQuery::hideNarratives($ev);

            return $ev;
        });

        return Inertia::render('sections/human-resources/evaluations/promotion/index', [
            'evaluations' => $evaluations,
            'metrics' => $metrics,
            'filters' => $request->only(['search', 'status', 'form_type', 'per_page', 'month']),
            'currentMonth' => now()->format('Y-m'),
            'canCreate' => $user->isSuperAdmin() || $user->hasPermission('promotion-evaluations.create'),
            'isSuperAdmin' => $user->isSuperAdmin(),
            'currentUserId' => $user->id,
            'userHasSignature' => $user->hasSignature(),
        ]);
    }

    public function create(Request $request)
    {
        $user = $request->user();
        $roleNames = OrganogramAccessService::mergedRoleNames($user);

        $isLineManager = $user->hasDirectPermission('branch_manager') || in_array('Branch Manager', $roleNames, true) ||
                         $user->hasDirectPermission('organogram.regional_manager') || in_array('Regional Manager', $roleNames, true) ||
                         $user->hasDirectPermission('organogram.zonal_manager') || in_array('Zonal Manager', $roleNames, true) ||
                         $user->hasDirectPermission('organogram.microfinance_director') || in_array('Director (Microfinance)', $roleNames, true) ||
                         $user->hasDirectPermission('organogram.microfinance_assistant_director') || in_array('Assistant Director (Microfinance)', $roleNames, true) ||
                         in_array('Director Finance and Accounts', $roleNames, true) || in_array('Director Finance and Account', $roleNames, true);

        if (! $isLineManager && ! $user->isSuperAdmin()) {
            return redirect()->to(MonthlyListFilters::returnUrl($request, 'promotions.evaluations.index'))->with('error', 'Only Branch Managers, Regional Managers, Zonal Managers, or Directors can create a promotion evaluation.');
        }

        if (! $user->hasSignature()) {
            return redirect()->route('settings.profile.edit')->with('error', 'পদোন্নতি মূল্যায়ন শুরু করার পূর্বে আপনার প্রোফাইলে ডিজিটাল স্বাক্ষর (Signature) আপলোড করা আবশ্যক। অনুগ্রহ করে প্রথমে স্বাক্ষর আপলোড করুন।');
        }

        if (! $user->isSuperAdmin() && $isLineManager && ! $user->employee) {
            return redirect()->to(MonthlyListFilters::returnUrl($request, 'promotions.evaluations.index'))->with('error', 'Your user account must be linked to an employee profile to create an evaluation.');
        }

        return Inertia::render('sections/human-resources/evaluations/promotion/create', [
            'listReturnUrl' => MonthlyListFilters::returnUrl($request, 'promotions.evaluations.index'),
            'employeeLookupUrl' => route('promotions.evaluations.employees.lookup'),
            'templates' => AppraisalTemplateCache::load('promotion', activeOnly: true, activeCriteriaOnly: true),
        ]);
    }

    public function lookupEmployees(Request $request)
    {
        $rows = app(AppraisalEmployeeLookup::class)->search(
            $request->user(),
            'promotion',
            (string) $request->query('q', ''),
            (int) $request->query('limit', 20),
        );

        return response()->json($rows);
    }

    public function store(Request $request)
    {
        $user = $request->user();
        if (! $user->hasSignature()) {
            return redirect()->route('settings.profile.edit')->with('error', 'পদোন্নতি মূল্যায়ন সংরক্ষণ করার পূর্বে আপনার প্রোফাইলে ডিজিটাল স্বাক্ষর (Signature) আপলোড করা আবশ্যক। অনুগ্রহ করে প্রথমে স্বাক্ষর আপলোড করুন।');
        }

        $validated = $request->validate([
            'employee_id' => 'required|exists:employees,id',
            'current_station_joining_date' => 'nullable|string',
            'service_length_current_post' => 'nullable|string',
            'education_at_joining' => 'nullable|string',
            'education_current' => 'nullable|string',
            'closing_month' => 'nullable|string',
            'members_count' => 'nullable|integer',
            'borrowers_count' => 'nullable|integer',
            'loan_balance' => 'nullable|numeric',
            'savings_balance' => 'nullable|numeric',
            'overdue_borrowers' => 'nullable|integer',
            'overdue_amount' => 'nullable|numeric',
            'otr_pct' => 'nullable|numeric',
            'par_pct' => 'nullable|numeric',
            'has_cashier' => 'nullable|boolean',
            'total_score' => 'nullable|numeric',
            'calculated_grade' => 'nullable|string|in:excellent,very_good,good,not_satisfactory',
            'strengths' => 'nullable|string',
            'weaknesses' => 'nullable|string',
            'training_need' => 'nullable|string',
            'recommendation_status' => 'nullable|string|in:recommended,consider_later,not_suitable',
            'consider_after_months' => 'nullable|integer',
            'scores' => 'nullable|array', // individual section scores
        ]);

        // 1. Strictly forbid self-evaluation
        if ($user->employee_id && (int) $validated['employee_id'] === (int) $user->employee_id) {
            return redirect()->back()->withErrors([
                'employee_id' => 'আপনি নিজের পদোন্নতি মূল্যায়ন করতে পারবেন না।',
            ])->withInput();
        }

        $employee = Employee::with('branch.regionalOffice', 'designation')->findOrFail($validated['employee_id']);

        // 2. Strictly forbid evaluating superior or peer rank
        $userLevel = $this->workflowService->getUserHierarchyLevel($user);
        if ($userLevel > 0) {
            $candTier = \App\Support\BranchOrganogram::resolveTier($employee->designation?->name);
            $candLevel = (int) ($candTier['level'] ?? 999);
            if ($candLevel <= $userLevel) {
                return redirect()->back()->withErrors([
                    'employee_id' => 'আপনি শুধুমাত্র আপনার অধীনস্থ (নিচের পদবীর) কর্মীদের পদোন্নতি মূল্যায়ন তৈরি করতে পারবেন।',
                ])->withInput();
            }
        }

        $formType = $this->workflowService->determineFormType($employee);

        $currentStationDate = null;
        if (! empty($validated['current_station_joining_date'])) {
            try {
                $currentStationDate = Carbon::createFromFormat('d/m/Y', $validated['current_station_joining_date'])->format('Y-m-d');
            } catch (\Throwable $e) {
                try {
                    $currentStationDate = Carbon::parse($validated['current_station_joining_date'])->format('Y-m-d');
                } catch (\Throwable $e2) {
                    $currentStationDate = null;
                }
            }
        }

        $evaluation = DB::transaction(function () use ($employee, $formType, $currentStationDate, $validated) {
            $evaluation = PromotionEvaluation::create([
                'employee_id' => $employee->id,
                'initiator_id' => Auth::id(),
                'branch_id' => $employee->current_branch_id,
                'regional_office_id' => $employee->branch->regional_office_id ?? null,
                'zone_id' => $employee->branch->regionalOffice->zone_id ?? null,
                'form_type' => $formType,

                'current_station_joining_date' => $currentStationDate,
                'service_length_current_post' => $validated['service_length_current_post'] ?? null,
                'education_at_joining' => $validated['education_at_joining'] ?? null,
                'education_current' => $validated['education_current'] ?? null,

                'closing_month' => $validated['closing_month'] ?? null,
                'members_count' => $validated['members_count'] ?? null,
                'borrowers_count' => $validated['borrowers_count'] ?? null,
                'loan_balance' => $validated['loan_balance'] ?? null,
                'savings_balance' => $validated['savings_balance'] ?? null,
                'overdue_borrowers' => $validated['overdue_borrowers'] ?? null,
                'overdue_amount' => $validated['overdue_amount'] ?? null,
                'otr_pct' => $validated['otr_pct'] ?? null,
                'par_pct' => $validated['par_pct'] ?? null,
                'has_cashier' => $validated['has_cashier'] ?? null,

                'total_score' => $validated['total_score'] ?? 0,
                'calculated_grade' => $validated['calculated_grade'] ?? 'not_satisfactory',

                'strengths' => $validated['strengths'] ?? null,
                'weaknesses' => $validated['weaknesses'] ?? null,
                'training_need' => $validated['training_need'] ?? null,
                'recommendation_status' => $validated['recommendation_status'] ?? 'recommended',
                'consider_after_months' => $validated['consider_after_months'] ?? null,

                'status' => 'draft',
            ]);

            foreach ($validated['scores'] ?? [] as $score) {
                $evaluation->scores()->create([
                    'section_key' => $score['section_key'],
                    'section_name' => $score['section_name'],
                    'criteria_key' => $score['criteria_key'],
                    'criteria_name' => $score['criteria_name'],
                    'max_score' => $score['max_score'],
                    'obtained_score' => $this->extractScoreValue($score),
                ]);
            }

            $evaluation->signatures()->create([
                'user_id' => Auth::id(),
                'stage' => 'initiator',
                'action' => 'drafted',
                'comments' => 'Initial Evaluation Drafted',
                'signed_at' => now(),
            ]);

            return $evaluation;
        });

        if ($this->hasIncompleteDraftFields($evaluation)) {
            return redirect()->route('promotions.evaluations.show', $evaluation)
                ->with('warning', 'খসড়া (Draft) হিসেবে এই পর্যন্ত সংরক্ষণ করা হয়েছে। তবে নিচের প্রয়োজনীয় তথ্যগুলো অসম্পূর্ণ রয়েছে — চূড়ান্ত দাখিলের আগে সেগুলো পূরণ করুন।');
        }

        return redirect()->route('promotions.evaluations.show', $evaluation)->with('success', 'Promotion evaluation draft created successfully.');
    }

    public function show(Request $request, PromotionEvaluation $evaluation)
    {
        $user = $request->user();

        $evaluation->load([
            'employee.designation',
            'employee.branch.regionalOffice.zone',
            'branch.regionalOffice.zone',
            'regionalOffice.zone',
            'zone',
            'initiator.employee.designation',
            'scores',
            ...AppraisalListQuery::signerWith(),
        ]);

        $hasSigned = $evaluation->signatures->where('user_id', $user->id)->whereIn('action', ['forwarded', 'submitted', 'approved'])->isNotEmpty();
        $canReview = ! $hasSigned && $this->workflowService->canUserReview($user, $evaluation);
        $sentBackSig = $evaluation->signatures->where('action', 'sent_back')->last();

        $isInitiator = (int) $evaluation->initiator_id === (int) $user->id;
        $isStuckAtRm = $this->workflowService->initiatorMayResubmitPastRm($user, $evaluation);

        $canEdit = (($evaluation->status === 'draft' || $isStuckAtRm) && $isInitiator)
            || ($canReview && ! in_array($evaluation->status, ['approved', 'rejected']))
            || $user->isSuperAdmin();

        $canDelete = (($evaluation->status === 'draft' && $isInitiator) || $user->isSuperAdmin());
        $canSubmit = ($evaluation->status === 'draft' || $isStuckAtRm) && $isInitiator;
        $canApprove = $canReview && ! in_array($evaluation->status, ['draft', 'approved', 'rejected']);
        $canSendBack = $canReview && ! in_array($evaluation->status, ['draft', 'approved', 'rejected']);

        \App\Services\Appraisal\AppraisalSignatureVisibility::apply($user, $evaluation);
        $sentBackSig = $evaluation->signatures->where('action', 'sent_back')->last();

        return Inertia::render('sections/human-resources/evaluations/promotion/show', [
            'listReturnUrl' => MonthlyListFilters::returnUrl($request, 'promotions.evaluations.index'),
            'evaluation' => $evaluation,
            'isSuperAdmin' => $user->isSuperAdmin(),
            'currentUserId' => $user->id,
            'userHasSignature' => $user->hasSignature(),
            'canEdit' => $canEdit,
            'canDelete' => $canDelete,
            'canSubmit' => $canSubmit,
            'canApprove' => $canApprove,
            'canSendBack' => $canSendBack,
            'hasUserSigned' => $hasSigned,
            'sentBackReason' => $sentBackSig?->comments,
            'currentStageLabel' => $this->workflowService->getStageLabel($evaluation->status),
        ]);
    }

    public function edit(Request $request, PromotionEvaluation $evaluation)
    {
        $user = $request->user();
        $isInitiator = (int) $evaluation->initiator_id === (int) $user->id;
        $isStuckAtRm = $this->workflowService->initiatorMayResubmitPastRm($user, $evaluation);

        $hasSigned = $evaluation->signatures->where('user_id', $user->id)->whereIn('action', ['forwarded', 'submitted', 'approved'])->isNotEmpty();
        $canReview = (! $hasSigned && $this->workflowService->canUserReview($user, $evaluation)) || $user->isSuperAdmin();
        $canEdit = (($evaluation->status === 'draft' || $isStuckAtRm) && $isInitiator)
            || ($canReview && ! in_array($evaluation->status, ['approved', 'rejected']))
            || $user->isSuperAdmin();

        if (! $canEdit) {
            return redirect()->route('promotions.evaluations.show', $evaluation)
                ->with('error', 'You cannot edit this evaluation at this stage.');
        }

        $evaluation->load([
            'employee.designation',
            'employee.branch.regionalOffice.zone',
            'branch.regionalOffice.zone',
            'regionalOffice.zone',
            'zone',
            'initiator.employee.designation',
            'scores',
            ...AppraisalListQuery::signerWith(),
        ]);

        $sentBackSig = $evaluation->signatures->where('action', 'sent_back')->last();

        $templates = AppraisalTemplateCache::load('promotion', activeOnly: true, activeCriteriaOnly: true);

        \App\Services\Appraisal\AppraisalSignatureVisibility::apply($user, $evaluation);
        $sentBackSig = $evaluation->signatures->where('action', 'sent_back')->last();

        return Inertia::render('sections/human-resources/evaluations/promotion/edit', [
            'listReturnUrl' => MonthlyListFilters::returnUrl($request, 'promotions.evaluations.index'),
            'evaluation' => $evaluation,
            'isReviewerEdit' => $evaluation->status !== 'draft',
            'returnComment' => $sentBackSig?->comments,
            'userHasSignature' => $user->hasSignature(),
            'templates' => $templates,
        ]);
    }

    public function update(Request $request, PromotionEvaluation $evaluation)
    {
        $user = $request->user();
        $isInitiator = (int) $evaluation->initiator_id === (int) $user->id;
        $isStuckAtRm = $this->workflowService->initiatorMayResubmitPastRm($user, $evaluation);

        $hasSigned = $evaluation->signatures->where('user_id', $user->id)->whereIn('action', ['forwarded', 'submitted', 'approved'])->isNotEmpty();
        $canReview = (! $hasSigned && $this->workflowService->canUserReview($user, $evaluation)) || $user->isSuperAdmin();
        $canEdit = (($evaluation->status === 'draft' || $isStuckAtRm) && $isInitiator)
            || ($canReview && ! in_array($evaluation->status, ['approved', 'rejected']))
            || $user->isSuperAdmin();

        if (! $canEdit) {
            return redirect()->route('promotions.evaluations.show', $evaluation)
                ->with('error', 'You cannot edit this evaluation at this stage.');
        }

        $validated = $request->validate([
            'current_station_joining_date' => 'nullable|string',
            'service_length_current_post' => 'nullable|string',
            'education_at_joining' => 'nullable|string',
            'education_current' => 'nullable|string',
            'closing_month' => 'nullable|string',
            'members_count' => 'nullable|integer',
            'borrowers_count' => 'nullable|integer',
            'loan_balance' => 'nullable|numeric',
            'savings_balance' => 'nullable|numeric',
            'overdue_borrowers' => 'nullable|integer',
            'overdue_amount' => 'nullable|numeric',
            'otr_pct' => 'nullable|numeric',
            'par_pct' => 'nullable|numeric',
            'has_cashier' => 'nullable|boolean',
            'total_score' => 'nullable|numeric',
            'calculated_grade' => 'nullable|string|in:excellent,very_good,good,not_satisfactory',
            'strengths' => 'nullable|string',
            'weaknesses' => 'nullable|string',
            'training_need' => 'nullable|string',
            'recommendation_status' => 'nullable|string|in:recommended,consider_later,not_suitable',
            'consider_after_months' => 'nullable|integer',
            'hr_financial_irregularity' => 'nullable|boolean',
            'hr_disciplinary_action' => 'nullable|boolean',
            'hr_audit_objection' => 'nullable|boolean',
            'hr_leave_without_pay' => 'nullable|boolean',
            'hr_acr_satisfactory' => 'nullable|boolean',
            'scores' => 'nullable|array',
            'submit_now' => 'nullable|boolean',
            'approve_now' => 'nullable|boolean',
            'comments' => 'nullable|string',
        ]);

        $isSubmitting = ! empty($validated['submit_now']);
        $isApproving = ! empty($validated['approve_now']);

        if ($isSubmitting || $isApproving) {
            AppraisalRequiredFields::assertInitiator($request, 'promotion', $evaluation->form_type);
        }
        if ($isApproving) {
            $actor = match ($evaluation->status) {
                'submitted_to_hr' => 'hr',
                'submitted_to_ed' => 'ed',
                default => 'reviewer',
            };
            AppraisalRequiredFields::assertActor($request, 'promotion', $actor);
        }

        if (($isSubmitting || $isApproving) && ! $user->hasSignature()) {
            return redirect()->route('settings.profile.edit')->with('error', 'পদোন্নতি মূল্যায়ন জমা বা অনুমোদন করার পূর্বে আপনার প্রোফাইলে ডিজিটাল স্বাক্ষর (Signature) আপলোড করা আবশ্যক।');
        }

        \Illuminate\Support\Facades\DB::transaction(function () use ($evaluation, $validated, $user, $isSubmitting, $isApproving, $request) {
            $newStatus = $evaluation->status;
            if ($isSubmitting) {
                $newStatus = $this->workflowService->determineNextStatus($evaluation, 'draft');
            } elseif ($isApproving) {
                $newStatus = $this->workflowService->determineNextStatus($evaluation, $evaluation->status);
            }

            $currentStationDate = null;
            if (! empty($validated['current_station_joining_date'])) {
                try {
                    $currentStationDate = Carbon::createFromFormat('d/m/Y', $validated['current_station_joining_date'])->format('Y-m-d');
                } catch (\Throwable $e) {
                    try {
                        $currentStationDate = Carbon::parse($validated['current_station_joining_date'])->format('Y-m-d');
                    } catch (\Throwable $e2) {
                        $currentStationDate = null;
                    }
                }
            }

            $originalStatus = $evaluation->status;

            $updateData = [
                'current_station_joining_date' => $currentStationDate,
                'service_length_current_post' => $validated['service_length_current_post'] ?? null,
                'education_at_joining' => $validated['education_at_joining'] ?? null,
                'education_current' => $validated['education_current'] ?? null,
                'closing_month' => $validated['closing_month'] ?? null,
                'members_count' => $validated['members_count'] ?? null,
                'borrowers_count' => $validated['borrowers_count'] ?? null,
                'loan_balance' => $validated['loan_balance'] ?? null,
                'savings_balance' => $validated['savings_balance'] ?? null,
                'overdue_borrowers' => $validated['overdue_borrowers'] ?? null,
                'overdue_amount' => $validated['overdue_amount'] ?? null,
                'otr_pct' => $validated['otr_pct'] ?? null,
                'par_pct' => $validated['par_pct'] ?? null,
                'has_cashier' => $validated['has_cashier'] ?? null,
                'total_score' => $validated['total_score'] ?? 0,
                'calculated_grade' => $validated['calculated_grade'] ?? 'not_satisfactory',
                'strengths' => $validated['strengths'] ?? null,
                'weaknesses' => $validated['weaknesses'] ?? null,
                'training_need' => $validated['training_need'] ?? null,
                'recommendation_status' => $validated['recommendation_status'] ?? 'recommended',
                'consider_after_months' => $validated['consider_after_months'] ?? null,
                'status' => $newStatus,
            ];

            if (array_key_exists('hr_financial_irregularity', $validated)) {
                $updateData['hr_financial_irregularity'] = $validated['hr_financial_irregularity'];
            }
            if (array_key_exists('hr_disciplinary_action', $validated)) {
                $updateData['hr_disciplinary_action'] = $validated['hr_disciplinary_action'];
            }
            if (array_key_exists('hr_audit_objection', $validated)) {
                $updateData['hr_audit_objection'] = $validated['hr_audit_objection'];
            }
            if (array_key_exists('hr_leave_without_pay', $validated)) {
                $updateData['hr_leave_without_pay'] = $validated['hr_leave_without_pay'];
            }
            if (array_key_exists('hr_acr_satisfactory', $validated)) {
                $updateData['hr_acr_satisfactory'] = $validated['hr_acr_satisfactory'];
            }

            $evaluation->update($updateData);

            // Sync scores
            $evaluation->scores()->delete();
            foreach ($validated['scores'] ?? [] as $score) {
                $evaluation->scores()->create([
                    'section_key' => $score['section_key'],
                    'section_name' => $score['section_name'],
                    'criteria_key' => $score['criteria_key'],
                    'criteria_name' => $score['criteria_name'],
                    'max_score' => $score['max_score'],
                    'obtained_score' => $this->extractScoreValue($score),
                ]);
            }

            if ($isSubmitting) {
                $comments = ! empty($validated['comments'])
                    ? $validated['comments']
                    : match ($newStatus) {
                        'submitted_to_director' => 'Evaluation submitted to Director (Microfinance)',
                        'submitted_to_director_fa' => 'Evaluation submitted to Director (Finance & Accounts)',
                        'submitted_to_hr' => 'Evaluation submitted to HR Department',
                        'submitted_to_zm' => 'Evaluation submitted to Zonal Manager',
                        default => 'Evaluation submitted to Regional Manager',
                    };
                $evaluation->signatures()->create([
                    'user_id' => $user->id,
                    'stage' => 'initiator',
                    'action' => 'submitted',
                    'comments' => $comments,
                    'signed_at' => now(),
                ]);
            } elseif ($isApproving) {
                $stage = $this->workflowService->determineStageRole($originalStatus);
                $comment = ! empty($request->input('comments')) ? $request->input('comments') : 'সুপারিশ ও স্বাক্ষরসহ সংশোধনপূর্বক অনুমোদন করা হলো।';
                $evaluation->signatures()->create([
                    'user_id' => $user->id,
                    'stage' => $stage,
                    'action' => 'forwarded',
                    'comments' => $comment,
                    'signed_at' => now(),
                ]);
            }
        });

        if ($isSubmitting) {
            $this->workflowService->notifyStakeholders($evaluation, 'submitted');
        } elseif ($isApproving) {
            $this->workflowService->notifyStakeholders($evaluation, 'forwarded');
        }

        $msg = 'মূল্যায়নের পরিবর্তনসমূহ সফলভাবে সংরক্ষণ করা হয়েছে।';
        if ($isSubmitting) {
            $stageLabel = $this->workflowService->getStageLabel($newStatus, 'bn');
            $msg = "মূল্যায়নটি সফলভাবে দাখিল করা হয়েছে ({$stageLabel})।";
        } elseif ($isApproving) {
            $msg = 'মূল্যায়নটি সফলভাবে সংশোধনপূর্বক অনুমোদন ও পরবর্তী স্তরে অগ্রবর্তী করা হয়েছে।';
        }

        if (! $isSubmitting && ! $isApproving && $this->hasIncompleteDraftFields($evaluation)) {
            return redirect()->route('promotions.evaluations.show', $evaluation)
                ->with('warning', 'খসড়া (Draft) হিসেবে এই পর্যন্ত সংরক্ষণ করা হয়েছে। তবে নিচের প্রয়োজনীয় তথ্যগুলো অসম্পূর্ণ রয়েছে — চূড়ান্ত দাখিলের আগে সেগুলো পূরণ করুন।');
        }

        return redirect()->route('promotions.evaluations.show', $evaluation)->with('success', $msg);
    }

    public function resetWorkflow(Request $request, PromotionEvaluation $evaluation)
    {
        return $this->resetAppraisalWorkflow($request, $evaluation);
    }

    public function destroy(Request $request, PromotionEvaluation $evaluation)
    {
        $user = $request->user();

        $canDelete = $user->isSuperAdmin() || ($evaluation->status === 'draft' && $evaluation->initiator_id === $user->id);
        if (! $canDelete) {
            return redirect()->back()->with('error', 'You cannot delete this evaluation once it has been submitted.');
        }

        \App\Support\ConfirmedPassword::validate($request);

        $evaluation->scores()->delete();
        $evaluation->signatures()->delete();
        $evaluation->delete();

        return redirect()->to(MonthlyListFilters::returnUrl($request, 'promotions.evaluations.index'))->with('success', 'Promotion evaluation deleted successfully.');
    }

    public function print(Request $request, PromotionEvaluation $evaluation)
    {
        $evaluation->load([
            'employee.designation',
            'employee.branch.regionalOffice.zone',
            'branch.regionalOffice.zone',
            'regionalOffice.zone',
            'zone',
            'initiator.employee.designation',
            'scores',
            ...AppraisalListQuery::signerWith(),
        ]);

        \App\Services\Appraisal\AppraisalSignatureVisibility::apply($request->user(), $evaluation);

        return Inertia::render('sections/human-resources/evaluations/promotion/print', [
            'evaluation' => $evaluation,
        ]);
    }

    public function forward(Request $request, PromotionEvaluation $evaluation)
    {
        $user = $request->user();

        if (! $user->hasSignature()) {
            return redirect()->route('settings.profile.edit')->with('error', 'পদোন্নতি মূল্যায়ন অনুমোদন বা অগ্রবর্তী করার পূর্বে আপনার প্রোফাইলে ডিজিটাল স্বাক্ষর (Signature) আপলোড করা আবশ্যক। অনুগ্রহ করে প্রথমে স্বাক্ষর আপলোড করুন।');
        }

        $isInitiator = (int) $evaluation->initiator_id === (int) $user->id;
        $isStuckAtRm = $this->workflowService->initiatorMayResubmitPastRm($user, $evaluation);

        if ($evaluation->status === 'draft' || $isStuckAtRm) {
            if (! $isInitiator) {
                return redirect()->back()->with('error', 'শুধুমাত্র মূল্যায়নটির স্রষ্টা (Creator) এটি দাখিল করতে পারবেন।');
            }
        } else {
            if (! $this->workflowService->canUserReview($user, $evaluation)) {
                return redirect()->back()->with('error', 'আপনার এই স্তরে মূল্যায়ন পর্যালোচনা বা অনুমোদন করার অনুমতি নেই।');
            }
        }

        if ($evaluation->status === 'draft' || $isStuckAtRm) {
            AppraisalRequiredFields::assertStored('promotion', $evaluation);
        } elseif ($evaluation->status === 'submitted_to_hr') {
            AppraisalRequiredFields::assertActor($request, 'promotion', 'hr');
        } elseif ($evaluation->status === 'submitted_to_ed') {
            AppraisalRequiredFields::assertActor($request, 'promotion', 'ed');
        } else {
            AppraisalRequiredFields::assertActor($request, 'promotion', 'reviewer');
        }

        if ($evaluation->status === 'submitted_to_hr') {
            $validated = $request->validate([
                'hr_financial_irregularity' => 'required|boolean',
                'hr_disciplinary_action' => 'required|boolean',
                'hr_audit_objection' => 'required|boolean',
                'hr_leave_without_pay' => 'required|boolean',
                'hr_acr_satisfactory' => 'required|boolean',
                'comments' => 'required|string',
            ]);
            $this->workflowService->hrVerify($evaluation, $user, $validated, trim((string) $request->input('comments')));

            return redirect()->back()->with('success', 'মূল্যায়নটির ব্যক্তিগত ফাইল পর্যবেক্ষণপূর্বক এইচআর যাচাই সম্পন্ন করে নির্বাহী পরিচালক (ED) বরাবর অগ্রবর্তী করা হয়েছে।');
        }

        if ($evaluation->status === 'submitted_to_ed') {
            $isApproved = $request->boolean('is_approved');
            $this->workflowService->edApprove($evaluation, $user, trim((string) $request->input('comments')), $isApproved);

            return redirect()->back()->with('success', $isApproved ? 'পদোন্নতি মূল্যায়নটি সফলভাবে চূড়ান্ত অনুমোদন দেওয়া হয়েছে।' : 'পদোন্নতি মূল্যায়নটি নামঞ্জুর করা হয়েছে।');
        }

        $isSubmitStage = $evaluation->status === 'draft' || $isStuckAtRm;
        $request->validate([
            'comments' => $isSubmitStage ? 'nullable|string' : 'required|string',
            'recommendation_status' => $isSubmitStage ? 'nullable|string' : 'required|string',
            'consider_after_months' => 'nullable|integer',
        ]);

        $nextStatus = $this->workflowService->determineNextStatus($evaluation, $isStuckAtRm ? 'draft' : $evaluation->status);
        $comments = $isSubmitStage
            ? (trim((string) $request->input('comments', '')) !== ''
                ? trim((string) $request->input('comments'))
                : match ($nextStatus) {
                    'submitted_to_director' => 'মূল্যায়নটি পরিচালক (মাইক্রোফাইন্যান্স) বরাবর দাখিল করা হয়েছে।',
                    'submitted_to_director_fa' => 'মূল্যায়নটি পরিচালক (অর্থ ও হিসাব) বরাবর দাখিল করা হয়েছে।',
                    'submitted_to_hr' => 'মূল্যায়নটি মানবসম্পদ বিভাগ (HR) বরাবর দাখিল করা হয়েছে।',
                    'submitted_to_zm' => 'মূল্যায়নটি জোনাল ম্যানেজার (ZM) বরাবর দাখিল করা হয়েছে।',
                    default => 'মূল্যায়নটি আঞ্চলিক ব্যবস্থাপক (RM) বরাবর দাখিল করা হয়েছে।',
                })
            : trim((string) $request->input('comments'));

        if ($isStuckAtRm) {
            $this->workflowService->resubmitPastRm($evaluation, $user, $comments);
        } else {
            $this->workflowService->forward(
                $evaluation,
                $user,
                $comments,
                $request->recommendation_status,
                $request->consider_after_months
            );
        }

        $nextStageLabel = $this->workflowService->getStageLabel($evaluation->fresh()->status, 'bn');
        $msg = $evaluation->fresh()->status === 'approved'
            ? 'পদোন্নতি মূল্যায়নটি সফলভাবে চূড়ান্ত অনুমোদন দেওয়া হয়েছে।'
            : "মূল্যায়নটি সফলভাবে পরবর্তী স্তরে ({$nextStageLabel}) অগ্রবর্তী করা হয়েছে।";

        return redirect()->back()->with('success', $msg);
    }

    public function sendBack(Request $request, PromotionEvaluation $evaluation)
    {
        $user = $request->user();

        if (! $this->workflowService->canUserReview($user, $evaluation)) {
            return redirect()->back()->with('error', 'আপনার এই মূল্যায়নটি সংশোধনের জন্য ফেরত পাঠানোর অনুমতি নেই।');
        }

        $request->validate([
            'comments' => 'required|string',
        ]);

        $this->workflowService->sendBack($evaluation, $user, $request->comments);

        return redirect()->back()->with('success', 'মূল্যায়নটি সফলভাবে সংশোধনের জন্য স্রষ্টার (Creator) নিকট ফেরত পাঠানো হয়েছে।');
    }

    public function hrVerify(Request $request, PromotionEvaluation $evaluation)
    {
        $user = $request->user();

        if (! $user->hasSignature()) {
            return redirect()->route('settings.profile.edit')->with('error', 'পদোন্নতি মূল্যায়ন যাচাই করার পূর্বে আপনার প্রোফাইলে ডিজিটাল স্বাক্ষর (Signature) আপলোড করা আবশ্যক। অনুগ্রহ করে প্রথমে স্বাক্ষর আপলোড করুন।');
        }

        AppraisalRequiredFields::assertActor($request, 'promotion', 'hr');

        $validated = $request->validate([
            'hr_financial_irregularity' => 'required|boolean',
            'hr_disciplinary_action' => 'required|boolean',
            'hr_audit_objection' => 'required|boolean',
            'hr_leave_without_pay' => 'required|boolean',
            'hr_acr_satisfactory' => 'required|boolean',
            'comments' => 'required|string',
        ]);

        $this->workflowService->hrVerify($evaluation, $user, $validated, trim((string) $request->input('comments')));

        return redirect()->back()->with('success', 'মূল্যায়নটির ব্যক্তিগত ফাইল পর্যবেক্ষণপূর্বক এইচআর যাচাই সম্পন্ন করে নির্বাহী পরিচালক (ED) বরাবর অগ্রবর্তী করা হয়েছে।');
    }

    public function edApprove(Request $request, PromotionEvaluation $evaluation)
    {
        $user = $request->user();

        if (! $user->hasSignature()) {
            return redirect()->route('settings.profile.edit')->with('error', 'পদোন্নতি মূল্যায়নে চূড়ান্ত সিদ্ধান্ত প্রদানের পূর্বে আপনার প্রোফাইলে ডিজিটাল স্বাক্ষর (Signature) আপলোড করা আবশ্যক। অনুগ্রহ করে প্রথমে স্বাক্ষর আপলোড করুন।');
        }

        if ($evaluation->status !== 'submitted_to_ed') {
            return redirect()->back()->with('error', 'এই মূল্যায়নটি বর্তমানে নির্বাহী পরিচালকের অনুমোদনের স্তরে নেই।');
        }

        if (! $this->workflowService->canUserReview($user, $evaluation)) {
            return redirect()->back()->with('error', 'আপনার এই স্তরে মূল্যায়ন পর্যালোচনা বা অনুমোদন করার অনুমতি নেই।');
        }

        AppraisalRequiredFields::assertActor($request, 'promotion', 'ed');

        $request->validate([
            'comments' => 'required|string',
            'is_approved' => 'required|boolean',
        ]);

        $this->workflowService->edApprove($evaluation, $user, trim((string) $request->input('comments')), $request->boolean('is_approved'));

        return redirect()->back()->with('success', $request->boolean('is_approved') ? 'পদোন্নতি মূল্যায়নটি সফলভাবে চূড়ান্ত অনুমোদন দেওয়া হয়েছে।' : 'পদোন্নতি মূল্যায়নটি নামঞ্জুর করা হয়েছে।');
    }

    public function correctComment(Request $request, PromotionEvaluation $evaluation, PromotionEvaluationSignature $signature)
    {
        return $this->correctSignatureComment($request, $signature, (int) $evaluation->id, 'promotion_evaluation_id');
    }

    /**
     * Extract numeric score or null when a scorecard criterion was left unentered in a draft.
     */
    private function extractScoreValue(array $score): ?float
    {
        $raw = $score['raw_input'] ?? null;
        if (array_key_exists('entered', $score) && ! $score['entered'] && (is_null($raw) || trim((string) $raw) === '')) {
            return null;
        }

        if (! array_key_exists('obtained_score', $score) || $score['obtained_score'] === null || $score['obtained_score'] === '') {
            return null;
        }

        return (float) $score['obtained_score'];
    }

    private function hasIncompleteDraftFields(PromotionEvaluation $evaluation): bool
    {
        try {
            AppraisalRequiredFields::assertStored('promotion', $evaluation);

            return false;
        } catch (ValidationException) {
            return true;
        }
    }
}
