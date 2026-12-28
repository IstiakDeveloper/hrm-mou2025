import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'hr_shared.dart';

// Transfers -----------------------------------------------------------------

String _currentBranch(Record o) => 'Current branch of the employee';

const _transferTarget = [
  FieldSpec('to_branch_id', 'New Branch', kind: FieldKind.select, required: true, optionsFrom: 'branches', initialFrom: 'transfer.to_branch_id'),
  FieldSpec('to_department_id', 'New Category', kind: FieldKind.select, optionsFrom: 'departments', initialFrom: 'transfer.to_department_id', help: 'Leave blank to keep the current one.'),
  FieldSpec('to_designation_id', 'New Designation', kind: FieldKind.select, optionsFrom: 'designations', initialFrom: 'transfer.to_designation_id', help: 'Leave blank to keep the current one.'),
  FieldSpec('effective_date', 'Effective Date', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'transfer.effective_date'),
  FieldSpec('transfer_order_no', 'Order Number', initialFrom: 'transfer.transfer_order_no|suggestedOrderNo'),
  FieldSpec('reason', 'Reason', kind: FieldKind.multiline, required: true, initialFrom: 'transfer.reason'),
];

const _transfers = ResourceSpec(
  id: 'transfers',
  title: 'Transfers',
  path: 'transfers',
  icon: Icons.swap_horiz,
  permission: 'transfers.view',
  listProp: 'transfers',
  titlePath: personTitle,
  subtitlePaths: ['from_branch.name', 'to_branch.name'],
  statusPath: 'status',
  facts: [ValueSpec('effective_date', 'Effective', format: ValueFormat.date), ValueSpec('transfer_order_no', 'Order')],
  filters: [
    ...requestFilters,
    FieldSpec('department_id', 'Department', kind: FieldKind.select, optionsFrom: 'departments'),
    FieldSpec('from_branch_id', 'Previous Branch', kind: FieldKind.select, optionsFrom: 'branches'),
    FieldSpec('to_branch_id', 'New Branch', kind: FieldKind.select, optionsFrom: 'branches'),
  ],
  detailPath: 'transfers/{id}',
  detailProp: 'transfer',
  sections: [
    SectionSpec('Transfer Details', values: [
      ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
      ValueSpec('from_branch.name', 'Previous Branch'),
      ValueSpec('to_branch.name', 'New Branch'),
      ValueSpec('from_department.name', 'Previous Department'),
      ValueSpec('to_department.name', 'New Category'),
      ValueSpec('from_designation.name', 'Previous Designation'),
      ValueSpec('to_designation.name', 'New Designation'),
      ValueSpec('effective_date', 'Effective Date', format: ValueFormat.date),
      ValueSpec('transfer_order_no', 'Order Number'),
      ValueSpec('reason', 'Reason'),
      ValueSpec('approver.name', 'Approved By'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'New Transfer', path: 'transfers', permission: 'transfers.create', formPath: 'transfers/create', fields: [
    FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, required: true, optionsFrom: 'employees'),
    // The only choice is the branch of the chosen employee, so a wrong origin cannot be sent.
    FieldSpec('from_branch_id', 'Previous Branch', kind: FieldKind.select, required: true, optionsFrom: 'employees', optionValue: 'current_branch_id', optionLabel: _currentBranch, dependsOn: 'employee_id', optionParent: 'id'),
    ..._transferTarget,
  ]),
  pageActions: [
    ActionSpec(id: 'bulk', label: 'Bulk Transfer', path: 'transfers/bulk', icon: Icons.group_add_outlined, permission: 'transfers.create', formPath: 'transfers/bulk', fields: [
      FieldSpec('reason', 'Reason', kind: FieldKind.multiline, required: true),
      FieldSpec('rows', 'Employees', kind: FieldKind.rows, required: true, columns: [
        FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, required: true, optionsFrom: 'employees'),
        FieldSpec('to_branch_id', 'New Branch', kind: FieldKind.select, required: true, optionsFrom: 'branches'),
        FieldSpec('effective_date', 'Effective Date', kind: FieldKind.date, required: true, initial: 'today'),
        FieldSpec('transfer_order_no', 'Order Number', help: 'Filled automatically if left blank.'),
        FieldSpec('to_department_id', 'New Category', kind: FieldKind.select, optionsFrom: 'departments'),
        FieldSpec('to_designation_id', 'New Designation', kind: FieldKind.select, optionsFrom: 'designations'),
      ]),
    ]),
  ],
  actions: [
    ActionSpec(id: 'approve', label: 'Approve', path: 'transfers/{id}/approve', permission: 'transfers.approve', when: canApprovePending, primary: true, confirm: 'The transfer will be approved. If the effective date has arrived, the branch of the employee changes now.'),
    ActionSpec(id: 'reject', label: 'Reject', path: 'transfers/{id}/reject', icon: Icons.cancel_outlined, permission: 'transfers.approve', when: canApprovePending, destructive: true, primary: true, fields: [
      FieldSpec('reason', 'Rejection Reason', kind: FieldKind.multiline, required: true),
    ]),
    ActionSpec(id: 'complete', label: 'Complete Now', path: 'transfers/{id}/complete', icon: Icons.task_alt, permission: 'transfers.edit', when: isApproved, primary: true, confirm: 'The branch, department and designation of the employee will change now.'),
    ActionSpec(id: 'edit', label: 'Edit', path: 'transfers/{id}', method: 'PUT', icon: editIcon, permission: 'transfers.edit', when: _editableOpen, formPath: 'transfers/{id}/edit', fields: [
      FieldSpec('employee_id', 'Employee', kind: FieldKind.hidden, initialFrom: 'transfer.employee_id'),
      FieldSpec('from_branch_id', 'Previous Branch', kind: FieldKind.hidden, initialFrom: 'transfer.from_branch_id'),
      ..._transferTarget,
    ]),
    ActionSpec(id: 'cancel', label: 'Cancel', path: 'transfers/{id}/cancel', icon: Icons.undo, permission: 'transfers.edit', when: _editableOpen, destructive: true, confirm: 'The transfer will not take effect.'),
    ActionSpec(id: 'delete', label: 'Delete', path: 'transfers/{id}', method: 'DELETE', icon: deleteIcon, permission: 'transfers.edit', when: canEditFlag, destructive: true, closes: true, confirm: 'The transfer will be deleted. If it already took effect, the employee returns to the previous branch.'),
  ],
  keywords: 'transfer posting branch change বদলি পদায়ন',
);

bool _editableOpen(Record r) => canEditFlag(r) && isOpen(r);

// Salary target shared by promotion, demotion and confirmation ---------------

const _designationField = FieldSpec('to_designation_id', 'New Designation', kind: FieldKind.select, required: true, optionsFrom: 'designations', initialFrom: 'promotion.to_designation_id|demotion.to_designation_id|confirmation.to_designation_id');

const _basicField = FieldSpec('to_basic_salary', 'New Basic Salary', kind: FieldKind.money, min: 0, initialFrom: 'promotion.to_basic_salary|demotion.to_basic_salary|confirmation.to_basic_salary', help: 'If left blank, the basic salary of the step is used. Check this field again if you change the step.');

const _salaryFields = [
  FieldSpec('to_payscale_id', 'Salary Structure', kind: FieldKind.select, optionsFrom: 'payscales', initialFrom: 'toPayscaleId|activePayscaleId'),
  FieldSpec('to_salary_grade_id', 'New Grade', kind: FieldKind.select, optionsFrom: 'payrollGrades', optionLabel: gradeLabel, dependsOn: 'to_payscale_id', optionParent: 'payscale_id', initialFrom: 'promotion.to_salary_grade_id|demotion.to_salary_grade_id'),
  FieldSpec('to_salary_step_id', 'New Step', kind: FieldKind.select, optionsFrom: 'payrollSteps', optionLabel: stepLabel, dependsOn: 'to_salary_grade_id', optionParent: 'salary_grade_id', initialFrom: 'promotion.to_salary_step_id|demotion.to_salary_step_id', help: 'Leave grade and step blank if the salary does not change.'),
  _basicField,
];

/// The server refuses a confirmation without a full salary assignment.
const _requiredSalaryFields = [
  FieldSpec('to_payscale_id', 'Salary Structure', kind: FieldKind.select, required: true, optionsFrom: 'payscales', initialFrom: 'toPayscaleId|activePayscaleId'),
  FieldSpec('to_salary_grade_id', 'Grade', kind: FieldKind.select, required: true, optionsFrom: 'payrollGrades', optionLabel: gradeLabel, dependsOn: 'to_payscale_id', optionParent: 'payscale_id', initialFrom: 'confirmation.to_salary_grade_id'),
  FieldSpec('to_salary_step_id', 'Step', kind: FieldKind.select, required: true, optionsFrom: 'payrollSteps', optionLabel: stepLabel, dependsOn: 'to_salary_grade_id', optionParent: 'salary_grade_id', initialFrom: 'confirmation.to_salary_step_id'),
  _basicField,
];

const _employeeField = FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, required: true, optionsFrom: 'employees');

const _salaryValues = [
  ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
  ValueSpec('employee.department.name', 'Department'),
  ValueSpec('from_designation.name', 'Previous Designation'),
  ValueSpec('to_designation.name', 'New Designation'),
  ValueSpec('from_salary_grade.name', 'Previous Grade'),
  ValueSpec('to_salary_grade.name', 'New Grade'),
  ValueSpec('from_salary_step.step_number', 'Previous Step'),
  ValueSpec('to_salary_step.step_number', 'New Step'),
  ValueSpec('from_basic_salary', 'Previous Basic Salary', format: ValueFormat.money),
  ValueSpec('to_basic_salary', 'New Basic Salary', format: ValueFormat.money),
];

const _promotionFields = [
  _designationField,
  ..._salaryFields,
  FieldSpec('effective_date', 'Effective Date', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'promotion.effective_date'),
  FieldSpec('promotion_order_no', 'Order Number', initialFrom: 'promotion.promotion_order_no|suggestedOrderNo'),
  FieldSpec('reason', 'Reason', kind: FieldKind.multiline, initialFrom: 'promotion.reason'),
];

bool _canRollback(Record r) => r['canRollback'] == true && r['status'] == 'completed';

const _promotions = ResourceSpec(
  id: 'promotions',
  title: 'Promotions',
  path: 'promotions',
  icon: Icons.trending_up,
  permission: 'promotions.view',
  listProp: 'promotions',
  titlePath: personTitle,
  subtitlePaths: ['from_designation.name', 'to_designation.name'],
  statusPath: 'status',
  facts: [ValueSpec('effective_date', 'Effective', format: ValueFormat.date), ValueSpec('promotion_order_no', 'Order')],
  filters: requestFilters,
  detailPath: 'promotions/{id}',
  detailProp: 'promotion',
  sections: [
    SectionSpec('Promotion Details', values: [
      ..._salaryValues,
      ValueSpec('effective_date', 'Effective Date', format: ValueFormat.date),
      ValueSpec('promotion_order_no', 'Order Number'),
      ValueSpec('reason', 'Reason'),
      ValueSpec('approver.name', 'Approved By'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'New Promotion', path: 'promotions', permission: 'promotions.create', formPath: 'promotions/create', fields: [_employeeField, ..._promotionFields]),
  actions: [
    ActionSpec(id: 'approve', label: 'Approve', path: 'promotions/{id}/approve', permission: 'promotions.approve', when: canApprovePending, primary: true, confirm: 'The promotion will be approved. If the date has arrived, designation and salary change now.'),
    ActionSpec(id: 'reject', label: 'Reject', path: 'promotions/{id}/reject', icon: Icons.cancel_outlined, permission: 'promotions.approve', when: canApprovePending, destructive: true, primary: true, fields: [optionalReason]),
    ActionSpec(id: 'complete', label: 'Complete Now', path: 'promotions/{id}/complete', icon: Icons.task_alt, permission: 'promotions.edit', when: isApproved, primary: true, confirm: 'The designation and salary of the employee will change now.'),
    ActionSpec(id: 'edit', label: 'Edit', path: 'promotions/{id}', method: 'PUT', icon: editIcon, permission: 'promotions.edit', when: canEditFlag, formPath: 'promotions/{id}/edit', fields: _promotionFields),
    ActionSpec(id: 'cancel', label: 'Cancel', path: 'promotions/{id}/cancel', icon: Icons.undo, permission: 'promotions.edit', when: isOpen, destructive: true, confirm: 'The promotion will not take effect.'),
    ActionSpec(id: 'rollback', label: 'Roll Back', path: 'promotions/{id}/rollback', icon: Icons.settings_backup_restore, permission: 'promotions.edit', when: _canRollback, destructive: true, confirm: 'The employee will return to the previous designation and salary.'),
  ],
  keywords: 'promotion পদোন্নতি প্রমোশন',
);

// Demotions -----------------------------------------------------------------

const _demotionFields = [
  _designationField,
  ..._salaryFields,
  FieldSpec('effective_date', 'Effective Date', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'demotion.effective_date'),
  FieldSpec('demotion_order_no', 'Order Number', initialFrom: 'demotion.demotion_order_no|suggestedOrderNo'),
  FieldSpec('reason', 'Reason', kind: FieldKind.multiline, initialFrom: 'demotion.reason'),
];

const _demotions = ResourceSpec(
  id: 'demotions',
  title: 'Demotions',
  path: 'demotions',
  icon: Icons.trending_down,
  permission: 'demotions.view',
  listProp: 'demotions',
  titlePath: personTitle,
  subtitlePaths: ['from_designation.name', 'to_designation.name'],
  statusPath: 'status',
  facts: [ValueSpec('effective_date', 'Effective', format: ValueFormat.date), ValueSpec('demotion_order_no', 'Order')],
  filters: requestFilters,
  detailPath: 'demotions/{id}',
  detailProp: 'demotion',
  sections: [
    SectionSpec('Demotion Details', values: [
      ..._salaryValues,
      ValueSpec('effective_date', 'Effective Date', format: ValueFormat.date),
      ValueSpec('demotion_order_no', 'Order Number'),
      ValueSpec('reason', 'Reason'),
      ValueSpec('approver.name', 'Approved By'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'New Demotion', path: 'demotions', permission: 'demotions.create', formPath: 'demotions/create', fields: [_employeeField, ..._demotionFields]),
  actions: [
    ActionSpec(id: 'approve', label: 'Approve', path: 'demotions/{id}/approve', permission: 'demotions.approve', when: canApprovePending, primary: true, confirm: 'The demotion will be approved. If the date has arrived, designation and salary change now.'),
    ActionSpec(id: 'reject', label: 'Reject', path: 'demotions/{id}/reject', icon: Icons.cancel_outlined, permission: 'demotions.approve', when: canApprovePending, destructive: true, primary: true, fields: [optionalReason]),
    ActionSpec(id: 'complete', label: 'Complete Now', path: 'demotions/{id}/complete', icon: Icons.task_alt, permission: 'demotions.edit', when: isApproved, primary: true, confirm: 'The designation and salary of the employee will change now.'),
    ActionSpec(id: 'edit', label: 'Edit', path: 'demotions/{id}', method: 'PUT', icon: editIcon, permission: 'demotions.edit', when: canEditFlag, formPath: 'demotions/{id}/edit', fields: _demotionFields),
    ActionSpec(id: 'cancel', label: 'Cancel', path: 'demotions/{id}/cancel', icon: Icons.undo, permission: 'demotions.edit', when: isOpen, destructive: true, confirm: 'The demotion will not take effect.'),
  ],
  keywords: 'demotion পদাবনতি ডিমোশন',
);

// Redesignations ------------------------------------------------------------

const _redesignationFields = [
  FieldSpec('to_department_id', 'New Category', kind: FieldKind.select, required: true, optionsFrom: 'departments', initialFrom: 'redesignation.to_department_id'),
  FieldSpec('to_designation_id', 'New Designation', kind: FieldKind.select, required: true, optionsFrom: 'designations', initialFrom: 'redesignation.to_designation_id'),
  FieldSpec('effective_date', 'Effective Date', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'redesignation.effective_date'),
  FieldSpec('order_no', 'Order Number', initialFrom: 'redesignation.order_no|suggestedOrderNo'),
  FieldSpec('reason', 'Reason', kind: FieldKind.multiline, initialFrom: 'redesignation.reason'),
];

const _redesignations = ResourceSpec(
  id: 'redesignations',
  title: 'Department & Designation Change',
  path: 'redesignations',
  icon: Icons.manage_accounts_outlined,
  permission: 'redesignations.view',
  listProp: 'redesignations',
  titlePath: personTitle,
  subtitlePaths: ['from_designation.name', 'to_designation.name'],
  facts: [ValueSpec('effective_date', 'Effective', format: ValueFormat.date), ValueSpec('order_no', 'Order')],
  filters: [
    FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, optionsFrom: 'employees'),
    FieldSpec('from_date', 'Start Date', kind: FieldKind.date),
    FieldSpec('to_date', 'End Date', kind: FieldKind.date),
  ],
  detailPath: 'redesignations/{id}',
  detailProp: 'redesignation',
  sections: [
    SectionSpec('Change Details', values: [
      ValueSpec('from_department.name', 'Previous Department'),
      ValueSpec('to_department.name', 'New Category'),
      ValueSpec('from_designation.name', 'Previous Designation'),
      ValueSpec('to_designation.name', 'New Designation'),
      ValueSpec('effective_date', 'Effective Date', format: ValueFormat.date),
      ValueSpec('order_no', 'Order Number'),
      ValueSpec('reason', 'Reason'),
      ValueSpec('creator.name', 'Created By'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'New Redesignation', path: 'redesignations', permission: 'redesignations.create', formPath: 'redesignations/create', confirm: 'The department and designation of the employee will change as soon as you submit.', fields: [_employeeField, ..._redesignationFields]),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit', path: 'redesignations/{id}', method: 'PUT', icon: editIcon, permission: 'redesignations.edit', when: canEditFlag, formPath: 'redesignations/{id}/edit', fields: _redesignationFields),
  ],
  keywords: 'redesignation department designation change পদবি বিভাগ পরিবর্তন',
);

// Confirmations -------------------------------------------------------------

const _confirmationFields = [
  _designationField,
  ..._requiredSalaryFields,
  FieldSpec('confirmation_date', 'Confirmation Date', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'confirmation.confirmation_date'),
  FieldSpec('confirmation_order_no', 'Order Number', initialFrom: 'confirmation.confirmation_order_no|suggestedOrderNo'),
  FieldSpec('reason', 'Reason or Remarks', kind: FieldKind.multiline, initialFrom: 'confirmation.reason'),
];

const _confirmations = ResourceSpec(
  id: 'confirmations',
  title: 'Confirmations',
  path: 'confirmations',
  icon: Icons.verified_user_outlined,
  permission: 'confirmations.view',
  listProp: 'confirmations',
  titlePath: personTitle,
  subtitlePaths: ['to_designation.name'],
  statusPath: 'status',
  facts: [ValueSpec('confirmation_date', 'Confirmation', format: ValueFormat.date), ValueSpec('confirmation_order_no', 'Order')],
  filters: requestFilters,
  detailPath: 'confirmations/{id}',
  detailProp: 'confirmation',
  sections: [
    SectionSpec('Confirmation Details', values: [
      ..._salaryValues,
      ValueSpec('from_employee_type.name', 'Previous Type'),
      ValueSpec('to_employee_type.name', 'New Type'),
      ValueSpec('confirmation_date', 'Confirmation Date', format: ValueFormat.date),
      ValueSpec('confirmation_order_no', 'Order Number'),
      ValueSpec('reason', 'Reason or Remarks'),
      ValueSpec('approver.name', 'Approved By'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'New Confirmation', path: 'confirmations', permission: 'confirmations.create', formPath: 'confirmations/create', fields: [
    FieldSpec('employee_id', 'Probationary Employee', kind: FieldKind.employee, required: true, optionsFrom: 'employees'),
    ..._confirmationFields,
  ]),
  actions: [
    ActionSpec(id: 'approve', label: 'Approve', path: 'confirmations/{id}/approve', permission: 'confirmations.approve', when: isPending, primary: true, confirm: 'The confirmation will be approved.'),
    ActionSpec(id: 'reject', label: 'Reject', path: 'confirmations/{id}/reject', icon: Icons.cancel_outlined, permission: 'confirmations.approve', when: isPending, destructive: true, primary: true, fields: [optionalReason]),
    ActionSpec(id: 'complete', label: 'Complete Now', path: 'confirmations/{id}/complete', icon: Icons.task_alt, permission: 'confirmations.edit', when: isApproved, primary: true, confirm: 'The employee will be confirmed now and the new salary applied.'),
    ActionSpec(id: 'edit', label: 'Edit', path: 'confirmations/{id}', method: 'PUT', icon: editIcon, permission: 'confirmations.edit', when: canEditFlag, formPath: 'confirmations/{id}/edit', fields: _confirmationFields),
    ActionSpec(id: 'cancel', label: 'Cancel', path: 'confirmations/{id}/cancel', icon: Icons.undo, permission: 'confirmations.edit', when: isOpen, destructive: true, confirm: 'The confirmation will not take effect.'),
  ],
  keywords: 'confirmation permanent probation স্থায়ীকরণ শিক্ষানবিশ',
);

// Separations ---------------------------------------------------------------

const separationTypes = [
  Option('Resigned', 'Resigned'),
  Option('Retirement', 'Retirement'),
  Option('Termination', 'Termination'),
  Option('Dismissal', 'Dismissal'),
  Option('Released', 'Released'),
  Option('End of Contract', 'End of Contract'),
  Option('Project Closing', 'Project Closing'),
  Option('Medical Grounds/Unfit for work', 'Medical Grounds'),
  Option('Not Joined', 'Not Joined'),
  Option('Honorary', 'Honorary'),
  Option('Death', 'Death'),
];

const separationCauses = [
  Option('Personal Problem', 'Personal Problem'),
  Option('Family Problem', 'Family Problem'),
  Option('Better Opportunity', 'Better Opportunity'),
  Option('Performance Issue', 'Performance'),
  Option('Unauthorized Leave', 'Unauthorized Absence'),
  Option('Corruption', 'Corruption'),
  Option('Corruption & Unauthorized Leave', 'Corruption & Unauthorized Absence'),
  Option('Indiscipline/Anti-Organizational Activities', 'Misconduct or Anti-Organization Activity'),
  Option('Anti-Social Activities', 'Anti-Social Activity'),
  Option('Fake Documents/Certificates', 'Fake Documents or Certificates'),
  Option('Not joined after posting', 'Did Not Join After Posting'),
  Option('End of Contract', 'End of Contract'),
  Option('Project Closing', 'Project Closing'),
  Option('Retirement', 'Retirement'),
  Option('Death', 'Death'),
];

const _separationFields = [
  FieldSpec('separation_date', 'Separation Date', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'separation.separation_date'),
  FieldSpec('type_of_separation', 'Type', kind: FieldKind.select, required: true, options: separationTypes, initialFrom: 'separation.type_of_separation'),
  FieldSpec('cause_of_separation', 'Reason', kind: FieldKind.select, options: separationCauses, initialFrom: 'separation.cause_of_separation'),
  FieldSpec('final_payment_date', 'Final Settlement Date', kind: FieldKind.date, initialFrom: 'separation.final_payment_date', help: 'Cannot be before the separation date.'),
  FieldSpec('reason', 'Additional Remarks', kind: FieldKind.multiline, initialFrom: 'separation.reason'),
];

bool _separationEditable(Record r) => canEditFlag(r) && r['status'] != 'rejected' && r['status'] != 'cancelled';

const _separations = ResourceSpec(
  id: 'separations',
  title: 'Separations',
  path: 'separations',
  icon: Icons.logout,
  permission: 'separations.view',
  listProp: 'separations',
  titlePath: personTitle,
  subtitlePaths: ['type_of_separation', 'employee.designation.name'],
  statusPath: 'status',
  facts: [ValueSpec('separation_date', 'Date', format: ValueFormat.date)],
  filters: requestFilters,
  detailPath: 'separations/{id}',
  detailProp: 'separation',
  sections: [
    SectionSpec('Separation Details', values: [
      ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
      ValueSpec('employee.department.name', 'Department'),
      ValueSpec('employee.designation.name', 'Designation'),
      ValueSpec('separation_date', 'Separation Date', format: ValueFormat.date),
      ValueSpec('type_of_separation', 'Type'),
      ValueSpec('cause_of_separation', 'Reason'),
      ValueSpec('final_payment_date', 'Final Settlement Date', format: ValueFormat.date),
      ValueSpec('final_payment.status', 'Final Settlement', format: ValueFormat.status),
      ValueSpec('reason', 'Additional Remarks'),
      ValueSpec('approver.name', 'Approved By'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'New Separation', path: 'separations', permission: 'separations.create', formPath: 'separations/create', confirm: 'If the date has arrived, the employee becomes inactive as soon as you submit.', fields: [_employeeField, ..._separationFields]),
  actions: [
    ActionSpec(id: 'approve', label: 'Approve', path: 'separations/{id}/approve', permission: 'separations.approve', when: isPending, primary: true, confirm: 'The separation will be approved.'),
    ActionSpec(id: 'reject', label: 'Reject', path: 'separations/{id}/reject', icon: Icons.cancel_outlined, permission: 'separations.approve', when: isPending, destructive: true, primary: true, fields: [optionalReason]),
    ActionSpec(id: 'complete', label: 'Complete Now', path: 'separations/{id}/complete', icon: Icons.task_alt, permission: 'separations.edit', when: isApproved, primary: true, confirm: 'The employee will become inactive now.'),
    ActionSpec(id: 'edit', label: 'Edit', path: 'separations/{id}', method: 'PUT', icon: editIcon, permission: 'separations.edit', when: _separationEditable, formPath: 'separations/{id}/edit', fields: _separationFields),
    ActionSpec(id: 'cancel', label: 'Cancel', path: 'separations/{id}/cancel', icon: Icons.undo, permission: 'separations.edit', when: isOpen, destructive: true, confirm: 'The separation will not take effect.'),
    ActionSpec(id: 'delete', label: 'Delete', path: 'separations/{id}', method: 'DELETE', icon: deleteIcon, permission: 'separations.view', when: canDeleteFlag, destructive: true, closes: true, confirm: 'The separation will be deleted. If it already took effect, the employee becomes active again.'),
  ],
  keywords: 'separation termination retirement dropout অবসান অব্যাহতি অবসর',
);

// Salary increments ---------------------------------------------------------

/// The web form first searches for a date. The app has no date yet, so it asks for a far one to
/// receive every candidate; the server checks each person again for the real date on save.
const _incrementPeople = 'salary-increments/create?searched=1&increment_date=2099-12-31&effective_date=2099-12-31';

String _incrementPerson(Record o) => '${o['name']} · ${o['employee_code']} · Step ${o['current_step'] ?? '—'}';
String _heldPerson(Record o) => '${o['name']} · ${o['employee_code']}';
bool _canRollbackOrder(Record r) => r['canRollback'] == true && const {'scheduled', 'pending', 'approved', 'applied'}.contains(r['status']);

const _increments = ResourceSpec(
  id: 'salary-increments',
  title: 'Salary Increments',
  path: 'salary-increments',
  icon: Icons.payments_outlined,
  permission: 'salary-increments.view',
  listProp: 'orders',
  titlePath: 'order_no',
  subtitlePaths: ['branch.name', 'notes'],
  statusPath: 'status',
  amountPath: 'increment_total',
  facts: [ValueSpec('effective_date', 'Effective', format: ValueFormat.date), ValueSpec('grant_count', 'Increments (count)'), ValueSpec('stop_count', 'Stopped (count)')],
  filters: [
    FieldSpec('status', 'Status', kind: FieldKind.select, options: [Option('scheduled', 'Scheduled'), Option('applied', 'Applied'), Option('rolled_back', 'Rolled Back'), Option('cancelled', 'Cancelled')]),
  ],
  detailPath: 'salary-increments/{id}',
  detailProp: 'order',
  sections: [
    SectionSpec('Order Details', values: [
      ValueSpec('increment_date', 'Order Date', format: ValueFormat.date),
      ValueSpec('effective_date', 'Effective Date', format: ValueFormat.date),
      ValueSpec('arrear_months', 'Arrear Months'),
      ValueSpec('arrear_total', 'Total Arrear', format: ValueFormat.money),
      ValueSpec('grant_count', 'Increments (count)'),
      ValueSpec('stop_count', 'Stopped (count)'),
      ValueSpec('notes', 'Remarks'),
      ValueSpec('created_by', 'Created By'),
      ValueSpec('applied_at', 'Applied', format: ValueFormat.date),
      ValueSpec('rolled_back_by', 'Rolled Back By'),
    ]),
    SectionSpec('Employees', listPath: 'lines', itemTitle: 'name', itemValues: [
      ValueSpec('employee_code', 'Employee ID'),
      ValueSpec('branch', 'Branch'),
      ValueSpec('grade', 'Grade'),
      ValueSpec('from_step', 'Previous Step'),
      ValueSpec('to_step', 'New Step'),
      ValueSpec('from_basic', 'Previous Basic Salary', format: ValueFormat.money),
      ValueSpec('to_basic', 'New Basic Salary', format: ValueFormat.money),
      ValueSpec('increment_amount', 'Increment', format: ValueFormat.money),
      ValueSpec('arrear_amount', 'Arrear', format: ValueFormat.money),
      ValueSpec('status', 'Status', format: ValueFormat.status),
      ValueSpec('skip_reason', 'Skip Reason'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'New Salary Increment', path: 'salary-increments', permission: 'salary-increments.create', formPath: _incrementPeople, confirm: 'If the effective date has arrived, salaries change as soon as you submit.', fields: [
    FieldSpec('order_no', 'Order Number', required: true, initialFrom: 'filters.order_no'),
    FieldSpec('increment_date', 'Order Date', kind: FieldKind.date, required: true, initial: 'today'),
    FieldSpec('effective_date', 'Effective Date', kind: FieldKind.date, required: true, initial: 'today'),
    FieldSpec('arrear_months', 'Arrear Months', kind: FieldKind.number, required: true, min: 0, max: 24, initial: 0),
    FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches', help: 'Select a branch if the order is for one branch only.'),
    FieldSpec('program_id', 'Program', kind: FieldKind.select, optionsFrom: 'programs'),
    FieldSpec('project_id', 'Project', kind: FieldKind.select, optionsFrom: 'projects'),
    FieldSpec('employee_type_id', 'Employee Type', kind: FieldKind.select, optionsFrom: 'employeeTypes'),
    FieldSpec('notes', 'Remarks', kind: FieldKind.multiline),
    FieldSpec('lines', 'Employees', kind: FieldKind.rows, required: true, columns: [
      FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, required: true, optionsFrom: 'eligible', optionValue: 'employee_id', optionLabel: _incrementPerson),
      FieldSpec('action', 'Decision', kind: FieldKind.select, required: true, initial: 'grant', options: [Option('grant', 'Grant Increment'), Option('stop', 'Stop Increment')]),
      FieldSpec('steps', 'Number of Steps', kind: FieldKind.number, required: true, min: 0, max: 30, initial: 1),
    ]),
  ]),
  pageActions: [
    ActionSpec(id: 'release', label: 'Release Stopped Increment', path: 'salary-increments/employees/{employee}/release-stop', icon: Icons.lock_open_outlined, permission: 'salary-increments.edit', formPath: _incrementPeople, fields: [
      // Narrows the list to people the server marks as releasable.
      FieldSpec('can_release', '', kind: FieldKind.hidden, initial: true),
      FieldSpec('employee', 'Employee', kind: FieldKind.employee, required: true, optionsFrom: 'held', optionValue: 'employee_id', optionLabel: _heldPerson, dependsOn: 'can_release', optionParent: 'can_release'),
    ]),
  ],
  actions: [
    ActionSpec(id: 'rollback', label: 'Roll Back Order', path: 'salary-increments/{id}/rollback', icon: Icons.settings_backup_restore, permission: 'salary-increments.view', when: _canRollbackOrder, destructive: true, confirm: 'The order will be rolled back. If salaries already changed, the previous salaries are restored.'),
  ],
  keywords: 'salary increment step বেতন বৃদ্ধি ইনক্রিমেন্ট',
);

// Disciplinary actions ------------------------------------------------------

const _disciplinary = ResourceSpec(
  id: 'disciplinary-actions',
  title: 'Disciplinary Actions',
  path: 'disciplinary-actions',
  icon: Icons.gavel_outlined,
  permission: 'employees.edit',
  listProp: 'disciplinaryActions',
  titlePath: personTitle,
  subtitlePaths: ['action_type', 'employee.branch.name'],
  facts: [
    ValueSpec('action_date', 'Date', format: ValueFormat.date),
    ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
    ValueSpec('employee.designation.name', 'Designation'),
    ValueSpec('details', 'Description'),
    ValueSpec('creator.name', 'Recorded By'),
  ],
  filters: [
    FieldSpec('action_type', 'Action Type', kind: FieldKind.select, optionsFrom: 'actionTypes', optionValue: 'value'),
    FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches'),
    FieldSpec('date_from', 'Start Date', kind: FieldKind.date),
    FieldSpec('date_to', 'End Date', kind: FieldKind.date),
  ],
  create: ActionSpec(id: 'create', label: 'New Action', path: 'disciplinary-actions', permission: 'employees.edit', formPath: 'disciplinary-actions/create', fields: [
    _employeeField,
    FieldSpec('action_type', 'Action Type', kind: FieldKind.select, required: true, optionsFrom: 'actionTypes', optionValue: 'value', initial: 'Warning'),
    FieldSpec('action_date', 'Date', kind: FieldKind.date, required: true, initial: 'today'),
    FieldSpec('details', 'Description', kind: FieldKind.multiline),
  ]),
  actions: [
    ActionSpec(id: 'delete', label: 'Delete', path: 'disciplinary-actions/{id}', method: 'DELETE', icon: deleteIcon, permission: 'employees.edit', destructive: true, closes: true, confirm: 'The record will be deleted.'),
  ],
  keywords: 'disciplinary warning show cause fine শৃঙ্খলা সতর্কীকরণ কারণ দর্শানো জরিমানা',
);

const changeResources = [_transfers, _promotions, _demotions, _redesignations, _confirmations, _increments, _disciplinary, _separations];
