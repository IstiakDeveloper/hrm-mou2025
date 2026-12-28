import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'time_common.dart';

const _view = 'movements.view';
const _approve = 'movements.approve';

const _typeOptions = [Option('official', 'দাপ্তরিক'), Option('personal', 'ব্যক্তিগত')];

const _movementEmployee = FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'employees', optionLabel: employeeOption, initialFrom: 'movement.employee_id|currentEmployee.id');
const _movementType = FieldSpec('movement_type', 'মুভমেন্টের ধরন', kind: FieldKind.select, required: true, options: _typeOptions, initialFrom: 'movement.movement_type', initial: 'official', help: 'সাপ্তাহিক ছুটির দিনে সব মুভমেন্ট ব্যক্তিগত ধরা হয়।');
const _movementDetails = [
  FieldSpec('from_datetime', 'শুরুর সময়', kind: FieldKind.datetime, required: true, initialFrom: 'movement.from_datetime'),
  FieldSpec('to_datetime', 'ফেরার সম্ভাব্য সময়', kind: FieldKind.datetime, required: true, initialFrom: 'movement.to_datetime'),
  FieldSpec('destination', 'গন্তব্য', required: true, initialFrom: 'movement.destination'),
  FieldSpec('purpose', 'উদ্দেশ্য', kind: FieldKind.multiline, required: true, initialFrom: 'movement.purpose'),
  FieldSpec('remarks', 'মন্তব্য', kind: FieldKind.multiline, initialFrom: 'movement.remarks'),
];

/// HR may pick someone from an allowed branch; the server checks that branch.
bool _multiDayPossible(Record values) => values['isMultiDayAllowedForCurrent'] == true || values['isAdmin'] == true;

const _createMovementFields = [
  _movementEmployee,
  _movementType,
  FieldSpec('isMultiDayAllowedForCurrent', '', kind: FieldKind.hidden, initialFrom: 'isMultiDayAllowedForCurrent'),
  FieldSpec('isAdmin', '', kind: FieldKind.hidden, initialFrom: 'isAdmin'),
  FieldSpec('is_multi_day', 'একাধিক দিনের মুভমেন্ট', kind: FieldKind.toggle, visibleWhen: _multiDayPossible, help: 'শুধু অনুমোদিত শাখার জন্য। বন্ধ থাকলে একই দিনে ফিরতে হবে।'),
  ..._movementDetails,
];

bool _wasCompleted(Record values) => values['status'] == 'completed';

const _editMovementFields = [
  _movementEmployee,
  _movementType,
  ..._movementDetails,
  FieldSpec('status', '', kind: FieldKind.hidden, initialFrom: 'movement.status'),
  FieldSpec('actual_return_datetime', 'প্রকৃত ফেরার সময়', kind: FieldKind.datetime, required: true, visibleWhen: _wasCompleted, initialFrom: 'movement.actual_return_datetime'),
];

bool _forgotReturn(Record values) => values['forgot_return_time'] == true;
bool _withLogBook(Record values) => values['create_log_book'] == true;
bool _firstMeter(Record values) => _withLogBook(values) && values['last_end_meter_reading'] == null;
bool _officialLogBook(Record values) => _withLogBook(values) && values['movement_type'] != 'personal';

const _completeFields = [
  FieldSpec('work_result', 'কী কাজ হয়েছে', kind: FieldKind.multiline, required: true, help: 'কমপক্ষে ৫ অক্ষর লিখুন।'),
  FieldSpec('forgot_return_time', 'আগে বন্ধ করতে ভুলে গিয়েছিলাম', kind: FieldKind.toggle),
  FieldSpec('actual_return_datetime', 'প্রকৃত ফেরার সময়', kind: FieldKind.datetime, required: true, visibleWhen: _forgotReturn),
  FieldSpec('create_log_book', 'লগ বুকে লিখুন', kind: FieldKind.toggle, initial: true),
  FieldSpec('start_place', 'কোথা থেকে শুরু', visibleWhen: _withLogBook, initialFrom: 'start_place|employee.branch.name'),
  FieldSpec('movement_type', '', kind: FieldKind.hidden, initialFrom: 'movement_type'),
  FieldSpec('last_end_meter_reading', '', kind: FieldKind.hidden, initialFrom: 'last_end_meter_reading|start_meter_reading'),
  FieldSpec('start_meter_reading', 'শুরুর মিটার', kind: FieldKind.number, required: true, min: 0, visibleWhen: _firstMeter),
  FieldSpec('end_meter_reading', 'শেষ মিটার', kind: FieldKind.number, required: true, min: 0, visibleWhen: _withLogBook, help: 'শুরুর মিটারের সমান বা বেশি হতে হবে।'),
  FieldSpec('personal_km', 'ব্যক্তিগত km', kind: FieldKind.number, min: 0, visibleWhen: _officialLogBook, help: 'মোট দূরত্বের মধ্যে ব্যক্তিগত কাজে কত km।'),
];

const _editable = {'active', 'completed', 'pending', 'approved'};

bool _canClose(Record r) => r['canClose'] == true;
bool _canEditMovement(Record r) => r['canEdit'] == true && _editable.contains(r['status']);
bool _canDelete(Record r) => r['canDelete'] == true;

/// Without the edit right the server lets people cancel only their own pending request.
bool _canCancelMovement(Record r) => isPending(r) || (r['canEdit'] == true && (r['status'] == 'active' || r['status'] == 'approved'));

String _movementOption(Record row) => '${readFirst(row, employeeTitle) ?? row['id']} · ${date(row['from_datetime'])} · ${row['destination'] ?? ''}';

const _movementFilters = [
  FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: [Option('active', 'চলমান'), Option('completed', 'সম্পন্ন')]),
  FieldSpec('movement_type', 'ধরন', kind: FieldKind.select, options: _typeOptions),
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
  title: 'মুভমেন্ট',
  path: 'movements',
  icon: Icons.directions_walk,
  permission: _view,
  listProp: 'movements',
  titlePath: employeeTitle,
  subtitlePaths: ['destination', 'purpose'],
  statusPath: 'status',
  facts: [
    ValueSpec('movement_type', 'ধরন', format: ValueFormat.status),
    ValueSpec('from_datetime', 'শুরু', format: ValueFormat.dateTime),
    ValueSpec('actual_return_datetime|to_datetime', 'ফেরা', format: ValueFormat.dateTime),
  ],
  filters: _movementFilters,
  summary: [
    ValueSpec('summary.total', 'মোট'),
    ValueSpec('summary.active', 'চলমান'),
    ValueSpec('summary.completed', 'সম্পন্ন'),
  ],
  detailPath: 'movements/{id}',
  detailProp: 'movement',
  sections: [
    SectionSpec('মুভমেন্ট', values: [
      ValueSpec('movement_type', 'ধরন', format: ValueFormat.status),
      ValueSpec('destination', 'গন্তব্য'),
      ValueSpec('purpose', 'উদ্দেশ্য'),
      ValueSpec('from_datetime', 'শুরু', format: ValueFormat.dateTime),
      ValueSpec('to_datetime', 'ফেরার সম্ভাব্য সময়', format: ValueFormat.dateTime),
      ValueSpec('actual_return_datetime', 'প্রকৃত ফেরা', format: ValueFormat.dateTime),
      ValueSpec('is_multi_day', 'একাধিক দিন', format: ValueFormat.yesNo),
      ValueSpec('last_end_meter_reading', 'আগের শেষ মিটার'),
      ValueSpec('work_result', 'কাজের ফল'),
      ValueSpec('remarks', 'মন্তব্য'),
    ]),
    SectionSpec('কর্মী', values: [
      ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
      ValueSpec('employee.designation.name', 'পদবি'),
      ValueSpec('employee.department.name', 'বিভাগ'),
      ValueSpec('employee.branch.name', 'শাখা'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'নতুন মুভমেন্ট', path: 'movements', icon: Icons.add, permission: 'movements.create', formPath: 'movements/create', fields: _createMovementFields),
  actions: [
    ActionSpec(id: 'complete', label: 'মুভমেন্ট শেষ করুন', path: 'movements/{id}/complete', icon: Icons.flag_outlined, permission: 'movements.complete', primary: true, when: _canClose, fields: _completeFields),
    ActionSpec(id: 'edit', label: 'মুভমেন্ট সংশোধন', path: 'movements/{id}', method: 'PUT', icon: Icons.edit_outlined, permission: 'movements.edit', when: _canEditMovement, formPath: 'movements/{id}/edit', fields: _editMovementFields),
    ActionSpec(id: 'cancel', label: 'মুভমেন্ট বাতিল', path: 'movements/{id}/cancel', icon: Icons.cancel_outlined, permission: 'movements.cancel', when: _canCancelMovement, confirm: 'মুভমেন্টটি বাতিল হবে।', destructive: true),
    ActionSpec(id: 'delete', label: 'মুভমেন্ট মুছুন', path: 'movements/{id}', method: 'DELETE', icon: Icons.delete_outline, permission: 'movements.delete', when: _canDelete, confirm: 'মুভমেন্টটি স্থায়ীভাবে মুছে যাবে।', destructive: true, closes: true),
  ],
  pageActions: [
    ActionSpec(
      id: 'export',
      label: 'এক্সেল ফাইল নামান',
      path: 'movements/export/xlsx',
      method: 'GET',
      icon: Icons.download_outlined,
      permission: _view,
      download: true,
      fields: [
        fromDateFilter,
        toDateFilter,
        FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: [Option('active', 'চলমান'), Option('completed', 'সম্পন্ন')]),
        FieldSpec('movement_type', 'ধরন', kind: FieldKind.select, options: _typeOptions),
        branchFilter,
        departmentFilter,
        employeeFilter,
      ],
    ),
    ActionSpec(
      id: 'bulk-delete',
      label: 'একসঙ্গে কয়েকটি মুছুন',
      path: 'movements/bulk-destroy',
      icon: Icons.delete_sweep_outlined,
      permission: 'movements.delete',
      formPath: 'movements?per_page=100',
      confirm: 'চলতি মাসের শেষ ১০০টি মুভমেন্ট দেখানো হচ্ছে। বাছাই করাগুলো স্থায়ীভাবে মুছে যাবে।',
      destructive: true,
      fields: [FieldSpec('ids', 'মুভমেন্ট', kind: FieldKind.multiSelect, required: true, optionsFrom: 'movements', optionLabel: _movementOption)],
    ),
  ],
  keywords: 'movement visit tour field official personal মুভমেন্ট ভ্রমণ মাঠ পরিদর্শন বাইরে',
);

const _payOptions = [Option('unpaid', 'অপরিশোধিত'), Option('paid', 'পরিশোধিত')];
const _scopeFilter = FieldSpec('view', 'কার তথ্য', kind: FieldKind.select, options: [Option('team', 'সবার'), Option('mine', 'শুধু আমার')]);

bool _canManageLogBook(Record r) => r['canManageLogBook'] == true;

const logBookResource = ResourceSpec(
  id: 'movement-log-books',
  title: 'লগ বুক',
  path: 'movement-log-books',
  icon: Icons.menu_book_outlined,
  permission: _view,
  listProp: 'logBooks',
  titlePath: employeeTitle,
  subtitlePaths: ['destination', 'purpose'],
  statusPath: 'payment_status',
  facts: [
    ValueSpec('date', 'তারিখ', format: ValueFormat.date),
    ValueSpec('distance_km', 'মোট km'),
    ValueSpec('official_km', 'দাপ্তরিক km'),
    ValueSpec('personal_km', 'ব্যক্তিগত km'),
  ],
  filters: [
    _scopeFilter,
    FieldSpec('payment_status', 'বিলের অবস্থা', kind: FieldKind.select, options: _payOptions),
    fromDateFilter,
    toDateFilter,
    employeeFilter,
    branchFilter,
    departmentFilter,
    regionFilter,
    zoneFilter,
  ],
  summary: [
    ValueSpec('summary.totalKm', 'মোট km'),
    ValueSpec('summary.officialKm', 'দাপ্তরিক km'),
    ValueSpec('summary.unpaid', 'অপরিশোধিত'),
  ],
  detailPath: 'movement-log-books/{id}',
  detailProp: 'logBook',
  sections: [
    SectionSpec('যাত্রা', values: [
      ValueSpec('date', 'তারিখ', format: ValueFormat.date),
      ValueSpec('start_place', 'শুরুর স্থান'),
      ValueSpec('destination', 'গন্তব্য'),
      ValueSpec('purpose', 'উদ্দেশ্য'),
      ValueSpec('start_time', 'শুরুর সময়', format: ValueFormat.dateTime),
      ValueSpec('return_time', 'ফেরার সময়', format: ValueFormat.dateTime),
      ValueSpec('work_result', 'কাজের ফল'),
    ]),
    SectionSpec('মিটার ও দূরত্ব', values: [
      ValueSpec('start_meter_reading', 'শুরুর মিটার'),
      ValueSpec('end_meter_reading', 'শেষ মিটার'),
      ValueSpec('distance_km', 'মোট km'),
      ValueSpec('personal_km', 'ব্যক্তিগত km'),
      ValueSpec('official_km', 'দাপ্তরিক km'),
      ValueSpec('ratePerKm', 'প্রতি km', format: ValueFormat.money),
    ]),
    SectionSpec('বিল', values: [
      ValueSpec('payment_status', 'অবস্থা', format: ValueFormat.status),
      ValueSpec('payment_batch.status', 'মাসিক বিলের অবস্থা', format: ValueFormat.status),
      ValueSpec('payment_batch.voucher_no', 'ভাউচার নম্বর', format: ValueFormat.text),
    ]),
  ],
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'লগ বুক সংশোধন',
      path: 'movement-log-books/{id}',
      method: 'PUT',
      icon: Icons.edit_outlined,
      permission: _view,
      when: _canManageLogBook,
      formPath: 'movement-log-books/{id}/edit',
      fields: [
        FieldSpec('start_place', 'শুরুর স্থান', required: true, initialFrom: 'logBook.start_place'),
        FieldSpec('destination', 'গন্তব্য', initialFrom: 'logBook.destination'),
        FieldSpec('purpose', 'উদ্দেশ্য', required: true, initialFrom: 'logBook.purpose'),
        FieldSpec('start_meter_reading', 'শুরুর মিটার', kind: FieldKind.number, required: true, min: 0, initialFrom: 'logBook.start_meter_reading'),
        FieldSpec('end_meter_reading', 'শেষ মিটার', kind: FieldKind.number, required: true, min: 0, initialFrom: 'logBook.end_meter_reading', help: 'শুরুর মিটারের চেয়ে বেশি হতে হবে।'),
        FieldSpec('personal_km', 'ব্যক্তিগত km', kind: FieldKind.number, min: 0, initialFrom: 'logBook.personal_km'),
        FieldSpec('work_result', 'কাজের ফল', kind: FieldKind.multiline, initialFrom: 'logBook.work_result'),
      ],
    ),
    ActionSpec(id: 'delete', label: 'লগ বুক মুছুন', path: 'movement-log-books/{id}', method: 'DELETE', icon: Icons.delete_outline, permission: _view, when: _canManageLogBook, confirm: 'লগ বুকের এই লেখা মুছে যাবে। মাসিক বিল অপেক্ষমাণ থাকলে হিসাবও বদলাবে।', destructive: true, closes: true),
  ],
  pageActions: [
    ActionSpec(
      id: 'export',
      label: 'এক্সেল ফাইল নামান',
      path: 'movement-log-books/export/xlsx',
      method: 'GET',
      icon: Icons.download_outlined,
      permission: _view,
      download: true,
      fields: [
        fromDateFilter,
        toDateFilter,
        FieldSpec('payment_status', 'বিলের অবস্থা', kind: FieldKind.select, options: _payOptions),
        employeeFilter,
        branchFilter,
        departmentFilter,
      ],
    ),
  ],
  keywords: 'log book register meter km motorcycle লগ বুক মিটার কিলোমিটার দূরত্ব মোটরসাইকেল',
);

bool _canProcess(Record r) => r['canProcess'] == true;
bool _canRecommend(Record r) => r['canRecommend'] == true;
bool _canApprovePayment(Record r) => r['canApprove'] == true;
bool _canRejectPayment(Record r) => r['canReject'] == true;

const logBookPaymentResource = ResourceSpec(
  id: 'movement-log-book-payments',
  title: 'লগ বুকের মাসিক বিল',
  path: 'movement-log-book-payments',
  icon: Icons.receipt_long_outlined,
  permission: _view,
  listProp: 'payments',
  titlePath: employeeTitle,
  subtitlePaths: ['employee.designation.name', 'employee.branch.name'],
  statusPath: 'status',
  amountPath: 'total_amount',
  facts: [
    ValueSpec('period_month', 'মাস'),
    ValueSpec('period_year', 'বছর', format: ValueFormat.text),
    ValueSpec('billed_official_km', 'বিলের km'),
    ValueSpec('entry_count', 'যাত্রা'),
  ],
  filters: [
    _scopeFilter,
    FieldSpec(
      'status',
      'অবস্থা',
      kind: FieldKind.select,
      options: [
        Option('my_pending', 'আমার কাছে অপেক্ষমাণ'),
        Option('pending', 'অপেক্ষমাণ'),
        Option('recommended', 'সুপারিশকৃত'),
        Option('in_process', 'প্রক্রিয়াধীন'),
        Option('paid', 'পরিশোধিত'),
        Option('rejected', 'বাতিল'),
      ],
    ),
    FieldSpec('period_month', 'মাস', kind: FieldKind.select, options: monthOptions),
    FieldSpec('period_year', 'বছর', kind: FieldKind.number, min: 2020, max: 2100),
  ],
  summary: [
    ValueSpec('myPendingCounts.total', 'আমার কাছে অপেক্ষমাণ'),
    ValueSpec('summary.pendingAmount', 'অপেক্ষমাণ টাকা', format: ValueFormat.money),
    ValueSpec('summary.totalAmount', 'অনুমোদিত টাকা', format: ValueFormat.money),
  ],
  detailPath: 'movement-log-book-payments/{id}',
  detailProp: 'payment',
  sections: [
    SectionSpec('বিল', values: [
      ValueSpec('voucher_no', 'ভাউচার নম্বর', format: ValueFormat.text),
      ValueSpec('period_month', 'মাস'),
      ValueSpec('period_year', 'বছর', format: ValueFormat.text),
      ValueSpec('total_official_km', 'মোট দাপ্তরিক km'),
      ValueSpec('km_limit', 'km সীমা'),
      ValueSpec('billed_official_km', 'বিলের km'),
      ValueSpec('rate_per_km', 'প্রতি km', format: ValueFormat.money),
      ValueSpec('total_amount', 'মোট টাকা', format: ValueFormat.money),
    ]),
    SectionSpec('অনুমোদন', values: [
      ValueSpec('processor.name', 'জমা দিয়েছেন'),
      ValueSpec('processed_at', 'জমার সময়', format: ValueFormat.dateTime),
      ValueSpec('recommender.name', 'সুপারিশ করেছেন'),
      ValueSpec('recommended_at', 'সুপারিশের সময়', format: ValueFormat.dateTime),
      ValueSpec('recommendation_remarks', 'সুপারিশের মন্তব্য'),
      ValueSpec('approver.name', 'সিদ্ধান্ত দিয়েছেন'),
      ValueSpec('approved_at', 'সিদ্ধান্তের সময়', format: ValueFormat.dateTime),
      ValueSpec('approval_remarks', 'সিদ্ধান্তের মন্তব্য'),
    ]),
    SectionSpec('যাত্রার তালিকা', listPath: 'log_books', itemTitle: 'date', itemValues: [
      ValueSpec('start_place', 'শুরু'),
      ValueSpec('destination', 'গন্তব্য'),
      ValueSpec('purpose', 'উদ্দেশ্য'),
      ValueSpec('start_meter_reading', 'শুরুর মিটার'),
      ValueSpec('end_meter_reading', 'শেষ মিটার'),
      ValueSpec('official_km', 'দাপ্তরিক km'),
      ValueSpec('personal_km', 'ব্যক্তিগত km'),
    ]),
  ],
  create: ActionSpec(
    id: 'process',
    label: 'আমার বিল জমা দিন',
    path: 'movement-log-book-payments/process',
    icon: Icons.add,
    permission: _view,
    when: _canProcess,
    confirm: 'মাসের শেষ দিন পর্যন্ত আপনার সব অপরিশোধিত লগ বুক এই বিলে যাবে।',
    fields: [
      FieldSpec('period_month', 'মাস', kind: FieldKind.select, required: true, options: monthOptions),
      FieldSpec('period_year', 'বছর', kind: FieldKind.number, required: true, min: 2020, max: 2100),
    ],
  ),
  actions: [
    ActionSpec(id: 'approve', label: 'অনুমোদন', path: 'movement-log-book-payments/{id}/approve', permission: _view, primary: true, when: _canApprovePayment, fields: [FieldSpec('approval_remarks', 'মন্তব্য', kind: FieldKind.multiline)]),
    ActionSpec(id: 'recommend', label: 'সুপারিশ', path: 'movement-log-book-payments/{id}/recommend', icon: Icons.thumb_up_outlined, permission: _view, primary: true, when: _canRecommend, fields: [FieldSpec('recommendation_remarks', 'মন্তব্য', kind: FieldKind.multiline)]),
    ActionSpec(
      id: 'reject',
      label: 'বাতিল',
      path: 'movement-log-book-payments/{id}/reject',
      icon: Icons.close,
      permission: _view,
      when: _canRejectPayment,
      confirm: 'লগ বুকগুলো আবার অপরিশোধিত হবে।',
      destructive: true,
      fields: [FieldSpec('approval_remarks', 'বাতিলের কারণ', kind: FieldKind.multiline, required: true, help: 'কমপক্ষে ৩ অক্ষর লিখুন।')],
    ),
    ActionSpec(id: 'delete', label: 'বিল মুছুন', path: 'movement-log-book-payments/{id}', method: 'DELETE', icon: Icons.delete_outline, permission: _view, when: _canDelete, confirm: 'বিল মুছে যাবে, লগ বুকগুলো আবার অপরিশোধিত হবে।', destructive: true, closes: true),
  ],
  keywords: 'log book payment voucher bill monthly recommend approve লগ বুক বিল ভাউচার সুপারিশ অনুমোদন',
);

const _penaltyTypes = [Option('movement_overdue', 'মুভমেন্ট বন্ধ হয়নি'), Option('attendance_absent', 'অনুপস্থিতি')];
/// The day the fine is for: the absent day, or the day the movement began.
const _penaltyDate = 'absent_date|movement.from_datetime|created_at';

const _payMethods = [
  Option('cash', 'নগদ'),
  Option('bkash', 'bKash'),
  Option('nagad', 'Nagad'),
  Option('rocket', 'Rocket'),
  Option('bank', 'ব্যাংক'),
  Option('direct', 'সরাসরি'),
];
const _penaltySections = [
  SectionSpec('জরিমানা', values: [
    ValueSpec('penalty_type', 'কারণ', format: ValueFormat.status),
    ValueSpec(_penaltyDate, 'তারিখ', format: ValueFormat.date),
    ValueSpec('movement.purpose', 'মুভমেন্ট'),
    ValueSpec('movement.from_datetime', 'মুভমেন্ট শুরু', format: ValueFormat.dateTime),
    ValueSpec('overdue_days', 'কত দিন'),
    ValueSpec('fine_per_day', 'প্রতিদিন', format: ValueFormat.money),
    ValueSpec('total_fine', 'মোট', format: ValueFormat.money),
  ]),
  SectionSpec('পেমেন্ট', values: [
    ValueSpec('payment_method', 'মাধ্যম'),
    ValueSpec('sender_number', 'প্রেরকের নম্বর', format: ValueFormat.text),
    ValueSpec('transaction_id', 'TrxID', format: ValueFormat.text),
    ValueSpec('payment_submitted_at', 'জমার সময়', format: ValueFormat.dateTime),
    ValueSpec('admin_remarks', 'অফিসের মন্তব্য'),
  ]),
];

/// Only the office page sends who verified a payment.
const _penaltyAdminSections = [
  ..._penaltySections,
  SectionSpec('যাচাই', values: [
    ValueSpec('approver.name', 'যাচাই করেছেন'),
    ValueSpec('approved_at', 'যাচাইয়ের সময়', format: ValueFormat.dateTime),
  ]),
];

bool _notCleared(Record r) => r['status'] != 'approved';
bool _isSubmitted(Record r) => r['status'] == 'pending_verification';
bool _hasUnpaid(Record props) => (readPath(props, 'stats.unpaid_count') ?? 0) != 0;
bool _hasSubmitted(Record props) => (readPath(props, 'stats.pending_count') ?? 0) != 0;
bool _seesPenalties(Access access) => access.can(_approve) || access.can('movements.edit');

String _penaltyOption(Record row) => '${readFirst(row, employeeTitle) ?? row['id']} · ${money(row['total_fine'])} · ${date(readFirst(row, _penaltyDate))}';

const _adminNote = FieldSpec('admin_remarks', 'মন্তব্য');
const _unpaidIds = FieldSpec('ids', 'জরিমানা', kind: FieldKind.multiSelect, required: true, optionsFrom: 'unpaidPenalties', optionLabel: _penaltyOption);
const _submittedIds = FieldSpec('ids', 'জরিমানা', kind: FieldKind.multiSelect, required: true, optionsFrom: 'pendingPenalties', optionLabel: _penaltyOption);

/// Reads the bare rows: this page counts pages with `all_page`, so asking for
/// `page=2` would repeat the first rows. 500 is the largest page the server gives.
const penaltyAdminResource = ResourceSpec(
  id: 'movement-penalties',
  title: 'জরিমানা যাচাই',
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
    ValueSpec(_penaltyDate, 'তারিখ', format: ValueFormat.date),
    ValueSpec('penalty_type', 'কারণ', format: ValueFormat.status),
    ValueSpec('overdue_days', 'দিন'),
    ValueSpec('sender_number', 'প্রেরক', format: ValueFormat.text),
  ],
  query: {'per_page': 500},
  filters: [
    FieldSpec(
      'status',
      'অবস্থা',
      kind: FieldKind.select,
      options: [Option('unpaid', 'অপরিশোধিত'), Option('pending_verification', 'যাচাই বাকি'), Option('approved', 'নিষ্পত্তি হয়েছে'), Option('rejected', 'পেমেন্ট বাতিল')],
    ),
    FieldSpec('penalty_type', 'ধরন', kind: FieldKind.select, options: _penaltyTypes),
    branchFilter,
    FieldSpec('start_date', 'শুরুর তারিখ', kind: FieldKind.date),
    FieldSpec('end_date', 'শেষ তারিখ', kind: FieldKind.date),
  ],
  summary: [
    ValueSpec('stats.unpaid_count', 'অপরিশোধিত'),
    ValueSpec('stats.pending_count', 'যাচাই বাকি'),
    ValueSpec('stats.total_fine_amount', 'মোট জরিমানা', format: ValueFormat.money),
  ],
  sections: _penaltyAdminSections,
  actions: [
    ActionSpec(
      id: 'approve',
      label: 'পরিশোধ হয়েছে',
      path: 'movement-penalties/{id}/approve',
      permission: _approve,
      primary: true,
      when: _notCleared,
      fixed: {'action_type': 'paid'},
      confirm: 'জরিমানা পরিশোধিত হবে এবং কর্মীর ID খুলে যাবে।',
      fields: [
        FieldSpec('payment_method', 'মাধ্যম', kind: FieldKind.select, required: true, options: _payMethods, initialFrom: 'payment_method', initial: 'cash'),
        FieldSpec('sender_number', 'প্রেরকের নম্বর', initialFrom: 'sender_number', initial: 'Cash Payment'),
        FieldSpec('transaction_id', 'TrxID', initialFrom: 'transaction_id'),
        _adminNote,
      ],
    ),
    ActionSpec(id: 'waive', label: 'জরিমানা মওকুফ', path: 'movement-penalties/{id}/approve', icon: Icons.volunteer_activism_outlined, permission: _approve, when: _notCleared, fixed: {'action_type': 'waive'}, confirm: 'টাকা ছাড়াই কর্মীর ID খুলে যাবে।', fields: [_adminNote]),
    ActionSpec(
      id: 'reject',
      label: 'পেমেন্ট বাতিল',
      path: 'movement-penalties/{id}/reject',
      icon: Icons.close,
      permission: _approve,
      when: _isSubmitted,
      destructive: true,
      confirm: 'কর্মীকে আবার সঠিক পেমেন্ট তথ্য দিতে হবে।',
      fields: [FieldSpec('admin_remarks', 'বাতিলের কারণ', kind: FieldKind.multiline, required: true)],
    ),
  ],
  pageActions: [
    ActionSpec(id: 'sync', label: 'জরিমানা হালনাগাদ', path: 'movement-penalties/sync', icon: Icons.sync, permission: _approve, confirm: 'বন্ধ না করা মুভমেন্ট ও অনুপস্থিতির জরিমানা নতুন করে হিসাব হবে।'),
    ActionSpec(
      id: 'bulk-verify',
      label: 'জমা পেমেন্ট একসঙ্গে যাচাই',
      path: 'movement-penalties/bulk',
      icon: Icons.fact_check_outlined,
      permission: _approve,
      when: _hasSubmitted,
      fixed: {'action': 'paid'},
      fields: [_submittedIds, FieldSpec('payment_method', 'মাধ্যম', kind: FieldKind.select, options: _payMethods, initial: 'bkash'), _adminNote],
    ),
    ActionSpec(
      id: 'bulk-paid',
      label: 'একসঙ্গে পরিশোধিত করুন',
      path: 'movement-penalties/bulk',
      icon: Icons.done_all,
      permission: _approve,
      when: _hasUnpaid,
      fixed: {'action': 'paid'},
      fields: [_unpaidIds, FieldSpec('payment_method', 'মাধ্যম', kind: FieldKind.select, options: _payMethods, initial: 'cash'), _adminNote],
    ),
    ActionSpec(id: 'bulk-waive', label: 'একসঙ্গে মওকুফ', path: 'movement-penalties/bulk', icon: Icons.volunteer_activism_outlined, permission: _approve, when: _hasUnpaid, fixed: {'action': 'waive'}, confirm: 'টাকা ছাড়াই বাছাই করা কর্মীদের ID খুলে যাবে।', fields: [_unpaidIds, _adminNote]),
    ActionSpec(
      id: 'bulk-reject',
      label: 'জমা পেমেন্ট একসঙ্গে বাতিল',
      path: 'movement-penalties/bulk',
      icon: Icons.close,
      permission: _approve,
      when: _hasSubmitted,
      fixed: {'action': 'reject'},
      destructive: true,
      fields: [_submittedIds, FieldSpec('admin_remarks', 'বাতিলের কারণ', kind: FieldKind.multiline, required: true)],
    ),
  ],
  keywords: 'penalty fine approve waive bkash জরিমানা মওকুফ যাচাই পেমেন্ট',
);

const _penaltyId = FieldSpec('penalty_id', '', kind: FieldKind.hidden, required: true, initialFrom: 'id');

const _paymentFields = [
  FieldSpec('payment_method', 'মাধ্যম', kind: FieldKind.select, required: true, options: [Option('bkash', 'bKash'), Option('nagad', 'Nagad')], initial: 'bkash'),
  FieldSpec('sender_number', 'যে নম্বর থেকে টাকা পাঠিয়েছেন', required: true, initialFrom: 'sender_number|penalty.sender_number', help: '১১ সংখ্যার মোবাইল নম্বর, ইংরেজি সংখ্যায়।'),
  FieldSpec('transaction_id', 'TrxID', initialFrom: 'transaction_id|penalty.transaction_id'),
];

bool _hasPenalty(Record props) => props['penalty'] != null;

const myPenaltyResource = ResourceSpec(
  id: 'my-penalties',
  title: 'আমার জরিমানা',
  path: 'movement/penalty-payment',
  icon: Icons.payments_outlined,
  listProp: 'activePenalties',
  searchParam: null,
  titlePath: 'movement.purpose|absent_date',
  subtitlePaths: ['employee.branch.name'],
  statusPath: 'status',
  amountPath: 'total_fine',
  facts: [
    ValueSpec(_penaltyDate, 'তারিখ', format: ValueFormat.date),
    ValueSpec('penalty_type', 'কারণ', format: ValueFormat.status),
    ValueSpec('overdue_days', 'দিন'),
    ValueSpec('admin_remarks', 'অফিসের মন্তব্য'),
  ],
  summary: [
    ValueSpec('totalPayableAmount', 'মোট দিতে হবে', format: ValueFormat.money),
    ValueSpec('merchantNumbers.bkash', 'bKash মার্চেন্ট', format: ValueFormat.text),
    ValueSpec('merchantNumbers.nagad', 'Nagad মার্চেন্ট', format: ValueFormat.text),
  ],
  sections: _penaltySections,
  actions: [
    ActionSpec(
      id: 'pay',
      label: 'পেমেন্টের তথ্য দিন',
      path: 'movement/penalty-submit',
      icon: Icons.payments_outlined,
      primary: true,
      when: _notCleared,
      confirm: 'আগে মার্চেন্ট নম্বরে টাকা পাঠান, তারপর তথ্য দিন।',
      fields: [_penaltyId, ..._paymentFields],
    ),
  ],
  pageActions: [
    ActionSpec(
      id: 'pay-many',
      label: 'একসঙ্গে সব জরিমানার পেমেন্ট',
      path: 'movement/penalty-submit',
      icon: Icons.payments_outlined,
      when: _hasPenalty,
      confirm: 'আগে মার্চেন্ট নম্বরে মোট টাকা পাঠান, তারপর তথ্য দিন।',
      fields: [
        FieldSpec('penalty_id', '', kind: FieldKind.hidden, required: true, initialFrom: 'penalty.id'),
        FieldSpec('penalty_ids', 'জরিমানা', kind: FieldKind.multiSelect, required: true, optionsFrom: 'activePenalties', optionLabel: _penaltyOption, initialFrom: 'activePenalties'),
        ..._paymentFields,
      ],
    ),
  ],
  keywords: 'my penalty fine payment bkash nagad আমার জরিমানা পেমেন্ট',
);

const absentResolutionResource = ResourceSpec(
  id: 'absent-resolution',
  title: 'অনুপস্থিতির ব্যাখ্যা',
  path: 'movement/absent-resolution',
  icon: Icons.event_busy_outlined,
  listProp: 'penalties',
  searchParam: null,
  titlePath: 'absent_date',
  subtitlePaths: ['employee_name', 'branch_name'],
  amountPath: 'total_fine',
  facts: [ValueSpec('absent_date', 'অনুপস্থিতির তারিখ', format: ValueFormat.date), ValueSpec('total_fine', 'জরিমানা', format: ValueFormat.money)],
  actions: [
    ActionSpec(
      id: 'present',
      label: 'আমি উপস্থিত ছিলাম',
      path: 'movement/absent-resolution',
      icon: Icons.how_to_reg_outlined,
      primary: true,
      fixed: {'resolution_type': 'present'},
      fields: [
        _penaltyId,
        FieldSpec('check_in', 'প্রবেশের সময়', kind: FieldKind.time, required: true, initial: '09:00'),
        FieldSpec('check_out', 'বের হওয়ার সময়', kind: FieldKind.time, required: true, initial: '17:00'),
        FieldSpec('notes', 'মন্তব্য', kind: FieldKind.multiline),
      ],
    ),
    ActionSpec(
      id: 'absent',
      label: 'আমি অনুপস্থিত ছিলাম',
      path: 'movement/absent-resolution',
      icon: Icons.event_busy_outlined,
      fixed: {'resolution_type': 'absent_confirmed'},
      fields: [_penaltyId, FieldSpec('notes', 'মন্তব্য', kind: FieldKind.multiline)],
    ),
  ],
  keywords: 'absent resolution present অনুপস্থিত ব্যাখ্যা উপস্থিত',
);
