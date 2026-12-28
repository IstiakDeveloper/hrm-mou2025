import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

const _view = 'employee-loan.view';
const _create = 'employee-loan.create';
const _edit = 'employee-loan.edit';
const _delete = 'employee-loan.delete';

const _money = ValueFormat.money;

// ---------------------------------------------------------------- conditions

bool _status(Record r, String status) => r['status'] == status;
bool _isDraft(Record r) => _status(r, 'draft');
bool _isPending(Record r) => _status(r, 'pending');
bool _isActive(Record r) => _status(r, 'active');
bool _isCancelled(Record r) => _status(r, 'cancelled');
bool _isEditable(Record r) => _isDraft(r) || _isPending(r);
bool _isMotorcycle(Record r) => r['loan_type'] == 'motorcycle_loan' || readPath(r, 'official_form.form') == 'motorcycle' || readPath(r, 'form.form') == 'motorcycle';

bool _myMotorcycleDraft(Record r) => _isDraft(r) && r['mine'] != false && _isMotorcycle(r);
bool _myPfDraft(Record r) => _isDraft(r) && r['mine'] != false && !_isMotorcycle(r);

bool _waitingForMe(Record r) => readPath(r, 'review.can_act') == true;
String _stage(Record r) => '${readPath(r, 'review.stage') ?? ''}';

/// HR gives the final yes on a PF loan; the Executive Director does on a motorcycle loan.
bool _isFinalStage(Record r) => _stage(r) == 'ed' || (_stage(r) == 'hr' && !_isMotorcycle(r));
bool _canRecommend(Record r) => _waitingForMe(r) && _stage(r) != 'accounts' && !_isFinalStage(r);
bool _canGiveApproval(Record r) => _waitingForMe(r) && _isFinalStage(r);
bool _canPayOut(Record r) => _waitingForMe(r) && _stage(r) == 'accounts';

bool _approvePlain(Record r) => _isPending(r) && !_isMotorcycle(r);
bool _isEmployeeChannel(Record r) => r['channel'] == 'employee';
bool _approveMotorcycle(Record r) => _isPending(r) && _isMotorcycle(r) && _isEmployeeChannel(r);
bool _approveDeskMotorcycle(Record r) => _isPending(r) && _isMotorcycle(r) && !_isEmployeeChannel(r);
bool _isApprovedUnpaid(Record r) => (r['status'] == null || _status(r, 'approved')) && r['employee_loan_id'] == null;
bool _canCancelApproved(Record r) => _status(r, 'approved') && r['employee_loan_id'] == null;
bool _canReset(Record r) => !_isDraft(r) && !_status(r, 'disbursed') && r['employee_loan_id'] == null;

bool _hasDue(Record r) {
  final schedule = r['schedule'];
  return _isActive(r) && schedule is List && schedule.any((row) => row is Map && (row['status'] == 'pending' || row['status'] == 'scheduled'));
}

bool _canRollbackLoan(Record r) => _isCancelled(r) && r['can_rollback'] == true;
bool _canRollbackBatch(Record r) => r['can_rollback'] == true && r['is_rolled_back'] != true;
bool _hasLoans(Record r) => r['loans'] is List && (r['loans'] as List).isNotEmpty;
bool _notManual(Record r) => r['items'] is List && (r['items'] as List).any((row) => row is Map && row['use_manual_terms'] != true);
bool _usesManualTerms(Record values) => values['use_manual_terms'] == true;

// ---------------------------------------------------------------- visibility

bool _superAdmin(Access a) => a.isSuperAdmin;
bool _notSuperAdmin(Access a) => !a.isSuperAdmin;
bool _editor(Access a) => a.canWrite(_edit);
bool _viewerOnly(Access a) => !a.canWrite(_edit);
bool _mayLookUp(Access a) => a.can('employees.view') || a.can('attendance.view') || a.can('reports.view');

/// The website opens this page only to Accounts and Super Admin, never to HR.
bool _accountsDesk(Access a) => a.isSuperAdmin || (a.canWrite(_edit) && !a.can('final-clearances.hr'));

// ---------------------------------------------------------------- option labels

String _loanLabel(Record r) => '${r['employee_label']} · ${r['loan_number']} · ${r['loan_type_label'] ?? r['policy_name'] ?? ''} · বাকি ${money(r['outstanding_balance'])}';
String _committeeLabel(Record r) => '${r['committee_name']}';
String _employeeLabel(Record r) => '${r['pin'] ?? ''} — ${r['name_en'] ?? r['name_bn'] ?? ''}';
String _selfPolicyLabel(Record r) => (r['total_installments'] is num && r['total_installments'] as num > 0) ? '${r['name']} · ${bn(r['total_installments'])} কিস্তি' : '${r['name']}';
String _limitPolicyLabel(Record r) => '${r['name']} · ${money(r['min_amount'])} থেকে ${money(r['max_amount'])}';
String _migrationItemLabel(Record r) => '${r['employee_label']} · ${r['policy_name'] ?? ''} · বাকি ${money(r['outstanding_total'])}';

// ---------------------------------------------------------------- shared options

const _loanStatus = [Option('all', 'সব'), Option('active', 'চালু'), Option('completed', 'পরিশোধিত'), Option('cancelled', 'বাতিল')];
const _loanTypes = [Option('all', 'সব'), Option('pf_loan', 'PF ঋণ'), Option('motorcycle_loan', 'মোটরসাইকেল ঋণ'), Option('laptop_loan', 'ল্যাপটপ ঋণ'), Option('housing_loan', 'গৃহ ঋণ'), Option('other', 'অন্যান্য')];
const _methods = [Option('reducing', 'ক্রমহ্রাসমান (Reducing)'), Option('flat', 'সমান হার (Flat)')];

// ---------------------------------------------------------------- shared sections

const _scheduleSection = SectionSpec('কিস্তির তালিকা', listPath: 'schedule', itemTitle: 'scheduled_month', itemValues: [
  ValueSpec('installment_no', 'কিস্তি নম্বর'),
  ValueSpec('due_date', 'দেওয়ার তারিখ'),
  ValueSpec('principal_amount', 'আসল', format: _money),
  ValueSpec('service_charge_amount', 'সার্ভিস চার্জ', format: _money),
  ValueSpec('total_amount', 'কিস্তি', format: _money),
  ValueSpec('paid_amount', 'পরিশোধ', format: _money),
  ValueSpec('paid_at', 'পরিশোধের তারিখ'),
  ValueSpec('balance_total', 'এরপর বাকি', format: _money),
  ValueSpec('status', 'অবস্থা', format: ValueFormat.status),
]);

const _loanSections = [
  SectionSpec('ঋণের হিসাব', values: [
    ValueSpec('principal_amount', 'ঋণের পরিমাণ', format: _money),
    ValueSpec('service_charge_amount', 'সার্ভিস চার্জ', format: _money),
    ValueSpec('total_payable', 'মোট পরিশোধযোগ্য', format: _money),
    ValueSpec('installment_amount', 'মাসিক কিস্তি', format: _money),
    ValueSpec('installment_count', 'মোট কিস্তি'),
    ValueSpec('paid_installments', 'পরিশোধিত কিস্তি'),
  ]),
  SectionSpec('পরিশোধ ও বাকি', values: [
    ValueSpec('recovered_principal', 'আসল আদায়', format: _money),
    ValueSpec('recovered_service_charge', 'সার্ভিস চার্জ আদায়', format: _money),
    ValueSpec('outstanding_principal', 'আসল বাকি', format: _money),
    ValueSpec('outstanding_service_charge', 'সার্ভিস চার্জ বাকি', format: _money),
    ValueSpec('outstanding_balance', 'মোট বাকি', format: _money),
  ]),
  SectionSpec('অন্যান্য তথ্য', values: [
    ValueSpec('employee.label', 'কর্মী'),
    ValueSpec('employee.branch', 'শাখা'),
    ValueSpec('employee.department', 'বিভাগ'),
    ValueSpec('employee.designation', 'পদবি'),
    ValueSpec('policy.name', 'ঋণের নীতি'),
    ValueSpec('disbursement_date', 'প্রদানের তারিখ'),
    ValueSpec('first_installment_date', 'প্রথম কিস্তি'),
    ValueSpec('reference_no', 'রেফারেন্স'),
    ValueSpec('notes', 'মন্তব্য'),
  ]),
  _scheduleSection,
];

const _timelineSection = SectionSpec('আবেদন কোন ধাপে', listPath: 'timeline', itemTitle: 'label', itemValues: [
  ValueSpec('holders', 'এখন যাঁর কাছে'),
  ValueSpec('actor', 'যিনি করেছেন'),
  ValueSpec('at', 'সময়'),
  ValueSpec('note', 'মন্তব্য'),
]);

/// The official form differs by loan type, so each row reads whichever field exists.
const _selfApplicationSections = [
  SectionSpec('আবেদন', values: [
    ValueSpec('application_date', 'আবেদনের তারিখ'),
    ValueSpec('policy_name', 'ঋণের ধরন'),
    ValueSpec('applied_amount', 'আবেদনের পরিমাণ', format: _money),
    ValueSpec('form.amount_in_words', 'কথায়'),
    ValueSpec('form.purpose|form.reason', 'ঋণের কারণ'),
    ValueSpec('rejection_reason', 'বাতিলের কারণ'),
  ]),
  SectionSpec('আবেদনকারী', values: [
    ValueSpec('form.name', 'নাম'),
    ValueSpec('form.pin', 'PIN'),
    ValueSpec('form.designation', 'পদবি'),
    ValueSpec('form.workplace|form.address', 'কর্মস্থল / ঠিকানা'),
    ValueSpec('form.joining_date', 'যোগদান'),
    ValueSpec('form.previous_count|form.previous_details', 'আগের ঋণ'),
  ]),
  SectionSpec('আমার করণীয়', values: [
    ValueSpec('review.can_act', 'আমার সিদ্ধান্তের অপেক্ষায়', format: ValueFormat.yesNo),
    ValueSpec('review.stage_label', 'বর্তমান ধাপ'),
    ValueSpec('review.has_signature', 'প্রোফাইলে সিল ও স্বাক্ষর আছে', format: ValueFormat.yesNo),
  ]),
  _timelineSection,
];

const _applicationSections = [
  SectionSpec('আবেদন', values: [
    ValueSpec('employee.label', 'কর্মী'),
    ValueSpec('employee.branch', 'শাখা'),
    ValueSpec('employee.department', 'বিভাগ'),
    ValueSpec('employee.designation', 'পদবি'),
    ValueSpec('application_date', 'আবেদনের তারিখ'),
    ValueSpec('policy.name', 'ঋণের নীতি'),
    ValueSpec('committee_name', 'কমিটি'),
    ValueSpec('loan_cycle_label', 'কততম ঋণ'),
    ValueSpec('notes', 'মন্তব্য'),
    ValueSpec('rejection_reason', 'বাতিলের কারণ'),
  ]),
  SectionSpec('হিসাব', values: [
    ValueSpec('applied_amount', 'আবেদনের পরিমাণ', format: _money),
    ValueSpec('principal_amount', 'ঋণের পরিমাণ', format: _money),
    ValueSpec('service_charge_amount', 'সার্ভিস চার্জ', format: _money),
    ValueSpec('total_payable', 'মোট পরিশোধযোগ্য', format: _money),
    ValueSpec('installment_amount_monthly', 'মাসিক কিস্তি', format: _money),
    ValueSpec('total_installments', 'মোট কিস্তি'),
    ValueSpec('rate_yearly', 'বার্ষিক হার', format: ValueFormat.percent),
  ]),
  SectionSpec('অনুমোদন ও প্রদান', values: [
    ValueSpec('approver_name', 'অনুমোদনকারী'),
    ValueSpec('approved_at', 'অনুমোদনের সময়'),
    ValueSpec('disbursed_at', 'প্রদানের সময়'),
    ValueSpec('loan_number', 'ঋণ নম্বর'),
  ]),
  _timelineSection,
];

// ---------------------------------------------------------------- review steps

const _comments = FieldSpec('comments', 'মন্তব্য ও সুপারিশ', kind: FieldKind.multiline, required: true);

const _reviewActions = [
  ActionSpec(
    id: 'recommend',
    label: 'সুপারিশ করে পাঠান',
    path: 'employee/loan/applications/{id}/forward',
    icon: Icons.forward_outlined,
    primary: true,
    when: _canRecommend,
    fields: [_comments],
    confirm: 'আপনার সুপারিশ, সিল ও স্বাক্ষরসহ আবেদনটি পরের ধাপে যাবে।',
  ),
  ActionSpec(
    id: 'final-approve',
    label: 'অনুমোদন করুন',
    path: 'employee/loan/applications/{id}/forward',
    icon: Icons.verified_outlined,
    primary: true,
    when: _canGiveApproval,
    fields: [_comments],
    confirm: 'ঋণের আবেদনটি অনুমোদিত হবে এবং টাকা দেওয়ার জন্য হিসাব বিভাগে যাবে।',
  ),
  ActionSpec(
    id: 'pay-out',
    label: 'ঋণ প্রদান করুন',
    path: 'employee/loan/applications/{id}/forward',
    icon: Icons.payments_outlined,
    primary: true,
    when: _canPayOut,
    fields: [
      FieldSpec('approved_amount', 'অনুমোদিত পরিমাণ', kind: FieldKind.money, required: true, min: 1, initialFrom: 'applied_amount', help: 'আবেদনের পরিমাণের বেশি দেওয়া যাবে না।'),
      FieldSpec('disbursement_date', 'প্রদানের তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
      _comments,
    ],
    confirm: 'জমা দিলে এই কর্মীর নামে ঋণ চালু হবে, কিস্তির তালিকা তৈরি হবে এবং বেতন থেকে কিস্তি কাটা শুরু হবে।',
  ),
  ActionSpec(
    id: 'send-back',
    label: 'আবেদনকারীর কাছে ফেরত দিন',
    path: 'employee/loan/applications/{id}/send-back',
    icon: Icons.undo,
    destructive: true,
    when: _waitingForMe,
    fields: [FieldSpec('comments', 'ফেরত পাঠানোর কারণ', kind: FieldKind.multiline, required: true)],
    confirm: 'আবেদনটি খসড়া হয়ে আবেদনকারীর কাছে ফিরে যাবে।',
  ),
];

// ---------------------------------------------------------------- own applications

const _pfCreatePage = 'employee/loan/applications/create';
const _motorcycleCreatePage = 'employee/loan/applications/motorcycle/create';

const _pfFields = [
  FieldSpec('loan_policy_id', 'কিস্তির মেয়াদ', kind: FieldKind.select, required: true, optionsFrom: 'policies', optionLabel: _selfPolicyLabel, initialFrom: 'saved_draft.loan_policy_id|policies.0.id'),
  FieldSpec('applied_amount', 'আবেদনের পরিমাণ', kind: FieldKind.money, required: true, min: 0, initialFrom: 'saved_draft.applied_amount', help: 'PF ব্যালেন্সের নির্ধারিত অংশের বেশি হলে আবেদন জমা হবে না।'),
  FieldSpec('amount_in_words', 'টাকার পরিমাণ কথায়', required: true, initialFrom: 'saved_draft.amount_in_words'),
  FieldSpec('reason', 'ঋণ নেওয়ার কারণ', kind: FieldKind.multiline, required: true, initialFrom: 'saved_draft.reason|draft.reason'),
  FieldSpec('address', 'ঠিকানা', kind: FieldKind.multiline, required: true, initialFrom: 'saved_draft.address|draft.address'),
  FieldSpec('previous_details', 'আগের ঋণের বিবরণ', initialFrom: 'saved_draft.previous_details|draft.previous_details'),
  FieldSpec('previous_settled', 'আগের ঋণ কবে শোধ হয়েছে', initialFrom: 'saved_draft.previous_settled|draft.previous_settled'),
  FieldSpec('previous_last_paid_on', 'শেষ কিস্তি দেওয়ার তারিখ', initialFrom: 'saved_draft.previous_last_paid_on|draft.previous_last_paid_on'),
  FieldSpec('previous_remaining', 'আগের ঋণের বাকি', initialFrom: 'saved_draft.previous_remaining|draft.previous_remaining'),
];

/// A draft may be incomplete, so nothing is required here.
const _pfDraftFields = [
  FieldSpec('loan_policy_id', 'কিস্তির মেয়াদ', kind: FieldKind.select, optionsFrom: 'policies', optionLabel: _selfPolicyLabel, initialFrom: 'saved_draft.loan_policy_id|policies.0.id'),
  FieldSpec('applied_amount', 'আবেদনের পরিমাণ', kind: FieldKind.money, min: 0, initialFrom: 'saved_draft.applied_amount'),
  FieldSpec('amount_in_words', 'টাকার পরিমাণ কথায়', initialFrom: 'saved_draft.amount_in_words'),
  FieldSpec('reason', 'ঋণ নেওয়ার কারণ', kind: FieldKind.multiline, initialFrom: 'saved_draft.reason|draft.reason'),
  FieldSpec('address', 'ঠিকানা', kind: FieldKind.multiline, initialFrom: 'saved_draft.address|draft.address'),
  FieldSpec('previous_details', 'আগের ঋণের বিবরণ', initialFrom: 'saved_draft.previous_details|draft.previous_details'),
  FieldSpec('previous_settled', 'আগের ঋণ কবে শোধ হয়েছে', initialFrom: 'saved_draft.previous_settled|draft.previous_settled'),
  FieldSpec('previous_last_paid_on', 'শেষ কিস্তি দেওয়ার তারিখ', initialFrom: 'saved_draft.previous_last_paid_on|draft.previous_last_paid_on'),
  FieldSpec('previous_remaining', 'আগের ঋণের বাকি', initialFrom: 'saved_draft.previous_remaining|draft.previous_remaining'),
];

const _motorcycleFields = [
  FieldSpec('loan_policy_id', 'কিস্তির মেয়াদ', kind: FieldKind.select, required: true, optionsFrom: 'policies', optionLabel: _selfPolicyLabel, initialFrom: 'saved_draft.loan_policy_id|policies.0.id'),
  FieldSpec('applied_amount', 'আবেদনের পরিমাণ', kind: FieldKind.money, required: true, min: 0, initialFrom: 'saved_draft.applied_amount', help: 'পদ অনুযায়ী সর্বোচ্চ সীমার বেশি হলে আবেদন জমা হবে না।'),
  FieldSpec('amount_in_words', 'টাকার পরিমাণ কথায়', required: true, initialFrom: 'saved_draft.amount_in_words'),
  FieldSpec('purpose', 'ঋণ নেওয়ার উদ্দেশ্য', kind: FieldKind.multiline, required: true, initialFrom: 'saved_draft.purpose'),
  FieldSpec('date', 'ফরমের তারিখ', initialFrom: 'saved_draft.date|draft.date', help: 'দিন/মাস/বছর'),
];

const _motorcycleDraftFields = [
  FieldSpec('loan_policy_id', 'কিস্তির মেয়াদ', kind: FieldKind.select, optionsFrom: 'policies', optionLabel: _selfPolicyLabel, initialFrom: 'saved_draft.loan_policy_id|policies.0.id'),
  FieldSpec('applied_amount', 'আবেদনের পরিমাণ', kind: FieldKind.money, min: 0, initialFrom: 'saved_draft.applied_amount'),
  FieldSpec('amount_in_words', 'টাকার পরিমাণ কথায়', initialFrom: 'saved_draft.amount_in_words'),
  FieldSpec('purpose', 'ঋণ নেওয়ার উদ্দেশ্য', kind: FieldKind.multiline, initialFrom: 'saved_draft.purpose'),
  FieldSpec('date', 'ফরমের তারিখ', initialFrom: 'saved_draft.date|draft.date', help: 'দিন/মাস/বছর'),
];

const _pfSubmitNote = 'আবেদনটি মানবসম্পদ (HR) বিভাগে যাবে। জমা দেওয়ার পর আর বদলানো যাবে না।';
const _motorcycleSubmitNote = 'আবেদনটি সুপারিশের জন্য যাবে। জমা দেওয়ার পর আর বদলানো যাবে না।';

const myLoanApplications = ResourceSpec(
  id: 'my-loan-applications',
  title: 'আমার ঋণের আবেদন',
  path: 'employee/loan/applications',
  icon: Icons.edit_document,
  listProp: 'applications',
  titlePath: 'employee_label',
  subtitlePaths: ['application_number', 'policy_name'],
  statusPath: 'status',
  amountPath: 'applied_amount',
  searchParam: null,
  facts: [
    ValueSpec('application_date', 'তারিখ'),
    ValueSpec('installment_amount_monthly', 'মাসিক কিস্তি', format: _money),
    ValueSpec('total_installments', 'মোট কিস্তি'),
    ValueSpec('stage_label', 'এখন যেখানে'),
  ],
  detailPath: 'employee/loan/applications/{id}',
  detailProp: 'application',
  sections: _selfApplicationSections,
  create: ActionSpec(
    id: 'pf-submit',
    label: 'PF ঋণের আবেদন',
    path: 'employee/loan/applications',
    icon: Icons.add,
    formPath: _pfCreatePage,
    fields: _pfFields,
    fixed: {'save_draft': false},
    confirm: _pfSubmitNote,
  ),
  pageActions: [
    ActionSpec(
      id: 'motorcycle-submit',
      label: 'মোটরসাইকেল ঋণের আবেদন',
      path: 'employee/loan/applications/motorcycle',
      icon: Icons.two_wheeler,
      formPath: _motorcycleCreatePage,
      fields: _motorcycleFields,
      fixed: {'save_draft': false},
      confirm: _motorcycleSubmitNote,
    ),
    ActionSpec(
      id: 'pf-draft',
      label: 'PF ঋণের খসড়া রাখুন',
      path: 'employee/loan/applications',
      icon: Icons.save_outlined,
      formPath: _pfCreatePage,
      fields: _pfDraftFields,
      fixed: {'save_draft': true},
    ),
    ActionSpec(
      id: 'motorcycle-draft',
      label: 'মোটরসাইকেল ঋণের খসড়া রাখুন',
      path: 'employee/loan/applications/motorcycle',
      icon: Icons.save_outlined,
      formPath: _motorcycleCreatePage,
      fields: _motorcycleDraftFields,
      fixed: {'save_draft': true},
    ),
  ],
  actions: [
    ActionSpec(
      id: 'continue-pf',
      label: 'সংশোধন করে জমা দিন',
      path: 'employee/loan/applications',
      icon: Icons.send_outlined,
      primary: true,
      when: _myPfDraft,
      formPath: _pfCreatePage,
      fields: _pfFields,
      fixed: {'save_draft': false},
      confirm: _pfSubmitNote,
    ),
    ActionSpec(
      id: 'continue-motorcycle',
      label: 'সংশোধন করে জমা দিন',
      path: 'employee/loan/applications/motorcycle',
      icon: Icons.send_outlined,
      primary: true,
      when: _myMotorcycleDraft,
      formPath: _motorcycleCreatePage,
      fields: _motorcycleFields,
      fixed: {'save_draft': false},
      confirm: _motorcycleSubmitNote,
    ),
    ..._reviewActions,
  ],
  keywords: 'my loan application apply pf motorcycle bike আমার ঋণ আবেদন লোন পিএফ মোটরসাইকেল',
);

const loanRecommendations = ResourceSpec(
  id: 'loan-recommendations',
  title: 'ঋণের সুপারিশ',
  path: 'employee/loan/recommendations',
  icon: Icons.rate_review_outlined,
  listProp: 'applications',
  titlePath: 'employee_label',
  subtitlePaths: ['application_number', 'policy_name'],
  statusPath: 'status',
  amountPath: 'applied_amount',
  searchParam: null,
  facts: [
    ValueSpec('can_act', 'আমার সিদ্ধান্তের অপেক্ষায়', format: ValueFormat.yesNo),
    ValueSpec('stage_label', 'এখন যেখানে'),
    ValueSpec('application_date', 'তারিখ'),
  ],
  detailPath: 'employee/loan/recommendations/{id}',
  detailProp: 'application',
  sections: _selfApplicationSections,
  actions: _reviewActions,
  keywords: 'loan recommendation forward approve inbox সুপারিশ অনুমোদন ঋণ মোটরসাইকেল',
);

const myLoans = ResourceSpec(
  id: 'my-loans',
  title: 'আমার চালু ও আগের ঋণ',
  path: 'employee/loan',
  icon: Icons.account_balance_wallet_outlined,
  listProp: 'loans',
  titlePath: 'loan_type_label',
  subtitlePaths: ['loan_number', 'policy_name'],
  statusPath: 'status',
  amountPath: 'principal_amount',
  searchParam: null,
  facts: [
    ValueSpec('outstanding_balance', 'বাকি', format: _money),
    ValueSpec('installment_amount', 'মাসিক কিস্তি', format: _money),
    ValueSpec('paid_installments', 'পরিশোধিত কিস্তি'),
    ValueSpec('installment_count', 'মোট কিস্তি'),
    ValueSpec('next_due_date', 'পরের কিস্তি'),
  ],
  filters: [
    FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: _loanStatus),
    FieldSpec('loan_type', 'ঋণের ধরন', kind: FieldKind.select, options: _loanTypes),
  ],
  detailPath: 'employee/loan/{id}',
  detailProp: 'loan',
  sections: _loanSections,
  keywords: 'my loan balance installment schedule আমার ঋণ লোন কিস্তি বাকি',
);

// ---------------------------------------------------------------- applications desk

const _applicationBody = [
  FieldSpec('application_date', 'আবেদনের তারিখ', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'application.application_date'),
  FieldSpec('loan_policy_id', 'ঋণের নীতি', kind: FieldKind.select, required: true, optionsFrom: 'policies', optionLabel: _limitPolicyLabel, initialFrom: 'application.loan_policy_id'),
  FieldSpec('applied_amount', 'আবেদনের পরিমাণ', kind: FieldKind.money, required: true, min: 1, initialFrom: 'application.applied_amount'),
  FieldSpec('loan_committee_id', 'কমিটি', kind: FieldKind.select, optionsFrom: 'committees', optionLabel: _committeeLabel, initialFrom: 'application.loan_committee_id'),
  FieldSpec('loan_cycle', 'কততম ঋণ', kind: FieldKind.number, min: 1, initialFrom: 'application.loan_cycle', help: 'খালি রাখলে নিজে থেকে বসবে।'),
  FieldSpec('notes', 'মন্তব্য', kind: FieldKind.multiline, initialFrom: 'application.notes'),
];

const _newApplicationFields = [
  FieldSpec('employee_id', 'কর্মী', kind: FieldKind.hidden, required: true, initialFrom: 'id'),
  FieldSpec('application_number', 'আবেদন নম্বর', required: true, initialFrom: 'nextApplicationNumber'),
  ..._applicationBody,
];

const _editApplicationFields = [
  FieldSpec('employee_id', 'কর্মী', kind: FieldKind.hidden, required: true, initialFrom: 'application.employee_id'),
  FieldSpec('application_number', 'আবেদন নম্বর', required: true, initialFrom: 'application.application_number'),
  ..._applicationBody,
];

const newLoanApplication = ResourceSpec(
  id: 'loan-application-new',
  title: 'নতুন ঋণের আবেদন',
  path: 'employees/lookup',
  icon: Icons.person_search_outlined,
  permission: _create,
  visible: _mayLookUp,
  listProp: 'items',
  query: {'for_loan': 1, 'limit': 50},
  searchParam: 'q',
  titlePath: 'name_bn|name_en',
  subtitlePaths: ['pin', 'name_en'],
  statusPath: 'status',
  facts: [ValueSpec('pin', 'PIN'), ValueSpec('pf_balance', 'PF ব্যালেন্স', format: _money)],
  actions: [
    ActionSpec(
      id: 'submit',
      label: 'আবেদন জমা দিন',
      path: 'loan-applications',
      icon: Icons.send_outlined,
      permission: _create,
      primary: true,
      formPath: 'loan-applications/create',
      fields: _newApplicationFields,
      fixed: {'submit_for_approval': true},
      confirm: 'এই কর্মীর নামে ঋণের আবেদন তৈরি হয়ে অনুমোদনের জন্য যাবে।',
    ),
    ActionSpec(
      id: 'draft',
      label: 'খসড়া রাখুন',
      path: 'loan-applications',
      icon: Icons.save_outlined,
      permission: _create,
      formPath: 'loan-applications/create',
      fields: _newApplicationFields,
      fixed: {'submit_for_approval': false},
    ),
  ],
  keywords: 'new loan application create employee নতুন ঋণ আবেদন কর্মী খুঁজুন',
);

const _applicationFacts = [
  ValueSpec('application_date', 'তারিখ'),
  ValueSpec('installment_amount_monthly', 'মাসিক কিস্তি', format: _money),
  ValueSpec('total_installments', 'মোট কিস্তি'),
];

const _applicationFilters = [
  FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: [
    Option('all', 'সব'),
    Option('draft', 'খসড়া'),
    Option('pending', 'অপেক্ষমাণ'),
    Option('approved', 'অনুমোদিত'),
    Option('rejected', 'বাতিল'),
    Option('disbursed', 'বিতরণ হয়েছে'),
    Option('cancelled', 'প্রত্যাহার'),
  ]),
];

const _applicationActions = [
  ActionSpec(
    id: 'submit',
    label: 'অনুমোদনের জন্য জমা দিন',
    path: 'loan-applications/{id}',
    method: 'PUT',
    icon: Icons.send_outlined,
    permission: _edit,
    primary: true,
    when: _isDraft,
    formPath: 'loan-applications/{id}/edit',
    fields: _editApplicationFields,
    fixed: {'submit_for_approval': true},
    confirm: 'আবেদনটি অনুমোদনের জন্য যাবে।',
  ),
  ActionSpec(
    id: 'edit',
    label: 'সংশোধন করুন',
    path: 'loan-applications/{id}',
    method: 'PUT',
    icon: Icons.edit_outlined,
    permission: _edit,
    when: _isEditable,
    formPath: 'loan-applications/{id}/edit',
    fields: _editApplicationFields,
    fixed: {'submit_for_approval': false},
  ),
  ActionSpec(
    id: 'cancel',
    label: 'টাকা না দিয়ে বাতিল করুন',
    path: 'loan-disburse/{id}/cancel',
    icon: Icons.block,
    permission: _edit,
    destructive: true,
    when: _canCancelApproved,
    confirm: 'অনুমোদিত আবেদনটি টাকা না দিয়েই বাতিল হবে। রেকর্ড থাকবে এবং কর্মী নতুন আবেদন করতে পারবেন।',
  ),
  ..._reviewActions,
];

const loanApplications = ResourceSpec(
  id: 'loan-applications',
  title: 'সব ঋণের আবেদন',
  path: 'loan-applications',
  icon: Icons.list_alt_outlined,
  permission: _view,
  visible: _notSuperAdmin,
  listProp: 'applications',
  titlePath: 'employee_label|employee.label',
  subtitlePaths: ['application_number', 'policy_name|policy.name'],
  statusPath: 'status',
  amountPath: 'applied_amount',
  searchParam: null,
  facts: _applicationFacts,
  filters: _applicationFilters,
  detailPath: 'loan-applications/{id}',
  detailProp: 'application',
  sections: _applicationSections,
  actions: _applicationActions,
  keywords: 'loan applications list ঋণ আবেদন তালিকা লোন',
);

/// Same list for Super Admin, the only account the server lets delete or reset an application.
const loanApplicationsAdmin = ResourceSpec(
  id: 'loan-applications-admin',
  title: 'সব ঋণের আবেদন',
  path: 'loan-applications',
  icon: Icons.list_alt_outlined,
  permission: _view,
  visible: _superAdmin,
  listProp: 'applications',
  titlePath: 'employee_label|employee.label',
  subtitlePaths: ['application_number', 'policy_name|policy.name'],
  statusPath: 'status',
  amountPath: 'applied_amount',
  searchParam: null,
  facts: _applicationFacts,
  filters: _applicationFilters,
  detailPath: 'loan-applications/{id}',
  detailProp: 'application',
  sections: _applicationSections,
  actions: [
    ..._applicationActions,
    ActionSpec(
      id: 'reset-workflow',
      label: 'ধাপগুলো নতুন করে শুরু করুন',
      path: 'loan-applications/{id}/reset-workflow',
      icon: Icons.restart_alt,
      permission: _view,
      destructive: true,
      when: _canReset,
      fields: [
        FieldSpec('reason', 'রিসেটের কারণ', kind: FieldKind.multiline, required: true),
        FieldSpec('password', 'আপনার পাসওয়ার্ড', kind: FieldKind.password, required: true),
      ],
      confirm: 'সব সুপারিশ ও অনুমোদন মুছে আবেদনটি আবার আবেদনকারীর খসড়ায় ফিরে যাবে।',
    ),
    ActionSpec(
      id: 'delete',
      label: 'আবেদন মুছুন',
      path: 'loan-applications/{id}',
      method: 'DELETE',
      icon: Icons.delete_outline,
      permission: _delete,
      destructive: true,
      closes: true,
      confirm: 'আবেদনটি স্থায়ীভাবে মুছে যাবে। আর ফেরত আনা যাবে না।',
    ),
  ],
  keywords: 'loan applications list delete reset ঋণ আবেদন তালিকা মুছুন রিসেট লোন',
);

const loanApproval = ResourceSpec(
  id: 'loan-approval',
  title: 'ঋণ অনুমোদন',
  path: 'loan-approval',
  icon: Icons.fact_check_outlined,
  permission: _view,
  visible: _editor,
  listProp: 'applications',
  query: {'status': 'pending'},
  titlePath: 'employee_label|employee.label',
  subtitlePaths: ['application_number', 'policy_name|policy.name'],
  statusPath: 'status',
  amountPath: 'applied_amount',
  searchParam: null,
  facts: [..._applicationFacts, ValueSpec('total_payable', 'মোট পরিশোধযোগ্য', format: _money)],
  filters: [
    FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: [Option('all', 'সব'), Option('pending', 'অপেক্ষমাণ'), Option('approved', 'অনুমোদিত'), Option('rejected', 'বাতিল')]),
  ],
  detailPath: 'loan-applications/{id}',
  detailProp: 'application',
  sections: _applicationSections,
  actions: [
    ActionSpec(
      id: 'approve',
      label: 'অনুমোদন করুন',
      path: 'loan-approval/{id}/approve',
      icon: Icons.verified_outlined,
      permission: _edit,
      primary: true,
      when: _approvePlain,
      confirm: 'আবেদনটি অনুমোদিত হবে এবং ঋণ প্রদানের তালিকায় যাবে।',
    ),
    // The server demands an amount and a date for every motorcycle loan but uses them only in the
    // accounts step of an employee's own application, so here they are sent without asking.
    ActionSpec(
      id: 'approve-desk-motorcycle',
      label: 'অনুমোদন করুন',
      path: 'loan-approval/{id}/approve',
      icon: Icons.verified_outlined,
      permission: _edit,
      primary: true,
      when: _approveDeskMotorcycle,
      fields: [
        FieldSpec('approved_amount', 'অনুমোদিত পরিমাণ', kind: FieldKind.hidden, required: true, initialFrom: 'applied_amount'),
        FieldSpec('disbursement_date', 'প্রদানের তারিখ', kind: FieldKind.hidden, required: true, initialFrom: 'application_date'),
      ],
      confirm: 'আবেদন করা পরিমাণেই অনুমোদিত হবে এবং ঋণ প্রদানের তালিকায় যাবে। এখনই ঋণ চালু হবে না।',
    ),
    ActionSpec(
      id: 'approve-motorcycle',
      label: 'অনুমোদন ও প্রদান করুন',
      path: 'loan-approval/{id}/approve',
      icon: Icons.payments_outlined,
      permission: _edit,
      primary: true,
      when: _approveMotorcycle,
      fields: [
        FieldSpec('approved_amount', 'অনুমোদিত পরিমাণ', kind: FieldKind.money, required: true, min: 1, initialFrom: 'applied_amount'),
        FieldSpec('disbursement_date', 'প্রদানের তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
      ],
      confirm: 'নির্বাহী পরিচালকের অনুমোদন থাকলে সঙ্গে সঙ্গে ঋণ চালু হবে ও কিস্তির তালিকা তৈরি হবে। না থাকলে আগে তাঁর কাছে যাবে।',
    ),
    ActionSpec(
      id: 'reject',
      label: 'আবেদন বাতিল করুন',
      path: 'loan-approval/{id}/reject',
      icon: Icons.cancel_outlined,
      permission: _edit,
      destructive: true,
      when: _isPending,
      fields: [FieldSpec('rejection_reason', 'বাতিলের কারণ', kind: FieldKind.multiline, required: true)],
      confirm: 'আবেদনটি বাতিল হবে এবং কারণটি আবেদনকারী দেখতে পাবেন।',
    ),
  ],
  keywords: 'loan approval approve reject ঋণ অনুমোদন বাতিল লোন',
);

const loanDisburse = ResourceSpec(
  id: 'loan-disburse',
  title: 'ঋণ প্রদান',
  path: 'loan-disburse',
  icon: Icons.payments_outlined,
  permission: _view,
  listProp: 'applications',
  titlePath: 'employee_label|employee.label',
  subtitlePaths: ['application_number', 'policy_name|policy.name'],
  statusPath: 'status',
  amountPath: 'principal_amount',
  searchParam: null,
  facts: [
    ValueSpec('approved_at', 'অনুমোদনের সময়'),
    ValueSpec('installment_amount_monthly', 'মাসিক কিস্তি', format: _money),
    ValueSpec('total_installments', 'মোট কিস্তি'),
    ValueSpec('total_payable', 'মোট পরিশোধযোগ্য', format: _money),
  ],
  detailPath: 'loan-applications/{id}',
  detailProp: 'application',
  sections: _applicationSections,
  actions: [
    ActionSpec(
      id: 'disburse',
      label: 'ঋণ প্রদান করুন',
      path: 'loan-disburse/{id}',
      icon: Icons.payments_outlined,
      permission: _create,
      primary: true,
      when: _isApprovedUnpaid,
      fields: [FieldSpec('disbursement_date', 'প্রদানের তারিখ', kind: FieldKind.date, required: true, initial: 'today')],
      confirm: 'জমা দিলে ঋণ চালু হবে, কিস্তির তালিকা তৈরি হবে এবং বেতন থেকে কিস্তি কাটা শুরু হবে।',
    ),
    ActionSpec(
      id: 'cancel',
      label: 'টাকা না দিয়ে বাতিল করুন',
      path: 'loan-disburse/{id}/cancel',
      icon: Icons.block,
      permission: _edit,
      destructive: true,
      when: _isApprovedUnpaid,
      confirm: 'অনুমোদিত আবেদনটি টাকা না দিয়েই বাতিল হবে। রেকর্ড থাকবে এবং কর্মী নতুন আবেদন করতে পারবেন।',
    ),
  ],
  keywords: 'loan disburse payout ঋণ প্রদান বিতরণ লোন',
);

const secondMotorcycleLoan = ResourceSpec(
  id: 'second-motorcycle-loan',
  title: 'দ্বিতীয় মোটরসাইকেল ঋণ',
  path: 'employee-loans/second-motorcycle',
  icon: Icons.two_wheeler,
  permission: _view,
  visible: _accountsDesk,
  listProp: 'candidates',
  titlePath: 'name_en',
  subtitlePaths: ['pin', 'active_loan_number'],
  statusPath: 'status',
  searchParam: null,
  facts: [
    ValueSpec('active_loan_number', 'চালু ঋণ'),
    ValueSpec('active_loan_cycle', 'কততম ঋণ'),
    ValueSpec('max_amount', 'সর্বোচ্চ সীমা', format: _money),
  ],
  actions: [
    ActionSpec(
      id: 'issue',
      label: 'দ্বিতীয় ঋণ দিন',
      path: 'employee-loans/second-motorcycle',
      icon: Icons.payments_outlined,
      permission: _view,
      primary: true,
      formPath: 'employee-loans/second-motorcycle',
      fields: [
        FieldSpec('employee_id', 'কর্মী', kind: FieldKind.hidden, required: true, initialFrom: 'id'),
        FieldSpec('loan_policy_id', 'ঋণের নীতি', kind: FieldKind.select, required: true, optionsFrom: 'policies', initialFrom: 'policies.0.id'),
        FieldSpec('principal_amount', 'ঋণের পরিমাণ', kind: FieldKind.money, required: true, min: 1),
        FieldSpec('disbursement_date', 'প্রদানের তারিখ', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'defaultDisbursementDate'),
        FieldSpec('notes', 'মন্তব্য', kind: FieldKind.multiline),
      ],
      confirm: 'আগের মোটরসাইকেল ঋণ চালু থাকতেই আরেকটি ঋণ চালু হবে। দুটি ঋণের কিস্তিই বেতন থেকে কাটা হবে।',
    ),
  ],
  keywords: 'second motorcycle loan bike দ্বিতীয় মোটরসাইকেল ঋণ',
);

// ---------------------------------------------------------------- register

const _registerFacts = [
  ValueSpec('outstanding_balance', 'বাকি', format: _money),
  ValueSpec('paid_installments', 'পরিশোধিত কিস্তি'),
  ValueSpec('installment_count', 'মোট কিস্তি'),
  ValueSpec('disbursement_date', 'প্রদানের তারিখ'),
];

const _registerFilters = [
  FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: _loanStatus),
  FieldSpec('loan_type', 'ঋণের ধরন', kind: FieldKind.select, optionsFrom: 'loanTypes', optionValue: 'value', options: [Option('all', 'সব')]),
  FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches'),
  FieldSpec('department_id', 'বিভাগ', kind: FieldKind.select, optionsFrom: 'departments'),
];

const _registerActions = [
  ActionSpec(
    id: 'full-paid',
    label: 'রিবেট দিয়ে পুরো পরিশোধ',
    path: 'employee-loans/{id}/full-paid',
    icon: Icons.price_check,
    permission: _edit,
    primary: true,
    when: _hasDue,
    formPath: 'employee-loans/{id}/ledger',
    fields: [
      FieldSpec('collection_date', 'আদায়ের তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
      FieldSpec('include_current_month', 'এই মাসের সার্ভিস চার্জেও রিবেট দিন', kind: FieldKind.toggle, initialFrom: 'defaultIncludeCurrentMonth', help: 'বন্ধ রাখলে এই মাসের সার্ভিস চার্জ আদায় হবে।'),
      FieldSpec('reference_no', 'রেফারেন্স'),
      FieldSpec('notes', 'মন্তব্য', kind: FieldKind.multiline, required: true, initial: 'রিবেটসহ ঋণ পুরো পরিশোধ'),
    ],
    confirm: 'বাকি সার্ভিস চার্জে নিয়ম অনুযায়ী রিবেট হবে, বাকি সব কিস্তি আদায় দেখানো হবে এবং ঋণটি বন্ধ হবে।',
  ),
  ActionSpec(
    id: 'edit-terms',
    label: 'ঋণের শর্ত সংশোধন',
    path: 'employee-loans/{id}/ledger-terms',
    method: 'PUT',
    icon: Icons.edit_note,
    permission: _edit,
    formPath: 'employee-loans/{id}/ledger',
    fields: [
      FieldSpec('loan_policy_id', 'ঋণের নীতি', kind: FieldKind.select, optionsFrom: 'policies', initialFrom: 'editTerms.loan_policy_id'),
      FieldSpec('use_manual_terms', 'হাতে লেখা শর্ত ব্যবহার করুন', kind: FieldKind.toggle, initialFrom: 'editTerms.use_manual_terms'),
      FieldSpec('service_charge_amount', 'সার্ভিস চার্জ', kind: FieldKind.money, required: true, min: 0, visibleWhen: _usesManualTerms, initialFrom: 'editTerms.service_charge_amount'),
      FieldSpec('calculation_method', 'হিসাবের পদ্ধতি', kind: FieldKind.select, options: _methods, initialFrom: 'editTerms.calculation_method', help: 'খালি রাখলে নীতি অনুযায়ী হবে।'),
      FieldSpec('disbursement_date', 'প্রদানের তারিখ', kind: FieldKind.date, required: true, initialFrom: 'editTerms.disbursement_date_iso'),
      FieldSpec('disburse_amount', 'ঋণের পরিমাণ', kind: FieldKind.money, required: true, min: 1, initialFrom: 'editTerms.disburse_amount'),
      FieldSpec('installment_amount', 'মাসিক কিস্তি', kind: FieldKind.money, required: true, min: 1, initialFrom: 'editTerms.installment_amount'),
      FieldSpec('passed_months', 'কত মাস পার হয়েছে', kind: FieldKind.number, required: true, min: 0, max: 360, initialFrom: 'editTerms.passed_months'),
      FieldSpec('total_installments', 'মোট কিস্তি', kind: FieldKind.number, required: true, min: 1, max: 360, initialFrom: 'editTerms.total_installments', help: 'পার হওয়া মাসের চেয়ে বেশি হতে হবে।'),
      FieldSpec('outstanding_principal', 'আসল বাকি', kind: FieldKind.money, required: true, min: 0, initialFrom: 'editTerms.outstanding_principal'),
      FieldSpec('outstanding_service_charge', 'সার্ভিস চার্জ বাকি', kind: FieldKind.money, required: true, min: 0, initialFrom: 'editTerms.outstanding_service_charge'),
      FieldSpec('outstanding_total', 'মোট বাকি', kind: FieldKind.money, required: true, min: 0.01, initialFrom: 'editTerms.outstanding_total', help: 'আসল ও সার্ভিস চার্জ বাকির যোগফল।'),
    ],
    confirm: 'ঋণের হিসাব ও কিস্তির তালিকা নতুন শর্তে আবার তৈরি হবে।',
  ),
  ActionSpec(
    id: 'cancel',
    label: 'ঋণ বাতিল করুন',
    path: 'employee-loans/{id}/cancel',
    icon: Icons.block,
    permission: _edit,
    destructive: true,
    when: _isActive,
    confirm: 'ঋণটি বাতিল হবে এবং আর কিস্তি কাটা হবে না। রেকর্ড থাকবে, পরে আবার চালু করা যাবে। কোনো কিস্তি পরিশোধ হয়ে থাকলে বাতিল হবে না।',
  ),
  ActionSpec(
    id: 'restore',
    label: 'ঋণ আবার চালু করুন',
    path: 'employee-loans/{id}/restore',
    icon: Icons.restore,
    permission: _edit,
    primary: true,
    when: _isCancelled,
    confirm: 'ঋণটি আবার চালু হবে এবং বাকি কিস্তি বেতন থেকে কাটা হবে।',
  ),
  ActionSpec(
    id: 'rollback',
    label: 'ঋণ রোলব্যাক করুন',
    path: 'employee-loans/{id}/rollback',
    icon: Icons.settings_backup_restore,
    permission: _edit,
    destructive: true,
    closes: true,
    when: _canRollbackLoan,
    confirm: 'ঋণ, কিস্তির তালিকা ও লেজার স্থায়ীভাবে মুছে যাবে। আর ফেরত আনা যাবে না।',
  ),
];

const loanRegister = ResourceSpec(
  id: 'loan-register',
  title: 'ঋণ রেজিস্টার',
  path: 'employee-loans',
  icon: Icons.menu_book_outlined,
  permission: _view,
  visible: _notSuperAdmin,
  listProp: 'loans',
  titlePath: 'employee.label',
  subtitlePaths: ['loan_number', 'loan_type_label', 'employee.branch'],
  statusPath: 'status',
  amountPath: 'principal_amount',
  facts: _registerFacts,
  filters: _registerFilters,
  detailPath: 'employee-loans/{id}',
  detailProp: 'loan',
  sections: _loanSections,
  actions: _registerActions,
  keywords: 'loan register ledger schedule ঋণ রেজিস্টার লেজার কিস্তি লোন',
);

/// Same register for Super Admin, the only account the server lets delete a loan.
const loanRegisterAdmin = ResourceSpec(
  id: 'loan-register-admin',
  title: 'ঋণ রেজিস্টার',
  path: 'employee-loans',
  icon: Icons.menu_book_outlined,
  permission: _view,
  visible: _superAdmin,
  listProp: 'loans',
  titlePath: 'employee.label',
  subtitlePaths: ['loan_number', 'loan_type_label', 'employee.branch'],
  statusPath: 'status',
  amountPath: 'principal_amount',
  facts: _registerFacts,
  filters: _registerFilters,
  detailPath: 'employee-loans/{id}',
  detailProp: 'loan',
  sections: _loanSections,
  actions: [
    ..._registerActions,
    ActionSpec(
      id: 'delete',
      label: 'ঋণ মুছুন',
      path: 'employee-loans/{id}',
      method: 'DELETE',
      icon: Icons.delete_outline,
      permission: _delete,
      destructive: true,
      closes: true,
      confirm: 'ঋণ, সব কিস্তি ও লেনদেন স্থায়ীভাবে মুছে যাবে। আর ফেরত আনা যাবে না।',
    ),
  ],
  keywords: 'loan register ledger schedule delete ঋণ রেজিস্টার লেজার কিস্তি মুছুন লোন',
);

const loanMigration = ResourceSpec(
  id: 'loan-migration',
  title: 'আগের ঋণ তোলা',
  path: 'loan-migration',
  icon: Icons.drive_file_move_outlined,
  permission: _view,
  listProp: 'batches',
  titlePath: 'migration_number',
  subtitlePaths: ['committee_name'],
  searchParam: null,
  facts: [
    ValueSpec('closing_date', 'ক্লোজিং তারিখ'),
    ValueSpec('item_count', 'ঋণের সংখ্যা'),
    ValueSpec('created_by', 'যিনি তুলেছেন'),
    ValueSpec('created_at', 'সময়'),
  ],
  detailPath: 'loan-migration/{id}',
  detailProp: 'batch',
  sections: [
    SectionSpec('ব্যাচ', values: [
      ValueSpec('closing_date', 'ক্লোজিং তারিখ'),
      ValueSpec('committee_name', 'কমিটি'),
      ValueSpec('created_by', 'যিনি তুলেছেন'),
      ValueSpec('created_at', 'সময়'),
    ]),
    SectionSpec('ঋণের তালিকা', listPath: 'items', itemTitle: 'employee_label', itemValues: [
      ValueSpec('loan_number', 'ঋণ নম্বর'),
      ValueSpec('policy_name', 'ঋণের নীতি'),
      ValueSpec('disbursement_date', 'প্রদানের তারিখ'),
      ValueSpec('disburse_amount', 'ঋণের পরিমাণ', format: _money),
      ValueSpec('installment_amount', 'মাসিক কিস্তি', format: _money),
      ValueSpec('passed_months', 'পার হওয়া মাস'),
      ValueSpec('outstanding_total', 'মোট বাকি', format: _money),
      ValueSpec('use_manual_terms', 'হাতে লেখা শর্ত', format: ValueFormat.yesNo),
      ValueSpec('loan_status', 'অবস্থা', format: ValueFormat.status),
    ]),
  ],
  create: ActionSpec(
    id: 'create',
    label: 'আগের ঋণ তুলুন',
    path: 'loan-migration',
    permission: _create,
    formPath: 'loan-migration/create',
    fields: [
      FieldSpec('closing_date', 'ক্লোজিং তারিখ', kind: FieldKind.date, required: true, initialFrom: 'defaultClosingDate'),
      FieldSpec('loan_committee_id', 'কমিটি', kind: FieldKind.select, required: true, optionsFrom: 'committees', optionLabel: _committeeLabel),
      FieldSpec('rows', 'ঋণের তালিকা', kind: FieldKind.rows, required: true, columns: [
        FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'employees', optionLabel: _employeeLabel),
        FieldSpec('loan_policy_id', 'ঋণের নীতি', kind: FieldKind.select, required: true, optionsFrom: 'policies'),
        FieldSpec('disbursement_date', 'প্রদানের তারিখ', kind: FieldKind.date, required: true),
        FieldSpec('disburse_amount', 'ঋণের পরিমাণ', kind: FieldKind.money, required: true, min: 1),
        FieldSpec('passed_months', 'কত মাস পার হয়েছে', kind: FieldKind.number, required: true, min: 0, max: 360),
        FieldSpec('use_manual_terms', 'হাতে লেখা শর্ত', kind: FieldKind.toggle, help: 'চালু করলে সার্ভিস চার্জ ও মাসিক কিস্তি লিখতে হবে। বন্ধ থাকলে নীতি অনুযায়ী হিসাব হবে।'),
        FieldSpec('service_charge_amount', 'সার্ভিস চার্জ', kind: FieldKind.money, min: 0),
        FieldSpec('installment_amount', 'মাসিক কিস্তি', kind: FieldKind.money, min: 1),
        FieldSpec('outstanding_principal', 'আসল বাকি', kind: FieldKind.money, min: 0),
        FieldSpec('outstanding_service_charge', 'সার্ভিস চার্জ বাকি', kind: FieldKind.money, min: 0),
        FieldSpec('outstanding_total', 'মোট বাকি', kind: FieldKind.money, min: 0),
        FieldSpec('calculation_method', 'হিসাবের পদ্ধতি', kind: FieldKind.select, options: _methods),
      ]),
    ],
    confirm: 'তালিকার প্রতিটি কর্মীর নামে চালু ঋণ তৈরি হবে এবং বাকি কিস্তি বেতন থেকে কাটা হবে।',
  ),
  actions: [
    ActionSpec(
      id: 'edit-batch',
      label: 'ক্লোজিং তারিখ বদলান',
      path: 'loan-migration/{id}',
      method: 'PUT',
      icon: Icons.edit_calendar_outlined,
      permission: _edit,
      fields: [
        FieldSpec('closing_date', 'ক্লোজিং তারিখ', kind: FieldKind.date, required: true, initialFrom: 'closing_date_iso'),
        FieldSpec('loan_committee_id', 'কমিটি', kind: FieldKind.hidden, initialFrom: 'loan_committee_id'),
      ],
      confirm: 'পুরো ব্যাচের ক্লোজিং তারিখ বদলে যাবে।',
    ),
    ActionSpec(
      id: 'recalculate-item',
      label: 'নীতি অনুযায়ী আবার হিসাব',
      path: 'loan-migration/items/{item}/recalculate',
      icon: Icons.calculate_outlined,
      permission: _edit,
      when: _notManual,
      fields: [
        FieldSpec('_policy_terms', '', kind: FieldKind.hidden, initial: false),
        FieldSpec('item', 'কোন ঋণ', kind: FieldKind.select, required: true, optionsFrom: 'items', optionLabel: _migrationItemLabel, dependsOn: '_policy_terms', optionParent: 'use_manual_terms'),
      ],
      confirm: 'বেছে নেওয়া ঋণের কিস্তি ও বাকি টাকা ঋণের নীতি অনুযায়ী আবার হিসাব হবে।',
    ),
  ],
  keywords: 'loan migration legacy old import আগের পুরোনো ঋণ মাইগ্রেশন লোন',
);

const loanRollback = ResourceSpec(
  id: 'loan-rollback',
  title: 'ঋণ রোলব্যাক',
  path: 'loan-rollback',
  icon: Icons.settings_backup_restore,
  permission: _view,
  visible: _editor,
  listProp: 'loans',
  titlePath: 'employee_label',
  subtitlePaths: ['loan_number', 'policy_name', 'branch'],
  statusPath: 'status',
  amountPath: 'principal_amount',
  facts: [
    ValueSpec('disbursement_date', 'প্রদানের তারিখ'),
    ValueSpec('outstanding_balance', 'বাকি', format: _money),
    ValueSpec('application_number|migration_number', 'উৎস'),
  ],
  filters: [FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches')],
  pageActions: [
    ActionSpec(
      id: 'rollback-many',
      label: 'কয়েকটি ঋণ একসাথে রোলব্যাক',
      path: 'loan-rollback/loans',
      icon: Icons.settings_backup_restore,
      permission: _edit,
      destructive: true,
      when: _hasLoans,
      fields: [FieldSpec('loan_ids', 'ঋণ বাছুন', kind: FieldKind.multiSelect, required: true, optionsFrom: 'loans', optionLabel: _loanLabel)],
      confirm: 'বেছে নেওয়া সব ঋণ, কিস্তির তালিকা ও লেজার স্থায়ীভাবে মুছে যাবে। আবেদনগুলো আবার প্রদানের অপেক্ষায় ফিরবে।',
    ),
  ],
  actions: [
    ActionSpec(
      id: 'rollback',
      label: 'ঋণ রোলব্যাক করুন',
      path: 'employee-loans/{id}/rollback',
      icon: Icons.settings_backup_restore,
      permission: _edit,
      destructive: true,
      primary: true,
      confirm: 'ঋণ, কিস্তির তালিকা ও লেজার স্থায়ীভাবে মুছে যাবে। আবেদন থাকলে সেটি আবার প্রদানের অপেক্ষায় ফিরবে।',
    ),
  ],
  keywords: 'loan rollback undo ঋণ রোলব্যাক ফেরত লোন',
);

const migrationRollback = ResourceSpec(
  id: 'loan-migration-rollback',
  title: 'আগের ঋণের ব্যাচ রোলব্যাক',
  path: 'loan-rollback',
  icon: Icons.layers_clear_outlined,
  permission: _view,
  visible: _editor,
  listProp: 'migrations',
  titlePath: 'migration_number',
  subtitlePaths: ['committee_name'],
  searchParam: null,
  facts: [
    ValueSpec('closing_date', 'ক্লোজিং তারিখ'),
    ValueSpec('item_count', 'ঋণের সংখ্যা'),
    ValueSpec('created_at', 'সময়'),
  ],
  actions: [
    ActionSpec(
      id: 'rollback',
      label: 'পুরো ব্যাচ রোলব্যাক করুন',
      path: 'loan-rollback/migrations/{id}',
      icon: Icons.settings_backup_restore,
      permission: _edit,
      destructive: true,
      primary: true,
      confirm: 'এই ব্যাচে তোলা সব ঋণ, কিস্তি ও লেজার স্থায়ীভাবে মুছে যাবে।',
    ),
  ],
  keywords: 'migration batch rollback undo ব্যাচ রোলব্যাক আগের ঋণ',
);

const loanTransfer = ResourceSpec(
  id: 'loan-transfer',
  title: 'ঋণ হস্তান্তর',
  path: 'loan-transfer',
  icon: Icons.swap_horiz,
  permission: _view,
  listProp: 'transfers',
  titlePath: 'transfer_number',
  subtitlePaths: ['loan_number|loan.loan_number'],
  amountPath: 'outstanding_at_transfer',
  facts: [
    ValueSpec('from_employee_label|from_employee.label', 'যাঁর কাছ থেকে'),
    ValueSpec('to_employee_label|to_employee.label', 'যাঁর কাছে'),
    ValueSpec('transfer_date', 'তারিখ'),
  ],
  detailPath: 'loan-transfer/{id}',
  detailProp: 'transfer',
  sections: [
    SectionSpec('হস্তান্তর', values: [
      ValueSpec('from_employee.label', 'যাঁর কাছ থেকে'),
      ValueSpec('from_employee.branch', 'আগের শাখা'),
      ValueSpec('to_employee.label', 'যাঁর কাছে'),
      ValueSpec('to_employee.branch', 'নতুন শাখা'),
      ValueSpec('transfer_date', 'তারিখ'),
      ValueSpec('outstanding_at_transfer', 'হস্তান্তরের সময় বাকি', format: _money),
      ValueSpec('pending_installments_at_transfer', 'বাকি কিস্তি'),
      ValueSpec('reference_no', 'রেফারেন্স'),
      ValueSpec('notes', 'মন্তব্য'),
      ValueSpec('created_by', 'যিনি করেছেন'),
    ]),
    SectionSpec('ঋণ', values: [
      ValueSpec('loan.loan_number', 'ঋণ নম্বর'),
      ValueSpec('loan.loan_type_label', 'ধরন'),
      ValueSpec('loan.policy_name', 'ঋণের নীতি'),
      ValueSpec('loan.outstanding_balance', 'এখন বাকি', format: _money),
    ]),
  ],
  create: ActionSpec(
    id: 'create',
    label: 'ঋণ হস্তান্তর করুন',
    path: 'loan-transfer',
    permission: _edit,
    formPath: 'loan-transfer/create',
    fields: [
      FieldSpec('employee_loan_id', 'কোন ঋণ', kind: FieldKind.select, required: true, optionsFrom: 'loans', optionLabel: _loanLabel),
      FieldSpec('to_employee_id', 'যাঁর কাছে যাবে', kind: FieldKind.employee, required: true, optionsFrom: 'employees', optionLabel: _employeeLabel),
      FieldSpec('transfer_date', 'তারিখ', kind: FieldKind.date, required: true, initialFrom: 'defaultTransferDate'),
      FieldSpec('reference_no', 'রেফারেন্স'),
      FieldSpec('notes', 'মন্তব্য', kind: FieldKind.multiline),
    ],
    confirm: 'ঋণের বাকি টাকা ও কিস্তি নতুন কর্মীর নামে চলে যাবে এবং তাঁর বেতন থেকে কাটা হবে।',
  ),
  keywords: 'loan transfer change employee ঋণ হস্তান্তর বদলি লোন',
);

// ---------------------------------------------------------------- collection

const _loanPick = FieldSpec('employee_loan_id', 'কোন ঋণ', kind: FieldKind.select, required: true, optionsFrom: 'loans', optionLabel: _loanLabel);
const _collectionDate = FieldSpec('collection_date', 'তারিখ', kind: FieldKind.date, required: true, initialFrom: 'defaultCollectionDate');
const _installmentCount = FieldSpec('installment_count', 'কয়টি কিস্তি', kind: FieldKind.number, required: true, min: 1, max: 120, initial: 1);
const _reference = FieldSpec('reference_no', 'রেফারেন্স');
const _notes = FieldSpec('notes', 'মন্তব্য', kind: FieldKind.multiline);

const _batchFacts = [
  ValueSpec('collection_date', 'তারিখ'),
  ValueSpec('item_count', 'ঋণের সংখ্যা'),
  ValueSpec('reference_no', 'রেফারেন্স'),
  ValueSpec('created_by', 'যিনি নিয়েছেন'),
  ValueSpec('is_rolled_back', 'রোলব্যাক হয়েছে', format: ValueFormat.yesNo),
];

const _batchSections = [
  SectionSpec('আদায়', values: [
    ValueSpec('collection_type_label', 'ধরন'),
    ValueSpec('collection_date', 'তারিখ'),
    ValueSpec('total_amount', 'মোট', format: _money),
    ValueSpec('reference_no', 'রেফারেন্স'),
    ValueSpec('notes', 'মন্তব্য'),
    ValueSpec('created_by', 'যিনি নিয়েছেন'),
    ValueSpec('created_at', 'সময়'),
    ValueSpec('is_rolled_back', 'রোলব্যাক হয়েছে', format: ValueFormat.yesNo),
    ValueSpec('rolled_back_by', 'যিনি রোলব্যাক করেছেন'),
    ValueSpec('rolled_back_at', 'রোলব্যাকের সময়'),
  ]),
  SectionSpec('কোন কোন ঋণ', listPath: 'items', itemTitle: 'employee_label', itemValues: [
    ValueSpec('loan_number', 'ঋণ নম্বর'),
    ValueSpec('installment_count', 'কিস্তির সংখ্যা'),
    ValueSpec('amount', 'পরিমাণ', format: _money),
    ValueSpec('notes', 'মন্তব্য'),
  ]),
  SectionSpec('লেনদেন', listPath: 'transactions', itemTitle: 'transaction_type_label', itemValues: [
    ValueSpec('installment_no', 'কিস্তি নম্বর'),
    ValueSpec('transaction_date', 'তারিখ'),
    ValueSpec('credit_amount', 'জমা', format: _money),
    ValueSpec('balance_after', 'এরপর বাকি', format: _money),
    ValueSpec('notes', 'মন্তব্য'),
  ]),
];

const _batchRollback = [
  ActionSpec(
    id: 'rollback',
    label: 'আদায় রোলব্যাক করুন',
    path: 'loan-collection/{id}/rollback',
    icon: Icons.settings_backup_restore,
    permission: _edit,
    destructive: true,
    when: _canRollbackBatch,
    confirm: 'এই আদায় বাতিল হবে, কিস্তিগুলো আবার বাকি দেখাবে এবং ঋণের বাকি টাকা বেড়ে যাবে।',
  ),
];

const loanCollection = ResourceSpec(
  id: 'loan-collection',
  title: 'কিস্তি আদায়',
  path: 'loan-collection',
  icon: Icons.point_of_sale_outlined,
  permission: _view,
  listProp: 'batches',
  titlePath: 'batch_number',
  subtitlePaths: ['collection_type_label'],
  amountPath: 'total_amount',
  facts: _batchFacts,
  filters: [
    FieldSpec('collection_type', 'ধরন', kind: FieldKind.select, options: [
      Option('single', 'একটি ঋণের কিস্তি'),
      Option('batch', 'একসাথে কয়েকটি'),
      Option('advance', 'আগাম কিস্তি'),
      Option('waive', 'মওকুফ'),
      Option('rebate', 'রিবেট'),
    ]),
  ],
  detailPath: 'loan-collection/{id}',
  detailProp: 'batch',
  sections: _batchSections,
  create: ActionSpec(
    id: 'single',
    label: 'কিস্তি আদায়',
    path: 'loan-collection/single',
    permission: _edit,
    formPath: 'loan-collection/single',
    fields: [_loanPick, _installmentCount, _collectionDate, _reference, _notes],
    confirm: 'বেতনের বাইরে নেওয়া কিস্তি আদায় হিসেবে লেখা হবে এবং ঋণের বাকি কমবে।',
  ),
  pageActions: [
    ActionSpec(
      id: 'batch',
      label: 'একসাথে কয়েকটি ঋণের কিস্তি',
      path: 'loan-collection/batch',
      icon: Icons.playlist_add_check,
      permission: _edit,
      formPath: 'loan-collection/batch',
      fields: [
        _collectionDate,
        _reference,
        _notes,
        FieldSpec('rows', 'ঋণের তালিকা', kind: FieldKind.rows, required: true, columns: [_loanPick, _installmentCount, FieldSpec('notes', 'মন্তব্য')]),
      ],
      confirm: 'তালিকার সব ঋণের কিস্তি আদায় হিসেবে লেখা হবে এবং বাকি কমবে।',
    ),
    ActionSpec(
      id: 'advance',
      label: 'আগাম কিস্তি নিন',
      path: 'loan-collection/advance',
      icon: Icons.fast_forward_outlined,
      permission: _edit,
      formPath: 'loan-collection/advance',
      fields: [_loanPick, _installmentCount, _collectionDate, _reference, _notes],
      confirm: 'সামনের কিস্তিগুলো আগাম পরিশোধ দেখানো হবে, তাই ওই মাসগুলোতে বেতন থেকে কাটা হবে না।',
    ),
    ActionSpec(
      id: 'waive',
      label: 'কিস্তি মওকুফ করুন',
      path: 'loan-collection/waive',
      icon: Icons.money_off,
      permission: _edit,
      destructive: true,
      formPath: 'loan-collection/waive',
      fields: [_loanPick, _installmentCount, _collectionDate, _reference, FieldSpec('notes', 'মওকুফের কারণ', kind: FieldKind.multiline, required: true)],
      confirm: 'টাকা না নিয়েই কিস্তিগুলো মাফ হয়ে যাবে এবং ঋণের বাকি কমবে।',
    ),
    ActionSpec(
      id: 'rebate',
      label: 'রিবেট দিয়ে ঋণ বন্ধ করুন',
      path: 'loan-collection/rebate',
      icon: Icons.price_check,
      permission: _edit,
      formPath: 'loan-collection/rebate',
      fields: [
        _loanPick,
        _collectionDate,
        FieldSpec('include_current_month', 'এই মাসের সার্ভিস চার্জেও রিবেট দিন', kind: FieldKind.toggle, initialFrom: 'defaultIncludeCurrentMonth', help: 'বন্ধ রাখলে এই মাসের সার্ভিস চার্জ আদায় হবে।'),
        FieldSpec('amount', 'রিবেটের পরিমাণ', kind: FieldKind.money, min: 0, help: 'খালি রাখলে নিয়ম অনুযায়ী হিসাব হবে।'),
        _reference,
        _notes,
      ],
      confirm: 'রিবেট বাদ দিয়ে বাকি সব টাকা একসাথে আদায় দেখানো হবে এবং ঋণটি বন্ধ হবে।',
    ),
  ],
  actions: _batchRollback,
  keywords: 'loan collection installment advance waive rebate batch কিস্তি আদায় আগাম মওকুফ রিবেট',
);

const loanCollectionRollback = ResourceSpec(
  id: 'loan-collection-rollback',
  title: 'আদায় রোলব্যাক',
  path: 'loan-collection/rollback',
  icon: Icons.history,
  permission: _edit,
  listProp: 'batches',
  titlePath: 'batch_number',
  subtitlePaths: ['collection_type_label'],
  amountPath: 'total_amount',
  facts: _batchFacts,
  detailPath: 'loan-collection/{id}',
  detailProp: 'batch',
  sections: _batchSections,
  actions: _batchRollback,
  keywords: 'collection rollback undo আদায় রোলব্যাক বাতিল কিস্তি',
);

// ---------------------------------------------------------------- setup

/// Months follow the installment count, exactly as the website and server do.
const _policyFields = [
  FieldSpec('name', 'নীতির নাম', required: true, initialFrom: 'policy.name'),
  FieldSpec('code', 'কোড', initialFrom: 'policy.code', help: 'খালি রাখলে নাম থেকে তৈরি হবে।'),
  FieldSpec('loan_type', 'ঋণের ধরন', kind: FieldKind.select, required: true, optionsFrom: 'loanTypes', optionValue: 'value', initialFrom: 'policy.loan_type', initial: 'other'),
  FieldSpec('min_amount', 'সর্বনিম্ন পরিমাণ', kind: FieldKind.money, required: true, min: 0, initialFrom: 'policy.min_amount', initial: 0),
  FieldSpec('max_amount', 'সর্বোচ্চ পরিমাণ', kind: FieldKind.money, required: true, initialFrom: 'policy.max_amount', help: 'সর্বনিম্নের চেয়ে বেশি হতে হবে।'),
  FieldSpec('tenure_years', 'মেয়াদ (বছর)', kind: FieldKind.number, min: 1, max: 50, initialFrom: 'policy.tenure_years'),
  FieldSpec('total_installments', 'মোট কিস্তি', kind: FieldKind.number, min: 1, max: 360, initialFrom: 'policy.total_installments', help: 'খালি রাখলে মেয়াদ থেকে হিসাব হবে।'),
  FieldSpec('min_tenure_months', 'সর্বনিম্ন মাস', kind: FieldKind.number, required: true, min: 1, max: 360, initialFrom: 'policy.min_tenure_months', initial: 1),
  FieldSpec('max_tenure_months', 'সর্বোচ্চ মাস', kind: FieldKind.number, required: true, min: 1, max: 360, initialFrom: 'policy.max_tenure_months', initial: 12, help: 'মোট কিস্তি বা মেয়াদ দিলে সেটিই ধরা হবে।'),
  FieldSpec('default_interest_rate', 'বার্ষিক হার (%)', kind: FieldKind.number, min: 0, max: 100, initialFrom: 'policy.default_interest_rate', initial: 0),
  FieldSpec('calculation_method', 'হিসাবের পদ্ধতি', kind: FieldKind.select, required: true, options: _methods, initialFrom: 'policy.calculation_method', initial: 'reducing'),
  FieldSpec('collection_method', 'আদায়ের পদ্ধতি', kind: FieldKind.select, required: true, options: _methods, initialFrom: 'policy.collection_method', initial: 'reducing'),
  FieldSpec('install_amount_calculation', 'কিস্তি হিসাবের গুণক', kind: FieldKind.number, min: 0, initialFrom: 'policy.install_amount_calculation'),
  FieldSpec('max_loan_limit_amount', 'ঋণের সর্বোচ্চ সীমা', kind: FieldKind.money, min: 0, initialFrom: 'policy.max_loan_limit_amount'),
  FieldSpec('max_loan_limit_percentage', 'সর্বোচ্চ সীমা (%)', kind: FieldKind.number, min: 0, max: 100, initialFrom: 'policy.max_loan_limit_percentage'),
  FieldSpec('grace_months', 'কিস্তি শুরুর আগে ছাড় (মাস)', kind: FieldKind.number, min: 0, max: 24, initialFrom: 'policy.grace_months', initial: 0),
  FieldSpec('interval_months', 'কত মাস পরপর কিস্তি', kind: FieldKind.number, min: 1, max: 12, initialFrom: 'policy.interval_months', initial: 1),
  FieldSpec('is_amortization', 'কিস্তিতে আসল ও চার্জ ভাগ হবে', kind: FieldKind.toggle, initialFrom: 'policy.is_amortization', initial: true),
  FieldSpec('install_amount_view', 'কিস্তির পরিমাণ দেখানো হবে', kind: FieldKind.toggle, initialFrom: 'policy.install_amount_view', initial: true),
  FieldSpec('is_active', 'চালু আছে', kind: FieldKind.toggle, initialFrom: 'policy.is_active', initial: true),
  FieldSpec('fixed_installment_amount', 'নির্দিষ্ট কিস্তি', kind: FieldKind.hidden, initialFrom: 'policy.fixed_installment_amount'),
  FieldSpec('sort_order', 'ক্রম', kind: FieldKind.hidden, initialFrom: 'policy.sort_order'),
  FieldSpec('description', 'বিবরণ', kind: FieldKind.multiline, initialFrom: 'policy.description'),
  FieldSpec('terms', 'শর্ত', kind: FieldKind.multiline, initialFrom: 'policy.terms'),
];

const loanPolicies = ResourceSpec(
  id: 'loan-policies',
  title: 'ঋণের নীতি',
  path: 'loan-policies',
  icon: Icons.policy_outlined,
  permission: _view,
  listProp: 'policies',
  titlePath: 'name',
  subtitlePaths: ['code', 'loan_type_label'],
  statusPath: 'is_active',
  facts: [
    ValueSpec('min_amount', 'সর্বনিম্ন', format: _money),
    ValueSpec('max_amount', 'সর্বোচ্চ', format: _money),
    ValueSpec('total_installments|max_tenure_months', 'মোট কিস্তি'),
    ValueSpec('default_interest_rate', 'বার্ষিক হার', format: ValueFormat.percent),
  ],
  filters: [
    FieldSpec('loan_type', 'ঋণের ধরন', kind: FieldKind.select, optionsFrom: 'loanTypes', optionValue: 'value'),
    FieldSpec('is_active', 'অবস্থা', kind: FieldKind.select, options: [Option('1', 'চালু'), Option('0', 'বন্ধ')]),
  ],
  sections: [
    SectionSpec('সীমা ও মেয়াদ', values: [
      ValueSpec('min_amount', 'সর্বনিম্ন', format: _money),
      ValueSpec('max_amount', 'সর্বোচ্চ', format: _money),
      ValueSpec('tenure_years', 'মেয়াদ (বছর)'),
      ValueSpec('total_installments|max_tenure_months', 'মোট কিস্তি'),
      ValueSpec('grace_months', 'কিস্তি শুরুর আগে ছাড় (মাস)'),
      ValueSpec('interval_months', 'কত মাস পরপর কিস্তি'),
      ValueSpec('max_loan_limit_amount', 'ঋণের সর্বোচ্চ সীমা', format: _money),
      ValueSpec('max_loan_limit_percentage', 'সর্বোচ্চ সীমা', format: ValueFormat.percent),
    ]),
    SectionSpec('হিসাব', values: [
      ValueSpec('default_interest_rate', 'বার্ষিক হার', format: ValueFormat.percent),
      ValueSpec('calculation_method', 'হিসাবের পদ্ধতি'),
      ValueSpec('collection_method', 'আদায়ের পদ্ধতি'),
      ValueSpec('loans_count', 'এই নীতির ঋণ'),
      ValueSpec('description', 'বিবরণ'),
      ValueSpec('terms', 'শর্ত'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'নতুন নীতি', path: 'loan-policies', permission: _create, formPath: 'loan-policies/create', fields: _policyFields),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'সংশোধন করুন',
      path: 'loan-policies/{id}',
      method: 'PUT',
      icon: Icons.edit_outlined,
      permission: _edit,
      formPath: 'loan-policies/{id}/edit',
      fields: _policyFields,
      confirm: 'নতুন আবেদনগুলোতে বদলানো নিয়ম কাজ করবে।',
    ),
    ActionSpec(
      id: 'delete',
      label: 'নীতি মুছুন',
      path: 'loan-policies/{id}',
      method: 'DELETE',
      icon: Icons.delete_outline,
      permission: _delete,
      destructive: true,
      closes: true,
      confirm: 'নীতিটি মুছে যাবে। এই নীতিতে কোনো ঋণ থাকলে মোছা যাবে না।',
    ),
  ],
  keywords: 'loan policy setup rate limit ঋণ নীতি সেটআপ হার সীমা',
);

const _committeeFields = [
  FieldSpec('committee_name', 'কমিটির নাম', required: true, initialFrom: 'committee.committee_name'),
  FieldSpec('establishment_date', 'গঠনের তারিখ', kind: FieldKind.date, required: true, initialFrom: 'committee.establishment_date', initial: 'today'),
  FieldSpec('inactive_date', 'বন্ধের তারিখ', kind: FieldKind.date, initialFrom: 'committee.inactive_date'),
  FieldSpec('is_active', 'চালু আছে', kind: FieldKind.toggle, initialFrom: 'committee.is_active', initial: true),
  FieldSpec('members', 'সদস্য', kind: FieldKind.rows, initialFrom: 'committee.members', columns: [
    FieldSpec('member_type', 'ধরন', kind: FieldKind.select, required: true, options: [Option('internal', 'প্রতিষ্ঠানের কর্মী'), Option('external', 'বাইরের সদস্য')], initialFrom: 'member_type', initial: 'internal'),
    FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, optionsFrom: 'employees', optionLabel: _employeeLabel, initialFrom: 'employee_id', help: 'প্রতিষ্ঠানের কর্মী হলে বাছুন।'),
    FieldSpec('display_name', 'বাইরের সদস্যের নাম', initialFrom: 'display_name'),
  ]),
];

const _committeeFacts = [
  ValueSpec('establishment_date', 'গঠনের তারিখ'),
  ValueSpec('total_member', 'সদস্য'),
  ValueSpec('inactive_date', 'বন্ধের তারিখ'),
];

const _committeeSections = [
  SectionSpec('কমিটি', values: _committeeFacts),
  SectionSpec('সদস্য', listPath: 'members', itemTitle: 'employee_name', itemValues: [
    ValueSpec('designation', 'পদবি'),
    ValueSpec('department', 'বিভাগ'),
    ValueSpec('branch', 'শাখা'),
  ]),
];

const loanCommittees = ResourceSpec(
  id: 'loan-committees',
  title: 'ঋণ কমিটি',
  path: 'loan-committees',
  icon: Icons.groups_outlined,
  permission: _view,
  visible: _viewerOnly,
  listProp: 'committees',
  titlePath: 'committee_name',
  statusPath: 'is_active',
  searchParam: null,
  facts: _committeeFacts,
  sections: _committeeSections,
  create: _committeeCreate,
  actions: [_committeeDelete],
  keywords: 'loan committee members ঋণ কমিটি সদস্য',
);

/// Editors also load the edit page, because only it carries the member employee ids.
/// [ResourceSpec.detailProp] is deliberately not a map: the row keeps its member names
/// on screen while the form reads `committee.*`.
const loanCommitteesEditor = ResourceSpec(
  id: 'loan-committees-editor',
  title: 'ঋণ কমিটি',
  path: 'loan-committees',
  icon: Icons.groups_outlined,
  permission: _view,
  visible: _editor,
  listProp: 'committees',
  titlePath: 'committee_name',
  statusPath: 'is_active',
  searchParam: null,
  facts: _committeeFacts,
  detailPath: 'loan-committees/{id}/edit',
  detailProp: 'committee.id',
  sections: _committeeSections,
  create: _committeeCreate,
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'সংশোধন করুন',
      path: 'loan-committees/{id}',
      method: 'PUT',
      icon: Icons.edit_outlined,
      permission: _edit,
      primary: true,
      formPath: 'loan-transfer/create',
      fields: _committeeFields,
      confirm: 'সদস্য তালিকা নতুন করে সংরক্ষণ হবে।',
    ),
    _committeeDelete,
  ],
  keywords: 'loan committee members edit ঋণ কমিটি সদস্য',
);

/// The committee page sends no employee list; the migration page does, with the same permission.
const _committeeCreate = ActionSpec(id: 'create', label: 'নতুন কমিটি', path: 'loan-committees', permission: _create, formPath: 'loan-migration/create', fields: _committeeFields);

const _committeeDelete = ActionSpec(
  id: 'delete',
  label: 'কমিটি মুছুন',
  path: 'loan-committees/{id}',
  method: 'DELETE',
  icon: Icons.delete_outline,
  permission: _delete,
  destructive: true,
  closes: true,
  confirm: 'কমিটি ও সদস্য তালিকা মুছে যাবে। কোনো আবেদন এই কমিটিতে থাকলে মোছা যাবে না।',
);
