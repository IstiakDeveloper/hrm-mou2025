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
  title: 'Leave Applications',
  path: 'leave/applications',
  icon: Icons.event_note_outlined,
  permission: 'leave-applications.view',
  listProp: 'applications',
  titlePath: employeeTitle,
  subtitlePaths: ['leave_type.name', 'employee.branch.name'],
  statusPath: 'status',
  facts: [
    ValueSpec('start_date', 'Start', format: ValueFormat.date),
    ValueSpec('end_date', 'End', format: ValueFormat.date),
    ValueSpec('days', 'Days'),
  ],
  filters: [
    FieldSpec('status', 'Status', kind: FieldKind.select, options: [Option('pending', 'Pending'), Option('approved', 'Approved'), Option('rejected', 'Rejected'), Option('cancelled', 'Cancelled')]),
    fromDateFilter,
    toDateFilter,
    employeeFilter,
    departmentFilter,
  ],
  detailPath: 'leave/applications/{id}',
  detailProp: 'application',
  sections: [
    SectionSpec('Leave', values: [
      ValueSpec('leave_type.name', 'Leave Type'),
      ValueSpec('start_date', 'Start', format: ValueFormat.date),
      ValueSpec('end_date', 'End', format: ValueFormat.date),
      ValueSpec('days', 'Total Days'),
      ValueSpec('reason', 'Reason'),
      ValueSpec('applied_at', 'Applied At', format: ValueFormat.dateTime),
      ValueSpec('approver_display.name', 'Currently With'),
      ValueSpec('approver.name', 'Decided By'),
      ValueSpec('rejection_reason', 'Rejection Reason'),
    ]),
    SectionSpec('Employee', values: [
      ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
      ValueSpec('employee.designation.name', 'Designation'),
      ValueSpec('employee.department.name', 'Department'),
      ValueSpec('employee.branch.name', 'Branch'),
    ]),
    SectionSpec('Documents', listPath: 'documents', itemTitle: 'name'),
    SectionSpec('Decision', listPath: 'approvals', itemTitle: 'approver.name', itemValues: [
      ValueSpec('status', 'Status', format: ValueFormat.status),
      ValueSpec('comments', 'Remarks'),
      ValueSpec('approved_at', 'Time', format: ValueFormat.dateTime),
    ]),
  ],
  create: ActionSpec(
    id: 'create',
    label: 'Leave Applications',
    path: 'leave/applications',
    icon: Icons.add,
    permission: 'leave-applications.create',
    formPath: 'leave/applications/create',
    fields: [
      FieldSpec('leave_type_id', 'Leave Type', kind: FieldKind.select, required: true, optionsFrom: 'leaveTypes'),
      FieldSpec('start_date', 'Start Date', kind: FieldKind.date, required: true),
      FieldSpec('end_date', 'End Date', kind: FieldKind.date, required: true, help: 'Both the start and end days are counted.'),
      FieldSpec('reason', 'Reason', kind: FieldKind.multiline, required: true),
      FieldSpec('documents', 'Documents', kind: FieldKind.files, help: 'Medical leave requires a document. Image, PDF or Word, up to 2 MB each.'),
    ],
  ),
  actions: [
    ActionSpec(id: 'approve', label: 'Approve', path: 'leave/applications/{id}/approve', permission: 'leave-applications.approve', primary: true, when: _canDecide, fields: [FieldSpec('comments', 'Remarks', kind: FieldKind.multiline)]),
    ActionSpec(
      id: 'reject',
      label: 'Reject',
      path: 'leave/applications/{id}/reject',
      icon: Icons.close,
      permission: 'leave-applications.approve',
      when: _canDecide,
      destructive: true,
      fields: [FieldSpec('rejection_reason', 'Rejection Reason', kind: FieldKind.multiline, required: true)],
    ),
    ActionSpec(id: 'cancel', label: 'Cancel Application', path: 'leave/applications/{id}/cancel', icon: Icons.undo, permission: 'leave-applications.cancel', when: _canCancel, confirm: 'The leave application will be cancelled.', destructive: true),
    ActionSpec(id: 'print', label: 'Print Application', path: 'leave/applications/{id}/pdf', method: 'GET', icon: Icons.print_outlined, permission: 'leave-applications.view', print: PrintOptions()),
    ActionSpec(id: 'document-1', label: 'View Document 1', path: 'leave/applications/{id}/document/0', method: 'GET', icon: Icons.attach_file, permission: 'leave-applications.view', when: _file1, download: true),
    ActionSpec(id: 'document-2', label: 'View Document 2', path: 'leave/applications/{id}/document/1', method: 'GET', icon: Icons.attach_file, permission: 'leave-applications.view', when: _file2, download: true),
    ActionSpec(id: 'document-3', label: 'View Document 3', path: 'leave/applications/{id}/document/2', method: 'GET', icon: Icons.attach_file, permission: 'leave-applications.view', when: _file3, download: true),
    ActionSpec(id: 'document-4', label: 'View Document 4', path: 'leave/applications/{id}/document/3', method: 'GET', icon: Icons.attach_file, permission: 'leave-applications.view', when: _file4, download: true),
    ActionSpec(id: 'document-5', label: 'View Document 5', path: 'leave/applications/{id}/document/4', method: 'GET', icon: Icons.attach_file, permission: 'leave-applications.view', when: _file5, download: true),
  ],
  keywords: 'leave application apply approve casual medical ছুটি আবেদন অনুমোদন নৈমিত্তিক অসুস্থতা',
);

String _typeWithDays(Record row) => '${row['name']} · ${row['days_allowed']} days';
String _balanceOption(Record row) => '${readPath(row, 'leave_type.name')} · Allocated ${row['allocated_days']} · Used ${row['used_days']}';

bool _notBranchAccount(Record props) => props['branchLocked'] != true;
bool _hasBalance(Record row) => row['leave_balances'] is List && (row['leave_balances'] as List).isNotEmpty;

const _allocated = FieldSpec('allocated_days', 'Allocated Days', kind: FieldKind.number, required: true, min: 0);
const _year = FieldSpec('year', 'Year', kind: FieldKind.select, required: true, optionsFrom: 'years', initialFrom: 'currentYear');
const _balanceSubtitles = ['designation.name', 'current_branch.name'];
const _balanceFacts = [ValueSpec('pin', 'PIN', format: ValueFormat.text), ValueSpec('department.name', 'Department')];
const _balanceFilters = [FieldSpec('year', 'Year', kind: FieldKind.select, optionsFrom: 'years'), branchFilter];
const _balanceSections = [
  SectionSpec('Leave Balance', listPath: 'leave_balances', itemTitle: 'leave_type.name', itemValues: [
    ValueSpec('year', 'Year', format: ValueFormat.text),
    ValueSpec('allocated_days', 'Allocated'),
    ValueSpec('used_days', 'Used'),
    ValueSpec('remaining_days', 'Pending'),
  ]),
];
const _balanceKeywords = 'leave balance allocate reset casual ছুটি ব্যালেন্স বরাদ্দ বাকি';

const _addBalance = ActionSpec(
  id: 'create',
  label: 'Add Balance',
  path: 'leave/balances',
  icon: Icons.add,
  permission: 'leave-balances.create',
  when: _notBranchAccount,
  formPath: 'leave/balances/create',
  fields: [
    FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, required: true, optionsFrom: 'employees', optionLabel: employeeOption),
    FieldSpec('leave_type_id', 'Leave Type', kind: FieldKind.select, required: true, optionsFrom: 'leaveTypes', optionLabel: _typeWithDays),
    _year,
    _allocated,
    FieldSpec('used_days', 'Used Days', kind: FieldKind.number, required: true, min: 0, initial: 0),
  ],
);

const _balancePageActions = [
  ActionSpec(
    id: 'allocate-bulk',
    label: 'Bulk Allocation',
    path: 'leave/balances/store-bulk',
    icon: Icons.group_add_outlined,
    permission: _balanceAdmin,
    when: _notBranchAccount,
    formPath: 'leave/balances/allocate-bulk',
    confirm: 'Employees who already have a balance for this leave will not change.',
    fields: [
      FieldSpec('leave_type_id', 'Leave Type', kind: FieldKind.select, required: true, optionsFrom: 'leaveTypes', optionLabel: _typeWithDays),
      _year,
      _allocated,
      FieldSpec('employee_ids', 'Employees', kind: FieldKind.multiSelect, required: true, optionsFrom: 'employees', optionLabel: employeeOption),
    ],
  ),
  ActionSpec(
    id: 'apply-defaults',
    label: 'Give Everyone Default Allocation',
    path: 'leave/balances/apply-defaults',
    icon: Icons.auto_fix_high_outlined,
    permission: _balanceAdmin,
    when: _notBranchAccount,
    formPath: 'leave/balances/allocate-bulk',
    confirm: 'All active employees will be allocated by leave type.',
    fields: [
      _year,
      FieldSpec('update_existing', 'Also change existing allocations', kind: FieldKind.toggle, help: 'Used days stay the same.'),
    ],
  ),
  ActionSpec(
    id: 'reset-year',
    label: 'New Year Balances',
    path: 'leave/balances/reset-for-new-year',
    icon: Icons.restart_alt,
    permission: _balanceAdmin,
    when: _notBranchAccount,
    confirm: 'Allocations for the new year will be created from the balances of the previous year.',
    fields: [
      FieldSpec('from_year', 'Previous Year', kind: FieldKind.number, required: true, min: 2000, max: 2100, initialFrom: 'year'),
      FieldSpec('to_year', 'New Year', kind: FieldKind.number, required: true, min: 2000, max: 2100, help: 'Enter the year after the previous year.'),
    ],
  ),
];

const leaveBalanceResource = ResourceSpec(
  id: 'leave-balances',
  title: 'Leave Balances',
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
  title: 'Leave Balances',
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
      label: 'Edit Balance',
      path: 'leave/balances/{balance}',
      method: 'PUT',
      icon: Icons.edit_outlined,
      permission: 'leave-balances.edit',
      when: _hasBalance,
      fields: [
        // Fills `{balance}` in the path; the server reads only the two day counts.
        FieldSpec('balance', 'Leave', kind: FieldKind.select, required: true, optionsFrom: 'leave_balances', optionLabel: _balanceOption),
        _allocated,
        FieldSpec('used_days', 'Used Days', kind: FieldKind.number, required: true, min: 0),
      ],
    ),
  ],
  pageActions: _balancePageActions,
  keywords: _balanceKeywords,
);

const _typeFields = [
  FieldSpec('name', 'Holiday Name', required: true, initialFrom: 'leaveType.name'),
  FieldSpec('days_allowed', 'Days per Year', kind: FieldKind.number, required: true, min: 0, initialFrom: 'leaveType.days_allowed'),
  FieldSpec('is_paid', 'Paid Leave', kind: FieldKind.toggle, initialFrom: 'leaveType.is_paid', initial: true),
  FieldSpec('carry_forward', 'Carry remaining days to next year', kind: FieldKind.toggle, initialFrom: 'leaveType.carry_forward'),
  FieldSpec('description', 'Description', kind: FieldKind.multiline, initialFrom: 'leaveType.description'),
];

const leaveTypeResource = ResourceSpec(
  id: 'leave-types',
  title: 'Leave Types',
  path: 'leave/types',
  icon: Icons.category_outlined,
  permission: 'leave-types.view',
  listProp: 'leaveTypes',
  subtitlePaths: ['description'],
  facts: [
    ValueSpec('days_allowed', 'Days per Year'),
    ValueSpec('is_paid', 'Paid', format: ValueFormat.yesNo),
    ValueSpec('carry_forward', 'Carried Forward', format: ValueFormat.yesNo),
  ],
  create: ActionSpec(id: 'create', label: 'Add Leave Type', path: 'leave/types', icon: Icons.add, permission: 'leave-types.create', fields: _typeFields),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit', path: 'leave/types/{id}', method: 'PUT', icon: Icons.edit_outlined, permission: 'leave-types.edit', formPath: 'leave/types/{id}/edit', fields: _typeFields),
    ActionSpec(id: 'delete', label: 'Delete', path: 'leave/types/{id}', method: 'DELETE', icon: Icons.delete_outline, permission: 'leave-types.delete', confirm: 'This type cannot be deleted if it has applications or balances.', destructive: true, closes: true),
  ],
  keywords: 'leave type casual medical annual maternity ছুটির ধরন মাতৃত্ব বার্ষিক',
);

const _contexts = [Option('head_office', 'Head Office'), Option('branch', 'Branch')];

bool _byDesignation(Record values) => values['approver_type'] == 'designation';

const _tierFields = [
  FieldSpec('context', 'Applies To', kind: FieldKind.select, required: true, options: _contexts, initialFrom: 'tier.context', initial: 'head_office'),
  FieldSpec('max_leave_days', 'Maximum Days', kind: FieldKind.number, required: true, min: 1, max: 366, initialFrom: 'tier.max_leave_days', help: 'Leave up to this many days goes to the approver of this tier.'),
  FieldSpec(
    'approver_type',
    'Approver',
    kind: FieldKind.select,
    required: true,
    options: [
      Option('department_head', 'Department Head'),
      Option('executive_director', 'Executive Director'),
      Option('branch_manager', 'Branch Manager'),
      Option('branch_head', 'Branch Head'),
      Option('designation', 'Specific Designation'),
    ],
    initialFrom: 'tier.approver_type',
    initial: 'department_head',
  ),
  FieldSpec('designation_id', 'Designation', kind: FieldKind.select, required: true, optionsFrom: 'designations', visibleWhen: _byDesignation, initialFrom: 'tier.designation_id'),
  FieldSpec('is_active', 'Open', kind: FieldKind.toggle, initialFrom: 'tier.is_active', initial: true),
];

const leaveTierResource = ResourceSpec(
  id: 'leave-approval-tiers',
  title: 'Leave Approval Tiers',
  path: 'leave/settings',
  icon: Icons.stairs_outlined,
  permission: 'leave-types.view',
  listProp: 'tiers',
  titlePath: 'designation.name|approver_type',
  searchParam: null,
  statusPath: 'is_active',
  facts: [
    ValueSpec('context', 'Applies To', format: ValueFormat.status),
    ValueSpec('max_leave_days', 'Maximum Days'),
    ValueSpec('approver_type', 'Approved By', format: ValueFormat.status),
  ],
  filters: [
    FieldSpec('context', 'Applies To', kind: FieldKind.select, options: _contexts),
    FieldSpec('is_active', 'Status', kind: FieldKind.select, options: [Option('1', 'Active'), Option('0', 'Inactive')]),
  ],
  create: ActionSpec(id: 'create', label: 'Add Tier', path: 'leave/settings', icon: Icons.add, permission: 'leave-types.edit', formPath: 'leave/settings/create', fields: _tierFields),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit Tier', path: 'leave/settings/{id}', method: 'PUT', icon: Icons.edit_outlined, permission: 'leave-types.edit', formPath: 'leave/settings/{id}/edit', fields: _tierFields),
    ActionSpec(id: 'delete', label: 'Delete Tier', path: 'leave/settings/{id}', method: 'DELETE', icon: Icons.delete_outline, permission: 'leave-types.edit', confirm: 'Leave applications will go to another tier if this one is deleted.', destructive: true, closes: true),
  ],
  keywords: 'leave approval tier approver setting ছুটি অনুমোদন ধাপ সেটিংস',
);
