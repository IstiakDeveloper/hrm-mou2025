import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'time_common.dart';

const _view = 'movements.view';
const _approve = 'movements.approve';

const _typeOptions = [Option('official', 'Official'), Option('personal', 'Personal')];

const _movementEmployee = FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, required: true, optionsFrom: 'employees', optionLabel: employeeOption, initialFrom: 'movement.employee_id|currentEmployee.id');
const _movementType = FieldSpec('movement_type', 'Movement Type', kind: FieldKind.select, required: true, options: _typeOptions, initialFrom: 'movement.movement_type', initial: 'official', help: 'Movements on weekend days are treated as personal.');
const _movementDetails = [
  FieldSpec('from_datetime', 'Start Time', kind: FieldKind.datetime, required: true, initialFrom: 'movement.from_datetime'),
  FieldSpec('to_datetime', 'Expected Return Time', kind: FieldKind.datetime, required: true, initialFrom: 'movement.to_datetime'),
  FieldSpec('destination', 'Destination', required: true, initialFrom: 'movement.destination'),
  FieldSpec('purpose', 'Purpose', kind: FieldKind.multiline, required: true, initialFrom: 'movement.purpose'),
  FieldSpec('remarks', 'Remarks', kind: FieldKind.multiline, initialFrom: 'movement.remarks'),
];

/// HR may pick someone from an allowed branch; the server checks that branch.
bool _multiDayPossible(Record values) => values['isMultiDayAllowedForCurrent'] == true || values['isAdmin'] == true;

const _createMovementFields = [
  _movementEmployee,
  _movementType,
  FieldSpec('isMultiDayAllowedForCurrent', '', kind: FieldKind.hidden, initialFrom: 'isMultiDayAllowedForCurrent'),
  FieldSpec('isAdmin', '', kind: FieldKind.hidden, initialFrom: 'isAdmin'),
  FieldSpec('is_multi_day', 'Multi-day movement', kind: FieldKind.toggle, visibleWhen: _multiDayPossible, help: 'Only for allowed branches. If off, return must be on the same day.'),
  ..._movementDetails,
];

bool _wasCompleted(Record values) => values['status'] == 'completed';

const _editMovementFields = [
  _movementEmployee,
  _movementType,
  ..._movementDetails,
  FieldSpec('status', '', kind: FieldKind.hidden, initialFrom: 'movement.status'),
  FieldSpec('actual_return_datetime', 'Actual Return Time', kind: FieldKind.datetime, required: true, visibleWhen: _wasCompleted, initialFrom: 'movement.actual_return_datetime'),
];

bool _forgotReturn(Record values) => values['forgot_return_time'] == true;
bool _withLogBook(Record values) => values['create_log_book'] == true;
bool _firstMeter(Record values) => _withLogBook(values) && values['last_end_meter_reading'] == null;
bool _officialLogBook(Record values) => _withLogBook(values) && values['movement_type'] != 'personal';

const _completeFields = [
  FieldSpec('work_result', 'Work Result', kind: FieldKind.multiline, required: true, help: 'Enter at least 5 characters.'),
  FieldSpec('forgot_return_time', 'I forgot to close it earlier', kind: FieldKind.toggle),
  FieldSpec('actual_return_datetime', 'Actual Return Time', kind: FieldKind.datetime, required: true, visibleWhen: _forgotReturn),
  FieldSpec('create_log_book', 'Add to log book', kind: FieldKind.toggle, initial: true),
  FieldSpec('start_place', 'Start Location', visibleWhen: _withLogBook, initialFrom: 'start_place|employee.branch.name'),
  FieldSpec('movement_type', '', kind: FieldKind.hidden, initialFrom: 'movement_type'),
  FieldSpec('last_end_meter_reading', '', kind: FieldKind.hidden, initialFrom: 'last_end_meter_reading|start_meter_reading'),
  FieldSpec('start_meter_reading', 'Start Meter', kind: FieldKind.number, required: true, min: 0, visibleWhen: _firstMeter),
  FieldSpec('end_meter_reading', 'End Meter', kind: FieldKind.number, required: true, min: 0, visibleWhen: _withLogBook, help: 'Must be equal to or more than the start meter.'),
  FieldSpec('personal_km', 'Personal km', kind: FieldKind.number, min: 0, visibleWhen: _officialLogBook, help: 'Personal km out of the total distance.'),
];

const _editable = {'active', 'completed', 'pending', 'approved'};

bool _canClose(Record r) => r['canClose'] == true;
bool _canEditMovement(Record r) => r['canEdit'] == true && _editable.contains(r['status']);
bool _canDelete(Record r) => r['canDelete'] == true;

/// Without the edit right the server lets people cancel only their own pending request.
bool _canCancelMovement(Record r) => isPending(r) || (r['canEdit'] == true && (r['status'] == 'active' || r['status'] == 'approved'));

String _movementOption(Record row) => '${readFirst(row, employeeTitle) ?? row['id']} · ${date(row['from_datetime'])} · ${row['destination'] ?? ''}';

const _movementFilters = [
  FieldSpec('status', 'Status', kind: FieldKind.select, options: [Option('active', 'Ongoing'), Option('completed', 'Completed')]),
  FieldSpec('movement_type', 'Type', kind: FieldKind.select, options: _typeOptions),
  fromDateFilter,
  toDateFilter,
  employeeFilter,
  branchFilter,
  departmentFilter,
  regionFilter,
  zoneFilter,
];

const movementResource = ResourceSpec(
  id: 'movements',
  title: 'Movements',
  path: 'movements',
  icon: Icons.directions_walk,
  permission: _view,
  listProp: 'movements',
  titlePath: employeeTitle,
  subtitlePaths: ['destination', 'purpose'],
  statusPath: 'status',
  facts: [
    ValueSpec('movement_type', 'Type', format: ValueFormat.status),
    ValueSpec('from_datetime', 'Start', format: ValueFormat.dateTime),
    ValueSpec('actual_return_datetime|to_datetime', 'Returned', format: ValueFormat.dateTime),
  ],
  filters: _movementFilters,
  summary: [
    ValueSpec('summary.total', 'Total'),
    ValueSpec('summary.active', 'Ongoing'),
    ValueSpec('summary.completed', 'Completed'),
  ],
  detailPath: 'movements/{id}',
  detailProp: 'movement',
  sections: [
    SectionSpec('Movement', values: [
      ValueSpec('movement_type', 'Type', format: ValueFormat.status),
      ValueSpec('destination', 'Destination'),
      ValueSpec('purpose', 'Purpose'),
      ValueSpec('from_datetime', 'Start', format: ValueFormat.dateTime),
      ValueSpec('to_datetime', 'Expected Return Time', format: ValueFormat.dateTime),
      ValueSpec('actual_return_datetime', 'Actual Return', format: ValueFormat.dateTime),
      ValueSpec('is_multi_day', 'Multi-Day', format: ValueFormat.yesNo),
      ValueSpec('last_end_meter_reading', 'Last End Meter'),
      ValueSpec('work_result', 'Work Result'),
      ValueSpec('remarks', 'Remarks'),
    ]),
    SectionSpec('Employee', values: [
      ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
      ValueSpec('employee.designation.name', 'Designation'),
      ValueSpec('employee.department.name', 'Department'),
      ValueSpec('employee.branch.name', 'Branch'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'New Movement', path: 'movements', icon: Icons.add, permission: 'movements.create', formPath: 'movements/create', fields: _createMovementFields),
  actions: [
    ActionSpec(id: 'complete', label: 'Complete Movement', path: 'movements/{id}/complete', icon: Icons.flag_outlined, permission: 'movements.complete', primary: true, when: _canClose, fields: _completeFields),
    ActionSpec(id: 'edit', label: 'Edit Movement', path: 'movements/{id}', method: 'PUT', icon: Icons.edit_outlined, permission: 'movements.edit', when: _canEditMovement, formPath: 'movements/{id}/edit', fields: _editMovementFields),
    ActionSpec(id: 'cancel', label: 'Cancel Movement', path: 'movements/{id}/cancel', icon: Icons.cancel_outlined, permission: 'movements.cancel', when: _canCancelMovement, confirm: 'The movement will be cancelled.', destructive: true),
    ActionSpec(id: 'delete', label: 'Delete Movement', path: 'movements/{id}', method: 'DELETE', icon: Icons.delete_outline, permission: 'movements.delete', when: _canDelete, confirm: 'The movement will be permanently deleted.', destructive: true, closes: true),
  ],
  pageActions: [
    ActionSpec(id: 'print', label: 'Print List', path: 'movements/print', method: 'GET', icon: Icons.print_outlined, permission: _view, print: PrintOptions()),
    ActionSpec(
      id: 'export',
      label: 'Download Excel',
      path: 'movements/export/xlsx',
      method: 'GET',
      icon: Icons.download_outlined,
      permission: _view,
      download: true,
      fields: [
        fromDateFilter,
        toDateFilter,
        FieldSpec('status', 'Status', kind: FieldKind.select, options: [Option('active', 'Ongoing'), Option('completed', 'Completed')]),
        FieldSpec('movement_type', 'Type', kind: FieldKind.select, options: _typeOptions),
        branchFilter,
        departmentFilter,
        employeeFilter,
      ],
    ),
    ActionSpec(
      id: 'bulk-delete',
      label: 'Delete Several',
      path: 'movements/bulk-destroy',
      icon: Icons.delete_sweep_outlined,
      permission: 'movements.delete',
      formPath: 'movements?per_page=100',
      confirm: 'Shows the last 100 movements of this month. The selected ones will be permanently deleted.',
      destructive: true,
      fields: [FieldSpec('ids', 'Movement', kind: FieldKind.multiSelect, required: true, optionsFrom: 'movements', optionLabel: _movementOption)],
    ),
  ],
  keywords: 'movement visit tour field official personal মুভমেন্ট ভ্রমণ মাঠ পরিদর্শন বাইরে',
);

const _payOptions = [Option('unpaid', 'Unpaid'), Option('paid', 'Paid')];
const _scopeFilter = FieldSpec('view', 'Show', kind: FieldKind.select, options: [Option('team', 'Everyone'), Option('mine', 'Only mine')]);

bool _canManageLogBook(Record r) => r['canManageLogBook'] == true;

const logBookResource = ResourceSpec(
  id: 'movement-log-books',
  title: 'Log Books',
  path: 'movement-log-books',
  icon: Icons.menu_book_outlined,
  permission: _view,
  listProp: 'logBooks',
  titlePath: employeeTitle,
  subtitlePaths: ['destination', 'purpose'],
  statusPath: 'payment_status',
  facts: [
    ValueSpec('date', 'Date', format: ValueFormat.date),
    ValueSpec('distance_km', 'Total km'),
    ValueSpec('official_km', 'Official km'),
    ValueSpec('personal_km', 'Personal km'),
  ],
  filters: [
    _scopeFilter,
    FieldSpec('payment_status', 'Bill Status', kind: FieldKind.select, options: _payOptions),
    fromDateFilter,
    toDateFilter,
    employeeFilter,
    branchFilter,
    departmentFilter,
    regionFilter,
    zoneFilter,
  ],
  summary: [
    ValueSpec('summary.totalKm', 'Total km'),
    ValueSpec('summary.officialKm', 'Official km'),
    ValueSpec('summary.unpaid', 'Unpaid'),
  ],
  detailPath: 'movement-log-books/{id}',
  detailProp: 'logBook',
  sections: [
    SectionSpec('Trip', values: [
      ValueSpec('date', 'Date', format: ValueFormat.date),
      ValueSpec('start_place', 'Start Location'),
      ValueSpec('destination', 'Destination'),
      ValueSpec('purpose', 'Purpose'),
      ValueSpec('start_time', 'Start Time', format: ValueFormat.dateTime),
      ValueSpec('return_time', 'Return Time', format: ValueFormat.dateTime),
      ValueSpec('work_result', 'Work Result'),
    ]),
    SectionSpec('Meter & Distance', values: [
      ValueSpec('start_meter_reading', 'Start Meter'),
      ValueSpec('end_meter_reading', 'End Meter'),
      ValueSpec('distance_km', 'Total km'),
      ValueSpec('personal_km', 'Personal km'),
      ValueSpec('official_km', 'Official km'),
      ValueSpec('ratePerKm', 'Per km', format: ValueFormat.money),
    ]),
    SectionSpec('Bill', values: [
      ValueSpec('payment_status', 'Status', format: ValueFormat.status),
      ValueSpec('payment_batch.status', 'Monthly Bill Status', format: ValueFormat.status),
      ValueSpec('payment_batch.voucher_no', 'Voucher Number', format: ValueFormat.text),
    ]),
  ],
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'Edit Log Book',
      path: 'movement-log-books/{id}',
      method: 'PUT',
      icon: Icons.edit_outlined,
      permission: _view,
      when: _canManageLogBook,
      formPath: 'movement-log-books/{id}/edit',
      fields: [
        FieldSpec('start_place', 'Start Location', required: true, initialFrom: 'logBook.start_place'),
        FieldSpec('destination', 'Destination', initialFrom: 'logBook.destination'),
        FieldSpec('purpose', 'Purpose', required: true, initialFrom: 'logBook.purpose'),
        FieldSpec('start_meter_reading', 'Start Meter', kind: FieldKind.number, required: true, min: 0, initialFrom: 'logBook.start_meter_reading'),
        FieldSpec('end_meter_reading', 'End Meter', kind: FieldKind.number, required: true, min: 0, initialFrom: 'logBook.end_meter_reading', help: 'Must be more than the start meter.'),
        FieldSpec('personal_km', 'Personal km', kind: FieldKind.number, min: 0, initialFrom: 'logBook.personal_km'),
        FieldSpec('work_result', 'Work Result', kind: FieldKind.multiline, initialFrom: 'logBook.work_result'),
      ],
    ),
    ActionSpec(id: 'delete', label: 'Delete Log Book', path: 'movement-log-books/{id}', method: 'DELETE', icon: Icons.delete_outline, permission: _view, when: _canManageLogBook, confirm: 'This log book entry will be deleted. A pending monthly bill will be recalculated.', destructive: true, closes: true),
  ],
  pageActions: [
    ActionSpec(id: 'print', label: 'Print Log Book', path: 'movement-log-books/print', method: 'GET', icon: Icons.print_outlined, permission: _view, print: PrintOptions(landscape: true)),
    ActionSpec(
      id: 'export',
      label: 'Download Excel',
      path: 'movement-log-books/export/xlsx',
      method: 'GET',
      icon: Icons.download_outlined,
      permission: _view,
      download: true,
      fields: [
        fromDateFilter,
        toDateFilter,
        FieldSpec('payment_status', 'Bill Status', kind: FieldKind.select, options: _payOptions),
        employeeFilter,
        branchFilter,
        departmentFilter,
      ],
    ),
  ],
  keywords: 'log book register meter km motorcycle লগ বুক মিটার কিলোমিটার দূরত্ব মোটরসাইকেল',
);

bool _hasPapers(Record r) => const {'pending', 'recommended', 'approved'}.contains(r['status']);

bool _canProcess(Record r) => r['canProcess'] == true;
bool _canRecommend(Record r) => r['canRecommend'] == true;
bool _canApprovePayment(Record r) => r['canApprove'] == true;
bool _canRejectPayment(Record r) => r['canReject'] == true;

const logBookPaymentResource = ResourceSpec(
  id: 'movement-log-book-payments',
  title: 'Monthly Log Book Bills',
  path: 'movement-log-book-payments',
  icon: Icons.receipt_long_outlined,
  permission: _view,
  listProp: 'payments',
  titlePath: employeeTitle,
  subtitlePaths: ['employee.designation.name', 'employee.branch.name'],
  statusPath: 'status',
  amountPath: 'total_amount',
  facts: [
    ValueSpec('period_month', 'Month', format: ValueFormat.month),
    ValueSpec('period_year', 'Year', format: ValueFormat.text),
    ValueSpec('billed_official_km', 'Billed km'),
    ValueSpec('entry_count', 'Trip'),
  ],
  filters: [
    _scopeFilter,
    FieldSpec(
      'status',
      'Status',
      kind: FieldKind.select,
      options: [
        Option('my_pending', 'Waiting for me'),
        Option('pending', 'Pending'),
        Option('recommended', 'Recommended'),
        Option('in_process', 'In Process'),
        Option('paid', 'Paid'),
        Option('rejected', 'Rejected'),
      ],
    ),
    FieldSpec('period_month', 'Month', kind: FieldKind.select, options: monthOptions),
    FieldSpec('period_year', 'Year', kind: FieldKind.year),
  ],
  summary: [
    ValueSpec('myPendingCounts.total', 'Waiting for me'),
    ValueSpec('summary.pendingAmount', 'Pending Amount', format: ValueFormat.money),
    ValueSpec('summary.totalAmount', 'Approved Amount', format: ValueFormat.money),
  ],
  detailPath: 'movement-log-book-payments/{id}',
  detailProp: 'payment',
  sections: [
    SectionSpec('Bill', values: [
      ValueSpec('voucher_no', 'Voucher Number', format: ValueFormat.text),
      ValueSpec('period_month', 'Month', format: ValueFormat.month),
      ValueSpec('period_year', 'Year', format: ValueFormat.text),
      ValueSpec('total_official_km', 'Total Official km'),
      ValueSpec('km_limit', 'km Limit'),
      ValueSpec('billed_official_km', 'Billed km'),
      ValueSpec('rate_per_km', 'Per km', format: ValueFormat.money),
      ValueSpec('total_amount', 'Total Amount', format: ValueFormat.money),
    ]),
    SectionSpec('Approve', values: [
      ValueSpec('processor.name', 'Submitted By'),
      ValueSpec('processed_at', 'Submitted At', format: ValueFormat.dateTime),
      ValueSpec('recommender.name', 'Recommended By'),
      ValueSpec('recommended_at', 'Recommended At', format: ValueFormat.dateTime),
      ValueSpec('recommendation_remarks', 'Recommendation Remarks'),
      ValueSpec('approver.name', 'Decided By'),
      ValueSpec('approved_at', 'Decided At', format: ValueFormat.dateTime),
      ValueSpec('approval_remarks', 'Decision Remarks'),
    ]),
    SectionSpec('Trips', listPath: 'log_books', itemTitle: 'date', itemValues: [
      ValueSpec('start_place', 'Start'),
      ValueSpec('destination', 'Destination'),
      ValueSpec('purpose', 'Purpose'),
      ValueSpec('start_meter_reading', 'Start Meter'),
      ValueSpec('end_meter_reading', 'End Meter'),
      ValueSpec('official_km', 'Official km'),
      ValueSpec('personal_km', 'Personal km'),
    ]),
  ],
  create: ActionSpec(
    id: 'process',
    label: 'Submit My Bill',
    path: 'movement-log-book-payments/process',
    icon: Icons.add,
    permission: _view,
    when: _canProcess,
    confirm: 'All your unpaid log books up to the end of the month will be included in this bill.',
    fields: [
      FieldSpec('period_month', 'Month', kind: FieldKind.select, required: true, options: monthOptions, initial: 'current-month'),
      FieldSpec('period_year', 'Year', kind: FieldKind.year, required: true, initial: 'current-year'),
    ],
  ),
  actions: [
    ActionSpec(id: 'approve', label: 'Approve', path: 'movement-log-book-payments/{id}/approve', permission: _view, primary: true, when: _canApprovePayment, fields: [FieldSpec('approval_remarks', 'Remarks', kind: FieldKind.multiline)]),
    ActionSpec(id: 'recommend', label: 'Recommendation', path: 'movement-log-book-payments/{id}/recommend', icon: Icons.thumb_up_outlined, permission: _view, primary: true, when: _canRecommend, fields: [FieldSpec('recommendation_remarks', 'Remarks', kind: FieldKind.multiline)]),
    ActionSpec(
      id: 'reject',
      label: 'Reject',
      path: 'movement-log-book-payments/{id}/reject',
      icon: Icons.close,
      permission: _view,
      when: _canRejectPayment,
      confirm: 'The log books will become unpaid again.',
      destructive: true,
      fields: [FieldSpec('approval_remarks', 'Rejection Reason', kind: FieldKind.multiline, required: true, help: 'Enter at least 3 characters.')],
    ),
    ActionSpec(id: 'voucher', label: 'Print Voucher', path: 'movement-log-book-payments/{id}/voucher', method: 'GET', icon: Icons.print_outlined, permission: _view, when: _hasPapers, print: PrintOptions()),
    ActionSpec(id: 'register', label: 'Print Register', path: 'movement-log-book-payments/{id}/register', method: 'GET', icon: Icons.print_outlined, permission: _view, when: _hasPapers, print: PrintOptions(landscape: true)),
    ActionSpec(id: 'delete', label: 'Delete Bill', path: 'movement-log-book-payments/{id}', method: 'DELETE', icon: Icons.delete_outline, permission: _view, when: _canDelete, confirm: 'The bill will be deleted and the log books become unpaid again.', destructive: true, closes: true),
  ],
  keywords: 'log book payment voucher bill monthly recommend approve লগ বুক বিল ভাউচার সুপারিশ অনুমোদন',
);

const _penaltyTypes = [Option('movement_overdue', 'Movement not closed'), Option('attendance_absent', 'Absence')];
/// The day the fine is for: the absent day, or the day the movement began.
const _penaltyDate = 'absent_date|movement.from_datetime|created_at';

const _payMethods = [
  Option('cash', 'Cash'),
  Option('bkash', 'bKash'),
  Option('nagad', 'Nagad'),
  Option('rocket', 'Rocket'),
  Option('bank', 'Bank'),
  Option('direct', 'Direct'),
];
const _penaltySections = [
  SectionSpec('Fine', values: [
    ValueSpec('penalty_type', 'Reason', format: ValueFormat.status),
    ValueSpec(_penaltyDate, 'Date', format: ValueFormat.date),
    ValueSpec('movement.purpose', 'Movement'),
    ValueSpec('movement.from_datetime', 'Movement Started', format: ValueFormat.dateTime),
    ValueSpec('overdue_days', 'Days'),
    ValueSpec('fine_per_day', 'Per Day', format: ValueFormat.money),
    ValueSpec('total_fine', 'Total', format: ValueFormat.money),
  ]),
  SectionSpec('Payment', values: [
    ValueSpec('payment_method', 'Method'),
    ValueSpec('sender_number', 'Sender Number', format: ValueFormat.text),
    ValueSpec('transaction_id', 'TrxID', format: ValueFormat.text),
    ValueSpec('payment_submitted_at', 'Submitted At', format: ValueFormat.dateTime),
    ValueSpec('admin_remarks', 'Office Remarks'),
  ]),
];

/// Only the office page sends who verified a payment.
const _penaltyAdminSections = [
  ..._penaltySections,
  SectionSpec('Verification', values: [
    ValueSpec('approver.name', 'Verified By'),
    ValueSpec('approved_at', 'Verified At', format: ValueFormat.dateTime),
  ]),
];

bool _notCleared(Record r) => r['status'] != 'approved';
bool _isSubmitted(Record r) => r['status'] == 'pending_verification';
bool _hasUnpaid(Record props) => (readPath(props, 'stats.unpaid_count') ?? 0) != 0;
bool _hasSubmitted(Record props) => (readPath(props, 'stats.pending_count') ?? 0) != 0;
bool _seesPenalties(Access access) => access.can(_approve) || access.can('movements.edit');

String _penaltyOption(Record row) => '${readFirst(row, employeeTitle) ?? row['id']} · ${money(row['total_fine'])} · ${date(readFirst(row, _penaltyDate))}';

const _adminNote = FieldSpec('admin_remarks', 'Remarks');
const _unpaidIds = FieldSpec('ids', 'Fine', kind: FieldKind.multiSelect, required: true, optionsFrom: 'unpaidPenalties', optionLabel: _penaltyOption);
const _submittedIds = FieldSpec('ids', 'Fine', kind: FieldKind.multiSelect, required: true, optionsFrom: 'pendingPenalties', optionLabel: _penaltyOption);

/// Reads the bare rows: this page counts pages with `all_page`, so asking for
/// `page=2` would repeat the first rows. 500 is the largest page the server gives.
const penaltyAdminResource = ResourceSpec(
  id: 'movement-penalties',
  title: 'Penalty Verification',
  path: 'movement-penalties',
  icon: Icons.gavel_outlined,
  permission: _view,
  visible: _seesPenalties,
  listProp: 'allPenalties.data',
  titlePath: employeeTitle,
  subtitlePaths: ['employee.branch.name', 'movement.purpose'],
  statusPath: 'status',
  amountPath: 'total_fine',
  facts: [
    ValueSpec(_penaltyDate, 'Date', format: ValueFormat.date),
    ValueSpec('penalty_type', 'Reason', format: ValueFormat.status),
    ValueSpec('overdue_days', 'Days'),
    ValueSpec('sender_number', 'Sender', format: ValueFormat.text),
  ],
  query: {'per_page': 500},
  filters: [
    FieldSpec(
      'status',
      'Status',
      kind: FieldKind.select,
      options: [Option('unpaid', 'Unpaid'), Option('pending_verification', 'Pending Verification'), Option('approved', 'Disposed'), Option('rejected', 'Payment Rejected')],
    ),
    FieldSpec('penalty_type', 'Type', kind: FieldKind.select, options: _penaltyTypes),
    branchFilter,
    FieldSpec('start_date', 'Start Date', kind: FieldKind.date),
    FieldSpec('end_date', 'End Date', kind: FieldKind.date),
  ],
  summary: [
    ValueSpec('stats.unpaid_count', 'Unpaid'),
    ValueSpec('stats.pending_count', 'Pending Verification'),
    ValueSpec('stats.total_fine_amount', 'Total Penalty', format: ValueFormat.money),
  ],
  sections: _penaltyAdminSections,
  actions: [
    ActionSpec(
      id: 'approve',
      label: 'Paid',
      path: 'movement-penalties/{id}/approve',
      permission: _approve,
      primary: true,
      when: _notCleared,
      fixed: {'action_type': 'paid'},
      confirm: 'The penalty will be marked as paid and the employee unlocked.',
      fields: [
        FieldSpec('payment_method', 'Method', kind: FieldKind.select, required: true, options: _payMethods, initialFrom: 'payment_method', initial: 'cash'),
        FieldSpec('sender_number', 'Sender Number', initialFrom: 'sender_number', initial: 'Cash Payment'),
        FieldSpec('transaction_id', 'TrxID', initialFrom: 'transaction_id'),
        _adminNote,
      ],
    ),
    ActionSpec(id: 'waive', label: 'Waive Penalty', path: 'movement-penalties/{id}/approve', icon: Icons.volunteer_activism_outlined, permission: _approve, when: _notCleared, fixed: {'action_type': 'waive'}, confirm: 'The employee will be unlocked without payment.', fields: [_adminNote]),
    ActionSpec(
      id: 'reject',
      label: 'Payment Rejected',
      path: 'movement-penalties/{id}/reject',
      icon: Icons.close,
      permission: _approve,
      when: _isSubmitted,
      destructive: true,
      confirm: 'The employee must submit correct payment details again.',
      fields: [FieldSpec('admin_remarks', 'Rejection Reason', kind: FieldKind.multiline, required: true)],
    ),
  ],
  pageActions: [
    ActionSpec(id: 'sync', label: 'Refresh Penalties', path: 'movement-penalties/sync', icon: Icons.sync, permission: _approve, confirm: 'Penalties for unclosed movements and absences will be recalculated.'),
    ActionSpec(
      id: 'bulk-verify',
      label: 'Verify Payments in Bulk',
      path: 'movement-penalties/bulk',
      icon: Icons.fact_check_outlined,
      permission: _approve,
      when: _hasSubmitted,
      fixed: {'action': 'paid'},
      fields: [_submittedIds, FieldSpec('payment_method', 'Method', kind: FieldKind.select, options: _payMethods, initial: 'bkash'), _adminNote],
    ),
    ActionSpec(
      id: 'bulk-paid',
      label: 'Mark All as Paid',
      path: 'movement-penalties/bulk',
      icon: Icons.done_all,
      permission: _approve,
      when: _hasUnpaid,
      fixed: {'action': 'paid'},
      fields: [_unpaidIds, FieldSpec('payment_method', 'Method', kind: FieldKind.select, options: _payMethods, initial: 'cash'), _adminNote],
    ),
    ActionSpec(id: 'bulk-waive', label: 'Waive in Bulk', path: 'movement-penalties/bulk', icon: Icons.volunteer_activism_outlined, permission: _approve, when: _hasUnpaid, fixed: {'action': 'waive'}, confirm: 'The selected employees will be unlocked without payment.', fields: [_unpaidIds, _adminNote]),
    ActionSpec(
      id: 'bulk-reject',
      label: 'Reject Payments in Bulk',
      path: 'movement-penalties/bulk',
      icon: Icons.close,
      permission: _approve,
      when: _hasSubmitted,
      fixed: {'action': 'reject'},
      destructive: true,
      fields: [_submittedIds, FieldSpec('admin_remarks', 'Rejection Reason', kind: FieldKind.multiline, required: true)],
    ),
  ],
  keywords: 'penalty fine approve waive bkash জরিমানা মওকুফ যাচাই পেমেন্ট',
);

const _penaltyId = FieldSpec('penalty_id', '', kind: FieldKind.hidden, required: true, initialFrom: 'id');

const _paymentFields = [
  FieldSpec('payment_method', 'Method', kind: FieldKind.select, required: true, options: [Option('bkash', 'bKash'), Option('nagad', 'Nagad')], initial: 'bkash'),
  FieldSpec('sender_number', 'Number the Money Was Sent From', required: true, initialFrom: 'sender_number|penalty.sender_number', help: '11-digit mobile number.'),
  FieldSpec('transaction_id', 'TrxID', initialFrom: 'transaction_id|penalty.transaction_id'),
];

bool _hasPenalty(Record props) => props['penalty'] != null;

const myPenaltyResource = ResourceSpec(
  id: 'my-penalties',
  title: 'My Penalties',
  path: 'movement/penalty-payment',
  icon: Icons.payments_outlined,
  listProp: 'activePenalties',
  searchParam: null,
  titlePath: 'movement.purpose|absent_date',
  subtitlePaths: ['employee.branch.name'],
  statusPath: 'status',
  amountPath: 'total_fine',
  facts: [
    ValueSpec(_penaltyDate, 'Date', format: ValueFormat.date),
    ValueSpec('penalty_type', 'Reason', format: ValueFormat.status),
    ValueSpec('overdue_days', 'Days'),
    ValueSpec('admin_remarks', 'Office Remarks'),
  ],
  summary: [
    ValueSpec('totalPayableAmount', 'Total Payable', format: ValueFormat.money),
    ValueSpec('merchantNumbers.bkash', 'bKash Merchant', format: ValueFormat.text),
    ValueSpec('merchantNumbers.nagad', 'Nagad Merchant', format: ValueFormat.text),
  ],
  sections: _penaltySections,
  actions: [
    ActionSpec(
      id: 'pay',
      label: 'Submit Payment Details',
      path: 'movement/penalty-submit',
      icon: Icons.payments_outlined,
      primary: true,
      when: _notCleared,
      confirm: 'Send the money to the merchant number first, then enter the details.',
      fields: [_penaltyId, ..._paymentFields],
    ),
  ],
  pageActions: [
    ActionSpec(
      id: 'pay-many',
      label: 'Pay All Penalties Together',
      path: 'movement/penalty-submit',
      icon: Icons.payments_outlined,
      when: _hasPenalty,
      confirm: 'Send the total to the merchant number first, then enter the details.',
      fields: [
        FieldSpec('penalty_id', '', kind: FieldKind.hidden, required: true, initialFrom: 'penalty.id'),
        FieldSpec('penalty_ids', 'Fine', kind: FieldKind.multiSelect, required: true, optionsFrom: 'activePenalties', optionLabel: _penaltyOption, initialFrom: 'activePenalties'),
        ..._paymentFields,
      ],
    ),
  ],
  keywords: 'my penalty fine payment bkash nagad আমার জরিমানা পেমেন্ট',
);

const absentResolutionResource = ResourceSpec(
  id: 'absent-resolution',
  title: 'Absence Explanation',
  path: 'movement/absent-resolution',
  icon: Icons.event_busy_outlined,
  listProp: 'penalties',
  searchParam: null,
  titlePath: 'absent_date',
  subtitlePaths: ['employee_name', 'branch_name'],
  amountPath: 'total_fine',
  facts: [ValueSpec('absent_date', 'Absent Date', format: ValueFormat.date), ValueSpec('total_fine', 'Fine', format: ValueFormat.money)],
  actions: [
    ActionSpec(
      id: 'present',
      label: 'I was present',
      path: 'movement/absent-resolution',
      icon: Icons.how_to_reg_outlined,
      primary: true,
      fixed: {'resolution_type': 'present'},
      fields: [
        _penaltyId,
        FieldSpec('check_in', 'Check-in Time', kind: FieldKind.time, required: true, initial: '09:00'),
        FieldSpec('check_out', 'Check-out Time', kind: FieldKind.time, required: true, initial: '17:00'),
        FieldSpec('notes', 'Remarks', kind: FieldKind.multiline),
      ],
    ),
    ActionSpec(
      id: 'absent',
      label: 'I was absent',
      path: 'movement/absent-resolution',
      icon: Icons.event_busy_outlined,
      fixed: {'resolution_type': 'absent_confirmed'},
      fields: [_penaltyId, FieldSpec('notes', 'Remarks', kind: FieldKind.multiline)],
    ),
  ],
  keywords: 'absent resolution present অনুপস্থিত ব্যাখ্যা উপস্থিত',
);
