import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'time_common.dart';

const _balanceAdmin = 'leave-balances.admin';

bool _canDecide(Record r) => isPending(r) && r['canApprove'] == true;
bool _canCancel(Record r) => isPending(r) && r['canCancel'] == true;

bool _hasFile(Record r, int index) => r['documents'] is List && (r['documents'] as List).length > index;
bool _file1(Record r) => _hasFile(r, 0);
bool _file2(Record r) => _hasFile(r, 1);
bool _file3(Record r) => _hasFile(r, 2);
bool _file4(Record r) => _hasFile(r, 3);
bool _file5(Record r) => _hasFile(r, 4);

const leaveApplicationResource = ResourceSpec(
  id: 'leave-applications',
  title: 'ছুটির আবেদন',
  path: 'leave/applications',
  icon: Icons.event_note_outlined,
  permission: 'leave-applications.view',
  listProp: 'applications',
  titlePath: employeeTitle,
  subtitlePaths: ['leave_type.name', 'employee.branch.name'],
  statusPath: 'status',
  facts: [
    ValueSpec('start_date', 'শুরু', format: ValueFormat.date),
    ValueSpec('end_date', 'শেষ', format: ValueFormat.date),
    ValueSpec('days', 'দিন'),
  ],
  filters: [
    FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: [Option('pending', 'অপেক্ষমাণ'), Option('approved', 'অনুমোদিত'), Option('rejected', 'বাতিল'), Option('cancelled', 'প্রত্যাহার')]),
    fromDateFilter,
    toDateFilter,
    employeeFilter,
    departmentFilter,
  ],
  detailPath: 'leave/applications/{id}',
  detailProp: 'application',
  sections: [
    SectionSpec('ছুটি', values: [
      ValueSpec('leave_type.name', 'ছুটির ধরন'),
      ValueSpec('start_date', 'শুরু', format: ValueFormat.date),
      ValueSpec('end_date', 'শেষ', format: ValueFormat.date),
      ValueSpec('days', 'মোট দিন'),
      ValueSpec('reason', 'কারণ'),
      ValueSpec('applied_at', 'আবেদনের সময়', format: ValueFormat.dateTime),
      ValueSpec('approver_display.name', 'যাঁর কাছে আছে'),
      ValueSpec('approver.name', 'সিদ্ধান্ত দিয়েছেন'),
      ValueSpec('rejection_reason', 'বাতিলের কারণ'),
    ]),
    SectionSpec('কর্মী', values: [
      ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
      ValueSpec('employee.designation.name', 'পদবি'),
      ValueSpec('employee.department.name', 'বিভাগ'),
      ValueSpec('employee.branch.name', 'শাখা'),
    ]),
    SectionSpec('কাগজপত্র', listPath: 'documents', itemTitle: 'name'),
    SectionSpec('সিদ্ধান্ত', listPath: 'approvals', itemTitle: 'approver.name', itemValues: [
      ValueSpec('status', 'অবস্থা', format: ValueFormat.status),
      ValueSpec('comments', 'মন্তব্য'),
      ValueSpec('approved_at', 'সময়', format: ValueFormat.dateTime),
    ]),
  ],
  create: ActionSpec(
    id: 'create',
    label: 'ছুটির আবেদন',
    path: 'leave/applications',
    icon: Icons.add,
    permission: 'leave-applications.create',
    formPath: 'leave/applications/create',
    fields: [
      FieldSpec('leave_type_id', 'ছুটির ধরন', kind: FieldKind.select, required: true, optionsFrom: 'leaveTypes'),
      FieldSpec('start_date', 'শুরুর তারিখ', kind: FieldKind.date, required: true),
      FieldSpec('end_date', 'শেষ তারিখ', kind: FieldKind.date, required: true, help: 'শুরু ও শেষ দুই দিনই ধরা হবে।'),
      FieldSpec('reason', 'কারণ', kind: FieldKind.multiline, required: true),
      FieldSpec('documents', 'কাগজপত্র', kind: FieldKind.files, help: 'মেডিকেল ছুটিতে কাগজ লাগবেই। ছবি, PDF বা Word, প্রতিটি ২ MB পর্যন্ত।'),
    ],
  ),
  actions: [
    ActionSpec(id: 'approve', label: 'অনুমোদন', path: 'leave/applications/{id}/approve', permission: 'leave-applications.approve', primary: true, when: _canDecide, fields: [FieldSpec('comments', 'মন্তব্য', kind: FieldKind.multiline)]),
    ActionSpec(
      id: 'reject',
      label: 'বাতিল',
      path: 'leave/applications/{id}/reject',
      icon: Icons.close,
      permission: 'leave-applications.approve',
      when: _canDecide,
      destructive: true,
      fields: [FieldSpec('rejection_reason', 'বাতিলের কারণ', kind: FieldKind.multiline, required: true)],
    ),
    ActionSpec(id: 'cancel', label: 'আবেদন প্রত্যাহার', path: 'leave/applications/{id}/cancel', icon: Icons.undo, permission: 'leave-applications.cancel', when: _canCancel, confirm: 'ছুটির আবেদনটি প্রত্যাহার হবে।', destructive: true),
    ActionSpec(id: 'document-1', label: '১ নম্বর কাগজ দেখুন', path: 'leave/applications/{id}/document/0', method: 'GET', icon: Icons.attach_file, permission: 'leave-applications.view', when: _file1, download: true),
    ActionSpec(id: 'document-2', label: '২ নম্বর কাগজ দেখুন', path: 'leave/applications/{id}/document/1', method: 'GET', icon: Icons.attach_file, permission: 'leave-applications.view', when: _file2, download: true),
    ActionSpec(id: 'document-3', label: '৩ নম্বর কাগজ দেখুন', path: 'leave/applications/{id}/document/2', method: 'GET', icon: Icons.attach_file, permission: 'leave-applications.view', when: _file3, download: true),
    ActionSpec(id: 'document-4', label: '৪ নম্বর কাগজ দেখুন', path: 'leave/applications/{id}/document/3', method: 'GET', icon: Icons.attach_file, permission: 'leave-applications.view', when: _file4, download: true),
    ActionSpec(id: 'document-5', label: '৫ নম্বর কাগজ দেখুন', path: 'leave/applications/{id}/document/4', method: 'GET', icon: Icons.attach_file, permission: 'leave-applications.view', when: _file5, download: true),
  ],
  keywords: 'leave application apply approve casual medical ছুটি আবেদন অনুমোদন নৈমিত্তিক অসুস্থতা',
);

String _typeWithDays(Record row) => '${row['name']} · ${bn(row['days_allowed'])} দিন';
String _balanceOption(Record row) => '${readPath(row, 'leave_type.name')} · বরাদ্দ ${bn(row['allocated_days'])} · ব্যবহৃত ${bn(row['used_days'])}';

bool _notBranchAccount(Record props) => props['branchLocked'] != true;
bool _hasBalance(Record row) => row['leave_balances'] is List && (row['leave_balances'] as List).isNotEmpty;

const _allocated = FieldSpec('allocated_days', 'বরাদ্দ দিন', kind: FieldKind.number, required: true, min: 0);
const _year = FieldSpec('year', 'বছর', kind: FieldKind.select, required: true, optionsFrom: 'years', initialFrom: 'currentYear');
const _balanceSubtitles = ['designation.name', 'current_branch.name'];
const _balanceFacts = [ValueSpec('pin', 'PIN', format: ValueFormat.text), ValueSpec('department.name', 'বিভাগ')];
const _balanceFilters = [FieldSpec('year', 'বছর', kind: FieldKind.select, optionsFrom: 'years'), branchFilter];
const _balanceSections = [
  SectionSpec('ছুটির হিসাব', listPath: 'leave_balances', itemTitle: 'leave_type.name', itemValues: [
    ValueSpec('year', 'বছর', format: ValueFormat.text),
    ValueSpec('allocated_days', 'বরাদ্দ'),
    ValueSpec('used_days', 'ব্যবহৃত'),
    ValueSpec('remaining_days', 'বাকি'),
  ]),
];
const _balanceKeywords = 'leave balance allocate reset casual ছুটি ব্যালেন্স বরাদ্দ বাকি';

const _addBalance = ActionSpec(
  id: 'create',
  label: 'ব্যালেন্স যোগ করুন',
  path: 'leave/balances',
  icon: Icons.add,
  permission: 'leave-balances.create',
  when: _notBranchAccount,
  formPath: 'leave/balances/create',
  fields: [
    FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'employees', optionLabel: employeeOption),
    FieldSpec('leave_type_id', 'ছুটির ধরন', kind: FieldKind.select, required: true, optionsFrom: 'leaveTypes', optionLabel: _typeWithDays),
    _year,
    _allocated,
    FieldSpec('used_days', 'ব্যবহৃত দিন', kind: FieldKind.number, required: true, min: 0, initial: 0),
  ],
);

const _balancePageActions = [
  ActionSpec(
    id: 'allocate-bulk',
    label: 'একসঙ্গে অনেককে বরাদ্দ',
    path: 'leave/balances/store-bulk',
    icon: Icons.group_add_outlined,
    permission: _balanceAdmin,
    when: _notBranchAccount,
    formPath: 'leave/balances/allocate-bulk',
    confirm: 'যাঁদের এই ছুটির ব্যালেন্স আগে থেকেই আছে, তাঁদেরটা বদলাবে না।',
    fields: [
      FieldSpec('leave_type_id', 'ছুটির ধরন', kind: FieldKind.select, required: true, optionsFrom: 'leaveTypes', optionLabel: _typeWithDays),
      _year,
      _allocated,
      FieldSpec('employee_ids', 'কর্মী', kind: FieldKind.multiSelect, required: true, optionsFrom: 'employees', optionLabel: employeeOption),
    ],
  ),
  ActionSpec(
    id: 'apply-defaults',
    label: 'সবাইকে সাধারণ বরাদ্দ দিন',
    path: 'leave/balances/apply-defaults',
    icon: Icons.auto_fix_high_outlined,
    permission: _balanceAdmin,
    when: _notBranchAccount,
    formPath: 'leave/balances/allocate-bulk',
    confirm: 'সব সক্রিয় কর্মী ছুটির ধরন অনুযায়ী বরাদ্দ পাবেন।',
    fields: [
      _year,
      FieldSpec('update_existing', 'আগের বরাদ্দও বদলান', kind: FieldKind.toggle, help: 'ব্যবহৃত দিন একই থাকবে।'),
    ],
  ),
  ActionSpec(
    id: 'reset-year',
    label: 'নতুন বছরের ব্যালেন্স',
    path: 'leave/balances/reset-for-new-year',
    icon: Icons.restart_alt,
    permission: _balanceAdmin,
    when: _notBranchAccount,
    confirm: 'আগের বছরের ব্যালেন্স দেখে নতুন বছরের বরাদ্দ তৈরি হবে।',
    fields: [
      FieldSpec('from_year', 'আগের বছর', kind: FieldKind.number, required: true, min: 2000, max: 2100, initialFrom: 'year'),
      FieldSpec('to_year', 'নতুন বছর', kind: FieldKind.number, required: true, min: 2000, max: 2100, help: 'আগের বছরের পরের বছর দিন।'),
    ],
  ),
];

const leaveBalanceResource = ResourceSpec(
  id: 'leave-balances',
  title: 'ছুটির ব্যালেন্স',
  path: 'leave/balances',
  icon: Icons.balance_outlined,
  permission: 'leave-balances.view',
  visible: notSuperAdmin,
  listProp: 'employees',
  titlePath: 'name_en',
  subtitlePaths: _balanceSubtitles,
  facts: _balanceFacts,
  filters: _balanceFilters,
  sections: _balanceSections,
  create: _addBalance,
  pageActions: _balancePageActions,
  keywords: _balanceKeywords,
);

/// Same screen with the edit button, which the website gives only to the super admin.
const leaveBalanceAdminResource = ResourceSpec(
  id: 'leave-balances-admin',
  title: 'ছুটির ব্যালেন্স',
  path: 'leave/balances',
  icon: Icons.balance_outlined,
  permission: 'leave-balances.view',
  visible: superAdminOnly,
  listProp: 'employees',
  titlePath: 'name_en',
  subtitlePaths: _balanceSubtitles,
  facts: _balanceFacts,
  filters: _balanceFilters,
  sections: _balanceSections,
  create: _addBalance,
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'ব্যালেন্স সংশোধন',
      path: 'leave/balances/{balance}',
      method: 'PUT',
      icon: Icons.edit_outlined,
      permission: 'leave-balances.edit',
      when: _hasBalance,
      fields: [
        // Fills `{balance}` in the path; the server reads only the two day counts.
        FieldSpec('balance', 'কোন ছুটি', kind: FieldKind.select, required: true, optionsFrom: 'leave_balances', optionLabel: _balanceOption),
        _allocated,
        FieldSpec('used_days', 'ব্যবহৃত দিন', kind: FieldKind.number, required: true, min: 0),
      ],
    ),
  ],
  pageActions: _balancePageActions,
  keywords: _balanceKeywords,
);

const _typeFields = [
  FieldSpec('name', 'ছুটির নাম', required: true, initialFrom: 'leaveType.name'),
  FieldSpec('days_allowed', 'বছরে কত দিন', kind: FieldKind.number, required: true, min: 0, initialFrom: 'leaveType.days_allowed'),
  FieldSpec('is_paid', 'বেতনসহ ছুটি', kind: FieldKind.toggle, initialFrom: 'leaveType.is_paid', initial: true),
  FieldSpec('carry_forward', 'বাকি দিন পরের বছরে যাবে', kind: FieldKind.toggle, initialFrom: 'leaveType.carry_forward'),
  FieldSpec('description', 'বিবরণ', kind: FieldKind.multiline, initialFrom: 'leaveType.description'),
];

const leaveTypeResource = ResourceSpec(
  id: 'leave-types',
  title: 'ছুটির ধরন',
  path: 'leave/types',
  icon: Icons.category_outlined,
  permission: 'leave-types.view',
  listProp: 'leaveTypes',
  subtitlePaths: ['description'],
  facts: [
    ValueSpec('days_allowed', 'বছরে দিন'),
    ValueSpec('is_paid', 'বেতনসহ', format: ValueFormat.yesNo),
    ValueSpec('carry_forward', 'পরের বছরে যাবে', format: ValueFormat.yesNo),
  ],
  create: ActionSpec(id: 'create', label: 'ছুটির ধরন যোগ করুন', path: 'leave/types', icon: Icons.add, permission: 'leave-types.create', fields: _typeFields),
  actions: [
    ActionSpec(id: 'edit', label: 'সংশোধন', path: 'leave/types/{id}', method: 'PUT', icon: Icons.edit_outlined, permission: 'leave-types.edit', formPath: 'leave/types/{id}/edit', fields: _typeFields),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'leave/types/{id}', method: 'DELETE', icon: Icons.delete_outline, permission: 'leave-types.delete', confirm: 'আবেদন বা ব্যালেন্স থাকলে এই ধরন মোছা যাবে না।', destructive: true, closes: true),
  ],
  keywords: 'leave type casual medical annual maternity ছুটির ধরন মাতৃত্ব বার্ষিক',
);

const _contexts = [Option('head_office', 'প্রধান কার্যালয়'), Option('branch', 'শাখা')];

bool _byDesignation(Record values) => values['approver_type'] == 'designation';

const _tierFields = [
  FieldSpec('context', 'কোথায় প্রযোজ্য', kind: FieldKind.select, required: true, options: _contexts, initialFrom: 'tier.context', initial: 'head_office'),
  FieldSpec('max_leave_days', 'সর্বোচ্চ কত দিন', kind: FieldKind.number, required: true, min: 1, max: 366, initialFrom: 'tier.max_leave_days', help: 'এত দিন পর্যন্ত ছুটি এই ধাপের অনুমোদনকারী দেখবেন।'),
  FieldSpec(
    'approver_type',
    'কে অনুমোদন করবেন',
    kind: FieldKind.select,
    required: true,
    options: [
      Option('department_head', 'বিভাগীয় প্রধান'),
      Option('executive_director', 'নির্বাহী পরিচালক'),
      Option('branch_manager', 'শাখা ব্যবস্থাপক'),
      Option('branch_head', 'শাখা প্রধান'),
      Option('designation', 'নির্দিষ্ট পদবি'),
    ],
    initialFrom: 'tier.approver_type',
    initial: 'department_head',
  ),
  FieldSpec('designation_id', 'পদবি', kind: FieldKind.select, required: true, optionsFrom: 'designations', visibleWhen: _byDesignation, initialFrom: 'tier.designation_id'),
  FieldSpec('is_active', 'চালু', kind: FieldKind.toggle, initialFrom: 'tier.is_active', initial: true),
];

const leaveTierResource = ResourceSpec(
  id: 'leave-approval-tiers',
  title: 'ছুটি অনুমোদনের ধাপ',
  path: 'leave/settings',
  icon: Icons.stairs_outlined,
  permission: 'leave-types.view',
  listProp: 'tiers',
  titlePath: 'designation.name|approver_type',
  searchParam: null,
  statusPath: 'is_active',
  facts: [
    ValueSpec('context', 'কোথায়', format: ValueFormat.status),
    ValueSpec('max_leave_days', 'সর্বোচ্চ দিন'),
    ValueSpec('approver_type', 'অনুমোদনকারী', format: ValueFormat.status),
  ],
  filters: [
    FieldSpec('context', 'কোথায়', kind: FieldKind.select, options: _contexts),
    FieldSpec('is_active', 'অবস্থা', kind: FieldKind.select, options: [Option('1', 'সক্রিয়'), Option('0', 'নিষ্ক্রিয়')]),
  ],
  create: ActionSpec(id: 'create', label: 'ধাপ যোগ করুন', path: 'leave/settings', icon: Icons.add, permission: 'leave-types.edit', formPath: 'leave/settings/create', fields: _tierFields),
  actions: [
    ActionSpec(id: 'edit', label: 'ধাপ সংশোধন', path: 'leave/settings/{id}', method: 'PUT', icon: Icons.edit_outlined, permission: 'leave-types.edit', formPath: 'leave/settings/{id}/edit', fields: _tierFields),
    ActionSpec(id: 'delete', label: 'ধাপ মুছুন', path: 'leave/settings/{id}', method: 'DELETE', icon: Icons.delete_outline, permission: 'leave-types.edit', confirm: 'এই ধাপ মুছলে ছুটির আবেদন অন্য ধাপে যাবে।', destructive: true, closes: true),
  ],
  keywords: 'leave approval tier approver setting ছুটি অনুমোদন ধাপ সেটিংস',
);
