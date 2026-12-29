import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'hr_shared.dart';

// Resignation applications ---------------------------------------------------

bool _reviews(Record r) => r['canReview'] == true;
bool _reviewsOnly(Record r) => _reviews(r) && r['canApprove'] != true;
bool _decides(Record r) => r['canApprove'] == true;

const _reasonCategories = [
  Option('family_reason', 'Family Reasons'),
  Option('personal_reason', 'Personal Reasons'),
  Option('better_job', 'Better Job Elsewhere'),
  Option('sickness', 'Illness'),
  Option('retirement', 'Reached Retirement Age'),
  Option('project_end', 'Project Ended'),
  Option('contract_end', 'Contract Ended'),
  Option('other', 'Other'),
];

const _reason = FieldSpec('reason_category', 'Reason', kind: FieldKind.select, required: true, optionsFrom: 'reasonCategories', initialFrom: 'application.reason_category');
const _reasonDetail = FieldSpec('reason_detail', 'Details', kind: FieldKind.multiline, initialFrom: 'application.reason_detail');
const _noticeDate = FieldSpec('notice_date', 'Notice Date', kind: FieldKind.date, initialFrom: 'application.notice_date');

const _draftDates = [
  _noticeDate,
  FieldSpec('last_working_date', 'Last Working Day', kind: FieldKind.date, initialFrom: 'application.last_working_date'),
  FieldSpec('effective_date', 'Effective Date', kind: FieldKind.date, initialFrom: 'application.effective_date'),
  FieldSpec('applicant_mobile', 'Contact Mobile', initialFrom: 'application.applicant_mobile|currentEmployee.mobile_personal'),
];

const _finalDates = [
  _noticeDate,
  FieldSpec('last_working_date', 'Last Working Day', kind: FieldKind.date, required: true, initialFrom: 'application.last_working_date'),
  FieldSpec('effective_date', 'Effective Date', kind: FieldKind.date, required: true, initialFrom: 'application.effective_date'),
  FieldSpec('applicant_mobile', 'Contact Mobile', required: true, initialFrom: 'application.applicant_mobile'),
];

const _applicationDate = FieldSpec('application_date', 'Request Date', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'application.application_date');

const _resignations = ResourceSpec(
  id: 'resignation-applications',
  title: 'Resignation Applications',
  path: 'resignation-applications',
  icon: Icons.exit_to_app,
  listProp: 'applications',
  titlePath: personTitle,
  subtitlePaths: ['application_no', 'employee.designation.name', 'employee.branch.name'],
  statusPath: 'status',
  facts: [ValueSpec('application_date', 'Application', format: ValueFormat.date), ValueSpec('reason_category_label', 'Reason')],
  filters: [
    FieldSpec('status', 'Status', kind: FieldKind.select, options: [
      Option('draft', 'Draft'),
      Option('sent_back', 'Returned'),
      Option('submitted_to_supervisor', 'With Supervisor'),
      Option('submitted_to_rm', 'With Regional Manager'),
      Option('submitted_to_zm', 'With Zonal Manager'),
      Option('submitted_to_director', 'With Director'),
      Option('submitted_to_hr', 'With HR'),
      Option('submitted_to_ed', 'With Executive Director'),
      Option('approved', 'Approved'),
      Option('rejected', 'Rejected'),
    ]),
  ],
  detailPath: 'resignation-applications/{id}',
  detailProp: 'application',
  sections: [
    SectionSpec('Application Details', values: [
      ValueSpec('currentStageLabel', 'Currently With'),
      ValueSpec('application_no', 'Application Number'),
      ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
      ValueSpec('employee.department.name', 'Department'),
      ValueSpec('application_date', 'Request Date', format: ValueFormat.date),
      ValueSpec('joining_date', 'Joining', format: ValueFormat.date),
      ValueSpec('reason_category', 'Reason', format: ValueFormat.status),
      ValueSpec('reason_detail', 'Details'),
      ValueSpec('notice_date', 'Notice Date', format: ValueFormat.date),
      ValueSpec('last_working_date', 'Last Working Day', format: ValueFormat.date),
      ValueSpec('effective_date', 'Effective Date', format: ValueFormat.date),
      ValueSpec('approved_effective_date', 'Approved Effective Date', format: ValueFormat.date),
      ValueSpec('ed_decision_notes', 'Executive Director Decision'),
      ValueSpec('applicant_mobile', 'Mobile', format: ValueFormat.text),
    ]),
    signatureSection,
  ],
  create: ActionSpec(id: 'create', label: 'My Application', path: 'resignation-applications', formPath: 'resignation-applications/create', confirm: 'The application is saved as a draft. Open and review it, then submit.', fields: [
    FieldSpec('employee_id', 'Employee', kind: FieldKind.hidden, initialFrom: 'currentEmployee.id|application.employee_id'),
    _applicationDate,
    _reason,
    _reasonDetail,
    ..._draftDates,
  ]),
  pageActions: [
    // The website's own form crashes for HR, so the names come from the separation form (same permission).
    ActionSpec(id: 'create-for', label: 'Apply for Another Employee (HR)', path: 'resignation-applications', icon: Icons.person_add_alt, permission: 'separations.create', formPath: 'separations/create', fields: [
      FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, required: true, optionsFrom: 'employees'),
      FieldSpec('application_date', 'Request Date', kind: FieldKind.date, required: true, initial: 'today'),
      FieldSpec('reason_category', 'Reason', kind: FieldKind.select, required: true, options: _reasonCategories),
      FieldSpec('reason_detail', 'Details', kind: FieldKind.multiline),
      FieldSpec('notice_date', 'Notice Date', kind: FieldKind.date),
      FieldSpec('last_working_date', 'Last Working Day', kind: FieldKind.date),
      FieldSpec('effective_date', 'Effective Date', kind: FieldKind.date),
      FieldSpec('applicant_mobile', 'Contact Mobile'),
    ]),
  ],
  actions: [
    ActionSpec(id: 'submit', label: 'Submit', path: 'resignation-applications/{id}', method: 'PUT', icon: Icons.send_outlined, when: canEditFlag, primary: true, formPath: 'resignation-applications/{id}/edit', fixed: {'submit_now': true}, confirm: 'The application goes to review after submission.', fields: [_reason, _reasonDetail, ..._finalDates]),
    ActionSpec(id: 'forward', label: 'Recommend & Forward', path: 'resignation-applications/{id}/forward', icon: Icons.send_outlined, when: _reviewsOnly, primary: true, fields: [
      requiredComments,
      FieldSpec('recommended_date', 'Proposed Effective Date', kind: FieldKind.date, initialFrom: 'effective_date'),
    ]),
    ActionSpec(id: 'approve', label: 'Approve', path: 'resignation-applications/{id}/ed-approve', when: _decides, primary: true, fixed: {'is_approved': true}, confirm: 'On approval, a separation record will be created for the employee.', fields: [
      requiredComments,
      FieldSpec('effective_date', 'Effective Date', kind: FieldKind.date, initialFrom: 'effective_date'),
    ]),
    ActionSpec(id: 'reject', label: 'Reject', path: 'resignation-applications/{id}/ed-approve', icon: Icons.cancel_outlined, when: _decides, primary: true, destructive: true, fixed: {'is_approved': false}, fields: [requiredComments]),
    ActionSpec(id: 'send-back', label: 'Send Back', path: 'resignation-applications/{id}/send-back', icon: Icons.undo, when: _reviews, destructive: true, fields: [requiredComments]),
    ActionSpec(id: 'edit', label: 'Edit Draft', path: 'resignation-applications/{id}', method: 'PUT', icon: editIcon, when: canEditFlag, formPath: 'resignation-applications/{id}/edit', fields: [_reason, _reasonDetail, ..._draftDates]),
    ActionSpec(id: 'print', label: 'Print Application', path: 'resignation-applications/{id}/print', method: 'GET', icon: printIcon, print: PrintOptions()),
    ActionSpec(id: 'comment', label: 'Correct Comment', path: 'resignation-applications/{id}/signatures/{signature}/comment', method: 'PUT', icon: Icons.edit_note, when: canCorrectComment, fields: commentFields),
    ActionSpec(id: 'delete', label: 'Delete', path: 'resignation-applications/{id}', method: 'DELETE', icon: deleteIcon, when: canDeleteFlag, destructive: true, closes: true, confirm: 'The draft application will be deleted.'),
  ],
  keywords: 'resignation application পদত্যাগ অব্যাহতি আবেদন',
);

// Final clearances -----------------------------------------------------------

bool _acts(Record r) => r['canAct'] == true;
bool _atField(Record r) => _acts(r) && r['status'] == 'draft';
bool _atHr(Record r) => _acts(r) && r['status'] == 'submitted_to_hr';
bool _atAccounts(Record r) => _acts(r) && r['status'] == 'submitted_to_accounts';
bool _atDecision(Record r) => _acts(r) && const {'submitted_to_director_fa', 'submitted_to_ed'}.contains(r['status']);
bool _atPayment(Record r) => _acts(r) && r['status'] == 'pending_disbursement';
bool _returnable(Record r) => _atHr(r) || _atAccounts(r) || _atDecision(r);
bool _wasConfirmed(Record v) => v['not_confirmed'] != true;
bool _canCreate(Record r) => r['canCreate'] == true;

const _fieldDraft = [
  FieldSpec('id_card_returned', 'ID Card Returned', kind: FieldKind.select, options: yesNo, initialFrom: 'id_card_returned'),
  FieldSpec('sim_returned', 'SIM Returned', kind: FieldKind.select, options: yesNo, initialFrom: 'sim_returned'),
  FieldSpec('member_loan_outstanding', 'Member Loan Outstanding', kind: FieldKind.money, min: 0, initialFrom: 'member_loan_outstanding'),
  FieldSpec('savings_outstanding', 'Savings Balance', kind: FieldKind.money, min: 0, initialFrom: 'savings_outstanding'),
  FieldSpec('total_member', 'Total Members', kind: FieldKind.number, min: 0, initialFrom: 'total_member'),
  FieldSpec('total_borrower', 'Total Borrowers', kind: FieldKind.number, min: 0, initialFrom: 'total_borrower'),
  FieldSpec('preparer_comments', 'Preparer Remarks', kind: FieldKind.multiline, initialFrom: 'preparer_comments'),
];

const _fieldFinal = [
  FieldSpec('id_card_returned', 'ID Card Returned', kind: FieldKind.select, required: true, options: yesNo, initialFrom: 'id_card_returned'),
  FieldSpec('sim_returned', 'SIM Returned', kind: FieldKind.select, required: true, options: yesNo, initialFrom: 'sim_returned'),
  FieldSpec('member_loan_outstanding', 'Member Loan Outstanding', kind: FieldKind.money, required: true, min: 0, initialFrom: 'member_loan_outstanding'),
  FieldSpec('savings_outstanding', 'Savings Balance', kind: FieldKind.money, required: true, min: 0, initialFrom: 'savings_outstanding'),
  FieldSpec('total_member', 'Total Members', kind: FieldKind.number, required: true, min: 0, initialFrom: 'total_member'),
  FieldSpec('total_borrower', 'Total Borrowers', kind: FieldKind.number, required: true, min: 0, initialFrom: 'total_borrower'),
  FieldSpec('preparer_comments', 'Preparer Remarks', kind: FieldKind.multiline, required: true, initialFrom: 'preparer_comments'),
];

const _hrDraft = [
  FieldSpec('joining_date', 'Joining Date', kind: FieldKind.date, initialFrom: 'joining_date'),
  FieldSpec('not_confirmed', 'Not Confirmed', kind: FieldKind.toggle, initialFrom: 'not_confirmed'),
  FieldSpec('confirmation_date', 'Confirmation Date', kind: FieldKind.date, visibleWhen: _wasConfirmed, initialFrom: 'confirmation_date'),
  FieldSpec('dropout_date', 'Separation Date', kind: FieldKind.date, initialFrom: 'dropout_date'),
  FieldSpec('leave_balance', 'Leave Balance', kind: FieldKind.number, min: 0, initialFrom: 'leave_balance'),
  FieldSpec('hr_issue', 'Any HR Issue', kind: FieldKind.select, options: yesNo, initialFrom: 'hr_issue'),
  FieldSpec('hr_issue_note', 'HR Remarks', kind: FieldKind.multiline, initialFrom: 'hr_issue_note'),
];

const _hrFinal = [
  FieldSpec('joining_date', 'Joining Date', kind: FieldKind.date, required: true, initialFrom: 'joining_date'),
  FieldSpec('not_confirmed', 'Not Confirmed', kind: FieldKind.toggle, initialFrom: 'not_confirmed'),
  FieldSpec('confirmation_date', 'Confirmation Date', kind: FieldKind.date, required: true, visibleWhen: _wasConfirmed, initialFrom: 'confirmation_date'),
  FieldSpec('dropout_date', 'Separation Date', kind: FieldKind.date, required: true, initialFrom: 'dropout_date'),
  FieldSpec('leave_balance', 'Leave Balance', kind: FieldKind.number, required: true, min: 0, initialFrom: 'leave_balance'),
  FieldSpec('hr_issue', 'Any HR Issue', kind: FieldKind.select, required: true, options: yesNo, initialFrom: 'hr_issue'),
  FieldSpec('hr_issue_note', 'HR Remarks', kind: FieldKind.multiline, required: true, initialFrom: 'hr_issue_note'),
];

const _accountsDraft = [
  FieldSpec('unpaid_salary', 'Salary Due', kind: FieldKind.money, min: 0, initialFrom: 'unpaid_salary'),
  FieldSpec('unpaid_salary_remarks', 'Salary Due: Remarks', initialFrom: 'unpaid_salary_remarks'),
  FieldSpec('pf_amount', 'PF', kind: FieldKind.money, min: 0, initialFrom: 'pf_amount'),
  FieldSpec('pf_remarks', 'PF: Remarks', initialFrom: 'pf_remarks'),
  FieldSpec('gratuity_amount', 'Gratuity', kind: FieldKind.money, min: 0, initialFrom: 'gratuity_amount'),
  FieldSpec('gratuity_remarks', 'Gratuity: Remarks', initialFrom: 'gratuity_remarks'),
  FieldSpec('staff_security', 'Security Fund', kind: FieldKind.money, min: 0, initialFrom: 'staff_security'),
  FieldSpec('staff_security_remarks', 'Security Fund: Remarks', initialFrom: 'staff_security_remarks'),
  FieldSpec('other_payable', 'Other Receivables', kind: FieldKind.money, min: 0, initialFrom: 'other_payable'),
  FieldSpec('other_payable_remarks', 'Other Receivables: Remarks', initialFrom: 'other_payable_remarks'),
  FieldSpec('pf_loan', 'PF Loan', kind: FieldKind.money, min: 0, initialFrom: 'pf_loan'),
  FieldSpec('pf_loan_remarks', 'PF Loan: Remarks', initialFrom: 'pf_loan_remarks'),
  FieldSpec('motorcycle_loan', 'Motorcycle Loan', kind: FieldKind.money, min: 0, initialFrom: 'motorcycle_loan'),
  FieldSpec('motorcycle_loan_remarks', 'Motorcycle Loan: Remarks', initialFrom: 'motorcycle_loan_remarks'),
  FieldSpec('laptop_loan', 'Laptop Loan', kind: FieldKind.money, min: 0, initialFrom: 'laptop_loan'),
  FieldSpec('laptop_loan_remarks', 'Laptop Loan: Remarks', initialFrom: 'laptop_loan_remarks'),
  FieldSpec('other_loan', 'Other Loans', kind: FieldKind.money, min: 0, initialFrom: 'other_loan'),
  FieldSpec('other_loan_remarks', 'Other Loans: Remarks', initialFrom: 'other_loan_remarks'),
  FieldSpec('advance_received', 'Advance Taken', kind: FieldKind.money, min: 0, initialFrom: 'advance_received'),
  FieldSpec('advance_remarks', 'Advance Taken: Remarks', initialFrom: 'advance_remarks'),
  FieldSpec('accounts_comments', 'Accounts Remarks', kind: FieldKind.multiline, initialFrom: 'accounts_comments'),
];

const _accountsFinal = [
  FieldSpec('unpaid_salary', 'Salary Due', kind: FieldKind.money, required: true, min: 0, initialFrom: 'unpaid_salary'),
  FieldSpec('unpaid_salary_remarks', 'Salary Due: Remarks', required: true, initialFrom: 'unpaid_salary_remarks'),
  FieldSpec('pf_amount', 'PF', kind: FieldKind.money, required: true, min: 0, initialFrom: 'pf_amount'),
  FieldSpec('pf_remarks', 'PF: Remarks', required: true, initialFrom: 'pf_remarks'),
  FieldSpec('gratuity_amount', 'Gratuity', kind: FieldKind.money, required: true, min: 0, initialFrom: 'gratuity_amount'),
  FieldSpec('gratuity_remarks', 'Gratuity: Remarks', required: true, initialFrom: 'gratuity_remarks'),
  FieldSpec('staff_security', 'Security Fund', kind: FieldKind.money, required: true, min: 0, initialFrom: 'staff_security'),
  FieldSpec('staff_security_remarks', 'Security Fund: Remarks', required: true, initialFrom: 'staff_security_remarks'),
  FieldSpec('other_payable', 'Other Receivables', kind: FieldKind.money, required: true, min: 0, initialFrom: 'other_payable'),
  FieldSpec('other_payable_remarks', 'Other Receivables: Remarks', required: true, initialFrom: 'other_payable_remarks'),
  FieldSpec('pf_loan', 'PF Loan', kind: FieldKind.money, required: true, min: 0, initialFrom: 'pf_loan'),
  FieldSpec('pf_loan_remarks', 'PF Loan: Remarks', required: true, initialFrom: 'pf_loan_remarks'),
  FieldSpec('motorcycle_loan', 'Motorcycle Loan', kind: FieldKind.money, required: true, min: 0, initialFrom: 'motorcycle_loan'),
  FieldSpec('motorcycle_loan_remarks', 'Motorcycle Loan: Remarks', required: true, initialFrom: 'motorcycle_loan_remarks'),
  FieldSpec('laptop_loan', 'Laptop Loan', kind: FieldKind.money, required: true, min: 0, initialFrom: 'laptop_loan'),
  FieldSpec('laptop_loan_remarks', 'Laptop Loan: Remarks', required: true, initialFrom: 'laptop_loan_remarks'),
  FieldSpec('other_loan', 'Other Loans', kind: FieldKind.money, required: true, min: 0, initialFrom: 'other_loan'),
  FieldSpec('other_loan_remarks', 'Other Loans: Remarks', required: true, initialFrom: 'other_loan_remarks'),
  FieldSpec('advance_received', 'Advance Taken', kind: FieldKind.money, required: true, min: 0, initialFrom: 'advance_received'),
  FieldSpec('advance_remarks', 'Advance Taken: Remarks', required: true, initialFrom: 'advance_remarks'),
  FieldSpec('accounts_comments', 'Accounts Remarks', kind: FieldKind.multiline, required: true, initialFrom: 'accounts_comments'),
];

const _clearances = ResourceSpec(
  id: 'final-clearances',
  title: 'Final Clearances',
  path: 'final-clearances',
  icon: Icons.assignment_turned_in_outlined,
  listProp: 'clearances',
  titlePath: 'employee_name',
  subtitlePaths: ['staff_id', 'designation_name', 'workplace'],
  statusPath: 'status',
  amountPath: 'net_payable',
  facts: [ValueSpec('dropout_date', 'Separation Date', format: ValueFormat.date), ValueSpec('initiator_name', 'Prepared By')],
  filters: [
    FieldSpec('status', 'Status', kind: FieldKind.select, options: [
      Option('draft', 'Draft'),
      Option('submitted_to_hr', 'With HR'),
      Option('submitted_to_accounts', 'With Accounts'),
      Option('submitted_to_director_fa', 'With Director (Finance)'),
      Option('submitted_to_ed', 'With Executive Director'),
      Option('pending_disbursement', 'Pending Disbursement'),
      Option('approved', 'Completed'),
      Option('rejected', 'Rejected'),
    ]),
    FieldSpec('month', 'Month', kind: FieldKind.month),
  ],
  detailPath: 'final-clearances/{id}',
  detailProp: 'clearance',
  sections: [
    SectionSpec('Employee Details', values: [
      ValueSpec('staff_id', 'PIN', format: ValueFormat.text),
      ValueSpec('designation_name', 'Designation'),
      ValueSpec('department_name', 'Department'),
      ValueSpec('workplace', 'Workplace'),
      ValueSpec('program_project', 'Program or Project'),
      ValueSpec('fathers_name', 'Father Name'),
      ValueSpec('mothers_name', 'Mother Name'),
      ValueSpec('mobile', 'Mobile', format: ValueFormat.text),
      ValueSpec('village', 'Village'),
      ValueSpec('post_office', 'Post Office'),
      ValueSpec('upazila', 'Upazila'),
      ValueSpec('district', 'District'),
      ValueSpec('rejected_reason', 'Rejection Reason'),
      ValueSpec('disbursement_date', 'Payment Date', format: ValueFormat.date),
    ]),
    SectionSpec('Workplace Accounts', values: [
      ValueSpec('id_card_returned', 'ID Card Returned'),
      ValueSpec('sim_returned', 'SIM Returned'),
      ValueSpec('member_loan_outstanding', 'Member Loan Outstanding', format: ValueFormat.money),
      ValueSpec('savings_outstanding', 'Savings Balance', format: ValueFormat.money),
      ValueSpec('total_member', 'Total Members'),
      ValueSpec('total_borrower', 'Total Borrowers'),
      ValueSpec('preparer_comments', 'Preparer Remarks'),
    ]),
    SectionSpec('HR Verification', values: [
      ValueSpec('joining_date', 'Joining', format: ValueFormat.date),
      ValueSpec('confirmation_date', 'Confirmation', format: ValueFormat.date),
      ValueSpec('dropout_date', 'Separation Date', format: ValueFormat.date),
      ValueSpec('service_length_label', 'Length of Service'),
      ValueSpec('leave_balance', 'Leave Balance'),
      ValueSpec('hr_issue', 'HR Issue'),
      ValueSpec('hr_issue_note', 'HR Remarks'),
    ]),
    SectionSpec('Receivables & Dues', values: [
      ValueSpec('unpaid_salary', 'Salary Due', format: ValueFormat.money),
      ValueSpec('unpaid_salary_remarks', 'Salary Due: Remarks'),
      ValueSpec('pf_amount', 'PF', format: ValueFormat.money),
      ValueSpec('pf_remarks', 'PF: Remarks'),
      ValueSpec('gratuity_amount', 'Gratuity', format: ValueFormat.money),
      ValueSpec('gratuity_remarks', 'Gratuity: Remarks'),
      ValueSpec('staff_security', 'Security Fund', format: ValueFormat.money),
      ValueSpec('staff_security_remarks', 'Security Fund: Remarks'),
      ValueSpec('other_payable', 'Other Receivables', format: ValueFormat.money),
      ValueSpec('other_payable_remarks', 'Other Receivables: Remarks'),
      ValueSpec('pf_loan', 'PF Loan', format: ValueFormat.money),
      ValueSpec('pf_loan_remarks', 'PF Loan: Remarks'),
      ValueSpec('motorcycle_loan', 'Motorcycle Loan', format: ValueFormat.money),
      ValueSpec('motorcycle_loan_remarks', 'Motorcycle Loan: Remarks'),
      ValueSpec('laptop_loan', 'Laptop Loan', format: ValueFormat.money),
      ValueSpec('laptop_loan_remarks', 'Laptop Loan: Remarks'),
      ValueSpec('other_loan', 'Other Loans', format: ValueFormat.money),
      ValueSpec('other_loan_remarks', 'Other Loans: Remarks'),
      ValueSpec('advance_received', 'Advance Taken', format: ValueFormat.money),
      ValueSpec('advance_remarks', 'Advance Taken: Remarks'),
      ValueSpec('staff_security_interest', 'Security Fund Interest', format: ValueFormat.money),
      ValueSpec('total_payable', 'Total Receivable', format: ValueFormat.money),
      ValueSpec('total_adjustable', 'Total Adjustment', format: ValueFormat.money),
      ValueSpec('net_payable', 'Net Payable', format: ValueFormat.money),
      ValueSpec('accounts_comments', 'Accounts Remarks'),
    ]),
    signatureSection,
  ],
  create: ActionSpec(id: 'create', label: 'New Clearance', path: 'final-clearances', when: _canCreate, formPath: 'final-clearances/employees/lookup?limit=25', fields: [
    FieldSpec('employee_id', 'Separated Employee', kind: FieldKind.employee, required: true, optionsFrom: 'items'),
  ]),
  actions: [
    ActionSpec(id: 'submit', label: 'Submit to HR', path: 'final-clearances/{id}/submit', icon: Icons.send_outlined, when: _atField, primary: true, fields: _fieldFinal),
    ActionSpec(id: 'save-field', label: 'Save Draft', path: 'final-clearances/{id}', method: 'PUT', icon: Icons.save_outlined, when: _atField, fields: _fieldDraft),
    ActionSpec(id: 'forward-hr', label: 'Send to Accounts', path: 'final-clearances/{id}/forward', icon: Icons.send_outlined, when: _atHr, primary: true, fields: [..._hrFinal, FieldSpec('comments', 'Signature Remarks', kind: FieldKind.multiline)]),
    ActionSpec(id: 'save-hr', label: 'Save Draft', path: 'final-clearances/{id}', method: 'PUT', icon: Icons.save_outlined, when: _atHr, fields: _hrDraft),
    ActionSpec(id: 'forward-accounts', label: 'Send to Director (Finance)', path: 'final-clearances/{id}/forward', icon: Icons.send_outlined, when: _atAccounts, primary: true, fields: [..._accountsFinal, FieldSpec('comments', 'Signature Remarks', kind: FieldKind.multiline)]),
    ActionSpec(id: 'save-accounts', label: 'Save Draft', path: 'final-clearances/{id}', method: 'PUT', icon: Icons.save_outlined, when: _atAccounts, fields: _accountsDraft),
    ActionSpec(id: 'approve', label: 'Approve', path: 'final-clearances/{id}/approve', when: _atDecision, primary: true, fields: [requiredComments]),
    ActionSpec(id: 'reject', label: 'Reject', path: 'final-clearances/{id}/reject', icon: Icons.cancel_outlined, when: _atDecision, primary: true, destructive: true, fields: [requiredComments]),
    ActionSpec(id: 'disburse', label: 'Pay Amount', path: 'final-clearances/{id}/disburse', icon: Icons.payments_outlined, when: _atPayment, primary: true, confirm: 'The net payable will be recorded as paid.', fields: [
      FieldSpec('disbursement_date', 'Payment Date', kind: FieldKind.date, required: true, initial: 'today'),
      FieldSpec('comments', 'Remarks', kind: FieldKind.multiline),
    ]),
    ActionSpec(id: 'send-back', label: 'Send Back', path: 'final-clearances/{id}/send-back', icon: Icons.undo, when: _returnable, destructive: true, fields: [requiredComments]),
    ActionSpec(id: 'print', label: 'Print Clearance', path: 'final-clearances/{id}/print', method: 'GET', icon: printIcon, print: PrintOptions()),
    ActionSpec(id: 'comment', label: 'Correct Comment', path: 'final-clearances/{id}/signatures/{signature}/comment', method: 'PUT', icon: Icons.edit_note, when: canCorrectComment, fields: commentFields),
    ActionSpec(id: 'delete', label: 'Delete', path: 'final-clearances/{id}', method: 'DELETE', icon: deleteIcon, when: superAdminFlag, destructive: true, closes: true, confirm: 'The clearance will be deleted.', fields: [passwordField]),
  ],
  keywords: 'final clearance settlement ছাড়পত্র চূড়ান্ত পাওনা',
);

const exitResources = [_resignations, _clearances];
