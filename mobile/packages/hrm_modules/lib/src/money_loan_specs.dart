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
bool _creator(Access a) => a.canWrite(_create);
bool _viewerOnly(Access a) => !a.canWrite(_edit);
bool _mayLookUp(Access a) => a.can('employees.view') || a.can('attendance.view') || a.can('reports.view');

/// The website opens this page only to Accounts and Super Admin, never to HR.
bool _accountsDesk(Access a) => a.isSuperAdmin || (a.canWrite(_edit) && !a.can('final-clearances.hr'));

// ---------------------------------------------------------------- option labels

String _loanLabel(Record r) => '${r['employee_label']} · ${r['loan_number']} · ${r['loan_type_label'] ?? r['policy_name'] ?? ''} · Due ${money(r['outstanding_balance'])}';
String _committeeLabel(Record r) => '${r['committee_name']}';
String _employeeLabel(Record r) => '${r['pin'] ?? ''} — ${r['name_en'] ?? r['name_bn'] ?? ''}';
String _selfPolicyLabel(Record r) => (r['total_installments'] is num && r['total_installments'] as num > 0) ? '${r['name']} · ${r['total_installments']} installments' : '${r['name']}';
String _limitPolicyLabel(Record r) => '${r['name']} · ${money(r['min_amount'])} to ${money(r['max_amount'])}';
String _migrationItemLabel(Record r) => '${r['employee_label']} · ${r['policy_name'] ?? ''} · Due ${money(r['outstanding_total'])}';

// ---------------------------------------------------------------- shared options

const _loanStatus = [Option('all', 'All'), Option('active', 'Open'), Option('completed', 'Paid'), Option('cancelled', 'Cancelled')];
const _loanTypes = [Option('all', 'All'), Option('pf_loan', 'PF Loan'), Option('motorcycle_loan', 'Motorcycle Loan'), Option('laptop_loan', 'Laptop Loan'), Option('housing_loan', 'Housing Loan'), Option('other', 'Other')];
const _methods = [Option('reducing', 'Declining balance (Reducing)'), Option('flat', 'Flat rate')];

// ---------------------------------------------------------------- shared sections

const _scheduleSection = SectionSpec('Installment Schedule', listPath: 'schedule', itemTitle: 'scheduled_month', itemValues: [
  ValueSpec('installment_no', 'Installment Number'),
  ValueSpec('due_date', 'Due Date'),
  ValueSpec('principal_amount', 'Principal', format: _money),
  ValueSpec('service_charge_amount', 'Service Charge', format: _money),
  ValueSpec('total_amount', 'Installment', format: _money),
  ValueSpec('paid_amount', 'Payment', format: _money),
  ValueSpec('paid_at', 'Payment Date'),
  ValueSpec('balance_total', 'Balance After', format: _money),
  ValueSpec('status', 'Status', format: ValueFormat.status),
]);

const _loanSections = [
  SectionSpec('Loan Calculation', values: [
    ValueSpec('principal_amount', 'Loan Amount', format: _money),
    ValueSpec('service_charge_amount', 'Service Charge', format: _money),
    ValueSpec('total_payable', 'Total Payable', format: _money),
    ValueSpec('installment_amount', 'Monthly Installment', format: _money),
    ValueSpec('installment_count', 'Total Installments'),
    ValueSpec('paid_installments', 'Paid Installments'),
  ]),
  SectionSpec('Paid & Due', values: [
    ValueSpec('recovered_principal', 'Principal Collected', format: _money),
    ValueSpec('recovered_service_charge', 'Service Charge Collected', format: _money),
    ValueSpec('outstanding_principal', 'Principal Due', format: _money),
    ValueSpec('outstanding_service_charge', 'Service Charge Due', format: _money),
    ValueSpec('outstanding_balance', 'Total Due', format: _money),
  ]),
  SectionSpec('Other Details', values: [
    ValueSpec('employee.label', 'Employee'),
    ValueSpec('employee.branch', 'Branch'),
    ValueSpec('employee.department', 'Department'),
    ValueSpec('employee.designation', 'Designation'),
    ValueSpec('policy.name', 'Loan Policy'),
    ValueSpec('disbursement_date', 'Disbursement Date'),
    ValueSpec('first_installment_date', 'First Installment'),
    ValueSpec('reference_no', 'Reference'),
    ValueSpec('notes', 'Remarks'),
  ]),
  _scheduleSection,
];

const _timelineSection = SectionSpec('Application Stage', listPath: 'timeline', itemTitle: 'label', itemValues: [
  ValueSpec('holders', 'Currently With'),
  ValueSpec('actor', 'Done By'),
  ValueSpec('at', 'Time'),
  ValueSpec('note', 'Remarks'),
]);

/// The official form differs by loan type, so each row reads whichever field exists.
const _selfApplicationSections = [
  SectionSpec('Application', values: [
    ValueSpec('application_date', 'Request Date'),
    ValueSpec('policy_name', 'Loan Type'),
    ValueSpec('applied_amount', 'Applied Amount', format: _money),
    ValueSpec('form.amount_in_words', 'In Words'),
    ValueSpec('form.purpose|form.reason', 'Loan Purpose'),
    ValueSpec('rejection_reason', 'Rejection Reason'),
  ]),
  SectionSpec('Requested By', values: [
    ValueSpec('form.name', 'Name'),
    ValueSpec('form.pin', 'PIN'),
    ValueSpec('form.designation', 'Designation'),
    ValueSpec('form.workplace|form.address', 'Workplace / Address'),
    ValueSpec('form.joining_date', 'Joining'),
    ValueSpec('form.previous_count|form.previous_details', 'Previous Loan'),
  ]),
  SectionSpec('My Action', values: [
    ValueSpec('review.can_act', 'Waiting for my decision', format: ValueFormat.yesNo),
    ValueSpec('review.stage_label', 'Current Stage'),
    ValueSpec('review.has_signature', 'Profile has seal and signature', format: ValueFormat.yesNo),
  ]),
  _timelineSection,
];

const _applicationSections = [
  SectionSpec('Application', values: [
    ValueSpec('employee.label', 'Employee'),
    ValueSpec('employee.branch', 'Branch'),
    ValueSpec('employee.department', 'Department'),
    ValueSpec('employee.designation', 'Designation'),
    ValueSpec('application_date', 'Request Date'),
    ValueSpec('policy.name', 'Loan Policy'),
    ValueSpec('committee_name', 'Committee'),
    ValueSpec('loan_cycle_label', 'Loan Cycle'),
    ValueSpec('notes', 'Remarks'),
    ValueSpec('rejection_reason', 'Rejection Reason'),
  ]),
  SectionSpec('Calculation', values: [
    ValueSpec('applied_amount', 'Applied Amount', format: _money),
    ValueSpec('principal_amount', 'Loan Amount', format: _money),
    ValueSpec('service_charge_amount', 'Service Charge', format: _money),
    ValueSpec('total_payable', 'Total Payable', format: _money),
    ValueSpec('installment_amount_monthly', 'Monthly Installment', format: _money),
    ValueSpec('total_installments', 'Total Installments'),
    ValueSpec('rate_yearly', 'Annual Rate', format: ValueFormat.percent),
  ]),
  SectionSpec('Approval & Disbursement', values: [
    ValueSpec('approver_name', 'Approved By'),
    ValueSpec('approved_at', 'Approved At'),
    ValueSpec('disbursed_at', 'Disbursed At'),
    ValueSpec('loan_number', 'Loan Number'),
  ]),
  _timelineSection,
];

// ---------------------------------------------------------------- review steps

const _comments = FieldSpec('comments', 'Comments & Recommendations', kind: FieldKind.multiline, required: true);

const _reviewActions = [
  ActionSpec(
    id: 'recommend',
    label: 'Recommend & Forward',
    path: 'employee/loan/applications/{id}/forward',
    icon: Icons.forward_outlined,
    primary: true,
    when: _canRecommend,
    fields: [_comments],
    confirm: 'The application will go to the next step with your recommendation, seal and signature.',
  ),
  ActionSpec(
    id: 'final-approve',
    label: 'Approve',
    path: 'employee/loan/applications/{id}/forward',
    icon: Icons.verified_outlined,
    primary: true,
    when: _canGiveApproval,
    fields: [_comments],
    confirm: 'The loan application will be approved and sent to Accounts for disbursement.',
  ),
  ActionSpec(
    id: 'pay-out',
    label: 'Disburse Loan',
    path: 'employee/loan/applications/{id}/forward',
    icon: Icons.payments_outlined,
    primary: true,
    when: _canPayOut,
    fields: [
      FieldSpec('approved_amount', 'Approved Amount', kind: FieldKind.money, required: true, min: 1, initialFrom: 'applied_amount', help: 'Cannot exceed the applied amount.'),
      FieldSpec('disbursement_date', 'Disbursement Date', kind: FieldKind.date, required: true, initial: 'today'),
      _comments,
    ],
    confirm: 'The loan will become active, the installment schedule created and salary deductions started.',
  ),
  ActionSpec(
    id: 'send-back',
    label: 'Return to Applicant',
    path: 'employee/loan/applications/{id}/send-back',
    icon: Icons.undo,
    destructive: true,
    when: _waitingForMe,
    fields: [FieldSpec('comments', 'Return Reason', kind: FieldKind.multiline, required: true)],
    confirm: 'The application will go back to the applicant as a draft.',
  ),
];

// ---------------------------------------------------------------- own applications

const _pfCreatePage = 'employee/loan/applications/create';
const _motorcycleCreatePage = 'employee/loan/applications/motorcycle/create';

const _pfFields = [
  FieldSpec('loan_policy_id', 'Installment Term', kind: FieldKind.select, required: true, optionsFrom: 'policies', optionLabel: _selfPolicyLabel, initialFrom: 'saved_draft.loan_policy_id|policies.0.id'),
  FieldSpec('applied_amount', 'Applied Amount', kind: FieldKind.money, required: true, min: 0, initialFrom: 'saved_draft.applied_amount', help: 'The application cannot be submitted if it exceeds the allowed share of the PF balance.'),
  FieldSpec('amount_in_words', 'Amount in Words', required: true, initialFrom: 'saved_draft.amount_in_words'),
  FieldSpec('reason', 'Reason for Loan', kind: FieldKind.multiline, required: true, initialFrom: 'saved_draft.reason|draft.reason'),
  FieldSpec('address', 'Address', kind: FieldKind.multiline, required: true, initialFrom: 'saved_draft.address|draft.address'),
  FieldSpec('previous_details', 'Previous Loan Details', initialFrom: 'saved_draft.previous_details|draft.previous_details'),
  FieldSpec('previous_settled', 'Previous Loan Repaid On', initialFrom: 'saved_draft.previous_settled|draft.previous_settled'),
  FieldSpec('previous_last_paid_on', 'Last Installment Date', initialFrom: 'saved_draft.previous_last_paid_on|draft.previous_last_paid_on'),
  FieldSpec('previous_remaining', 'Previous Loan Due', initialFrom: 'saved_draft.previous_remaining|draft.previous_remaining'),
];

/// A draft may be incomplete, so nothing is required here.
const _pfDraftFields = [
  FieldSpec('loan_policy_id', 'Installment Term', kind: FieldKind.select, optionsFrom: 'policies', optionLabel: _selfPolicyLabel, initialFrom: 'saved_draft.loan_policy_id|policies.0.id'),
  FieldSpec('applied_amount', 'Applied Amount', kind: FieldKind.money, min: 0, initialFrom: 'saved_draft.applied_amount'),
  FieldSpec('amount_in_words', 'Amount in Words', initialFrom: 'saved_draft.amount_in_words'),
  FieldSpec('reason', 'Reason for Loan', kind: FieldKind.multiline, initialFrom: 'saved_draft.reason|draft.reason'),
  FieldSpec('address', 'Address', kind: FieldKind.multiline, initialFrom: 'saved_draft.address|draft.address'),
  FieldSpec('previous_details', 'Previous Loan Details', initialFrom: 'saved_draft.previous_details|draft.previous_details'),
  FieldSpec('previous_settled', 'Previous Loan Repaid On', initialFrom: 'saved_draft.previous_settled|draft.previous_settled'),
  FieldSpec('previous_last_paid_on', 'Last Installment Date', initialFrom: 'saved_draft.previous_last_paid_on|draft.previous_last_paid_on'),
  FieldSpec('previous_remaining', 'Previous Loan Due', initialFrom: 'saved_draft.previous_remaining|draft.previous_remaining'),
];

const _motorcycleFields = [
  FieldSpec('loan_policy_id', 'Installment Term', kind: FieldKind.select, required: true, optionsFrom: 'policies', optionLabel: _selfPolicyLabel, initialFrom: 'saved_draft.loan_policy_id|policies.0.id'),
  FieldSpec('applied_amount', 'Applied Amount', kind: FieldKind.money, required: true, min: 0, initialFrom: 'saved_draft.applied_amount', help: 'The application cannot be submitted if it exceeds the limit for the position.'),
  FieldSpec('amount_in_words', 'Amount in Words', required: true, initialFrom: 'saved_draft.amount_in_words'),
  FieldSpec('purpose', 'Purpose of Loan', kind: FieldKind.multiline, required: true, initialFrom: 'saved_draft.purpose'),
  FieldSpec('date', 'Form Date', initialFrom: 'saved_draft.date|draft.date', help: 'Day/Month/Year'),
];

const _motorcycleDraftFields = [
  FieldSpec('loan_policy_id', 'Installment Term', kind: FieldKind.select, optionsFrom: 'policies', optionLabel: _selfPolicyLabel, initialFrom: 'saved_draft.loan_policy_id|policies.0.id'),
  FieldSpec('applied_amount', 'Applied Amount', kind: FieldKind.money, min: 0, initialFrom: 'saved_draft.applied_amount'),
  FieldSpec('amount_in_words', 'Amount in Words', initialFrom: 'saved_draft.amount_in_words'),
  FieldSpec('purpose', 'Purpose of Loan', kind: FieldKind.multiline, initialFrom: 'saved_draft.purpose'),
  FieldSpec('date', 'Form Date', initialFrom: 'saved_draft.date|draft.date', help: 'Day/Month/Year'),
];

const _pfSubmitNote = 'The application goes to HR. It cannot be changed after submission.';
const _motorcycleSubmitNote = 'The application goes for recommendation. It cannot be changed after submission.';

const myLoanApplications = ResourceSpec(
  id: 'my-loan-applications',
  title: 'My Loan Applications',
  path: 'employee/loan/applications',
  icon: Icons.edit_document,
  listProp: 'applications',
  titlePath: 'employee_label',
  subtitlePaths: ['application_number', 'policy_name'],
  statusPath: 'status',
  amountPath: 'applied_amount',
  searchParam: null,
  facts: [
    ValueSpec('application_date', 'Date'),
    ValueSpec('installment_amount_monthly', 'Monthly Installment', format: _money),
    ValueSpec('total_installments', 'Total Installments'),
    ValueSpec('stage_label', 'Currently At'),
  ],
  detailPath: 'employee/loan/applications/{id}',
  detailProp: 'application',
  sections: _selfApplicationSections,
  create: ActionSpec(
    id: 'pf-submit',
    label: 'PF Loan Application',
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
      label: 'Motorcycle Loan Application',
      path: 'employee/loan/applications/motorcycle',
      icon: Icons.two_wheeler,
      formPath: _motorcycleCreatePage,
      fields: _motorcycleFields,
      fixed: {'save_draft': false},
      confirm: _motorcycleSubmitNote,
    ),
    ActionSpec(
      id: 'pf-draft',
      label: 'Save PF Loan Draft',
      path: 'employee/loan/applications',
      icon: Icons.save_outlined,
      formPath: _pfCreatePage,
      fields: _pfDraftFields,
      fixed: {'save_draft': true},
    ),
    ActionSpec(
      id: 'motorcycle-draft',
      label: 'Save Motorcycle Loan Draft',
      path: 'employee/loan/applications/motorcycle',
      icon: Icons.save_outlined,
      formPath: _motorcycleCreatePage,
      fields: _motorcycleDraftFields,
      fixed: {'save_draft': true},
    ),
  ],
  actions: [
    ActionSpec(id: 'print', label: 'Print Application', path: 'employee/loan/applications/{id}', method: 'GET', icon: Icons.print_outlined, print: PrintOptions()),
    ActionSpec(
      id: 'continue-pf',
      label: 'Correct & Submit',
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
      label: 'Correct & Submit',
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
  title: 'Loan Recommendations',
  path: 'employee/loan/recommendations',
  icon: Icons.rate_review_outlined,
  listProp: 'applications',
  titlePath: 'employee_label',
  subtitlePaths: ['application_number', 'policy_name'],
  statusPath: 'status',
  amountPath: 'applied_amount',
  searchParam: null,
  facts: [
    ValueSpec('can_act', 'Waiting for my decision', format: ValueFormat.yesNo),
    ValueSpec('stage_label', 'Currently At'),
    ValueSpec('application_date', 'Date'),
  ],
  detailPath: 'employee/loan/recommendations/{id}',
  detailProp: 'application',
  sections: _selfApplicationSections,
  actions: _reviewActions,
  keywords: 'loan recommendation forward approve inbox সুপারিশ অনুমোদন ঋণ মোটরসাইকেল',
);

const myLoans = ResourceSpec(
  id: 'my-loans',
  title: 'My Active & Previous Loans',
  path: 'employee/loan',
  icon: Icons.account_balance_wallet_outlined,
  listProp: 'loans',
  titlePath: 'loan_type_label',
  subtitlePaths: ['loan_number', 'policy_name'],
  statusPath: 'status',
  amountPath: 'principal_amount',
  searchParam: null,
  facts: [
    ValueSpec('outstanding_balance', 'Pending', format: _money),
    ValueSpec('installment_amount', 'Monthly Installment', format: _money),
    ValueSpec('paid_installments', 'Paid Installments'),
    ValueSpec('installment_count', 'Total Installments'),
    ValueSpec('next_due_date', 'Next Installment'),
  ],
  filters: [
    FieldSpec('status', 'Status', kind: FieldKind.select, options: _loanStatus),
    FieldSpec('loan_type', 'Loan Type', kind: FieldKind.select, options: _loanTypes),
  ],
  detailPath: 'employee/loan/{id}',
  detailProp: 'loan',
  sections: _loanSections,
  keywords: 'my loan balance installment schedule আমার ঋণ লোন কিস্তি বাকি',
);

// ---------------------------------------------------------------- applications desk

const _applicationBody = [
  FieldSpec('application_date', 'Request Date', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'application.application_date'),
  FieldSpec('loan_policy_id', 'Loan Policy', kind: FieldKind.select, required: true, optionsFrom: 'policies', optionLabel: _limitPolicyLabel, initialFrom: 'application.loan_policy_id'),
  FieldSpec('applied_amount', 'Applied Amount', kind: FieldKind.money, required: true, min: 1, initialFrom: 'application.applied_amount'),
  FieldSpec('loan_committee_id', 'Committee', kind: FieldKind.select, optionsFrom: 'committees', optionLabel: _committeeLabel, initialFrom: 'application.loan_committee_id'),
  FieldSpec('loan_cycle', 'Loan Cycle', kind: FieldKind.number, min: 1, initialFrom: 'application.loan_cycle', help: 'Filled automatically if left blank.'),
  FieldSpec('notes', 'Remarks', kind: FieldKind.multiline, initialFrom: 'application.notes'),
];

const _newApplicationFields = [
  FieldSpec('employee_id', 'Employee', kind: FieldKind.hidden, required: true, initialFrom: 'id'),
  FieldSpec('application_number', 'Application Number', required: true, initialFrom: 'nextApplicationNumber'),
  ..._applicationBody,
];

const _editApplicationFields = [
  FieldSpec('employee_id', 'Employee', kind: FieldKind.hidden, required: true, initialFrom: 'application.employee_id'),
  FieldSpec('application_number', 'Application Number', required: true, initialFrom: 'application.application_number'),
  ..._applicationBody,
];

const newLoanApplication = ResourceSpec(
  id: 'loan-application-new',
  title: 'New Loan Application',
  path: 'employees/lookup',
  icon: Icons.person_search_outlined,
  permission: _create,
  visible: _mayLookUp,
  listProp: 'items',
  query: {'for_loan': 1, 'limit': 50},
  searchParam: 'q',
  titlePath: 'name_en|name_bn',
  subtitlePaths: ['pin', 'name_en'],
  statusPath: 'status',
  facts: [ValueSpec('pin', 'PIN'), ValueSpec('pf_balance', 'PF Balance', format: _money)],
  actions: [
    ActionSpec(
      id: 'submit',
      label: 'Submit Application',
      path: 'loan-applications',
      icon: Icons.send_outlined,
      permission: _create,
      primary: true,
      formPath: 'loan-applications/create',
      fields: _newApplicationFields,
      fixed: {'submit_for_approval': true},
      confirm: 'A loan application will be created for this employee and sent for approval.',
    ),
    ActionSpec(
      id: 'draft',
      label: 'Save Draft',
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
  ValueSpec('application_date', 'Date'),
  ValueSpec('installment_amount_monthly', 'Monthly Installment', format: _money),
  ValueSpec('total_installments', 'Total Installments'),
];

const _applicationFilters = [
  FieldSpec('status', 'Status', kind: FieldKind.select, options: [
    Option('all', 'All'),
    Option('draft', 'Draft'),
    Option('pending', 'Pending'),
    Option('approved', 'Approved'),
    Option('rejected', 'Rejected'),
    Option('disbursed', 'Disbursed'),
    Option('cancelled', 'Cancelled'),
  ]),
];

bool _hasForm(Record r) => readFirst(r, 'official_form|application.official_form') != null;

const _applicationActions = [
  ActionSpec(id: 'print', label: 'Print Form', path: 'loan-applications/{id}', method: 'GET', icon: Icons.print_outlined, when: _hasForm, print: PrintOptions()),
  ActionSpec(
    id: 'submit',
    label: 'Submit for Approval',
    path: 'loan-applications/{id}',
    method: 'PUT',
    icon: Icons.send_outlined,
    permission: _edit,
    primary: true,
    when: _isDraft,
    formPath: 'loan-applications/{id}/edit',
    fields: _editApplicationFields,
    fixed: {'submit_for_approval': true},
    confirm: 'The application will be sent for approval.',
  ),
  ActionSpec(
    id: 'edit',
    label: 'Edit',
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
    label: 'Cancel without Disbursing',
    path: 'loan-disburse/{id}/cancel',
    icon: Icons.block,
    permission: _edit,
    destructive: true,
    when: _canCancelApproved,
    confirm: 'The approved application will be cancelled without payment. The record stays and the employee can apply again.',
  ),
  ..._reviewActions,
];

const loanApplications = ResourceSpec(
  id: 'loan-applications',
  title: 'All Loan Applications',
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
  title: 'All Loan Applications',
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
      label: 'Restart Workflow',
      path: 'loan-applications/{id}/reset-workflow',
      icon: Icons.restart_alt,
      permission: _view,
      destructive: true,
      when: _canReset,
      fields: [
        FieldSpec('reason', 'Reset Reason', kind: FieldKind.multiline, required: true),
        FieldSpec('password', 'Your Password', kind: FieldKind.password, required: true),
      ],
      confirm: 'All recommendations and approvals will be removed and the application returns to the applicant as a draft.',
    ),
    ActionSpec(
      id: 'delete',
      label: 'Delete Application',
      path: 'loan-applications/{id}',
      method: 'DELETE',
      icon: Icons.delete_outline,
      permission: _delete,
      destructive: true,
      closes: true,
      confirm: 'The application will be permanently deleted and cannot be restored.',
    ),
  ],
  keywords: 'loan applications list delete reset ঋণ আবেদন তালিকা মুছুন রিসেট লোন',
);

const loanApproval = ResourceSpec(
  id: 'loan-approval',
  title: 'Loan Approval',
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
  facts: [..._applicationFacts, ValueSpec('total_payable', 'Total Payable', format: _money)],
  filters: [
    FieldSpec('status', 'Status', kind: FieldKind.select, options: [Option('all', 'All'), Option('pending', 'Pending'), Option('approved', 'Approved'), Option('rejected', 'Rejected')]),
  ],
  detailPath: 'loan-applications/{id}',
  detailProp: 'application',
  sections: _applicationSections,
  actions: [
    ActionSpec(
      id: 'approve',
      label: 'Approve',
      path: 'loan-approval/{id}/approve',
      icon: Icons.verified_outlined,
      permission: _edit,
      primary: true,
      when: _approvePlain,
      confirm: 'The application will be approved and moved to the disbursement list.',
    ),
    // The server demands an amount and a date for every motorcycle loan but uses them only in the
    // accounts step of an employee's own application, so here they are sent without asking.
    ActionSpec(
      id: 'approve-desk-motorcycle',
      label: 'Approve',
      path: 'loan-approval/{id}/approve',
      icon: Icons.verified_outlined,
      permission: _edit,
      primary: true,
      when: _approveDeskMotorcycle,
      fields: [
        FieldSpec('approved_amount', 'Approved Amount', kind: FieldKind.hidden, required: true, initialFrom: 'applied_amount'),
        FieldSpec('disbursement_date', 'Disbursement Date', kind: FieldKind.hidden, required: true, initialFrom: 'application_date'),
      ],
      confirm: 'The applied amount will be approved and moved to the disbursement list. The loan does not start yet.',
    ),
    ActionSpec(
      id: 'approve-motorcycle',
      label: 'Approve & Disburse',
      path: 'loan-approval/{id}/approve',
      icon: Icons.payments_outlined,
      permission: _edit,
      primary: true,
      when: _approveMotorcycle,
      fields: [
        FieldSpec('approved_amount', 'Approved Amount', kind: FieldKind.money, required: true, min: 1, initialFrom: 'applied_amount'),
        FieldSpec('disbursement_date', 'Disbursement Date', kind: FieldKind.date, required: true, initial: 'today'),
      ],
      confirm: 'If the Executive Director has approved, the loan starts now and the schedule is created. Otherwise it goes to the Executive Director first.',
    ),
    ActionSpec(
      id: 'reject',
      label: 'Reject Application',
      path: 'loan-approval/{id}/reject',
      icon: Icons.cancel_outlined,
      permission: _edit,
      destructive: true,
      when: _isPending,
      fields: [FieldSpec('rejection_reason', 'Rejection Reason', kind: FieldKind.multiline, required: true)],
      confirm: 'The application will be rejected and the applicant will see the reason.',
    ),
  ],
  keywords: 'loan approval approve reject ঋণ অনুমোদন বাতিল লোন',
);

const loanDisburse = ResourceSpec(
  id: 'loan-disburse',
  title: 'Loan Disbursement',
  path: 'loan-disburse',
  icon: Icons.payments_outlined,
  permission: _view,
  visible: _creator,
  listProp: 'applications',
  titlePath: 'employee_label|employee.label',
  subtitlePaths: ['application_number', 'policy_name|policy.name'],
  statusPath: 'status',
  amountPath: 'principal_amount',
  searchParam: null,
  facts: [
    ValueSpec('approved_at', 'Approved At'),
    ValueSpec('installment_amount_monthly', 'Monthly Installment', format: _money),
    ValueSpec('total_installments', 'Total Installments'),
    ValueSpec('total_payable', 'Total Payable', format: _money),
  ],
  detailPath: 'loan-applications/{id}',
  detailProp: 'application',
  sections: _applicationSections,
  actions: [
    ActionSpec(
      id: 'disburse',
      label: 'Disburse Loan',
      path: 'loan-disburse/{id}',
      icon: Icons.payments_outlined,
      permission: _create,
      primary: true,
      when: _isApprovedUnpaid,
      fields: [FieldSpec('disbursement_date', 'Disbursement Date', kind: FieldKind.date, required: true, initial: 'today')],
      confirm: 'The loan will become active, the installment schedule created and salary deductions started.',
    ),
    ActionSpec(
      id: 'cancel',
      label: 'Cancel without Disbursing',
      path: 'loan-disburse/{id}/cancel',
      icon: Icons.block,
      permission: _edit,
      destructive: true,
      when: _isApprovedUnpaid,
      confirm: 'The approved application will be cancelled without payment. The record stays and the employee can apply again.',
    ),
  ],
  keywords: 'loan disburse payout ঋণ প্রদান বিতরণ লোন',
);

const secondMotorcycleLoan = ResourceSpec(
  id: 'second-motorcycle-loan',
  title: 'Second Motorcycle Loan',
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
    ValueSpec('active_loan_number', 'Active Loans'),
    ValueSpec('active_loan_cycle', 'Loan Cycle'),
    ValueSpec('max_amount', 'Maximum Limit', format: _money),
  ],
  actions: [
    ActionSpec(
      id: 'issue',
      label: 'Give Second Loan',
      path: 'employee-loans/second-motorcycle',
      icon: Icons.payments_outlined,
      permission: _view,
      primary: true,
      formPath: 'employee-loans/second-motorcycle',
      fields: [
        FieldSpec('employee_id', 'Employee', kind: FieldKind.hidden, required: true, initialFrom: 'id'),
        FieldSpec('loan_policy_id', 'Loan Policy', kind: FieldKind.select, required: true, optionsFrom: 'policies', initialFrom: 'policies.0.id'),
        FieldSpec('principal_amount', 'Loan Amount', kind: FieldKind.money, required: true, min: 1),
        FieldSpec('disbursement_date', 'Disbursement Date', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'defaultDisbursementDate'),
        FieldSpec('notes', 'Remarks', kind: FieldKind.multiline),
      ],
      confirm: 'Another loan will start while the earlier motorcycle loan is still active. Installments of both are deducted from salary.',
    ),
  ],
  keywords: 'second motorcycle loan bike দ্বিতীয় মোটরসাইকেল ঋণ',
);

// ---------------------------------------------------------------- register

const _registerFacts = [
  ValueSpec('outstanding_balance', 'Pending', format: _money),
  ValueSpec('paid_installments', 'Paid Installments'),
  ValueSpec('installment_count', 'Total Installments'),
  ValueSpec('disbursement_date', 'Disbursement Date'),
];

const _registerFilters = [
  FieldSpec('status', 'Status', kind: FieldKind.select, options: _loanStatus),
  FieldSpec('loan_type', 'Loan Type', kind: FieldKind.select, optionsFrom: 'loanTypes', optionValue: 'value', options: [Option('all', 'All')]),
  FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches'),
  FieldSpec('department_id', 'Department', kind: FieldKind.select, optionsFrom: 'departments'),
];

const _registerActions = [
  ActionSpec(
    id: 'full-paid',
    label: 'Pay in Full with Rebate',
    path: 'employee-loans/{id}/full-paid',
    icon: Icons.price_check,
    permission: _edit,
    primary: true,
    when: _hasDue,
    formPath: 'employee-loans/{id}/ledger',
    fields: [
      FieldSpec('collection_date', 'Collection Date', kind: FieldKind.date, required: true, initial: 'today'),
      FieldSpec('include_current_month', 'Also rebate the service charge of this month', kind: FieldKind.toggle, initialFrom: 'defaultIncludeCurrentMonth', help: 'If off, the service charge of this month is collected.'),
      FieldSpec('reference_no', 'Reference'),
      FieldSpec('notes', 'Remarks', kind: FieldKind.multiline, required: true, initial: 'Full Payment with Rebate'),
    ],
    confirm: 'The remaining service charge will be rebated by rule, all remaining installments marked as collected and the loan closed.',
  ),
  ActionSpec(
    id: 'edit-terms',
    label: 'Edit Loan Terms',
    path: 'employee-loans/{id}/ledger-terms',
    method: 'PUT',
    icon: Icons.edit_note,
    permission: _edit,
    formPath: 'employee-loans/{id}/ledger',
    fields: [
      FieldSpec('loan_policy_id', 'Loan Policy', kind: FieldKind.select, optionsFrom: 'policies', initialFrom: 'editTerms.loan_policy_id'),
      FieldSpec('use_manual_terms', 'Use manual terms', kind: FieldKind.toggle, initialFrom: 'editTerms.use_manual_terms'),
      FieldSpec('service_charge_amount', 'Service Charge', kind: FieldKind.money, required: true, min: 0, visibleWhen: _usesManualTerms, initialFrom: 'editTerms.service_charge_amount'),
      FieldSpec('calculation_method', 'Calculation Method', kind: FieldKind.select, options: _methods, initialFrom: 'editTerms.calculation_method', help: 'If left blank, the policy is used.'),
      FieldSpec('disbursement_date', 'Disbursement Date', kind: FieldKind.date, required: true, initialFrom: 'editTerms.disbursement_date_iso'),
      FieldSpec('disburse_amount', 'Loan Amount', kind: FieldKind.money, required: true, min: 1, initialFrom: 'editTerms.disburse_amount'),
      FieldSpec('installment_amount', 'Monthly Installment', kind: FieldKind.money, required: true, min: 1, initialFrom: 'editTerms.installment_amount'),
      FieldSpec('passed_months', 'Months Elapsed', kind: FieldKind.number, required: true, min: 0, max: 360, initialFrom: 'editTerms.passed_months'),
      FieldSpec('total_installments', 'Total Installments', kind: FieldKind.number, required: true, min: 1, max: 360, initialFrom: 'editTerms.total_installments', help: 'Must be more than the months elapsed.'),
      FieldSpec('outstanding_principal', 'Principal Due', kind: FieldKind.money, required: true, min: 0, initialFrom: 'editTerms.outstanding_principal'),
      FieldSpec('outstanding_service_charge', 'Service Charge Due', kind: FieldKind.money, required: true, min: 0, initialFrom: 'editTerms.outstanding_service_charge'),
      FieldSpec('outstanding_total', 'Total Due', kind: FieldKind.money, required: true, min: 0.01, initialFrom: 'editTerms.outstanding_total', help: 'Principal due plus service charge due.'),
    ],
    confirm: 'The loan and installment schedule will be recalculated with the new terms.',
  ),
  ActionSpec(
    id: 'cancel',
    label: 'Cancel Loan',
    path: 'employee-loans/{id}/cancel',
    icon: Icons.block,
    permission: _edit,
    destructive: true,
    when: _isActive,
    confirm: 'The loan will be cancelled and no more installments deducted. The record stays and it can be reactivated. A loan with paid installments cannot be cancelled.',
  ),
  ActionSpec(
    id: 'restore',
    label: 'Reactivate Loan',
    path: 'employee-loans/{id}/restore',
    icon: Icons.restore,
    permission: _edit,
    primary: true,
    when: _isCancelled,
    confirm: 'The loan will be active again and remaining installments deducted from salary.',
  ),
  ActionSpec(
    id: 'rollback',
    label: 'Roll Back Loan',
    path: 'employee-loans/{id}/rollback',
    icon: Icons.settings_backup_restore,
    permission: _edit,
    destructive: true,
    closes: true,
    when: _canRollbackLoan,
    confirm: 'The loan, schedule and ledger will be permanently deleted and cannot be restored.',
  ),
];

const loanRegister = ResourceSpec(
  id: 'loan-register',
  title: 'Loan Register',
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
  title: 'Loan Register',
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
      label: 'Delete Loan',
      path: 'employee-loans/{id}',
      method: 'DELETE',
      icon: Icons.delete_outline,
      permission: _delete,
      destructive: true,
      closes: true,
      confirm: 'The loan, all installments and transactions will be permanently deleted and cannot be restored.',
    ),
  ],
  keywords: 'loan register ledger schedule delete ঋণ রেজিস্টার লেজার কিস্তি মুছুন লোন',
);

const loanMigration = ResourceSpec(
  id: 'loan-migration',
  title: 'Loan Migration',
  path: 'loan-migration',
  icon: Icons.drive_file_move_outlined,
  permission: _view,
  visible: _creator,
  listProp: 'batches',
  titlePath: 'migration_number',
  subtitlePaths: ['committee_name'],
  searchParam: null,
  facts: [
    ValueSpec('closing_date', 'Closing Date'),
    ValueSpec('item_count', 'Loans'),
    ValueSpec('created_by', 'Migrated By'),
    ValueSpec('created_at', 'Time'),
  ],
  detailPath: 'loan-migration/{id}',
  detailProp: 'batch',
  sections: [
    SectionSpec('Batch', values: [
      ValueSpec('closing_date', 'Closing Date'),
      ValueSpec('committee_name', 'Committee'),
      ValueSpec('created_by', 'Migrated By'),
      ValueSpec('created_at', 'Time'),
    ]),
    SectionSpec('Loan List', listPath: 'items', itemTitle: 'employee_label', itemValues: [
      ValueSpec('loan_number', 'Loan Number'),
      ValueSpec('policy_name', 'Loan Policy'),
      ValueSpec('disbursement_date', 'Disbursement Date'),
      ValueSpec('disburse_amount', 'Loan Amount', format: _money),
      ValueSpec('installment_amount', 'Monthly Installment', format: _money),
      ValueSpec('passed_months', 'Elapsed Months'),
      ValueSpec('outstanding_total', 'Total Due', format: _money),
      ValueSpec('use_manual_terms', 'Manual Terms', format: ValueFormat.yesNo),
      ValueSpec('loan_status', 'Status', format: ValueFormat.status),
    ]),
  ],
  create: ActionSpec(
    id: 'create',
    label: 'Migrate Loans',
    path: 'loan-migration',
    permission: _create,
    formPath: 'loan-migration/create',
    fields: [
      FieldSpec('closing_date', 'Closing Date', kind: FieldKind.date, required: true, initialFrom: 'defaultClosingDate'),
      FieldSpec('loan_committee_id', 'Committee', kind: FieldKind.select, required: true, optionsFrom: 'committees', optionLabel: _committeeLabel),
      FieldSpec('rows', 'Loan List', kind: FieldKind.rows, required: true, columns: [
        FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, required: true, optionsFrom: 'employees', optionLabel: _employeeLabel),
        FieldSpec('loan_policy_id', 'Loan Policy', kind: FieldKind.select, required: true, optionsFrom: 'policies'),
        FieldSpec('disbursement_date', 'Disbursement Date', kind: FieldKind.date, required: true),
        FieldSpec('disburse_amount', 'Loan Amount', kind: FieldKind.money, required: true, min: 1),
        FieldSpec('passed_months', 'Months Elapsed', kind: FieldKind.number, required: true, min: 0, max: 360),
        FieldSpec('use_manual_terms', 'Manual Terms', kind: FieldKind.toggle, help: 'If on, enter the service charge and monthly installment. If off, the policy is used.'),
        FieldSpec('service_charge_amount', 'Service Charge', kind: FieldKind.money, min: 0),
        FieldSpec('installment_amount', 'Monthly Installment', kind: FieldKind.money, min: 1),
        FieldSpec('outstanding_principal', 'Principal Due', kind: FieldKind.money, min: 0),
        FieldSpec('outstanding_service_charge', 'Service Charge Due', kind: FieldKind.money, min: 0),
        FieldSpec('outstanding_total', 'Total Due', kind: FieldKind.money, min: 0),
        FieldSpec('calculation_method', 'Calculation Method', kind: FieldKind.select, options: _methods),
      ]),
    ],
    confirm: 'An active loan will be created for every employee in the list and remaining installments deducted from salary.',
  ),
  actions: [
    ActionSpec(
      id: 'edit-batch',
      label: 'Change Closing Date',
      path: 'loan-migration/{id}',
      method: 'PUT',
      icon: Icons.edit_calendar_outlined,
      permission: _edit,
      fields: [
        FieldSpec('closing_date', 'Closing Date', kind: FieldKind.date, required: true, initialFrom: 'closing_date_iso'),
        FieldSpec('loan_committee_id', 'Committee', kind: FieldKind.hidden, initialFrom: 'loan_committee_id'),
      ],
      confirm: 'The closing date of the whole batch will change.',
    ),
    ActionSpec(
      id: 'recalculate-item',
      label: 'Recalculate by Policy',
      path: 'loan-migration/items/{item}/recalculate',
      icon: Icons.calculate_outlined,
      permission: _edit,
      when: _notManual,
      fields: [
        FieldSpec('_policy_terms', '', kind: FieldKind.hidden, initial: false),
        FieldSpec('item', 'Loan', kind: FieldKind.select, required: true, optionsFrom: 'items', optionLabel: _migrationItemLabel, dependsOn: '_policy_terms', optionParent: 'use_manual_terms'),
      ],
      confirm: 'The installment and due amount of the selected loan will be recalculated by the loan policy.',
    ),
  ],
  keywords: 'loan migration legacy old import আগের পুরোনো ঋণ মাইগ্রেশন লোন',
);

const loanRollback = ResourceSpec(
  id: 'loan-rollback',
  title: 'Loan Rollback',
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
    ValueSpec('disbursement_date', 'Disbursement Date'),
    ValueSpec('outstanding_balance', 'Pending', format: _money),
    ValueSpec('application_number|migration_number', 'Source'),
  ],
  filters: [FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches')],
  pageActions: [
    ActionSpec(
      id: 'rollback-many',
      label: 'Roll Back Several Loans',
      path: 'loan-rollback/loans',
      icon: Icons.settings_backup_restore,
      permission: _edit,
      destructive: true,
      when: _hasLoans,
      fields: [FieldSpec('loan_ids', 'Select Loans', kind: FieldKind.multiSelect, required: true, optionsFrom: 'loans', optionLabel: _loanLabel)],
      confirm: 'All selected loans, schedules and ledgers will be permanently deleted. Applications return to pending disbursement.',
    ),
  ],
  actions: [
    ActionSpec(
      id: 'rollback',
      label: 'Roll Back Loan',
      path: 'employee-loans/{id}/rollback',
      icon: Icons.settings_backup_restore,
      permission: _edit,
      destructive: true,
      primary: true,
      confirm: 'The loan, schedule and ledger will be permanently deleted. Its application, if any, returns to pending disbursement.',
    ),
  ],
  keywords: 'loan rollback undo ঋণ রোলব্যাক ফেরত লোন',
);

const migrationRollback = ResourceSpec(
  id: 'loan-migration-rollback',
  title: 'Migration Batch Rollback',
  path: 'loan-rollback',
  icon: Icons.layers_clear_outlined,
  permission: _view,
  visible: _editor,
  listProp: 'migrations',
  titlePath: 'migration_number',
  subtitlePaths: ['committee_name'],
  searchParam: null,
  facts: [
    ValueSpec('closing_date', 'Closing Date'),
    ValueSpec('item_count', 'Loans'),
    ValueSpec('created_at', 'Time'),
  ],
  actions: [
    ActionSpec(
      id: 'rollback',
      label: 'Roll Back Whole Batch',
      path: 'loan-rollback/migrations/{id}',
      icon: Icons.settings_backup_restore,
      permission: _edit,
      destructive: true,
      primary: true,
      confirm: 'All loans, installments and ledgers in this batch will be permanently deleted.',
    ),
  ],
  keywords: 'migration batch rollback undo ব্যাচ রোলব্যাক আগের ঋণ',
);

const loanTransfer = ResourceSpec(
  id: 'loan-transfer',
  title: 'Loan Transfer',
  path: 'loan-transfer',
  icon: Icons.swap_horiz,
  permission: _view,
  visible: _editor,
  listProp: 'transfers',
  titlePath: 'transfer_number',
  subtitlePaths: ['loan_number|loan.loan_number'],
  amountPath: 'outstanding_at_transfer',
  facts: [
    ValueSpec('from_employee_label|from_employee.label', 'From Employee'),
    ValueSpec('to_employee_label|to_employee.label', 'To Employee'),
    ValueSpec('transfer_date', 'Date'),
  ],
  detailPath: 'loan-transfer/{id}',
  detailProp: 'transfer',
  sections: [
    SectionSpec('Transfer', values: [
      ValueSpec('from_employee.label', 'From Employee'),
      ValueSpec('from_employee.branch', 'Previous Branch'),
      ValueSpec('to_employee.label', 'To Employee'),
      ValueSpec('to_employee.branch', 'New Branch'),
      ValueSpec('transfer_date', 'Date'),
      ValueSpec('outstanding_at_transfer', 'Due at Transfer', format: _money),
      ValueSpec('pending_installments_at_transfer', 'Remaining Installments'),
      ValueSpec('reference_no', 'Reference'),
      ValueSpec('notes', 'Remarks'),
      ValueSpec('created_by', 'Done By'),
    ]),
    SectionSpec('Loan', values: [
      ValueSpec('loan.loan_number', 'Loan Number'),
      ValueSpec('loan.loan_type_label', 'Type'),
      ValueSpec('loan.policy_name', 'Loan Policy'),
      ValueSpec('loan.outstanding_balance', 'Current Due', format: _money),
    ]),
  ],
  create: ActionSpec(
    id: 'create',
    label: 'Transfer Loan',
    path: 'loan-transfer',
    permission: _edit,
    formPath: 'loan-transfer/create',
    fields: [
      FieldSpec('employee_loan_id', 'Loan', kind: FieldKind.select, required: true, optionsFrom: 'loans', optionLabel: _loanLabel),
      FieldSpec('to_employee_id', 'To Employee', kind: FieldKind.employee, required: true, optionsFrom: 'employees', optionLabel: _employeeLabel),
      FieldSpec('transfer_date', 'Date', kind: FieldKind.date, required: true, initialFrom: 'defaultTransferDate'),
      FieldSpec('reference_no', 'Reference'),
      FieldSpec('notes', 'Remarks', kind: FieldKind.multiline),
    ],
    confirm: 'The remaining balance and installments will move to the new employee and be deducted from that salary.',
  ),
  keywords: 'loan transfer change employee ঋণ হস্তান্তর বদলি লোন',
);

// ---------------------------------------------------------------- collection

const _loanPick = FieldSpec('employee_loan_id', 'Loan', kind: FieldKind.select, required: true, optionsFrom: 'loans', optionLabel: _loanLabel);
const _collectionDate = FieldSpec('collection_date', 'Date', kind: FieldKind.date, required: true, initialFrom: 'defaultCollectionDate');
const _installmentCount = FieldSpec('installment_count', 'Number of Installments', kind: FieldKind.number, required: true, min: 1, max: 120, initial: 1);
const _reference = FieldSpec('reference_no', 'Reference');
const _notes = FieldSpec('notes', 'Remarks', kind: FieldKind.multiline);

const _batchFacts = [
  ValueSpec('collection_date', 'Date'),
  ValueSpec('item_count', 'Loans'),
  ValueSpec('reference_no', 'Reference'),
  ValueSpec('created_by', 'Collected By'),
  ValueSpec('is_rolled_back', 'Rolled Back', format: ValueFormat.yesNo),
];

const _batchSections = [
  SectionSpec('Collection', values: [
    ValueSpec('collection_type_label', 'Type'),
    ValueSpec('collection_date', 'Date'),
    ValueSpec('total_amount', 'Total', format: _money),
    ValueSpec('reference_no', 'Reference'),
    ValueSpec('notes', 'Remarks'),
    ValueSpec('created_by', 'Collected By'),
    ValueSpec('created_at', 'Time'),
    ValueSpec('is_rolled_back', 'Rolled Back', format: ValueFormat.yesNo),
    ValueSpec('rolled_back_by', 'Rolled Back By'),
    ValueSpec('rolled_back_at', 'Rolled Back At'),
  ]),
  SectionSpec('Loans Included', listPath: 'items', itemTitle: 'employee_label', itemValues: [
    ValueSpec('loan_number', 'Loan Number'),
    ValueSpec('installment_count', 'Installments'),
    ValueSpec('amount', 'Quantity', format: _money),
    ValueSpec('notes', 'Remarks'),
  ]),
  SectionSpec('Transactions', listPath: 'transactions', itemTitle: 'transaction_type_label', itemValues: [
    ValueSpec('installment_no', 'Installment Number'),
    ValueSpec('transaction_date', 'Date'),
    ValueSpec('credit_amount', 'Credit', format: _money),
    ValueSpec('balance_after', 'Balance After', format: _money),
    ValueSpec('notes', 'Remarks'),
  ]),
];

const _batchRollback = [
  ActionSpec(
    id: 'rollback',
    label: 'Roll Back Collection',
    path: 'loan-collection/{id}/rollback',
    icon: Icons.settings_backup_restore,
    permission: _edit,
    destructive: true,
    when: _canRollbackBatch,
    confirm: 'This collection will be cancelled, the installments become due again and the loan balance increases.',
  ),
];

const loanCollection = ResourceSpec(
  id: 'loan-collection',
  title: 'Installment Collection',
  path: 'loan-collection',
  icon: Icons.point_of_sale_outlined,
  permission: _view,
  listProp: 'batches',
  titlePath: 'batch_number',
  subtitlePaths: ['collection_type_label'],
  amountPath: 'total_amount',
  facts: _batchFacts,
  filters: [
    FieldSpec('collection_type', 'Type', kind: FieldKind.select, options: [
      Option('single', 'Single Loan'),
      Option('batch', 'Multiple Loans'),
      Option('advance', 'Advance Installments'),
      Option('waive', 'Waiver'),
      Option('rebate', 'Rebate'),
    ]),
  ],
  detailPath: 'loan-collection/{id}',
  detailProp: 'batch',
  sections: _batchSections,
  create: ActionSpec(
    id: 'single',
    label: 'Installment Collection',
    path: 'loan-collection/single',
    permission: _edit,
    formPath: 'loan-collection/single',
    fields: [_loanPick, _installmentCount, _collectionDate, _reference, _notes],
    confirm: 'Installments received outside payroll will be recorded as collected and the loan balance reduced.',
  ),
  pageActions: [
    ActionSpec(
      id: 'batch',
      label: 'Multiple Loan Collection',
      path: 'loan-collection/batch',
      icon: Icons.playlist_add_check,
      permission: _edit,
      formPath: 'loan-collection/batch',
      fields: [
        _collectionDate,
        _reference,
        _notes,
        FieldSpec('rows', 'Loan List', kind: FieldKind.rows, required: true, columns: [_loanPick, _installmentCount, FieldSpec('notes', 'Remarks')]),
      ],
      confirm: 'Installments of all loans in the list will be recorded as collected and the balances reduced.',
    ),
    ActionSpec(
      id: 'advance',
      label: 'Collect Advance Installments',
      path: 'loan-collection/advance',
      icon: Icons.fast_forward_outlined,
      permission: _edit,
      formPath: 'loan-collection/advance',
      fields: [_loanPick, _installmentCount, _collectionDate, _reference, _notes],
      confirm: 'Upcoming installments will be marked as paid in advance, so they are not deducted from salary in those months.',
    ),
    ActionSpec(
      id: 'waive',
      label: 'Waive Installments',
      path: 'loan-collection/waive',
      icon: Icons.money_off,
      permission: _edit,
      destructive: true,
      formPath: 'loan-collection/waive',
      fields: [_loanPick, _installmentCount, _collectionDate, _reference, FieldSpec('notes', 'Waiver Reason', kind: FieldKind.multiline, required: true)],
      confirm: 'The installments will be waived without payment and the loan balance reduced.',
    ),
    ActionSpec(
      id: 'rebate',
      label: 'Close Loan with Rebate',
      path: 'loan-collection/rebate',
      icon: Icons.price_check,
      permission: _edit,
      formPath: 'loan-collection/rebate',
      fields: [
        _loanPick,
        _collectionDate,
        FieldSpec('include_current_month', 'Also rebate the service charge of this month', kind: FieldKind.toggle, initialFrom: 'defaultIncludeCurrentMonth', help: 'If off, the service charge of this month is collected.'),
        FieldSpec('amount', 'Rebate Amount', kind: FieldKind.money, min: 0, help: 'If left blank, it is calculated by rule.'),
        _reference,
        _notes,
      ],
      confirm: 'The full balance minus the rebate will be marked as collected and the loan closed.',
    ),
  ],
  actions: _batchRollback,
  keywords: 'loan collection installment advance waive rebate batch কিস্তি আদায় আগাম মওকুফ রিবেট',
);

const loanCollectionRollback = ResourceSpec(
  id: 'loan-collection-rollback',
  title: 'Collection Rollback',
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
  FieldSpec('name', 'Policy Name', required: true, initialFrom: 'policy.name'),
  FieldSpec('code', 'Code', initialFrom: 'policy.code', help: 'Created from the name if left blank.'),
  FieldSpec('loan_type', 'Loan Type', kind: FieldKind.select, required: true, optionsFrom: 'loanTypes', optionValue: 'value', initialFrom: 'policy.loan_type', initial: 'other'),
  FieldSpec('min_amount', 'Minimum Amount', kind: FieldKind.money, required: true, min: 0, initialFrom: 'policy.min_amount', initial: 0),
  FieldSpec('max_amount', 'Maximum Amount', kind: FieldKind.money, required: true, initialFrom: 'policy.max_amount', help: 'Must be more than the minimum.'),
  FieldSpec('tenure_years', 'Term (years)', kind: FieldKind.number, min: 1, max: 50, initialFrom: 'policy.tenure_years'),
  FieldSpec('total_installments', 'Total Installments', kind: FieldKind.number, min: 1, max: 360, initialFrom: 'policy.total_installments', help: 'If left blank, it is calculated from the term.'),
  FieldSpec('min_tenure_months', 'Minimum Months', kind: FieldKind.number, required: true, min: 1, max: 360, initialFrom: 'policy.min_tenure_months', initial: 1),
  FieldSpec('max_tenure_months', 'Maximum Months', kind: FieldKind.number, required: true, min: 1, max: 360, initialFrom: 'policy.max_tenure_months', initial: 12, help: 'If total installments or term is given, that is used.'),
  FieldSpec('default_interest_rate', 'Annual Rate (%)', kind: FieldKind.number, min: 0, max: 100, initialFrom: 'policy.default_interest_rate', initial: 0),
  FieldSpec('calculation_method', 'Calculation Method', kind: FieldKind.select, required: true, options: _methods, initialFrom: 'policy.calculation_method', initial: 'reducing'),
  FieldSpec('collection_method', 'Collection Method', kind: FieldKind.select, required: true, options: _methods, initialFrom: 'policy.collection_method', initial: 'reducing'),
  FieldSpec('install_amount_calculation', 'Installment Factor', kind: FieldKind.number, min: 0, initialFrom: 'policy.install_amount_calculation'),
  FieldSpec('max_loan_limit_amount', 'Loan Limit', kind: FieldKind.money, min: 0, initialFrom: 'policy.max_loan_limit_amount'),
  FieldSpec('max_loan_limit_percentage', 'Maximum Limit (%)', kind: FieldKind.number, min: 0, max: 100, initialFrom: 'policy.max_loan_limit_percentage'),
  FieldSpec('grace_months', 'Grace Period (months)', kind: FieldKind.number, min: 0, max: 24, initialFrom: 'policy.grace_months', initial: 0),
  FieldSpec('interval_months', 'Installment Interval (months)', kind: FieldKind.number, min: 1, max: 12, initialFrom: 'policy.interval_months', initial: 1),
  FieldSpec('is_amortization', 'Split installments into principal and charge', kind: FieldKind.toggle, initialFrom: 'policy.is_amortization', initial: true),
  FieldSpec('install_amount_view', 'Show installment amount', kind: FieldKind.toggle, initialFrom: 'policy.install_amount_view', initial: true),
  FieldSpec('is_active', 'Enabled', kind: FieldKind.toggle, initialFrom: 'policy.is_active', initial: true),
  FieldSpec('fixed_installment_amount', 'Fixed Installment', kind: FieldKind.hidden, initialFrom: 'policy.fixed_installment_amount'),
  FieldSpec('sort_order', 'Rank', kind: FieldKind.hidden, initialFrom: 'policy.sort_order'),
  FieldSpec('description', 'Description', kind: FieldKind.multiline, initialFrom: 'policy.description'),
  FieldSpec('terms', 'Terms', kind: FieldKind.multiline, initialFrom: 'policy.terms'),
];

const loanPolicies = ResourceSpec(
  id: 'loan-policies',
  title: 'Loan Policies',
  path: 'loan-policies',
  icon: Icons.policy_outlined,
  permission: _view,
  listProp: 'policies',
  titlePath: 'name',
  subtitlePaths: ['code', 'loan_type_label'],
  statusPath: 'is_active',
  facts: [
    ValueSpec('min_amount', 'Minimum', format: _money),
    ValueSpec('max_amount', 'Maximum', format: _money),
    ValueSpec('total_installments|max_tenure_months', 'Total Installments'),
    ValueSpec('default_interest_rate', 'Annual Rate', format: ValueFormat.percent),
  ],
  filters: [
    FieldSpec('loan_type', 'Loan Type', kind: FieldKind.select, optionsFrom: 'loanTypes', optionValue: 'value'),
    FieldSpec('is_active', 'Status', kind: FieldKind.select, options: [Option('1', 'Open'), Option('0', 'Closed')]),
  ],
  sections: [
    SectionSpec('Limits & Term', values: [
      ValueSpec('min_amount', 'Minimum', format: _money),
      ValueSpec('max_amount', 'Maximum', format: _money),
      ValueSpec('tenure_years', 'Term (years)'),
      ValueSpec('total_installments|max_tenure_months', 'Total Installments'),
      ValueSpec('grace_months', 'Grace Period (months)'),
      ValueSpec('interval_months', 'Installment Interval (months)'),
      ValueSpec('max_loan_limit_amount', 'Loan Limit', format: _money),
      ValueSpec('max_loan_limit_percentage', 'Maximum Limit', format: ValueFormat.percent),
    ]),
    SectionSpec('Calculation', values: [
      ValueSpec('default_interest_rate', 'Annual Rate', format: ValueFormat.percent),
      ValueSpec('calculation_method', 'Calculation Method'),
      ValueSpec('collection_method', 'Collection Method'),
      ValueSpec('loans_count', 'Loans under This Policy'),
      ValueSpec('description', 'Description'),
      ValueSpec('terms', 'Terms'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'New Policy', path: 'loan-policies', permission: _create, formPath: 'loan-policies/create', fields: _policyFields),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'Edit',
      path: 'loan-policies/{id}',
      method: 'PUT',
      icon: Icons.edit_outlined,
      permission: _edit,
      formPath: 'loan-policies/{id}/edit',
      fields: _policyFields,
      confirm: 'The changed rules apply to new applications.',
    ),
    ActionSpec(
      id: 'delete',
      label: 'Delete Policy',
      path: 'loan-policies/{id}',
      method: 'DELETE',
      icon: Icons.delete_outline,
      permission: _delete,
      destructive: true,
      closes: true,
      confirm: 'The policy will be deleted. It cannot be deleted if it has loans.',
    ),
  ],
  keywords: 'loan policy setup rate limit ঋণ নীতি সেটআপ হার সীমা',
);

const _committeeFields = [
  FieldSpec('committee_name', 'Committee Name', required: true, initialFrom: 'committee.committee_name'),
  FieldSpec('establishment_date', 'Formation Date', kind: FieldKind.date, required: true, initialFrom: 'committee.establishment_date', initial: 'today'),
  FieldSpec('inactive_date', 'Closing Date', kind: FieldKind.date, initialFrom: 'committee.inactive_date'),
  FieldSpec('is_active', 'Enabled', kind: FieldKind.toggle, initialFrom: 'committee.is_active', initial: true),
  FieldSpec('members', 'Members', kind: FieldKind.rows, initialFrom: 'committee.members', columns: [
    FieldSpec('member_type', 'Type', kind: FieldKind.select, required: true, options: [Option('internal', 'Employee Member'), Option('external', 'External Member')], initialFrom: 'member_type', initial: 'internal'),
    FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, optionsFrom: 'employees', optionLabel: _employeeLabel, initialFrom: 'employee_id', help: 'Select if the member is an employee.'),
    FieldSpec('display_name', 'External Member Name', initialFrom: 'display_name'),
  ]),
];

const _committeeFacts = [
  ValueSpec('establishment_date', 'Formation Date'),
  ValueSpec('total_member', 'Members'),
  ValueSpec('inactive_date', 'Closing Date'),
];

const _committeeSections = [
  SectionSpec('Committee', values: _committeeFacts),
  SectionSpec('Members', listPath: 'members', itemTitle: 'employee_name', itemValues: [
    ValueSpec('designation', 'Designation'),
    ValueSpec('department', 'Department'),
    ValueSpec('branch', 'Branch'),
  ]),
];

const loanCommittees = ResourceSpec(
  id: 'loan-committees',
  title: 'Loan Committees',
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
  title: 'Loan Committees',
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
      label: 'Edit',
      path: 'loan-committees/{id}',
      method: 'PUT',
      icon: Icons.edit_outlined,
      permission: _edit,
      primary: true,
      formPath: 'loan-transfer/create',
      fields: _committeeFields,
      confirm: 'The member list will be saved again.',
    ),
    _committeeDelete,
  ],
  keywords: 'loan committee members edit ঋণ কমিটি সদস্য',
);

/// The committee page sends no employee list; the migration page does, with the same permission.
const _committeeCreate = ActionSpec(id: 'create', label: 'New Committee', path: 'loan-committees', permission: _create, formPath: 'loan-migration/create', fields: _committeeFields);

const _committeeDelete = ActionSpec(
  id: 'delete',
  label: 'Delete Committee',
  path: 'loan-committees/{id}',
  method: 'DELETE',
  icon: Icons.delete_outline,
  permission: _delete,
  destructive: true,
  closes: true,
  confirm: 'The committee and its members will be deleted. It cannot be deleted if applications use it.',
);
