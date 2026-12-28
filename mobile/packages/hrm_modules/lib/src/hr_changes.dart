import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'hr_shared.dart';

// Transfers -----------------------------------------------------------------

String _currentBranch(Record o) => 'কর্মীর বর্তমান শাখা';

const _transferTarget = [
  FieldSpec('to_branch_id', 'নতুন শাখা', kind: FieldKind.select, required: true, optionsFrom: 'branches', initialFrom: 'transfer.to_branch_id'),
  FieldSpec('to_department_id', 'নতুন বিভাগ', kind: FieldKind.select, optionsFrom: 'departments', initialFrom: 'transfer.to_department_id', help: 'না বদলালে খালি রাখুন।'),
  FieldSpec('to_designation_id', 'নতুন পদবি', kind: FieldKind.select, optionsFrom: 'designations', initialFrom: 'transfer.to_designation_id', help: 'না বদলালে খালি রাখুন।'),
  FieldSpec('effective_date', 'কার্যকর তারিখ', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'transfer.effective_date'),
  FieldSpec('transfer_order_no', 'আদেশ নম্বর', initialFrom: 'transfer.transfer_order_no|suggestedOrderNo'),
  FieldSpec('reason', 'কারণ', kind: FieldKind.multiline, required: true, initialFrom: 'transfer.reason'),
];

const _transfers = ResourceSpec(
  id: 'transfers',
  title: 'বদলি',
  path: 'transfers',
  icon: Icons.swap_horiz,
  permission: 'transfers.view',
  listProp: 'transfers',
  titlePath: personTitle,
  subtitlePaths: ['from_branch.name', 'to_branch.name'],
  statusPath: 'status',
  facts: [ValueSpec('effective_date', 'কার্যকর', format: ValueFormat.date), ValueSpec('transfer_order_no', 'আদেশ')],
  filters: [
    ...requestFilters,
    FieldSpec('department_id', 'বিভাগ', kind: FieldKind.select, optionsFrom: 'departments'),
    FieldSpec('from_branch_id', 'আগের শাখা', kind: FieldKind.select, optionsFrom: 'branches'),
    FieldSpec('to_branch_id', 'নতুন শাখা', kind: FieldKind.select, optionsFrom: 'branches'),
  ],
  detailPath: 'transfers/{id}',
  detailProp: 'transfer',
  sections: [
    SectionSpec('বদলির তথ্য', values: [
      ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
      ValueSpec('from_branch.name', 'আগের শাখা'),
      ValueSpec('to_branch.name', 'নতুন শাখা'),
      ValueSpec('from_department.name', 'আগের বিভাগ'),
      ValueSpec('to_department.name', 'নতুন বিভাগ'),
      ValueSpec('from_designation.name', 'আগের পদবি'),
      ValueSpec('to_designation.name', 'নতুন পদবি'),
      ValueSpec('effective_date', 'কার্যকর তারিখ', format: ValueFormat.date),
      ValueSpec('transfer_order_no', 'আদেশ নম্বর'),
      ValueSpec('reason', 'কারণ'),
      ValueSpec('approver.name', 'অনুমোদনকারী'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'নতুন বদলি', path: 'transfers', permission: 'transfers.create', formPath: 'transfers/create', fields: [
    FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'employees'),
    // The only choice is the branch of the chosen employee, so a wrong origin cannot be sent.
    FieldSpec('from_branch_id', 'আগের শাখা', kind: FieldKind.select, required: true, optionsFrom: 'employees', optionValue: 'current_branch_id', optionLabel: _currentBranch, dependsOn: 'employee_id', optionParent: 'id'),
    ..._transferTarget,
  ]),
  pageActions: [
    ActionSpec(id: 'bulk', label: 'একসঙ্গে অনেক বদলি', path: 'transfers/bulk', icon: Icons.group_add_outlined, permission: 'transfers.create', formPath: 'transfers/bulk', fields: [
      FieldSpec('reason', 'কারণ', kind: FieldKind.multiline, required: true),
      FieldSpec('rows', 'কর্মীদের তালিকা', kind: FieldKind.rows, required: true, columns: [
        FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'employees'),
        FieldSpec('to_branch_id', 'নতুন শাখা', kind: FieldKind.select, required: true, optionsFrom: 'branches'),
        FieldSpec('effective_date', 'কার্যকর তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
        FieldSpec('transfer_order_no', 'আদেশ নম্বর', help: 'খালি রাখলে নিজে থেকে বসবে।'),
        FieldSpec('to_department_id', 'নতুন বিভাগ', kind: FieldKind.select, optionsFrom: 'departments'),
        FieldSpec('to_designation_id', 'নতুন পদবি', kind: FieldKind.select, optionsFrom: 'designations'),
      ]),
    ]),
  ],
  actions: [
    ActionSpec(id: 'approve', label: 'অনুমোদন করুন', path: 'transfers/{id}/approve', permission: 'transfers.approve', when: canApprovePending, primary: true, confirm: 'বদলিটি অনুমোদন হবে। কার্যকর তারিখ এসে গেলে কর্মীর শাখা এখনই বদলে যাবে।'),
    ActionSpec(id: 'reject', label: 'বাতিল করুন', path: 'transfers/{id}/reject', icon: Icons.cancel_outlined, permission: 'transfers.approve', when: canApprovePending, destructive: true, primary: true, fields: [
      FieldSpec('reason', 'বাতিলের কারণ', kind: FieldKind.multiline, required: true),
    ]),
    ActionSpec(id: 'complete', label: 'এখনই কার্যকর করুন', path: 'transfers/{id}/complete', icon: Icons.task_alt, permission: 'transfers.edit', when: isApproved, primary: true, confirm: 'কর্মীর শাখা, বিভাগ ও পদবি এখনই বদলে যাবে।'),
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'transfers/{id}', method: 'PUT', icon: editIcon, permission: 'transfers.edit', when: _editableOpen, formPath: 'transfers/{id}/edit', fields: [
      FieldSpec('employee_id', 'কর্মী', kind: FieldKind.hidden, initialFrom: 'transfer.employee_id'),
      FieldSpec('from_branch_id', 'আগের শাখা', kind: FieldKind.hidden, initialFrom: 'transfer.from_branch_id'),
      ..._transferTarget,
    ]),
    ActionSpec(id: 'cancel', label: 'প্রত্যাহার করুন', path: 'transfers/{id}/cancel', icon: Icons.undo, permission: 'transfers.edit', when: _editableOpen, destructive: true, confirm: 'বদলিটি আর কার্যকর হবে না।'),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'transfers/{id}', method: 'DELETE', icon: deleteIcon, permission: 'transfers.edit', when: canEditFlag, destructive: true, closes: true, confirm: 'বদলিটি মুছে যাবে। আগে কার্যকর হয়ে থাকলে কর্মী আগের শাখায় ফিরে যাবেন।'),
  ],
  keywords: 'transfer posting branch change বদলি পদায়ন',
);

bool _editableOpen(Record r) => canEditFlag(r) && isOpen(r);

// Salary target shared by promotion, demotion and confirmation ---------------

const _designationField = FieldSpec('to_designation_id', 'নতুন পদবি', kind: FieldKind.select, required: true, optionsFrom: 'designations', initialFrom: 'promotion.to_designation_id|demotion.to_designation_id|confirmation.to_designation_id');

const _basicField = FieldSpec('to_basic_salary', 'নতুন মূল বেতন', kind: FieldKind.money, min: 0, initialFrom: 'promotion.to_basic_salary|demotion.to_basic_salary|confirmation.to_basic_salary', help: 'খালি রাখলে ধাপের মূল বেতন বসবে। ধাপ বদলালে এই ঘরও মিলিয়ে নিন।');

const _salaryFields = [
  FieldSpec('to_payscale_id', 'বেতন কাঠামো', kind: FieldKind.select, optionsFrom: 'payscales', initialFrom: 'toPayscaleId|activePayscaleId'),
  FieldSpec('to_salary_grade_id', 'নতুন গ্রেড', kind: FieldKind.select, optionsFrom: 'payrollGrades', optionLabel: gradeLabel, dependsOn: 'to_payscale_id', optionParent: 'payscale_id', initialFrom: 'promotion.to_salary_grade_id|demotion.to_salary_grade_id'),
  FieldSpec('to_salary_step_id', 'নতুন ধাপ', kind: FieldKind.select, optionsFrom: 'payrollSteps', optionLabel: stepLabel, dependsOn: 'to_salary_grade_id', optionParent: 'salary_grade_id', initialFrom: 'promotion.to_salary_step_id|demotion.to_salary_step_id', help: 'বেতন না বদলালে গ্রেড ও ধাপ খালি রাখুন।'),
  _basicField,
];

/// The server refuses a confirmation without a full salary assignment.
const _requiredSalaryFields = [
  FieldSpec('to_payscale_id', 'বেতন কাঠামো', kind: FieldKind.select, required: true, optionsFrom: 'payscales', initialFrom: 'toPayscaleId|activePayscaleId'),
  FieldSpec('to_salary_grade_id', 'গ্রেড', kind: FieldKind.select, required: true, optionsFrom: 'payrollGrades', optionLabel: gradeLabel, dependsOn: 'to_payscale_id', optionParent: 'payscale_id', initialFrom: 'confirmation.to_salary_grade_id'),
  FieldSpec('to_salary_step_id', 'ধাপ', kind: FieldKind.select, required: true, optionsFrom: 'payrollSteps', optionLabel: stepLabel, dependsOn: 'to_salary_grade_id', optionParent: 'salary_grade_id', initialFrom: 'confirmation.to_salary_step_id'),
  _basicField,
];

const _employeeField = FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'employees');

const _salaryValues = [
  ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
  ValueSpec('employee.department.name', 'বিভাগ'),
  ValueSpec('from_designation.name', 'আগের পদবি'),
  ValueSpec('to_designation.name', 'নতুন পদবি'),
  ValueSpec('from_salary_grade.name', 'আগের গ্রেড'),
  ValueSpec('to_salary_grade.name', 'নতুন গ্রেড'),
  ValueSpec('from_salary_step.step_number', 'আগের ধাপ'),
  ValueSpec('to_salary_step.step_number', 'নতুন ধাপ'),
  ValueSpec('from_basic_salary', 'আগের মূল বেতন', format: ValueFormat.money),
  ValueSpec('to_basic_salary', 'নতুন মূল বেতন', format: ValueFormat.money),
];

const _promotionFields = [
  _designationField,
  ..._salaryFields,
  FieldSpec('effective_date', 'কার্যকর তারিখ', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'promotion.effective_date'),
  FieldSpec('promotion_order_no', 'আদেশ নম্বর', initialFrom: 'promotion.promotion_order_no|suggestedOrderNo'),
  FieldSpec('reason', 'কারণ', kind: FieldKind.multiline, initialFrom: 'promotion.reason'),
];

bool _canRollback(Record r) => r['canRollback'] == true && r['status'] == 'completed';

const _promotions = ResourceSpec(
  id: 'promotions',
  title: 'পদোন্নতি',
  path: 'promotions',
  icon: Icons.trending_up,
  permission: 'promotions.view',
  listProp: 'promotions',
  titlePath: personTitle,
  subtitlePaths: ['from_designation.name', 'to_designation.name'],
  statusPath: 'status',
  facts: [ValueSpec('effective_date', 'কার্যকর', format: ValueFormat.date), ValueSpec('promotion_order_no', 'আদেশ')],
  filters: requestFilters,
  detailPath: 'promotions/{id}',
  detailProp: 'promotion',
  sections: [
    SectionSpec('পদোন্নতির তথ্য', values: [
      ..._salaryValues,
      ValueSpec('effective_date', 'কার্যকর তারিখ', format: ValueFormat.date),
      ValueSpec('promotion_order_no', 'আদেশ নম্বর'),
      ValueSpec('reason', 'কারণ'),
      ValueSpec('approver.name', 'অনুমোদনকারী'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'নতুন পদোন্নতি', path: 'promotions', permission: 'promotions.create', formPath: 'promotions/create', fields: [_employeeField, ..._promotionFields]),
  actions: [
    ActionSpec(id: 'approve', label: 'অনুমোদন করুন', path: 'promotions/{id}/approve', permission: 'promotions.approve', when: canApprovePending, primary: true, confirm: 'পদোন্নতিটি অনুমোদন হবে। তারিখ এসে গেলে পদবি ও বেতন এখনই বদলে যাবে।'),
    ActionSpec(id: 'reject', label: 'বাতিল করুন', path: 'promotions/{id}/reject', icon: Icons.cancel_outlined, permission: 'promotions.approve', when: canApprovePending, destructive: true, primary: true, fields: [optionalReason]),
    ActionSpec(id: 'complete', label: 'এখনই কার্যকর করুন', path: 'promotions/{id}/complete', icon: Icons.task_alt, permission: 'promotions.edit', when: isApproved, primary: true, confirm: 'কর্মীর পদবি ও বেতন এখনই বদলে যাবে।'),
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'promotions/{id}', method: 'PUT', icon: editIcon, permission: 'promotions.edit', when: canEditFlag, formPath: 'promotions/{id}/edit', fields: _promotionFields),
    ActionSpec(id: 'cancel', label: 'প্রত্যাহার করুন', path: 'promotions/{id}/cancel', icon: Icons.undo, permission: 'promotions.edit', when: isOpen, destructive: true, confirm: 'পদোন্নতিটি আর কার্যকর হবে না।'),
    ActionSpec(id: 'rollback', label: 'আগের অবস্থায় ফেরান', path: 'promotions/{id}/rollback', icon: Icons.settings_backup_restore, permission: 'promotions.edit', when: _canRollback, destructive: true, confirm: 'কর্মী আগের পদবি ও বেতনে ফিরে যাবেন।'),
  ],
  keywords: 'promotion পদোন্নতি প্রমোশন',
);

// Demotions -----------------------------------------------------------------

const _demotionFields = [
  _designationField,
  ..._salaryFields,
  FieldSpec('effective_date', 'কার্যকর তারিখ', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'demotion.effective_date'),
  FieldSpec('demotion_order_no', 'আদেশ নম্বর', initialFrom: 'demotion.demotion_order_no|suggestedOrderNo'),
  FieldSpec('reason', 'কারণ', kind: FieldKind.multiline, initialFrom: 'demotion.reason'),
];

const _demotions = ResourceSpec(
  id: 'demotions',
  title: 'পদাবনতি',
  path: 'demotions',
  icon: Icons.trending_down,
  permission: 'demotions.view',
  listProp: 'demotions',
  titlePath: personTitle,
  subtitlePaths: ['from_designation.name', 'to_designation.name'],
  statusPath: 'status',
  facts: [ValueSpec('effective_date', 'কার্যকর', format: ValueFormat.date), ValueSpec('demotion_order_no', 'আদেশ')],
  filters: requestFilters,
  detailPath: 'demotions/{id}',
  detailProp: 'demotion',
  sections: [
    SectionSpec('পদাবনতির তথ্য', values: [
      ..._salaryValues,
      ValueSpec('effective_date', 'কার্যকর তারিখ', format: ValueFormat.date),
      ValueSpec('demotion_order_no', 'আদেশ নম্বর'),
      ValueSpec('reason', 'কারণ'),
      ValueSpec('approver.name', 'অনুমোদনকারী'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'নতুন পদাবনতি', path: 'demotions', permission: 'demotions.create', formPath: 'demotions/create', fields: [_employeeField, ..._demotionFields]),
  actions: [
    ActionSpec(id: 'approve', label: 'অনুমোদন করুন', path: 'demotions/{id}/approve', permission: 'demotions.approve', when: canApprovePending, primary: true, confirm: 'পদাবনতিটি অনুমোদন হবে। তারিখ এসে গেলে পদবি ও বেতন এখনই বদলে যাবে।'),
    ActionSpec(id: 'reject', label: 'বাতিল করুন', path: 'demotions/{id}/reject', icon: Icons.cancel_outlined, permission: 'demotions.approve', when: canApprovePending, destructive: true, primary: true, fields: [optionalReason]),
    ActionSpec(id: 'complete', label: 'এখনই কার্যকর করুন', path: 'demotions/{id}/complete', icon: Icons.task_alt, permission: 'demotions.edit', when: isApproved, primary: true, confirm: 'কর্মীর পদবি ও বেতন এখনই বদলে যাবে।'),
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'demotions/{id}', method: 'PUT', icon: editIcon, permission: 'demotions.edit', when: canEditFlag, formPath: 'demotions/{id}/edit', fields: _demotionFields),
    ActionSpec(id: 'cancel', label: 'প্রত্যাহার করুন', path: 'demotions/{id}/cancel', icon: Icons.undo, permission: 'demotions.edit', when: isOpen, destructive: true, confirm: 'পদাবনতিটি আর কার্যকর হবে না।'),
  ],
  keywords: 'demotion পদাবনতি ডিমোশন',
);

// Redesignations ------------------------------------------------------------

const _redesignationFields = [
  FieldSpec('to_department_id', 'নতুন বিভাগ', kind: FieldKind.select, required: true, optionsFrom: 'departments', initialFrom: 'redesignation.to_department_id'),
  FieldSpec('to_designation_id', 'নতুন পদবি', kind: FieldKind.select, required: true, optionsFrom: 'designations', initialFrom: 'redesignation.to_designation_id'),
  FieldSpec('effective_date', 'কার্যকর তারিখ', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'redesignation.effective_date'),
  FieldSpec('order_no', 'আদেশ নম্বর', initialFrom: 'redesignation.order_no|suggestedOrderNo'),
  FieldSpec('reason', 'কারণ', kind: FieldKind.multiline, initialFrom: 'redesignation.reason'),
];

const _redesignations = ResourceSpec(
  id: 'redesignations',
  title: 'বিভাগ ও পদবি পরিবর্তন',
  path: 'redesignations',
  icon: Icons.manage_accounts_outlined,
  permission: 'redesignations.view',
  listProp: 'redesignations',
  titlePath: personTitle,
  subtitlePaths: ['from_designation.name', 'to_designation.name'],
  facts: [ValueSpec('effective_date', 'কার্যকর', format: ValueFormat.date), ValueSpec('order_no', 'আদেশ')],
  filters: [
    FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, optionsFrom: 'employees'),
    FieldSpec('from_date', 'শুরুর তারিখ', kind: FieldKind.date),
    FieldSpec('to_date', 'শেষ তারিখ', kind: FieldKind.date),
  ],
  detailPath: 'redesignations/{id}',
  detailProp: 'redesignation',
  sections: [
    SectionSpec('পরিবর্তনের তথ্য', values: [
      ValueSpec('from_department.name', 'আগের বিভাগ'),
      ValueSpec('to_department.name', 'নতুন বিভাগ'),
      ValueSpec('from_designation.name', 'আগের পদবি'),
      ValueSpec('to_designation.name', 'নতুন পদবি'),
      ValueSpec('effective_date', 'কার্যকর তারিখ', format: ValueFormat.date),
      ValueSpec('order_no', 'আদেশ নম্বর'),
      ValueSpec('reason', 'কারণ'),
      ValueSpec('creator.name', 'তৈরি করেছেন'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'নতুন পরিবর্তন', path: 'redesignations', permission: 'redesignations.create', formPath: 'redesignations/create', confirm: 'জমা দিলেই কর্মীর বিভাগ ও পদবি বদলে যাবে।', fields: [_employeeField, ..._redesignationFields]),
  actions: [
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'redesignations/{id}', method: 'PUT', icon: editIcon, permission: 'redesignations.edit', when: canEditFlag, formPath: 'redesignations/{id}/edit', fields: _redesignationFields),
  ],
  keywords: 'redesignation department designation change পদবি বিভাগ পরিবর্তন',
);

// Confirmations -------------------------------------------------------------

const _confirmationFields = [
  _designationField,
  ..._requiredSalaryFields,
  FieldSpec('confirmation_date', 'স্থায়ীকরণের তারিখ', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'confirmation.confirmation_date'),
  FieldSpec('confirmation_order_no', 'আদেশ নম্বর', initialFrom: 'confirmation.confirmation_order_no|suggestedOrderNo'),
  FieldSpec('reason', 'কারণ বা মন্তব্য', kind: FieldKind.multiline, initialFrom: 'confirmation.reason'),
];

const _confirmations = ResourceSpec(
  id: 'confirmations',
  title: 'চাকরি স্থায়ীকরণ',
  path: 'confirmations',
  icon: Icons.verified_user_outlined,
  permission: 'confirmations.view',
  listProp: 'confirmations',
  titlePath: personTitle,
  subtitlePaths: ['to_designation.name'],
  statusPath: 'status',
  facts: [ValueSpec('confirmation_date', 'স্থায়ীকরণ', format: ValueFormat.date), ValueSpec('confirmation_order_no', 'আদেশ')],
  filters: requestFilters,
  detailPath: 'confirmations/{id}',
  detailProp: 'confirmation',
  sections: [
    SectionSpec('স্থায়ীকরণের তথ্য', values: [
      ..._salaryValues,
      ValueSpec('from_employee_type.name', 'আগের ধরন'),
      ValueSpec('to_employee_type.name', 'নতুন ধরন'),
      ValueSpec('confirmation_date', 'স্থায়ীকরণের তারিখ', format: ValueFormat.date),
      ValueSpec('confirmation_order_no', 'আদেশ নম্বর'),
      ValueSpec('reason', 'কারণ বা মন্তব্য'),
      ValueSpec('approver.name', 'অনুমোদনকারী'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'নতুন স্থায়ীকরণ', path: 'confirmations', permission: 'confirmations.create', formPath: 'confirmations/create', fields: [
    FieldSpec('employee_id', 'শিক্ষানবিশ কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'employees'),
    ..._confirmationFields,
  ]),
  actions: [
    ActionSpec(id: 'approve', label: 'অনুমোদন করুন', path: 'confirmations/{id}/approve', permission: 'confirmations.approve', when: isPending, primary: true, confirm: 'স্থায়ীকরণটি অনুমোদন হবে।'),
    ActionSpec(id: 'reject', label: 'বাতিল করুন', path: 'confirmations/{id}/reject', icon: Icons.cancel_outlined, permission: 'confirmations.approve', when: isPending, destructive: true, primary: true, fields: [optionalReason]),
    ActionSpec(id: 'complete', label: 'এখনই কার্যকর করুন', path: 'confirmations/{id}/complete', icon: Icons.task_alt, permission: 'confirmations.edit', when: isApproved, primary: true, confirm: 'কর্মী এখনই স্থায়ী হবেন এবং নতুন বেতন বসবে।'),
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'confirmations/{id}', method: 'PUT', icon: editIcon, permission: 'confirmations.edit', when: canEditFlag, formPath: 'confirmations/{id}/edit', fields: _confirmationFields),
    ActionSpec(id: 'cancel', label: 'প্রত্যাহার করুন', path: 'confirmations/{id}/cancel', icon: Icons.undo, permission: 'confirmations.edit', when: isOpen, destructive: true, confirm: 'স্থায়ীকরণটি আর কার্যকর হবে না।'),
  ],
  keywords: 'confirmation permanent probation স্থায়ীকরণ শিক্ষানবিশ',
);

// Separations ---------------------------------------------------------------

const separationTypes = [
  Option('Resigned', 'পদত্যাগ (Resigned)'),
  Option('Retirement', 'অবসর (Retirement)'),
  Option('Termination', 'চাকরির অবসান (Termination)'),
  Option('Dismissal', 'বরখাস্ত (Dismissal)'),
  Option('Released', 'অব্যাহতি (Released)'),
  Option('End of Contract', 'চুক্তি শেষ (End of Contract)'),
  Option('Project Closing', 'প্রকল্প শেষ (Project Closing)'),
  Option('Medical Grounds/Unfit for work', 'শারীরিক অক্ষমতা (Medical Grounds)'),
  Option('Not Joined', 'যোগদান করেননি (Not Joined)'),
  Option('Honorary', 'সম্মানসূচক (Honorary)'),
  Option('Death', 'মৃত্যু (Death)'),
];

const separationCauses = [
  Option('Personal Problem', 'ব্যক্তিগত সমস্যা'),
  Option('Family Problem', 'পারিবারিক সমস্যা'),
  Option('Better Opportunity', 'ভালো সুযোগ'),
  Option('Performance Issue', 'কাজের মান'),
  Option('Unauthorized Leave', 'অননুমোদিত অনুপস্থিতি'),
  Option('Corruption', 'দুর্নীতি'),
  Option('Corruption & Unauthorized Leave', 'দুর্নীতি ও অননুমোদিত অনুপস্থিতি'),
  Option('Indiscipline/Anti-Organizational Activities', 'শৃঙ্খলাভঙ্গ বা সংস্থাবিরোধী কাজ'),
  Option('Anti-Social Activities', 'সমাজবিরোধী কাজ'),
  Option('Fake Documents/Certificates', 'জাল কাগজ বা সনদ'),
  Option('Not joined after posting', 'পদায়নের পর যোগ দেননি'),
  Option('End of Contract', 'চুক্তি শেষ'),
  Option('Project Closing', 'প্রকল্প শেষ'),
  Option('Retirement', 'অবসর'),
  Option('Death', 'মৃত্যু'),
];

const _separationFields = [
  FieldSpec('separation_date', 'চাকরি ছাড়ার তারিখ', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'separation.separation_date'),
  FieldSpec('type_of_separation', 'ধরন', kind: FieldKind.select, required: true, options: separationTypes, initialFrom: 'separation.type_of_separation'),
  FieldSpec('cause_of_separation', 'কারণ', kind: FieldKind.select, options: separationCauses, initialFrom: 'separation.cause_of_separation'),
  FieldSpec('final_payment_date', 'চূড়ান্ত পাওনা পরিশোধের তারিখ', kind: FieldKind.date, initialFrom: 'separation.final_payment_date', help: 'চাকরি ছাড়ার তারিখের আগে হবে না।'),
  FieldSpec('reason', 'বাড়তি মন্তব্য', kind: FieldKind.multiline, initialFrom: 'separation.reason'),
];

bool _separationEditable(Record r) => canEditFlag(r) && r['status'] != 'rejected' && r['status'] != 'cancelled';

const _separations = ResourceSpec(
  id: 'separations',
  title: 'চাকরি অবসান',
  path: 'separations',
  icon: Icons.logout,
  permission: 'separations.view',
  listProp: 'separations',
  titlePath: personTitle,
  subtitlePaths: ['type_of_separation', 'employee.designation.name'],
  statusPath: 'status',
  facts: [ValueSpec('separation_date', 'তারিখ', format: ValueFormat.date)],
  filters: requestFilters,
  detailPath: 'separations/{id}',
  detailProp: 'separation',
  sections: [
    SectionSpec('অবসানের তথ্য', values: [
      ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
      ValueSpec('employee.department.name', 'বিভাগ'),
      ValueSpec('employee.designation.name', 'পদবি'),
      ValueSpec('separation_date', 'চাকরি ছাড়ার তারিখ', format: ValueFormat.date),
      ValueSpec('type_of_separation', 'ধরন'),
      ValueSpec('cause_of_separation', 'কারণ'),
      ValueSpec('final_payment_date', 'চূড়ান্ত পাওনার তারিখ', format: ValueFormat.date),
      ValueSpec('final_payment.status', 'চূড়ান্ত পাওনা', format: ValueFormat.status),
      ValueSpec('reason', 'বাড়তি মন্তব্য'),
      ValueSpec('approver.name', 'অনুমোদনকারী'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'নতুন অবসান', path: 'separations', permission: 'separations.create', formPath: 'separations/create', confirm: 'তারিখ এসে গেলে জমা দিলেই কর্মী নিষ্ক্রিয় হয়ে যাবেন।', fields: [_employeeField, ..._separationFields]),
  actions: [
    ActionSpec(id: 'approve', label: 'অনুমোদন করুন', path: 'separations/{id}/approve', permission: 'separations.approve', when: isPending, primary: true, confirm: 'অবসানটি অনুমোদন হবে।'),
    ActionSpec(id: 'reject', label: 'বাতিল করুন', path: 'separations/{id}/reject', icon: Icons.cancel_outlined, permission: 'separations.approve', when: isPending, destructive: true, primary: true, fields: [optionalReason]),
    ActionSpec(id: 'complete', label: 'এখনই কার্যকর করুন', path: 'separations/{id}/complete', icon: Icons.task_alt, permission: 'separations.edit', when: isApproved, primary: true, confirm: 'কর্মী এখনই নিষ্ক্রিয় হয়ে যাবেন।'),
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'separations/{id}', method: 'PUT', icon: editIcon, permission: 'separations.edit', when: _separationEditable, formPath: 'separations/{id}/edit', fields: _separationFields),
    ActionSpec(id: 'cancel', label: 'প্রত্যাহার করুন', path: 'separations/{id}/cancel', icon: Icons.undo, permission: 'separations.edit', when: isOpen, destructive: true, confirm: 'অবসানটি আর কার্যকর হবে না।'),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'separations/{id}', method: 'DELETE', icon: deleteIcon, permission: 'separations.view', when: canDeleteFlag, destructive: true, closes: true, confirm: 'অবসানটি মুছে যাবে। কার্যকর হয়ে থাকলে কর্মী আবার সক্রিয় হবেন।'),
  ],
  keywords: 'separation termination retirement dropout অবসান অব্যাহতি অবসর',
);

// Salary increments ---------------------------------------------------------

/// The web form first searches for a date. The app has no date yet, so it asks for a far one to
/// receive every candidate; the server checks each person again for the real date on save.
const _incrementPeople = 'salary-increments/create?searched=1&increment_date=2099-12-31&effective_date=2099-12-31';

String _incrementPerson(Record o) => '${o['name']} · ${o['employee_code']} · ধাপ ${bn(o['current_step'] ?? '—')}';
String _heldPerson(Record o) => '${o['name']} · ${o['employee_code']}';
bool _canRollbackOrder(Record r) => r['canRollback'] == true && const {'scheduled', 'pending', 'approved', 'applied'}.contains(r['status']);

const _increments = ResourceSpec(
  id: 'salary-increments',
  title: 'বেতন বৃদ্ধি',
  path: 'salary-increments',
  icon: Icons.payments_outlined,
  permission: 'salary-increments.view',
  listProp: 'orders',
  titlePath: 'order_no',
  subtitlePaths: ['branch.name', 'notes'],
  statusPath: 'status',
  amountPath: 'increment_total',
  facts: [ValueSpec('effective_date', 'কার্যকর', format: ValueFormat.date), ValueSpec('grant_count', 'বৃদ্ধি (জন)'), ValueSpec('stop_count', 'স্থগিত (জন)')],
  filters: [
    FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: [Option('scheduled', 'নির্ধারিত'), Option('applied', 'কার্যকর হয়েছে'), Option('rolled_back', 'ফেরানো হয়েছে'), Option('cancelled', 'প্রত্যাহার')]),
  ],
  detailPath: 'salary-increments/{id}',
  detailProp: 'order',
  sections: [
    SectionSpec('আদেশের তথ্য', values: [
      ValueSpec('increment_date', 'আদেশের তারিখ', format: ValueFormat.date),
      ValueSpec('effective_date', 'কার্যকর তারিখ', format: ValueFormat.date),
      ValueSpec('arrear_months', 'বকেয়া মাস'),
      ValueSpec('arrear_total', 'মোট বকেয়া', format: ValueFormat.money),
      ValueSpec('grant_count', 'বৃদ্ধি (জন)'),
      ValueSpec('stop_count', 'স্থগিত (জন)'),
      ValueSpec('notes', 'মন্তব্য'),
      ValueSpec('created_by', 'তৈরি করেছেন'),
      ValueSpec('applied_at', 'কার্যকর হয়েছে', format: ValueFormat.date),
      ValueSpec('rolled_back_by', 'ফিরিয়েছেন'),
    ]),
    SectionSpec('কর্মী', listPath: 'lines', itemTitle: 'name', itemValues: [
      ValueSpec('employee_code', 'কর্মী নম্বর'),
      ValueSpec('branch', 'শাখা'),
      ValueSpec('grade', 'গ্রেড'),
      ValueSpec('from_step', 'আগের ধাপ'),
      ValueSpec('to_step', 'নতুন ধাপ'),
      ValueSpec('from_basic', 'আগের মূল বেতন', format: ValueFormat.money),
      ValueSpec('to_basic', 'নতুন মূল বেতন', format: ValueFormat.money),
      ValueSpec('increment_amount', 'বৃদ্ধি', format: ValueFormat.money),
      ValueSpec('arrear_amount', 'বকেয়া', format: ValueFormat.money),
      ValueSpec('status', 'অবস্থা', format: ValueFormat.status),
      ValueSpec('skip_reason', 'বাদ পড়ার কারণ'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'নতুন বেতন বৃদ্ধি', path: 'salary-increments', permission: 'salary-increments.create', formPath: _incrementPeople, confirm: 'কার্যকর তারিখ এসে গেলে জমা দিলেই বেতন বদলে যাবে।', fields: [
    FieldSpec('order_no', 'আদেশ নম্বর', required: true, initialFrom: 'filters.order_no'),
    FieldSpec('increment_date', 'আদেশের তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
    FieldSpec('effective_date', 'কার্যকর তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
    FieldSpec('arrear_months', 'বকেয়া মাস', kind: FieldKind.number, required: true, min: 0, max: 24, initial: 0),
    FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches', help: 'আদেশটি নির্দিষ্ট শাখার হলে বাছুন।'),
    FieldSpec('program_id', 'কর্মসূচি', kind: FieldKind.select, optionsFrom: 'programs'),
    FieldSpec('project_id', 'প্রকল্প', kind: FieldKind.select, optionsFrom: 'projects'),
    FieldSpec('employee_type_id', 'কর্মীর ধরন', kind: FieldKind.select, optionsFrom: 'employeeTypes'),
    FieldSpec('notes', 'মন্তব্য', kind: FieldKind.multiline),
    FieldSpec('lines', 'কর্মীদের তালিকা', kind: FieldKind.rows, required: true, columns: [
      FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'eligible', optionValue: 'employee_id', optionLabel: _incrementPerson),
      FieldSpec('action', 'সিদ্ধান্ত', kind: FieldKind.select, required: true, initial: 'grant', options: [Option('grant', 'বৃদ্ধি দিন'), Option('stop', 'স্থগিত রাখুন')]),
      FieldSpec('steps', 'কয় ধাপ', kind: FieldKind.number, required: true, min: 0, max: 30, initial: 1),
    ]),
  ]),
  pageActions: [
    ActionSpec(id: 'release', label: 'স্থগিত বৃদ্ধি আবার চালু করুন', path: 'salary-increments/employees/{employee}/release-stop', icon: Icons.lock_open_outlined, permission: 'salary-increments.edit', formPath: _incrementPeople, fields: [
      // Narrows the list to people the server marks as releasable.
      FieldSpec('can_release', '', kind: FieldKind.hidden, initial: true),
      FieldSpec('employee', 'কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'held', optionValue: 'employee_id', optionLabel: _heldPerson, dependsOn: 'can_release', optionParent: 'can_release'),
    ]),
  ],
  actions: [
    ActionSpec(id: 'rollback', label: 'আদেশ ফিরিয়ে নিন', path: 'salary-increments/{id}/rollback', icon: Icons.settings_backup_restore, permission: 'salary-increments.view', when: _canRollbackOrder, destructive: true, confirm: 'আদেশটি ফিরিয়ে নেওয়া হবে। বেতন বদলে গিয়ে থাকলে আগের বেতন ফিরে আসবে।'),
  ],
  keywords: 'salary increment step বেতন বৃদ্ধি ইনক্রিমেন্ট',
);

// Disciplinary actions ------------------------------------------------------

const _disciplinary = ResourceSpec(
  id: 'disciplinary-actions',
  title: 'শৃঙ্খলামূলক ব্যবস্থা',
  path: 'disciplinary-actions',
  icon: Icons.gavel_outlined,
  permission: 'employees.edit',
  listProp: 'disciplinaryActions',
  titlePath: personTitle,
  subtitlePaths: ['action_type', 'employee.branch.name'],
  facts: [
    ValueSpec('action_date', 'তারিখ', format: ValueFormat.date),
    ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
    ValueSpec('employee.designation.name', 'পদবি'),
    ValueSpec('details', 'বিবরণ'),
    ValueSpec('creator.name', 'লিখেছেন'),
  ],
  filters: [
    FieldSpec('action_type', 'ব্যবস্থার ধরন', kind: FieldKind.select, optionsFrom: 'actionTypes', optionValue: 'value'),
    FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches'),
    FieldSpec('date_from', 'শুরুর তারিখ', kind: FieldKind.date),
    FieldSpec('date_to', 'শেষ তারিখ', kind: FieldKind.date),
  ],
  create: ActionSpec(id: 'create', label: 'নতুন ব্যবস্থা', path: 'disciplinary-actions', permission: 'employees.edit', formPath: 'disciplinary-actions/create', fields: [
    _employeeField,
    FieldSpec('action_type', 'ব্যবস্থার ধরন', kind: FieldKind.select, required: true, optionsFrom: 'actionTypes', optionValue: 'value', initial: 'Warning'),
    FieldSpec('action_date', 'তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
    FieldSpec('details', 'বিবরণ', kind: FieldKind.multiline),
  ]),
  actions: [
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'disciplinary-actions/{id}', method: 'DELETE', icon: deleteIcon, permission: 'employees.edit', destructive: true, closes: true, confirm: 'রেকর্ডটি মুছে ফেলা হবে।'),
  ],
  keywords: 'disciplinary warning show cause fine শৃঙ্খলা সতর্কীকরণ কারণ দর্শানো জরিমানা',
);

const changeResources = [_transfers, _promotions, _demotions, _redesignations, _confirmations, _increments, _disciplinary, _separations];
