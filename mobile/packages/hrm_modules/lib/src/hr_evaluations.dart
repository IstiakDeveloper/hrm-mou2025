import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'hr_shared.dart';

// Shared by the four evaluations ---------------------------------------------

const _statuses = [
  Option('draft', 'Draft'),
  Option('submitted_to_rm', 'With Regional Manager'),
  Option('submitted_to_zm', 'With Zonal Manager'),
  Option('submitted_to_director', 'With Director'),
  Option('submitted_to_director_fa', 'With Director (Finance)'),
  Option('submitted_to_hr', 'With HR'),
  Option('submitted_to_ed', 'With Executive Director'),
  Option('approved', 'Approved'),
  Option('rejected', 'Rejected'),
];

const _forms = [
  Option('officer_abm', 'Form A: Officer & Assistant Manager'),
  Option('accountant', 'Form B: Accountant'),
  Option('bm_and_above', 'Form C: Branch Manager & Above'),
];

const _grades = [
  Option('excellent', 'Outstanding (85 or more)'),
  Option('very_good', 'Very Good (65 to 84)'),
  Option('good', 'Good (50 to 64)'),
  Option('not_satisfactory', 'Unsatisfactory (below 50)'),
];

const _filters = [
  FieldSpec('status', 'Status', kind: FieldKind.select, options: _statuses),
  FieldSpec('form_type', 'Form', kind: FieldKind.select, options: _forms),
  FieldSpec('month', 'Month', kind: FieldKind.month),
];

const _placeFilters = [
  ..._filters,
  FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches'),
  FieldSpec('zone_id', 'Zone', kind: FieldKind.select, optionsFrom: 'zones'),
];

bool _flag(Record r, String key) => r[key] == true;
bool _canSubmit(Record r) => _flag(r, 'canSubmit');
bool _canSendBack(Record r) => _flag(r, 'canSendBack');
bool _atHr(Record r) => _flag(r, 'canApprove') && r['status'] == 'submitted_to_hr';
bool _atEd(Record r) => _flag(r, 'canApprove') && r['status'] == 'submitted_to_ed';
bool _atReviewer(Record r) => _flag(r, 'canApprove') && !_atHr(r) && !_atEd(r);
bool _canReset(Record r) => superAdminFlag(r) && r['status'] != 'draft';

const _resetFields = [
  FieldSpec('reason', 'Reset Reason', kind: FieldKind.multiline, required: true),
  passwordField,
];

const _submitText = 'The evaluation goes to the next reviewer after submission. It cannot be submitted with empty fields.';
const _resetText = 'All signatures will be removed and the evaluation returns to the submitter as a draft.';
const _deleteText = 'The evaluation will be permanently deleted.';

const _totalField = FieldSpec('total_score', 'Total Score', kind: FieldKind.number, required: true, min: 0, max: 100, initialFrom: 'evaluation.total_score', help: 'Enter the sum of all scores below. Update it if any score changes.');
const _gradeField = FieldSpec('calculated_grade', 'Grade', kind: FieldKind.select, required: true, options: _grades, initialFrom: 'evaluation.calculated_grade');

String _criterion(Record o) => '${o['criteria_name'] ?? o['name_bn'] ?? o['name_en']} (full marks ${o['max_score']})';

/// Saved score lines. Keys, names and full marks travel unseen so the paper keeps its wording.
const _scoreField = FieldSpec('scores', 'Scores', kind: FieldKind.rows, required: true, initialFrom: 'evaluation.scores', columns: [
  FieldSpec('section_key', '', kind: FieldKind.hidden, initialFrom: 'section_key'),
  FieldSpec('section_name', '', kind: FieldKind.hidden, initialFrom: 'section_name'),
  FieldSpec('criteria_name', '', kind: FieldKind.hidden, initialFrom: 'criteria_name'),
  FieldSpec('max_score', '', kind: FieldKind.hidden, initialFrom: 'max_score'),
  FieldSpec('entered', '', kind: FieldKind.hidden, initial: true),
  FieldSpec('criteria_key', 'Subject', kind: FieldKind.select, required: true, optionsFrom: 'evaluation.scores', optionValue: 'criteria_key', optionLabel: _criterion, initialFrom: 'criteria_key'),
  FieldSpec('obtained_score', 'Obtained Score', kind: FieldKind.number, required: true, min: 0, initialFrom: 'obtained_score'),
]);

const _writtenFields = [
  FieldSpec('strengths', 'Strengths & Skills', kind: FieldKind.multiline, required: true, initialFrom: 'evaluation.strengths'),
  FieldSpec('weaknesses', 'Weaknesses', kind: FieldKind.multiline, required: true, initialFrom: 'evaluation.weaknesses'),
  FieldSpec('training_need', 'Training Needs', kind: FieldKind.multiline, required: true, initialFrom: 'evaluation.training_need'),
];

const _educationFields = [
  FieldSpec('education_at_joining', 'Education at Joining', required: true, initialFrom: 'evaluation.education_at_joining'),
  FieldSpec('education_current', 'Current Education', required: true, initialFrom: 'evaluation.education_current'),
];

const _closingMonth = FieldSpec('closing_month', 'Closing Month', required: true, initialFrom: 'evaluation.closing_month', help: 'e.g. November 2026');
const _cashier = FieldSpec('has_cashier', 'Branch has a cashier', kind: FieldKind.toggle, initialFrom: 'evaluation.has_cashier');

const _promotionOperations = [
  FieldSpec('members_count', 'Members', kind: FieldKind.number, required: true, initialFrom: 'evaluation.members_count'),
  FieldSpec('borrowers_count', 'Borrowers', kind: FieldKind.number, required: true, initialFrom: 'evaluation.borrowers_count'),
  FieldSpec('loan_balance', 'Loan Outstanding', kind: FieldKind.money, required: true, initialFrom: 'evaluation.loan_balance'),
  FieldSpec('savings_balance', 'Savings Balance', kind: FieldKind.money, required: true, initialFrom: 'evaluation.savings_balance'),
  FieldSpec('overdue_borrowers', 'Overdue Members', kind: FieldKind.number, required: true, initialFrom: 'evaluation.overdue_borrowers'),
  FieldSpec('overdue_amount', 'Overdue Amount', kind: FieldKind.money, required: true, initialFrom: 'evaluation.overdue_amount'),
  FieldSpec('otr_pct', 'OTR (%)', kind: FieldKind.number, required: true, initialFrom: 'evaluation.otr_pct'),
  FieldSpec('par_pct', 'PAR (%)', kind: FieldKind.number, required: true, initialFrom: 'evaluation.par_pct'),
];

const _operationFields = [
  FieldSpec('joining_members_count', 'Members at Joining', kind: FieldKind.number, initialFrom: 'evaluation.joining_members_count'),
  FieldSpec('joining_borrowers_count', 'Borrowers at Joining', kind: FieldKind.number, initialFrom: 'evaluation.joining_borrowers_count'),
  FieldSpec('joining_loan_balance', 'Loan Outstanding at Joining', kind: FieldKind.money, initialFrom: 'evaluation.joining_loan_balance'),
  FieldSpec('joining_savings_balance', 'Savings Balance at Joining', kind: FieldKind.money, initialFrom: 'evaluation.joining_savings_balance'),
  FieldSpec('joining_overdue_borrowers', 'Overdue Members at Joining', kind: FieldKind.number, initialFrom: 'evaluation.joining_overdue_borrowers'),
  FieldSpec('joining_overdue_amount', 'Overdue Amount at Joining', kind: FieldKind.money, initialFrom: 'evaluation.joining_overdue_amount'),
  FieldSpec('joining_otr_pct', 'OTR at Joining (%)', kind: FieldKind.number, initialFrom: 'evaluation.joining_otr_pct'),
  FieldSpec('joining_par_pct', 'PAR at Joining (%)', kind: FieldKind.number, initialFrom: 'evaluation.joining_par_pct'),
  FieldSpec('closing_members_count', 'Closing Members', kind: FieldKind.number, required: true, initialFrom: 'evaluation.closing_members_count'),
  FieldSpec('closing_borrowers_count', 'Closing Borrowers', kind: FieldKind.number, required: true, initialFrom: 'evaluation.closing_borrowers_count'),
  FieldSpec('closing_loan_balance', 'Closing Loan Outstanding', kind: FieldKind.money, required: true, initialFrom: 'evaluation.closing_loan_balance'),
  FieldSpec('closing_savings_balance', 'Closing Savings Balance', kind: FieldKind.money, required: true, initialFrom: 'evaluation.closing_savings_balance'),
  FieldSpec('closing_overdue_borrowers', 'Closing Overdue Members', kind: FieldKind.number, required: true, initialFrom: 'evaluation.closing_overdue_borrowers'),
  FieldSpec('closing_overdue_amount', 'Closing Overdue Amount', kind: FieldKind.money, required: true, initialFrom: 'evaluation.closing_overdue_amount'),
  FieldSpec('closing_otr_pct', 'Closing OTR (%)', kind: FieldKind.number, required: true, initialFrom: 'evaluation.closing_otr_pct'),
  FieldSpec('closing_par_pct', 'Closing PAR (%)', kind: FieldKind.number, required: true, initialFrom: 'evaluation.closing_par_pct'),
];

const _hrFields = [
  FieldSpec('hr_financial_irregularity', 'Any financial irregularity?', kind: FieldKind.select, required: true, options: yesNo, initialFrom: 'hr_financial_irregularity'),
  FieldSpec('hr_disciplinary_action', 'Any disciplinary action?', kind: FieldKind.select, required: true, options: yesNo, initialFrom: 'hr_disciplinary_action'),
  FieldSpec('hr_audit_objection', 'Any audit objection?', kind: FieldKind.select, required: true, options: yesNo, initialFrom: 'hr_audit_objection'),
  FieldSpec('hr_leave_without_pay', 'Any leave without pay?', kind: FieldKind.select, required: true, options: yesNo, initialFrom: 'hr_leave_without_pay'),
];

const _hrValues = SectionSpec('HR Verification', values: [
  ValueSpec('hr_financial_irregularity', 'Financial Irregularity'),
  ValueSpec('hr_disciplinary_action', 'Disciplinary Actions'),
  ValueSpec('hr_audit_objection', 'Audit Objection'),
  ValueSpec('hr_leave_without_pay', 'Leave Without Pay'),
]);

const _scoreSection = SectionSpec('Scores', listPath: 'scores', itemTitle: 'criteria_name', itemValues: [
  ValueSpec('section_name', 'Section'),
  ValueSpec('max_score', 'Full Marks'),
  ValueSpec('obtained_score', 'Obtained Score'),
]);

const _writtenSection = SectionSpec('Written Assessment', values: [
  ValueSpec('strengths', 'Strengths & Skills'),
  ValueSpec('weaknesses', 'Weaknesses'),
  ValueSpec('training_need', 'Training Needs'),
  ValueSpec('other_remarks', 'Other Remarks'),
]);

const _operationSection = SectionSpec('Performance Status', values: [
  ValueSpec('closing_month', 'Closing Month'),
  ValueSpec('joining_members_count', 'Members at Joining'),
  ValueSpec('joining_borrowers_count', 'Borrowers at Joining'),
  ValueSpec('joining_loan_balance', 'Loan Outstanding at Joining', format: ValueFormat.money),
  ValueSpec('joining_savings_balance', 'Savings Balance at Joining', format: ValueFormat.money),
  ValueSpec('joining_overdue_borrowers', 'Overdue Members at Joining'),
  ValueSpec('joining_overdue_amount', 'Overdue Amount at Joining', format: ValueFormat.money),
  ValueSpec('joining_otr_pct', 'OTR at Joining (%)'),
  ValueSpec('joining_par_pct', 'PAR at Joining (%)'),
  ValueSpec('closing_members_count', 'Closing Members'),
  ValueSpec('closing_borrowers_count', 'Closing Borrowers'),
  ValueSpec('closing_loan_balance', 'Closing Loan Outstanding', format: ValueFormat.money),
  ValueSpec('closing_savings_balance', 'Closing Savings Balance', format: ValueFormat.money),
  ValueSpec('closing_overdue_borrowers', 'Closing Overdue Members'),
  ValueSpec('closing_overdue_amount', 'Closing Overdue Amount', format: ValueFormat.money),
  ValueSpec('closing_otr_pct', 'Closing OTR (%)'),
  ValueSpec('closing_par_pct', 'Closing PAR (%)'),
]);

// Promotion evaluation -------------------------------------------------------

const _promotionChoices = [
  Option('recommended', 'Promotion Recommendation'),
  Option('consider_later', 'May be considered later'),
  Option('not_suitable', 'Not suitable'),
];

bool _considersLater(Record v) => v['recommendation_status'] == 'consider_later';

const _promotionDecision = [
  FieldSpec('recommendation_status', 'Recommendation', kind: FieldKind.select, required: true, options: _promotionChoices, initialFrom: 'recommendation_status|evaluation.recommendation_status'),
  FieldSpec('consider_after_months', 'Consider After (months)', kind: FieldKind.number, required: true, min: 1, visibleWhen: _considersLater, initialFrom: 'consider_after_months|evaluation.consider_after_months'),
];

const promotionEvaluations = ResourceSpec(
  id: 'promotion-evaluations',
  title: 'Promotion Evaluations',
  path: 'promotion-evaluations',
  icon: Icons.stars_outlined,
  permission: 'promotion-evaluations.view',
  listProp: 'evaluations',
  titlePath: personTitle,
  subtitlePaths: ['employee.pin', 'employee.designation.name', 'employee.branch.name'],
  statusPath: 'status',
  facts: [ValueSpec('total_score', 'Total Score'), ValueSpec('calculated_grade', 'Grade', format: ValueFormat.status)],
  filters: _filters,
  detailPath: 'promotion-evaluations/{id}',
  detailProp: 'evaluation',
  sections: [
    SectionSpec('Evaluation Details', values: [
      ValueSpec('currentStageLabel', 'Currently With'),
      ValueSpec('sentBackReason', 'Return Reason'),
      ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
      ValueSpec('branch.name', 'Branch'),
      ValueSpec('total_score', 'Total Score'),
      ValueSpec('calculated_grade', 'Grade', format: ValueFormat.status),
      ValueSpec('recommendation_status', 'Recommendation', format: ValueFormat.status),
      ValueSpec('consider_after_months', 'Consider After (months)'),
      ValueSpec('current_station_joining_date', 'Joined Current Workplace', format: ValueFormat.date),
      ValueSpec('service_length_current_post', 'Service in Current Position'),
      ValueSpec('education_at_joining', 'Education at Joining'),
      ValueSpec('education_current', 'Current Education'),
      ValueSpec('initiator.name', 'Submitted By'),
    ]),
    SectionSpec('Performance Status', values: [
      ValueSpec('closing_month', 'Closing Month'),
  ValueSpec('members_count', 'Members'),
  ValueSpec('borrowers_count', 'Borrowers'),
  ValueSpec('loan_balance', 'Loan Outstanding', format: ValueFormat.money),
  ValueSpec('savings_balance', 'Savings Balance', format: ValueFormat.money),
  ValueSpec('overdue_borrowers', 'Overdue Members'),
  ValueSpec('overdue_amount', 'Overdue Amount', format: ValueFormat.money),
  ValueSpec('otr_pct', 'OTR (%)'),
  ValueSpec('par_pct', 'PAR (%)'),
    ]),
    _scoreSection,
    _writtenSection,
    _hrValues,
    signatureSection,
  ],
  create: ActionSpec(id: 'create', label: 'New Draft', path: 'promotion-evaluations', permission: 'promotion-evaluations.create', formPath: 'promotion-evaluations/employees/lookup?limit=25', confirm: 'This only starts a draft. Criteria scores must be entered from the website the first time.', fields: [
    FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, required: true, optionsFrom: 'items'),
    FieldSpec('current_station_joining_date', 'Joined Current Workplace', kind: FieldKind.date),
    FieldSpec('service_length_current_post', 'Service in Current Position'),
    FieldSpec('education_at_joining', 'Education at Joining'),
    FieldSpec('education_current', 'Current Education'),
    FieldSpec('strengths', 'Strengths & Skills', kind: FieldKind.multiline),
    FieldSpec('weaknesses', 'Weaknesses', kind: FieldKind.multiline),
    FieldSpec('training_need', 'Training Needs', kind: FieldKind.multiline),
  ]),
  actions: [
    ActionSpec(id: 'submit', label: 'Submit', path: 'promotion-evaluations/{id}/forward', icon: Icons.send_outlined, permission: 'promotion-evaluations.view', when: _canSubmit, primary: true, confirm: _submitText),
    ActionSpec(id: 'forward', label: 'Recommend & Forward', path: 'promotion-evaluations/{id}/forward', icon: Icons.send_outlined, permission: 'promotion-evaluations.view', when: _atReviewer, primary: true, fields: [..._promotionDecision, requiredComments]),
    ActionSpec(id: 'hr-verify', label: 'HR Verification', path: 'promotion-evaluations/{id}/hr-verify', icon: Icons.fact_check_outlined, permission: 'promotion-evaluations.hr_verify', when: _atHr, primary: true, fields: [
      ..._hrFields,
      FieldSpec('hr_acr_satisfactory', 'Is the ACR satisfactory?', kind: FieldKind.select, required: true, options: yesNo, initialFrom: 'hr_acr_satisfactory'),
      requiredComments,
    ]),
    ActionSpec(id: 'approve', label: 'Approve', path: 'promotion-evaluations/{id}/ed-approve', permission: 'promotion-evaluations.approve', when: _atEd, primary: true, fixed: {'is_approved': true}, fields: [requiredComments]),
    ActionSpec(id: 'reject', label: 'Reject', path: 'promotion-evaluations/{id}/ed-approve', icon: Icons.cancel_outlined, permission: 'promotion-evaluations.approve', when: _atEd, primary: true, destructive: true, fixed: {'is_approved': false}, fields: [requiredComments]),
    ActionSpec(id: 'send-back', label: 'Send Back', path: 'promotion-evaluations/{id}/send-back', icon: Icons.undo, permission: 'promotion-evaluations.view', when: _canSendBack, destructive: true, fields: [requiredComments]),
    ActionSpec(id: 'edit', label: 'Edit', path: 'promotion-evaluations/{id}', method: 'PUT', icon: editIcon, permission: 'promotion-evaluations.view', when: _editable, formPath: 'promotion-evaluations/{id}/edit', fields: [
      FieldSpec('current_station_joining_date', 'Joined Current Workplace', kind: FieldKind.date, required: true, initialFrom: 'evaluation.current_station_joining_date'),
      FieldSpec('service_length_current_post', 'Service in Current Position', required: true, initialFrom: 'evaluation.service_length_current_post'),
      ..._educationFields,
      _closingMonth,
      ..._promotionOperations,
      _cashier,
      _scoreField,
      _totalField,
      _gradeField,
      ..._writtenFields,
      ..._promotionDecision,
    ]),
    ActionSpec(id: 'print', label: 'Print Evaluation Form', path: 'promotion-evaluations/{id}/print', method: 'GET', icon: printIcon, permission: 'promotion-evaluations.view', print: PrintOptions(languages: true)),
    ActionSpec(id: 'comment', label: 'Correct Comment', path: 'promotion-evaluations/{id}/signatures/{signature}/comment', method: 'PUT', icon: Icons.edit_note, permission: 'promotion-evaluations.view', when: canCorrectComment, fields: commentFields),
    ActionSpec(id: 'reset', label: 'Restart from Beginning', path: 'promotion-evaluations/{id}/reset-workflow', icon: Icons.restart_alt, permission: 'promotion-evaluations.view', when: _canReset, destructive: true, confirm: _resetText, fields: _resetFields),
    ActionSpec(id: 'delete', label: 'Delete', path: 'promotion-evaluations/{id}', method: 'DELETE', icon: deleteIcon, permission: 'promotion-evaluations.view', when: canDeleteFlag, destructive: true, closes: true, confirm: _deleteText, fields: [passwordField]),
  ],
  keywords: 'promotion evaluation appraisal পদোন্নতি মূল্যায়ন নম্বর',
);

/// Score lines come from the first save on the website; without them there is nothing to edit here.
bool _editable(Record r) => canEditFlag(r) && r['scores'] is List && (r['scores'] as List).isNotEmpty;

// Confirmation evaluation ----------------------------------------------------

const _confirmationChoices = [
  Option('recommended', 'Recommendation for Confirmation'),
  Option('extend_probation', 'Extend Probation'),
  Option('not_suitable', 'Not suitable'),
];

bool _extends(Record v) => v['recommendation_status'] == 'extend_probation';

const _confirmationDecision = [
  FieldSpec('recommendation_status', 'Recommendation', kind: FieldKind.select, required: true, options: _confirmationChoices, initialFrom: 'recommendation_status|evaluation.recommendation_status'),
  FieldSpec('extend_months', 'Extend by (months)', kind: FieldKind.number, required: true, min: 1, visibleWhen: _extends, initialFrom: 'extend_months|evaluation.extend_months'),
];

const _serviceValues = [
  ValueSpec('currentStageLabel', 'Currently With'),
  ValueSpec('sentBackReason', 'Return Reason'),
  ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
  ValueSpec('branch.name', 'Branch'),
  ValueSpec('total_score', 'Total Score'),
  ValueSpec('calculated_grade', 'Grade', format: ValueFormat.status),
  ValueSpec('recommendation_status', 'Recommendation', format: ValueFormat.status),
  ValueSpec('joining_date', 'Joining', format: ValueFormat.date),
  ValueSpec('education_at_joining', 'Education at Joining'),
  ValueSpec('education_current', 'Current Education'),
  ValueSpec('initiator.name', 'Submitted By'),
];

const _joiningField = FieldSpec('joining_date', 'Joining Date', kind: FieldKind.date, required: true, initialFrom: 'evaluation.joining_date');
const _otherRemarks = FieldSpec('other_remarks', 'Other Remarks', kind: FieldKind.multiline, required: true, initialFrom: 'evaluation.other_remarks');

const confirmationEvaluations = ResourceSpec(
  id: 'confirmation-evaluations',
  title: 'Confirmation Evaluations',
  path: 'confirmation-evaluations',
  icon: Icons.workspace_premium_outlined,
  permission: 'confirmation-evaluations.view',
  listProp: 'evaluations',
  titlePath: personTitle,
  subtitlePaths: ['employee.pin', 'employee.designation.name', 'employee.branch.name'],
  statusPath: 'status',
  facts: [ValueSpec('total_score', 'Total Score'), ValueSpec('calculated_grade', 'Grade', format: ValueFormat.status)],
  filters: _filters,
  detailPath: 'confirmation-evaluations/{id}',
  detailProp: 'evaluation',
  sections: [
    SectionSpec('Evaluation Details', values: [
      ..._serviceValues,
      ValueSpec('probation_end_date', 'Probation Ends', format: ValueFormat.date),
      ValueSpec('extend_months', 'Extra Months'),
    ]),
    _operationSection,
    _scoreSection,
    _writtenSection,
    _hrValues,
    signatureSection,
  ],
  actions: [
    ActionSpec(id: 'submit', label: 'Submit', path: 'confirmation-evaluations/{id}/forward', icon: Icons.send_outlined, permission: 'confirmation-evaluations.view', when: _canSubmit, primary: true, confirm: _submitText),
    ActionSpec(id: 'forward', label: 'Recommend & Forward', path: 'confirmation-evaluations/{id}/forward', icon: Icons.send_outlined, permission: 'confirmation-evaluations.view', when: _atReviewer, primary: true, fields: [..._confirmationDecision, requiredComments]),
    ActionSpec(id: 'hr-verify', label: 'HR Verification', path: 'confirmation-evaluations/{id}/hr-verify', icon: Icons.fact_check_outlined, permission: 'confirmation-evaluations.hr_verify', when: _atHr, primary: true, fields: [..._hrFields, requiredComments]),
    ActionSpec(id: 'approve', label: 'Approve', path: 'confirmation-evaluations/{id}/ed-approve', permission: 'confirmation-evaluations.approve', when: _atEd, primary: true, fixed: {'is_approved': true}, fields: [requiredComments]),
    ActionSpec(id: 'reject', label: 'Reject', path: 'confirmation-evaluations/{id}/ed-approve', icon: Icons.cancel_outlined, permission: 'confirmation-evaluations.approve', when: _atEd, primary: true, destructive: true, fixed: {'is_approved': false}, fields: [requiredComments]),
    ActionSpec(id: 'send-back', label: 'Send Back', path: 'confirmation-evaluations/{id}/send-back', icon: Icons.undo, permission: 'confirmation-evaluations.view', when: _canSendBack, destructive: true, fields: [requiredComments]),
    ActionSpec(id: 'edit', label: 'Edit', path: 'confirmation-evaluations/{id}', method: 'PUT', icon: editIcon, permission: 'confirmation-evaluations.view', when: _editable, formPath: 'confirmation-evaluations/{id}/edit', fields: [
      FieldSpec('employee_id', 'Employee', kind: FieldKind.hidden, initialFrom: 'evaluation.employee_id'),
      _joiningField,
      FieldSpec('probation_end_date', 'Probation End Date', kind: FieldKind.date, required: true, initialFrom: 'evaluation.probation_end_date'),
      ..._educationFields,
      _closingMonth,
      ..._operationFields,
      _cashier,
      _scoreField,
      _totalField,
      _gradeField,
      ..._writtenFields,
      _otherRemarks,
      ..._confirmationDecision,
    ]),
    ActionSpec(id: 'print', label: 'Print Evaluation Form', path: 'confirmation-evaluations/{id}/print', method: 'GET', icon: printIcon, permission: 'confirmation-evaluations.view', print: PrintOptions(languages: true)),
    ActionSpec(id: 'comment', label: 'Correct Comment', path: 'confirmation-evaluations/{id}/signatures/{signature}/comment', method: 'PUT', icon: Icons.edit_note, permission: 'confirmation-evaluations.view', when: canCorrectComment, fields: commentFields),
    ActionSpec(id: 'reset', label: 'Restart from Beginning', path: 'confirmation-evaluations/{id}/reset-workflow', icon: Icons.restart_alt, permission: 'confirmation-evaluations.view', when: _canReset, destructive: true, confirm: _resetText, fields: _resetFields),
    ActionSpec(id: 'delete', label: 'Delete', path: 'confirmation-evaluations/{id}', method: 'DELETE', icon: deleteIcon, permission: 'confirmation-evaluations.view', when: canDeleteFlag, destructive: true, closes: true, confirm: _deleteText, fields: [passwordField]),
  ],
  keywords: 'confirmation evaluation appraisal স্থায়ীকরণ মূল্যায়ন',
);

// Probation increment evaluation ---------------------------------------------

const _incrementDecision = FieldSpec('recommendation_status', 'Recommendation', kind: FieldKind.select, required: true, initialFrom: 'recommendation_status|evaluation.recommendation_status', options: [
  Option('recommend_increment', 'Increment Recommendation'),
  Option('defer_increment', 'Defer Increment'),
  Option('not_suitable', 'Not suitable'),
]);

const probationEvaluations = ResourceSpec(
  id: 'probation-increment-evaluations',
  title: 'Probation Increment Evaluations',
  path: 'probation-increment-evaluations',
  icon: Icons.insights_outlined,
  permission: 'probation-increment-evaluations.view',
  listProp: 'evaluations',
  titlePath: personTitle,
  subtitlePaths: ['employee.pin', 'employee.designation.name', 'employee.branch.name'],
  statusPath: 'status',
  facts: [ValueSpec('total_score', 'Total Score'), ValueSpec('calculated_grade', 'Grade', format: ValueFormat.status)],
  filters: _placeFilters,
  detailPath: 'probation-increment-evaluations/{id}',
  detailProp: 'evaluation',
  sections: [
    SectionSpec('Evaluation Details', values: [..._serviceValues, ValueSpec('probation_3m_completion_date', '3 Months Completed', format: ValueFormat.date)]),
    _operationSection,
    _scoreSection,
    _writtenSection,
    _hrValues,
    signatureSection,
  ],
  actions: [
    ActionSpec(id: 'submit', label: 'Submit', path: 'probation-increment-evaluations/{id}/forward', icon: Icons.send_outlined, permission: 'probation-increment-evaluations.view', when: _canSubmit, primary: true, confirm: _submitText),
    ActionSpec(id: 'forward', label: 'Recommend & Forward', path: 'probation-increment-evaluations/{id}/forward', icon: Icons.send_outlined, permission: 'probation-increment-evaluations.view', when: _atReviewer, primary: true, fields: [_incrementDecision, requiredComments]),
    ActionSpec(id: 'hr-verify', label: 'HR Verification', path: 'probation-increment-evaluations/{id}/hr-verify', icon: Icons.fact_check_outlined, permission: 'probation-increment-evaluations.hr_verify', when: _atHr, primary: true, fields: [..._hrFields, requiredComments]),
    ActionSpec(id: 'approve', label: 'Approve', path: 'probation-increment-evaluations/{id}/ed-approve', permission: 'probation-increment-evaluations.approve', when: _atEd, primary: true, fixed: {'is_approved': true}, fields: [requiredComments]),
    ActionSpec(id: 'reject', label: 'Reject', path: 'probation-increment-evaluations/{id}/ed-approve', icon: Icons.cancel_outlined, permission: 'probation-increment-evaluations.approve', when: _atEd, primary: true, destructive: true, fixed: {'is_approved': false}, fields: [requiredComments]),
    ActionSpec(id: 'send-back', label: 'Send Back', path: 'probation-increment-evaluations/{id}/send-back', icon: Icons.undo, permission: 'probation-increment-evaluations.view', when: _canSendBack, destructive: true, fields: [requiredComments]),
    ActionSpec(id: 'edit', label: 'Edit', path: 'probation-increment-evaluations/{id}', method: 'PUT', icon: editIcon, permission: 'probation-increment-evaluations.view', when: _editable, formPath: 'probation-increment-evaluations/{id}/edit', fields: [
      FieldSpec('employee_id', 'Employee', kind: FieldKind.hidden, initialFrom: 'evaluation.employee_id'),
      _joiningField,
      FieldSpec('probation_3m_completion_date', '3-Month Completion Date', kind: FieldKind.date, required: true, initialFrom: 'evaluation.probation_3m_completion_date'),
      ..._educationFields,
      _closingMonth,
      ..._operationFields,
      _cashier,
      _scoreField,
      _totalField,
      _gradeField,
      ..._writtenFields,
      _otherRemarks,
      _incrementDecision,
    ]),
    ActionSpec(id: 'print', label: 'Print Evaluation Form', path: 'probation-increment-evaluations/{id}/print', method: 'GET', icon: printIcon, permission: 'probation-increment-evaluations.view', print: PrintOptions(languages: true)),
    ActionSpec(id: 'comment', label: 'Correct Comment', path: 'probation-increment-evaluations/{id}/signatures/{signature}/comment', method: 'PUT', icon: Icons.edit_note, permission: 'probation-increment-evaluations.view', when: canCorrectComment, fields: commentFields),
    ActionSpec(id: 'reset', label: 'Restart from Beginning', path: 'probation-increment-evaluations/{id}/reset-workflow', icon: Icons.restart_alt, permission: 'probation-increment-evaluations.view', when: _canReset, destructive: true, confirm: _resetText, fields: _resetFields),
    ActionSpec(id: 'delete', label: 'Delete', path: 'probation-increment-evaluations/{id}', method: 'DELETE', icon: deleteIcon, permission: 'probation-increment-evaluations.view', when: canDeleteFlag, destructive: true, closes: true, confirm: _deleteText, fields: [passwordField]),
  ],
  keywords: 'probation increment evaluation শিক্ষানবিশ বেতন বৃদ্ধি মূল্যায়ন',
);

// Trainee evaluation ---------------------------------------------------------

/// The website keeps these indicators in its form, not in the database.
const _officerRatings = [
  {'sl_no': 1, 'indicator_key': 'q_off_comm', 'indicator_name': 'Contact with Members'},
  {'sl_no': 2, 'indicator_key': 'q_off_survey', 'indicator_name': 'Member Survey & Verification'},
  {'sl_no': 3, 'indicator_key': 'q_off_field_visit', 'indicator_name': 'Field Visit'},
  {'sl_no': 4, 'indicator_key': 'q_off_loan_proposal', 'indicator_name': 'Loan Proposal Preparation'},
  {'sl_no': 5, 'indicator_key': 'q_off_regular_recovery', 'indicator_name': 'Regular Installment Collection'},
  {'sl_no': 6, 'indicator_key': 'q_off_savings_collection', 'indicator_name': 'Savings/Deposit Collection Ability'},
  {'sl_no': 7, 'indicator_key': 'q_off_overdue_recovery', 'indicator_name': 'Overdue Collection Ability'},
  {'sl_no': 8, 'indicator_key': 'q_off_records', 'indicator_name': 'Accounts & Record Keeping'},
  {'sl_no': 9, 'indicator_key': 'q_off_reporting', 'indicator_name': 'Reporting'},
  {'sl_no': 10, 'indicator_key': 'q_off_problem_solving', 'indicator_name': 'Problem Solving'},
  {'sl_no': 11, 'indicator_key': 'q_off_teamwork', 'indicator_name': 'Leadership/Teamwork'},
  {'sl_no': 12, 'indicator_key': 'q_off_overtime', 'indicator_name': 'Willingness to Work Extra Hours'},
  {'sl_no': 13, 'indicator_key': 'q_off_stress_handling', 'indicator_name': 'Ability to Work under Pressure'},
  {'sl_no': 14, 'indicator_key': 'q_off_it_skill', 'indicator_name': 'ICT Skills'},
];

const _accountantRatings = [
  {'sl_no': 1, 'indicator_key': 'q_acc_daily_accounts', 'indicator_name': 'Daily Accounts Keeping'},
  {'sl_no': 2, 'indicator_key': 'q_acc_cash_handling', 'indicator_name': 'Care in Cash Receipts and Payments'},
  {'sl_no': 3, 'indicator_key': 'q_acc_voucher_prep', 'indicator_name': 'Voucher Preparation & Verification'},
  {'sl_no': 4, 'indicator_key': 'q_acc_loan_savings_acc', 'indicator_name': 'Loan & Savings Account Management'},
  {'sl_no': 5, 'indicator_key': 'q_acc_records_keeping', 'indicator_name': 'Keeping Required Documents/Records'},
  {'sl_no': 6, 'indicator_key': 'q_acc_bank_recon', 'indicator_name': 'Bank Transactions & Bank Reconciliation'},
  {'sl_no': 7, 'indicator_key': 'q_acc_error_detection', 'indicator_name': 'Finding Accounting Errors/Mismatches'},
  {'sl_no': 8, 'indicator_key': 'q_acc_software_knowledge', 'indicator_name': 'Knowledge of Accounts/HR/Other Software'},
  {'sl_no': 9, 'indicator_key': 'q_acc_timely_reporting', 'indicator_name': 'Preparing and Submitting Reports on Time'},
  {'sl_no': 10, 'indicator_key': 'q_acc_peer_behavior', 'indicator_name': 'Professional Conduct with Colleagues and Seniors'},
  {'sl_no': 11, 'indicator_key': 'q_acc_policy_following', 'indicator_name': 'Honesty, Responsibility & Following Rules'},
  {'sl_no': 12, 'indicator_key': 'q_acc_overtime', 'indicator_name': 'Willingness to Work Extra Hours'},
  {'sl_no': 13, 'indicator_key': 'q_acc_stress_handling', 'indicator_name': 'Ability to Work under Pressure'},
  {'sl_no': 14, 'indicator_key': 'q_acc_computer_office', 'indicator_name': 'Use of Computer, Office Package, Internet'},
];

const _managerRatings = [
  {'sl_no': 1, 'indicator_key': 'q_bm_integrity', 'indicator_name': 'Honesty & Ethics'},
  {'sl_no': 2, 'indicator_key': 'q_bm_cash_control', 'indicator_name': 'Cash/Financial Control'},
  {'sl_no': 3, 'indicator_key': 'q_bm_loan_recovery', 'indicator_name': 'Loan Collection Ability'},
  {'sl_no': 4, 'indicator_key': 'q_bm_savings_collection', 'indicator_name': 'Savings/Deposit Collection Ability'},
  {'sl_no': 5, 'indicator_key': 'q_bm_overdue_recovery', 'indicator_name': 'Overdue Collection Ability'},
  {'sl_no': 6, 'indicator_key': 'q_bm_risk_detection', 'indicator_name': 'Loan Risk Identification'},
  {'sl_no': 7, 'indicator_key': 'q_bm_staff_mgmt', 'indicator_name': 'Staff Management'},
  {'sl_no': 8, 'indicator_key': 'q_bm_policy_following', 'indicator_name': 'Policy Compliance'},
  {'sl_no': 9, 'indicator_key': 'q_bm_decision', 'indicator_name': 'Decision Making'},
  {'sl_no': 10, 'indicator_key': 'q_bm_software_knowledge', 'indicator_name': 'Knowledge of Accounts/HR/Other Software'},
  {'sl_no': 11, 'indicator_key': 'q_bm_reporting', 'indicator_name': 'Preparing and Submitting Reports on Time'},
  {'sl_no': 12, 'indicator_key': 'q_bm_overtime', 'indicator_name': 'Willingness to Work Extra Hours'},
  {'sl_no': 13, 'indicator_key': 'q_bm_stress_handling', 'indicator_name': 'Ability to Work under Pressure'},
  {'sl_no': 14, 'indicator_key': 'q_bm_computer_office', 'indicator_name': 'Use of Computer, Office Package, Internet'},
];

const _ratingOptions = [
  Option('excellent', 'Outstanding'),
  Option('good', 'Good'),
  Option('satisfactory', 'Satisfactory'),
  Option('needs_improvement', 'Needs Improvement'),
  Option('poor', 'Weak'),
];

const _ratingColumns = [
  FieldSpec('sl_no', '', kind: FieldKind.hidden, initialFrom: 'sl_no'),
  FieldSpec('indicator_key', '', kind: FieldKind.hidden, initialFrom: 'indicator_key'),
  FieldSpec('indicator_name', 'Criteria', required: true, initialFrom: 'indicator_name'),
  FieldSpec('rating', 'Grade', kind: FieldKind.select, required: true, options: _ratingOptions, initialFrom: 'rating'),
];

/// Columns for a new paper; rows are seeded from the rubric of the chosen form.
const _newScoreColumns = [
  FieldSpec('sl_no', '', kind: FieldKind.hidden, initialFrom: 'order'),
  FieldSpec('criteria_key', '', kind: FieldKind.hidden, initialFrom: 'criteria_key'),
  FieldSpec('max_score', 'Full Marks', kind: FieldKind.number, required: true, min: 1, initialFrom: 'max_score'),
  FieldSpec('criteria_name', 'Subject', kind: FieldKind.multiline, required: true, initialFrom: 'name_en|name_bn'),
  FieldSpec('score', 'Obtained Score', kind: FieldKind.number, required: true, min: 0),
];

String _branchName(Record o) => '${o['name']}';

bool _extendsTraining(Record v) => v['recommendation_type'] == 'extend_probation';

const _traineeDecision = [
  FieldSpec('recommendation_type', 'Recommendation', kind: FieldKind.select, required: true, initialFrom: 'recommendation_type|evaluation.recommendation_type', options: [
    Option('recommend_appointment', 'Recommendation for Appointment'),
    Option('extend_probation', 'Extend Training'),
    Option('not_satisfactory', 'Unsatisfactory'),
  ]),
  FieldSpec('extension_days', 'Extend by (days)', kind: FieldKind.number, required: true, min: 1, visibleWhen: _extendsTraining, initialFrom: 'extension_days|evaluation.extension_days'),
];

const _traineePerson = [
  FieldSpec('candidate_name', 'Trainee Name', required: true, initialFrom: 'evaluation.candidate_name'),
  FieldSpec('designation_name', 'Designation', required: true, initialFrom: 'evaluation.designation_name'),
  FieldSpec('pin', 'PIN', required: true, initialFrom: 'evaluation.pin'),
  FieldSpec('branch_id', 'Branch', kind: FieldKind.select, required: true, optionsFrom: 'branches', optionLabel: _branchName, initialFrom: 'evaluation.branch_id|currentUserBranch.id'),
  FieldSpec('branch_name', 'Branch Name on Form', required: true, initialFrom: 'evaluation.branch_name|currentUserBranch.name', help: 'Enter the same branch name as selected above.'),
  FieldSpec('regional_office_name', 'Regional Office', required: true, initialFrom: 'evaluation.regional_office_name|currentUserBranch.regional_office.name'),
  FieldSpec('zone_name', 'Zone', required: true, initialFrom: 'evaluation.zone_name|currentUserBranch.regional_office.zone.name'),
  FieldSpec('evaluation_month', 'Evaluation Month', required: true, initialFrom: 'evaluation.evaluation_month', help: 'e.g. December 2026'),
  FieldSpec('training_joining_date', 'Training Started', kind: FieldKind.date, required: true, initialFrom: 'evaluation.training_joining_date'),
  FieldSpec('training_completion_date', 'Training Ended', kind: FieldKind.date, required: true, initialFrom: 'evaluation.training_completion_date'),
];

const _traineeResult = [
  _totalField,
  _gradeField,
  _otherRemarks,
  ..._traineeDecision,
  FieldSpec('supervisor_remarks', 'Supervisor Comments', kind: FieldKind.multiline, required: true, initialFrom: 'evaluation.supervisor_remarks'),
];

const traineeEvaluations = ResourceSpec(
  id: 'trainee-evaluations',
  title: 'Trainee Evaluations',
  path: 'trainee-evaluations',
  icon: Icons.school_outlined,
  permission: 'trainee-evaluations.view',
  listProp: 'evaluations',
  titlePath: 'candidate_name',
  subtitlePaths: ['pin', 'designation_name', 'branch_name'],
  statusPath: 'status',
  facts: [ValueSpec('total_score', 'Total Score'), ValueSpec('evaluation_month', 'Month')],
  filters: _placeFilters,
  detailPath: 'trainee-evaluations/{id}',
  detailProp: 'evaluation',
  sections: [
    SectionSpec('Evaluation Details', values: [
      ValueSpec('currentStageLabel', 'Next Step'),
      ValueSpec('sentBackReason', 'Return Reason'),
      ValueSpec('pin', 'PIN', format: ValueFormat.text),
      ValueSpec('designation_name', 'Designation'),
      ValueSpec('branch_name', 'Branch'),
      ValueSpec('regional_office_name', 'Regional Office'),
      ValueSpec('zone_name', 'Zone'),
      ValueSpec('evaluation_month', 'Evaluation Month'),
      ValueSpec('training_joining_date', 'Training Started', format: ValueFormat.date),
      ValueSpec('training_completion_date', 'Training Ended', format: ValueFormat.date),
      ValueSpec('total_score', 'Total Score'),
      ValueSpec('calculated_grade', 'Grade', format: ValueFormat.status),
      ValueSpec('recommendation_type', 'Recommendation', format: ValueFormat.status),
      ValueSpec('extension_days', 'Extra Days'),
      ValueSpec('supervisor_remarks', 'Supervisor Comments'),
      ValueSpec('other_remarks', 'Other Remarks'),
      ValueSpec('initiator.name', 'Submitted By'),
    ]),
    SectionSpec('Scores', listPath: 'scores', itemTitle: 'criteria_name', itemValues: [ValueSpec('max_score', 'Full Marks'), ValueSpec('score', 'Obtained Score')]),
    SectionSpec('Quality', listPath: 'ratings', itemTitle: 'indicator_name', itemValues: [ValueSpec('rating', 'Grade', format: ValueFormat.status)]),
    signatureSection,
  ],
  pageActions: [
    ActionSpec(id: 'create-officer', label: 'New Evaluation: Officer', path: 'trainee-evaluations', icon: Icons.note_add_outlined, permission: 'trainee-evaluations.create', formPath: 'trainee-evaluations/create', fixed: {'form_type': 'officer_abm'}, fields: [
      ..._traineePerson,
      FieldSpec('scores', 'Scores', kind: FieldKind.rows, required: true, initialFrom: 'templates.0.sections.0.criteria', columns: _newScoreColumns),
      FieldSpec('ratings', 'Quality', kind: FieldKind.rows, required: true, initial: _officerRatings, columns: _ratingColumns),
      ..._traineeResult,
    ]),
    ActionSpec(id: 'create-accountant', label: 'New Evaluation: Accountant', path: 'trainee-evaluations', icon: Icons.note_add_outlined, permission: 'trainee-evaluations.create', formPath: 'trainee-evaluations/create', fixed: {'form_type': 'accountant'}, fields: [
      ..._traineePerson,
      FieldSpec('scores', 'Scores', kind: FieldKind.rows, required: true, initialFrom: 'templates.1.sections.0.criteria', columns: _newScoreColumns),
      FieldSpec('ratings', 'Quality', kind: FieldKind.rows, required: true, initial: _accountantRatings, columns: _ratingColumns),
      ..._traineeResult,
    ]),
    ActionSpec(id: 'create-manager', label: 'New Evaluation: Manager', path: 'trainee-evaluations', icon: Icons.note_add_outlined, permission: 'trainee-evaluations.create', formPath: 'trainee-evaluations/create', fixed: {'form_type': 'bm_and_above'}, fields: [
      ..._traineePerson,
      FieldSpec('scores', 'Scores', kind: FieldKind.rows, required: true, initialFrom: 'templates.2.sections.0.criteria', columns: _newScoreColumns),
      FieldSpec('ratings', 'Quality', kind: FieldKind.rows, required: true, initial: _managerRatings, columns: _ratingColumns),
      ..._traineeResult,
    ]),
  ],
  actions: [
    ActionSpec(id: 'submit', label: 'Submit', path: 'trainee-evaluations/{id}/forward', icon: Icons.send_outlined, permission: 'trainee-evaluations.view', when: _canSubmit, primary: true, confirm: _submitText),
    ActionSpec(id: 'forward', label: 'Recommend & Forward', path: 'trainee-evaluations/{id}/forward', icon: Icons.send_outlined, permission: 'trainee-evaluations.view', when: _atReviewer, primary: true, fields: [..._traineeDecision, requiredComments]),
    ActionSpec(id: 'hr-verify', label: 'HR Verification', path: 'trainee-evaluations/{id}/hr-verify', icon: Icons.fact_check_outlined, permission: 'trainee-evaluations.hr_verify', when: _atHr, primary: true, fields: [requiredComments]),
    ActionSpec(id: 'approve', label: 'Approve', path: 'trainee-evaluations/{id}/ed-approve', permission: 'trainee-evaluations.approve', when: _atEd, primary: true, fixed: {'is_approved': true}, fields: [requiredComments]),
    ActionSpec(id: 'reject', label: 'Reject', path: 'trainee-evaluations/{id}/ed-approve', icon: Icons.cancel_outlined, permission: 'trainee-evaluations.approve', when: _atEd, primary: true, destructive: true, fixed: {'is_approved': false}, fields: [requiredComments]),
    ActionSpec(id: 'send-back', label: 'Send Back', path: 'trainee-evaluations/{id}/send-back', icon: Icons.undo, permission: 'trainee-evaluations.view', when: _canSendBack, destructive: true, fields: [requiredComments]),
    ActionSpec(id: 'edit', label: 'Edit', path: 'trainee-evaluations/{id}', method: 'PUT', icon: editIcon, permission: 'trainee-evaluations.view', when: canEditFlag, formPath: 'trainee-evaluations/{id}/edit', fields: [
      ..._traineePerson,
      FieldSpec('scores', 'Scores', kind: FieldKind.rows, required: true, initialFrom: 'evaluation.scores', columns: [
        FieldSpec('sl_no', '', kind: FieldKind.hidden, initialFrom: 'sl_no'),
        FieldSpec('criteria_name', '', kind: FieldKind.hidden, initialFrom: 'criteria_name'),
        FieldSpec('max_score', '', kind: FieldKind.hidden, initialFrom: 'max_score'),
        FieldSpec('criteria_key', 'Subject', kind: FieldKind.select, required: true, optionsFrom: 'evaluation.scores', optionValue: 'criteria_key', optionLabel: _criterion, initialFrom: 'criteria_key'),
        FieldSpec('score', 'Obtained Score', kind: FieldKind.number, required: true, min: 0, initialFrom: 'score'),
      ]),
      FieldSpec('ratings', 'Quality', kind: FieldKind.rows, required: true, initialFrom: 'evaluation.ratings', columns: _ratingColumns),
      ..._traineeResult,
    ]),
    ActionSpec(id: 'print', label: 'Print Evaluation Form', path: 'trainee-evaluations/{id}/print', method: 'GET', icon: printIcon, permission: 'trainee-evaluations.view', print: PrintOptions(languages: true)),
    ActionSpec(id: 'comment', label: 'Correct Comment', path: 'trainee-evaluations/{id}/signatures/{signature}/comment', method: 'PUT', icon: Icons.edit_note, permission: 'trainee-evaluations.view', when: canCorrectComment, fields: commentFields),
    ActionSpec(id: 'reset', label: 'Restart from Beginning', path: 'trainee-evaluations/{id}/reset-workflow', icon: Icons.restart_alt, permission: 'trainee-evaluations.view', when: _canReset, destructive: true, confirm: _resetText, fields: _resetFields),
    ActionSpec(id: 'delete', label: 'Delete', path: 'trainee-evaluations/{id}', method: 'DELETE', icon: deleteIcon, permission: 'trainee-evaluations.view', when: canDeleteFlag, destructive: true, closes: true, confirm: _deleteText, fields: [passwordField]),
  ],
  keywords: 'trainee evaluation training প্রশিক্ষণার্থী মূল্যায়ন',
);

const evaluationResources = [promotionEvaluations, confirmationEvaluations, probationEvaluations, traineeEvaluations];
