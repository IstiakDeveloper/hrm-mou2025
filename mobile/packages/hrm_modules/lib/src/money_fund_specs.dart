import 'dart:math';

import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

const _view = 'staff-fund.view';
const _create = 'staff-fund.create';
const _edit = 'staff-fund.edit';

const _money = ValueFormat.money;

/// The security fund expects a fresh UUID in every request body, and a const spec cannot hold one.
/// It is made when the body is encoded; a retry of the same form is stopped by the Idempotency-Key header.
class RequestUuid {
  const RequestUuid();

  String toJson() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}

const _requestKey = {'idempotency_key': RequestUuid()};

// ---------------------------------------------------------------- conditions

num _number(Object? value) => num.tryParse('${value ?? ''}'.replaceAll(',', '')) ?? 0;

Iterable<Map> _transactions(Record r) => r['transactions'] is List ? (r['transactions'] as List).whereType<Map>() : const [];

bool _hasPf(Record r) => _number(r['pf_balance']) > 0;
bool _hasOpening(Record r) => r['opening_transaction'] is Map;
bool _noOpening(Record r) => !_transactions(r).any((tx) => tx['transaction_type'] == 'opening_balance');
bool _hasManualPf(Record r) => _transactions(r).any((tx) => tx['transaction_type'] == 'manual');
bool _hasCorrectablePf(Record r) => _transactions(r).any((tx) => tx['can_correct'] == true);

bool _interestReady(Record r) => r['preview'] is Map && readPath(r, 'preview.already_posted') != true;

bool _gratuityDue(Record r) => readPath(r, 'calculation.eligible') == true && r['has_paid'] != true;

bool _fundOpen(Record r) => r['canEdit'] == true && r['status'] == 'open';
bool _hasReversible(Record r) => _fundOpen(r) && _transactions(r).any((tx) => tx['type'] != 'reversal' && tx['type'] != 'final_settlement');
bool _fundInterestDue(Record r) => r['canEdit'] == true && _number(readPath(r, 'summary.unposted_interest')) > 0;
bool _importFailed(Record r) => _number(readPath(r, 'result.failed')) > 0;

bool _finalPending(Record r) => r['canProcess'] == true && r['status'] == 'pending';

bool _mayLookUp(Access a) => a.can('employees.view') || a.can('attendance.view') || a.can('reports.view');
bool _mayImport(Access a) => a.canWrite(_create) || a.canWrite(_edit);

// ---------------------------------------------------------------- option labels

String _employeeLabel(Record r) => '${r['pin'] ?? ''} — ${r['name_en'] ?? r['name_bn'] ?? ''}';
String _pfEmployeeLabel(Record r) => '${r['label']} · ব্যালেন্স ${money(r['pf_balance'])}';
String _pfEntryLabel(Record r) => '${r['transaction_type_label']} · ${bn(r['payroll_period'] ?? r['transaction_date'] ?? '')} · নিজ ${money(r['employee_contribution'])} · প্রতিষ্ঠান ${money(r['employer_contribution'])}';

String _fundEntryLabel(Record r) {
  final type = switch (r['type']) { 'deposit' => 'জমা', 'refund' => 'ফেরত', 'interest' => 'সুদ', _ => '${r['type']}' };
  final amounts = [
    for (final key in const ['principal_credit', 'principal_debit', 'interest_credit', 'interest_debit'])
      if (_number(r[key]) != 0) money(r[key]),
  ];
  return '$type · ${date(r['transaction_date'])} · ${amounts.join(' + ')}';
}

// ---------------------------------------------------------------- own ledgers

const _pfTransactionFacts = [
  ValueSpec('payroll_period', 'বেতনের মাস'),
  ValueSpec('employee_contribution', 'নিজ অংশ', format: _money),
  ValueSpec('employer_contribution', 'প্রতিষ্ঠানের অংশ', format: _money),
  ValueSpec('debit_amount', 'উত্তোলন', format: _money),
  ValueSpec('balance_after', 'এরপর ব্যালেন্স', format: _money),
  ValueSpec('reference_no', 'রেফারেন্স'),
  ValueSpec('notes', 'মন্তব্য'),
];

const _dateRange = [
  FieldSpec('from', 'শুরুর তারিখ', kind: FieldKind.date),
  FieldSpec('to', 'শেষের তারিখ', kind: FieldKind.date),
];

const myPf = ResourceSpec(
  id: 'my-pf',
  title: 'আমার PF',
  path: 'employee/staff-fund/pf-ledger',
  icon: Icons.savings_outlined,
  listProp: 'transactions',
  titlePath: 'transaction_type_label',
  subtitlePaths: ['transaction_date'],
  amountPath: 'credit_amount',
  searchParam: null,
  facts: _pfTransactionFacts,
  filters: _dateRange,
  summary: [
    ValueSpec('employee.pf_balance', 'মোট ব্যালেন্স', format: _money),
    ValueSpec('employee.own_contribution', 'নিজ অংশ', format: _money),
    ValueSpec('employee.org_contribution', 'প্রতিষ্ঠানের অংশ', format: _money),
  ],
  keywords: 'my pf provident fund ledger statement balance আমার পিএফ ভবিষ্য তহবিল ব্যালেন্স',
);

const _gratuityRecordFacts = [
  ValueSpec('service_end_date', 'চাকরি শেষের তারিখ'),
  ValueSpec('completed_years', 'পূর্ণ বছর'),
  ValueSpec('basic_multiplier', 'মূল বেতনের গুণ'),
  ValueSpec('payment_date', 'পরিশোধের তারিখ'),
  ValueSpec('payment_reference', 'রেফারেন্স'),
];

const myGratuity = ResourceSpec(
  id: 'my-gratuity',
  title: 'আমার গ্র্যাচুইটি',
  path: 'employee/staff-fund/gratuity',
  icon: Icons.card_giftcard_outlined,
  listProp: 'tiers',
  titlePath: 'min_years',
  searchParam: null,
  facts: [
    ValueSpec('min_years', 'কমপক্ষে চাকরির বছর'),
    ValueSpec('basic_multiplier', 'প্রতি বছরে মূল বেতনের গুণ'),
  ],
  summary: [
    ValueSpec('calculation.gratuity_amount', 'আজকের হিসাবে পাওনা', format: _money),
    ValueSpec('calculation.completed_years', 'পূর্ণ বছর'),
    ValueSpec('calculation.basic_salary', 'মূল বেতন', format: _money),
    ValueSpec('calculation.eligible', 'পাওয়ার যোগ্য', format: ValueFormat.yesNo),
    ValueSpec('has_paid', 'পরিশোধ হয়েছে', format: ValueFormat.yesNo),
  ],
  filters: [FieldSpec('as_of', 'কোন তারিখ পর্যন্ত হিসাব', kind: FieldKind.date)],
  keywords: 'my gratuity entitlement আমার গ্র্যাচুইটি পাওনা',
);

const _fundTransactionFacts = [
  ValueSpec('transaction_date', 'তারিখ', format: ValueFormat.date),
  ValueSpec('principal_credit', 'আসল জমা', format: _money),
  ValueSpec('principal_debit', 'আসল ফেরত', format: _money),
  ValueSpec('interest_credit', 'সুদ জমা', format: _money),
  ValueSpec('interest_debit', 'সুদ ফেরত', format: _money),
  ValueSpec('reference_no', 'রসিদ / ভাউচার'),
  ValueSpec('notes', 'মন্তব্য'),
];

const mySecurityFund = ResourceSpec(
  id: 'my-security-fund',
  title: 'আমার সিকিউরিটি ফান্ড',
  path: 'employee/staff-fund/security-fund',
  icon: Icons.shield_outlined,
  listProp: 'transactions',
  titlePath: 'type',
  subtitlePaths: ['reference_no'],
  searchParam: null,
  facts: _fundTransactionFacts,
  summary: [
    ValueSpec('snapshot.principal', 'আসল জমা', format: _money),
    ValueSpec('snapshot.interest', 'সুদ', format: _money),
    ValueSpec('snapshot.total', 'মোট পাওনা', format: _money),
  ],
  filters: [FieldSpec('as_of', 'কোন তারিখ পর্যন্ত হিসাব', kind: FieldKind.date)],
  keywords: 'my security fund deposit interest আমার সিকিউরিটি ফান্ড জামানত সুদ',
);

// ---------------------------------------------------------------- PF

const _months = [
  Option(1, 'জানুয়ারি'),
  Option(2, 'ফেব্রুয়ারি'),
  Option(3, 'মার্চ'),
  Option(4, 'এপ্রিল'),
  Option(5, 'মে'),
  Option(6, 'জুন'),
  Option(7, 'জুলাই'),
  Option(8, 'আগস্ট'),
  Option(9, 'সেপ্টেম্বর'),
  Option(10, 'অক্টোবর'),
  Option(11, 'নভেম্বর'),
  Option(12, 'ডিসেম্বর'),
];

const _employeeHidden = FieldSpec('employee_id', 'কর্মী', kind: FieldKind.hidden, required: true, initialFrom: 'id');
const _ownShare = FieldSpec('employee_amount', 'নিজ অংশ', kind: FieldKind.money, required: true, min: 0);
const _orgShare = FieldSpec('employer_amount', 'প্রতিষ্ঠানের অংশ', kind: FieldKind.money, required: true, min: 0);
const _year = FieldSpec('year', 'বছর', kind: FieldKind.number, required: true, min: 2000, max: 2100);
const _month = FieldSpec('month', 'মাস', kind: FieldKind.select, required: true, options: _months);
const _reference = FieldSpec('reference_no', 'রেফারেন্স');
const _reason = FieldSpec('notes', 'কারণ / মন্তব্য', kind: FieldKind.multiline, required: true);
const _notes = FieldSpec('notes', 'মন্তব্য', kind: FieldKind.multiline);

const _pfOpening = ActionSpec(
  id: 'opening',
  label: 'শুরুর ব্যালেন্স লিখুন',
  path: 'provident-fund/opening-balance',
  icon: Icons.flag_outlined,
  permission: _edit,
  when: _noOpening,
  fields: [_employeeHidden, _ownShare, _orgShare, FieldSpec('transaction_date', 'তারিখ', kind: FieldKind.date, required: true, initial: 'today'), _reference, _notes],
  confirm: 'সিস্টেম চালুর আগের PF জমা এই কর্মীর ব্যালেন্সে যোগ হবে। একজনের জন্য একবারই লেখা যায়।',
);

const _pfManual = ActionSpec(
  id: 'manual',
  label: 'হাতে PF জমা লিখুন',
  path: 'provident-fund/manual',
  icon: Icons.add_card_outlined,
  permission: _edit,
  primary: true,
  fields: [_employeeHidden, _ownShare, _orgShare, _year, _month, _reference, _reason],
  confirm: 'বেতনের বাইরে এই PF জমা কর্মীর ব্যালেন্সে যোগ হবে।',
);

const _pfWithdraw = ActionSpec(
  id: 'withdraw',
  label: 'PF পরিশোধ লিখুন',
  path: 'provident-fund/withdrawals',
  icon: Icons.payments_outlined,
  permission: _edit,
  when: _hasPf,
  fields: [
    _employeeHidden,
    FieldSpec('amount', 'পরিশোধের পরিমাণ', kind: FieldKind.money, required: true, min: 1, initialFrom: 'pf_balance', help: 'বর্তমান ব্যালেন্সের বেশি দেওয়া যাবে না।'),
    FieldSpec('transaction_date', 'তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
    _reference,
    _reason,
  ],
  confirm: 'কর্মীকে PF-এর টাকা দেওয়া হয়েছে বলে লেখা হবে এবং তাঁর ব্যালেন্স কমে যাবে।',
);

const _pfTransfer = ActionSpec(
  id: 'transfer',
  label: 'পুরো PF অন্য কর্মীর নামে সরান',
  path: 'provident-fund/transfer',
  icon: Icons.swap_horiz,
  permission: _edit,
  destructive: true,
  when: _hasPf,
  // The only page that lists every active employee for a picker.
  formPath: 'loan-transfer/create',
  fields: [
    FieldSpec('from_employee_id', 'যাঁর কাছ থেকে', kind: FieldKind.hidden, required: true, initialFrom: 'id'),
    FieldSpec('to_employee_id', 'যাঁর নামে যাবে', kind: FieldKind.employee, required: true, optionsFrom: 'employees', optionLabel: _employeeLabel, help: 'এই কর্মীর PF লেজার খালি থাকতে হবে।'),
    FieldSpec('reason', 'কেন সরানো হচ্ছে', kind: FieldKind.multiline, required: true),
    FieldSpec('password', 'আপনার পাসওয়ার্ড', kind: FieldKind.password, required: true),
  ],
  confirm: 'এই কর্মীর PF-এর সব লেনদেন ও পুরো ব্যালেন্স অন্য কর্মীর নামে চলে যাবে। বেতনের কাগজ বদলাবে না।',
);

const _pfEditManual = ActionSpec(
  id: 'edit-manual',
  label: 'হাতে লেখা জমা সংশোধন',
  path: 'provident-fund/transactions/{transaction}',
  method: 'PUT',
  icon: Icons.edit_note,
  permission: _edit,
  when: _hasManualPf,
  fields: [
    FieldSpec('_type', '', kind: FieldKind.hidden, initial: 'manual'),
    FieldSpec('transaction', 'কোন জমা', kind: FieldKind.select, required: true, optionsFrom: 'transactions', optionLabel: _pfEntryLabel, dependsOn: '_type', optionParent: 'transaction_type'),
    _ownShare,
    _orgShare,
    _year,
    _month,
    _reference,
    _reason,
  ],
  confirm: 'বেছে নেওয়া জমার আগের তথ্য বদলে যাবে এবং PF ব্যালেন্স আবার হিসাব হবে।',
);

const _pfDeleteEntry = ActionSpec(
  id: 'delete-entry',
  label: 'PF জমা মুছুন',
  path: 'provident-fund/transactions/{transaction}',
  method: 'DELETE',
  icon: Icons.delete_outline,
  permission: _edit,
  destructive: true,
  when: _hasCorrectablePf,
  fields: [
    FieldSpec('_correctable', '', kind: FieldKind.hidden, initial: true),
    FieldSpec('transaction', 'কোন জমা', kind: FieldKind.select, required: true, optionsFrom: 'transactions', optionLabel: _pfEntryLabel, dependsOn: '_correctable', optionParent: 'can_correct'),
  ],
  confirm: 'বেছে নেওয়া জমাটি স্থায়ীভাবে মুছে যাবে এবং PF ব্যালেন্স কমে আবার হিসাব হবে।',
);

const _pfSections = [
  SectionSpec('ব্যালেন্স', values: [
    ValueSpec('pf_balance', 'মোট ব্যালেন্স', format: _money),
    ValueSpec('own_contribution', 'নিজ অংশ', format: _money),
    ValueSpec('org_contribution', 'প্রতিষ্ঠানের অংশ', format: _money),
    ValueSpec('totals.credits', 'মোট জমা', format: _money),
    ValueSpec('totals.debits', 'মোট উত্তোলন', format: _money),
    ValueSpec('branch', 'শাখা'),
    ValueSpec('department', 'বিভাগ'),
  ]),
  SectionSpec('PF লেজার', listPath: 'transactions', itemTitle: 'transaction_type_label', itemValues: [ValueSpec('transaction_date', 'তারিখ'), ..._pfTransactionFacts]),
];

const pfRegister = ResourceSpec(
  id: 'pf-register',
  title: 'PF রেজিস্টার',
  path: 'provident-fund',
  icon: Icons.menu_book_outlined,
  permission: _view,
  listProp: 'pfList',
  titlePath: 'label',
  subtitlePaths: ['branch', 'department'],
  statusPath: 'status',
  amountPath: 'pf_balance',
  facts: [
    ValueSpec('own_contribution', 'নিজ অংশ', format: _money),
    ValueSpec('org_contribution', 'প্রতিষ্ঠানের অংশ', format: _money),
    ValueSpec('has_opening', 'শুরুর ব্যালেন্স আছে', format: ValueFormat.yesNo),
  ],
  filters: [
    FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches'),
    FieldSpec('department_id', 'বিভাগ', kind: FieldKind.select, optionsFrom: 'departments'),
    FieldSpec('enrolled_only', 'শুধু PF চালু আছে যাঁদের', kind: FieldKind.toggle),
  ],
  detailPath: 'provident-fund/{id}/ledger',
  detailProp: 'employee',
  sections: _pfSections,
  actions: [
    _pfManual,
    _pfOpening,
    ActionSpec(
      id: 'edit-opening',
      label: 'শুরুর ব্যালেন্স সংশোধন',
      path: 'provident-fund/transactions/{opening_transaction.id}',
      method: 'PUT',
      icon: Icons.edit_outlined,
      permission: _edit,
      when: _hasOpening,
      fields: [
        _employeeHidden,
        FieldSpec('employee_amount', 'নিজ অংশ', kind: FieldKind.money, required: true, min: 0, initialFrom: 'opening_transaction.employee_amount'),
        FieldSpec('employer_amount', 'প্রতিষ্ঠানের অংশ', kind: FieldKind.money, required: true, min: 0, initialFrom: 'opening_transaction.employer_amount'),
        FieldSpec('transaction_date', 'তারিখ', kind: FieldKind.date, required: true, initialFrom: 'opening_transaction.transaction_date'),
        FieldSpec('reference_no', 'রেফারেন্স', initialFrom: 'opening_transaction.reference_no'),
        FieldSpec('notes', 'মন্তব্য', kind: FieldKind.multiline, initialFrom: 'opening_transaction.notes'),
      ],
      confirm: 'শুরুর ব্যালেন্স বদলে যাবে এবং PF ব্যালেন্স আবার হিসাব হবে।',
    ),
    _pfWithdraw,
    _pfEditManual,
    _pfTransfer,
    _pfDeleteEntry,
  ],
  keywords: 'pf provident fund register ledger পিএফ রেজিস্টার লেজার ভবিষ্য তহবিল',
);

/// The register lists only employees with a balance, so a first entry starts from employee search.
const pfEntry = ResourceSpec(
  id: 'pf-entry',
  title: 'PF এন্ট্রি (কর্মী খুঁজে)',
  path: 'employees/lookup',
  icon: Icons.person_search_outlined,
  permission: _edit,
  visible: _mayLookUp,
  listProp: 'items',
  query: {'for_pf': 1, 'limit': 50},
  searchParam: 'q',
  titlePath: 'name_bn|name_en',
  subtitlePaths: ['pin', 'name_en'],
  statusPath: 'status',
  facts: [ValueSpec('pin', 'PIN'), ValueSpec('pf_balance', 'PF ব্যালেন্স', format: _money)],
  detailPath: 'provident-fund/{id}/ledger',
  detailProp: 'employee',
  sections: _pfSections,
  actions: [_pfManual, _pfOpening],
  keywords: 'pf entry opening manual employee পিএফ এন্ট্রি শুরুর ব্যালেন্স জমা কর্মী',
);

const pfWithdrawals = ResourceSpec(
  id: 'pf-withdrawals',
  title: 'PF পরিশোধ',
  path: 'provident-fund/withdrawals',
  icon: Icons.payments_outlined,
  permission: _view,
  listProp: 'records',
  titlePath: 'employee_label',
  subtitlePaths: ['transaction_date', 'reference_no'],
  amountPath: 'debit_amount',
  facts: [
    ValueSpec('own_amount', 'নিজ অংশ', format: _money),
    ValueSpec('org_amount', 'প্রতিষ্ঠানের অংশ', format: _money),
    ValueSpec('notes', 'মন্তব্য'),
  ],
  create: ActionSpec(
    id: 'create',
    label: 'PF পরিশোধ',
    path: 'provident-fund/withdrawals',
    permission: _edit,
    formPath: 'provident-fund/withdrawals',
    fields: [
      FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'pfEmployees', optionLabel: _pfEmployeeLabel),
      FieldSpec('amount', 'পরিশোধের পরিমাণ', kind: FieldKind.money, required: true, min: 1, help: 'বর্তমান ব্যালেন্সের বেশি দেওয়া যাবে না।'),
      FieldSpec('transaction_date', 'তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
      _reference,
      _reason,
    ],
    confirm: 'কর্মীকে PF-এর টাকা দেওয়া হয়েছে বলে লেখা হবে এবং তাঁর ব্যালেন্স কমে যাবে।',
  ),
  keywords: 'pf withdrawal payment পিএফ পরিশোধ উত্তোলন',
);

const pfTransfers = ResourceSpec(
  id: 'pf-transfers',
  title: 'PF হস্তান্তরের ইতিহাস',
  path: 'provident-fund/transfer',
  icon: Icons.swap_horiz,
  permission: _view,
  listProp: 'history',
  titlePath: 'transfer_number',
  amountPath: 'amount',
  searchParam: null,
  facts: [
    ValueSpec('from_label', 'যাঁর কাছ থেকে'),
    ValueSpec('to_label', 'যাঁর কাছে'),
    ValueSpec('own_amount', 'নিজ অংশ', format: _money),
    ValueSpec('org_amount', 'প্রতিষ্ঠানের অংশ', format: _money),
    ValueSpec('transaction_count', 'লেনদেনের সংখ্যা'),
    ValueSpec('reason', 'কারণ'),
    ValueSpec('created_by', 'যিনি করেছেন'),
    ValueSpec('created_at', 'সময়'),
  ],
  keywords: 'pf transfer history পিএফ হস্তান্তর',
);

const pfInterestPreview = ResourceSpec(
  id: 'pf-interest-preview',
  title: 'PF সুদ হিসাব ও পোস্ট',
  path: 'provident-fund/interest',
  icon: Icons.calculate_outlined,
  permission: _edit,
  listProp: 'preview.rows',
  titlePath: 'label',
  amountPath: 'interest_total',
  searchParam: null,
  facts: [
    ValueSpec('pf_balance', 'PF ব্যালেন্স', format: _money),
    ValueSpec('own_amount', 'নিজ অংশে', format: _money),
    ValueSpec('org_amount', 'প্রতিষ্ঠানের অংশে', format: _money),
  ],
  summary: [
    ValueSpec('preview.year_label', 'অর্থবছর'),
    ValueSpec('preview.total_interest', 'মোট সুদ', format: _money),
    ValueSpec('preview.employee_count', 'কর্মী'),
    ValueSpec('preview.fund_total_before', 'এখন ফান্ডে', format: _money),
    ValueSpec('preview.expected_fund_total_after', 'সুদের পর ফান্ডে', format: _money),
    ValueSpec('preview.already_posted', 'আগেই পোস্ট হয়েছে', format: ValueFormat.yesNo),
  ],
  create: ActionSpec(
    id: 'preview',
    label: 'সুদ হিসাব করুন',
    path: 'provident-fund/interest/preview',
    icon: Icons.calculate_outlined,
    permission: _edit,
    formPath: 'provident-fund/interest',
    fields: [
      FieldSpec('year', 'অর্থবছর', kind: FieldKind.select, required: true, optionsFrom: 'fiscalYears', optionValue: 'value', initialFrom: 'formDefaults.year'),
      FieldSpec('total_interest', 'মোট সুদ', kind: FieldKind.money, required: true, min: 1, initialFrom: 'preview.total_interest', help: 'পূর্ণ টাকায় লিখুন।'),
      FieldSpec('transaction_date', 'পোস্টের তারিখ', kind: FieldKind.date, required: true, initialFrom: 'formDefaults.transaction_date'),
      FieldSpec('notes', 'মন্তব্য', kind: FieldKind.multiline, initialFrom: 'preview.notes'),
    ],
    confirm: 'এখানে শুধু হিসাব দেখা যাবে, কারও ব্যালেন্সে টাকা যোগ হবে না।',
  ),
  pageActions: [
    ActionSpec(
      id: 'post',
      label: 'সুদ পোস্ট করুন',
      path: 'provident-fund/interest',
      icon: Icons.publish_outlined,
      permission: _edit,
      when: _interestReady,
      fields: [
        FieldSpec('year', 'অর্থবছর', required: true, initialFrom: 'preview.year_label'),
        FieldSpec('total_interest', 'মোট সুদ', kind: FieldKind.money, required: true, min: 1, initialFrom: 'preview.total_interest'),
        FieldSpec('transaction_date', 'পোস্টের তারিখ', kind: FieldKind.date, required: true, initialFrom: 'preview.transaction_date'),
        FieldSpec('notes', 'মন্তব্য', kind: FieldKind.multiline, initialFrom: 'preview.notes'),
      ],
      confirm: 'হিসাব করা সুদ সব কর্মীর PF ব্যালেন্সে যোগ হবে, অর্ধেক নিজ অংশে ও অর্ধেক প্রতিষ্ঠানের অংশে।',
    ),
  ],
  keywords: 'pf interest preview post পিএফ সুদ হিসাব পোস্ট',
);

const pfInterestRuns = ResourceSpec(
  id: 'pf-interest-runs',
  title: 'পোস্ট করা PF সুদ',
  path: 'provident-fund/interest',
  icon: Icons.percent,
  permission: _view,
  listProp: 'pastRuns',
  titlePath: 'interest_year_label',
  amountPath: 'total_interest',
  searchParam: null,
  facts: [
    ValueSpec('employee_count', 'কর্মী'),
    ValueSpec('total_pf_balance', 'তখনকার মোট PF', format: _money),
    ValueSpec('transaction_date', 'তারিখ'),
    ValueSpec('created_by', 'যিনি করেছেন'),
    ValueSpec('created_at', 'সময়'),
    ValueSpec('notes', 'মন্তব্য'),
  ],
  actions: [
    ActionSpec(
      id: 'rollback',
      label: 'সুদ রোলব্যাক করুন',
      path: 'provident-fund/interest/{id}/rollback',
      icon: Icons.settings_backup_restore,
      permission: _edit,
      destructive: true,
      confirm: 'এই অর্থবছরে যোগ করা সুদ সব কর্মীর PF ব্যালেন্স থেকে বাদ যাবে।',
    ),
  ],
  keywords: 'pf interest posted rollback পিএফ সুদ রোলব্যাক',
);

const _summaryFilters = [
  FieldSpec('year', 'বছর', kind: FieldKind.number),
  FieldSpec('month', 'মাস', kind: FieldKind.select, options: _months),
  FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches'),
];

const pfSummary = ResourceSpec(
  id: 'pf-summary',
  title: 'PF ব্যালেন্সের সারসংক্ষেপ',
  path: 'provident-fund/summary',
  icon: Icons.summarize_outlined,
  permission: _view,
  listProp: 'balances',
  titlePath: 'employee_label',
  subtitlePaths: ['branch', 'department'],
  statusPath: 'status',
  amountPath: 'pf_balance',
  searchParam: null,
  facts: [ValueSpec('pf_enrolled', 'PF চালু আছে', format: ValueFormat.yesNo)],
  filters: [
    FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches'),
    FieldSpec('department_id', 'বিভাগ', kind: FieldKind.select, optionsFrom: 'departments'),
  ],
  keywords: 'pf summary balance পিএফ সারসংক্ষেপ ব্যালেন্স',
);

const pfMonthly = ResourceSpec(
  id: 'pf-monthly',
  title: 'মাসের PF জমা',
  path: 'provident-fund/summary',
  icon: Icons.calendar_month_outlined,
  permission: _view,
  listProp: 'monthly.rows',
  titlePath: 'transaction_type',
  amountPath: 'credits',
  searchParam: null,
  facts: [
    ValueSpec('count', 'কতটি জমা'),
    ValueSpec('employee_contribution', 'নিজ অংশ', format: _money),
    ValueSpec('employer_contribution', 'প্রতিষ্ঠানের অংশ', format: _money),
  ],
  summary: [
    ValueSpec('monthly.grand.employee_contribution', 'নিজ অংশ', format: _money),
    ValueSpec('monthly.grand.employer_contribution', 'প্রতিষ্ঠানের অংশ', format: _money),
    ValueSpec('monthly.grand.credits', 'মোট জমা', format: _money),
    ValueSpec('monthly.grand.debits', 'মোট উত্তোলন', format: _money),
  ],
  filters: _summaryFilters,
  keywords: 'pf monthly contribution মাসিক পিএফ জমা',
);

// ---------------------------------------------------------------- gratuity

const gratuityList = ResourceSpec(
  id: 'gratuity',
  title: 'গ্র্যাচুইটি পাওনা',
  path: 'gratuity',
  icon: Icons.card_giftcard_outlined,
  permission: _view,
  listProp: 'rows',
  titlePath: 'label',
  subtitlePaths: ['designation', 'branch'],
  statusPath: 'payment_state',
  amountPath: 'gratuity_amount',
  facts: [
    ValueSpec('eligible', 'পাওয়ার যোগ্য', format: ValueFormat.yesNo),
    ValueSpec('completed_years', 'পূর্ণ বছর'),
    ValueSpec('basic_salary', 'মূল বেতন', format: _money),
    ValueSpec('basic_multiplier', 'মূল বেতনের গুণ'),
    ValueSpec('service_end_date', 'হিসাবের তারিখ'),
  ],
  filters: [
    FieldSpec('as_of', 'কোন তারিখ পর্যন্ত হিসাব', kind: FieldKind.date),
    FieldSpec('eligibility', 'যোগ্যতা', kind: FieldKind.select, options: [Option('all', 'সব'), Option('eligible', 'যোগ্য'), Option('not_eligible', 'যোগ্য নয়')]),
    FieldSpec('payment_status', 'পরিশোধের অবস্থা', kind: FieldKind.select, options: [Option('all', 'সব'), Option('unpaid', 'অপরিশোধিত'), Option('pending', 'অপেক্ষমাণ'), Option('paid', 'পরিশোধিত')]),
    FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches'),
    FieldSpec('department_id', 'বিভাগ', kind: FieldKind.select, optionsFrom: 'departments'),
  ],
  detailPath: 'gratuity/{id}',
  detailProp: 'employee',
  sections: [
    SectionSpec('হিসাব', values: [
      ValueSpec('calculation.gratuity_amount', 'গ্র্যাচুইটির পরিমাণ', format: _money),
      ValueSpec('calculation.eligible', 'পাওয়ার যোগ্য', format: ValueFormat.yesNo),
      ValueSpec('calculation.completed_years', 'পূর্ণ বছর'),
      ValueSpec('calculation.basic_salary', 'মূল বেতন', format: _money),
      ValueSpec('calculation.basic_multiplier', 'মূল বেতনের গুণ'),
      ValueSpec('calculation.service_start', 'চাকরি শুরু'),
      ValueSpec('calculation.service_end', 'চাকরি শেষ'),
      ValueSpec('has_paid', 'এই মেয়াদে পরিশোধ হয়েছে', format: ValueFormat.yesNo),
    ]),
    SectionSpec('কর্মী', values: [
      ValueSpec('branch', 'শাখা'),
      ValueSpec('department', 'বিভাগ'),
      ValueSpec('joining_date', 'যোগদান'),
      ValueSpec('confirmation_date', 'স্থায়ীকরণ'),
      ValueSpec('employment_status', 'চাকরির অবস্থা', format: ValueFormat.status),
    ]),
    SectionSpec('পরিশোধের রেকর্ড', listPath: 'payments', itemTitle: 'payment_date', itemValues: [
      ValueSpec('gratuity_amount', 'পরিমাণ', format: _money),
      ..._gratuityRecordFacts,
      ValueSpec('status', 'অবস্থা', format: ValueFormat.status),
      ValueSpec('notes', 'মন্তব্য'),
    ]),
  ],
  actions: [
    ActionSpec(
      id: 'pay',
      label: 'গ্র্যাচুইটি পরিশোধ লিখুন',
      path: 'gratuity/{id}/payments',
      icon: Icons.payments_outlined,
      permission: _edit,
      primary: true,
      when: _gratuityDue,
      fields: [
        FieldSpec('as_of', 'চাকরি শেষের তারিখ', kind: FieldKind.date, required: true, initialFrom: 'filters.as_of'),
        FieldSpec('payment_date', 'পরিশোধের তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
        FieldSpec('payment_reference', 'রেফারেন্স / ভাউচার'),
        _reason,
      ],
      confirm: 'কর্মীকে গ্র্যাচুইটির টাকা দেওয়া হয়েছে বলে লেখা হবে এবং তালিকায় পরিশোধিত দেখাবে।',
    ),
  ],
  keywords: 'gratuity entitlement eligible গ্র্যাচুইটি পাওনা',
);

const gratuityPayments = ResourceSpec(
  id: 'gratuity-payments',
  title: 'গ্র্যাচুইটি পরিশোধ',
  path: 'gratuity/payments',
  icon: Icons.receipt_long_outlined,
  permission: _view,
  listProp: 'records',
  titlePath: 'employee_label',
  statusPath: 'status',
  amountPath: 'gratuity_amount',
  searchParam: null,
  facts: _gratuityRecordFacts,
  filters: [
    FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: [Option('calculated', 'হিসাব হয়েছে'), Option('approved', 'অনুমোদিত'), Option('paid', 'পরিশোধিত'), Option('cancelled', 'বাতিল')]),
  ],
  keywords: 'gratuity payment records গ্র্যাচুইটি পরিশোধ',
);

const gratuityRules = ResourceSpec(
  id: 'gratuity-rules',
  title: 'গ্র্যাচুইটির নিয়ম',
  path: 'gratuity/rules',
  icon: Icons.rule_outlined,
  permission: _view,
  listProp: 'tiers',
  titlePath: 'min_years',
  searchParam: null,
  facts: [
    ValueSpec('min_years', 'কমপক্ষে চাকরির বছর'),
    ValueSpec('basic_multiplier', 'প্রতি বছরে মূল বেতনের গুণ'),
  ],
  keywords: 'gratuity rules tiers গ্র্যাচুইটি নিয়ম',
);

// ---------------------------------------------------------------- security fund

const _depositFields = [
  FieldSpec('amount', 'জমার পরিমাণ', kind: FieldKind.money, required: true, min: 0.01, max: 99999999.99),
  FieldSpec('transaction_date', 'জমার তারিখ', kind: FieldKind.date, required: true, initial: 'today', help: 'আজকের পরের তারিখ দেওয়া যাবে না।'),
  FieldSpec('reference_no', 'রসিদ / ভাউচার নম্বর', help: 'খালি রাখলে নিজে থেকে তৈরি হবে।'),
  _notes,
];

const _fundAccountFacts = [
  ValueSpec('principal', 'আসল জমা', format: _money),
  ValueSpec('interest', 'মোট সুদ', format: _money),
  ValueSpec('unposted_interest', 'পোস্ট বাকি সুদ', format: _money),
  ValueSpec('opened_on', 'শুরু'),
  ValueSpec('review_required', 'যাচাই দরকার'),
];

const _fundSummary = [
  ValueSpec('summary.principal', 'মোট আসল', format: _money),
  ValueSpec('summary.posted_interest', 'পোস্ট করা সুদ', format: _money),
  ValueSpec('summary.unposted_interest', 'পোস্ট বাকি সুদ', format: _money),
  ValueSpec('summary.total', 'সর্বমোট', format: _money),
];

const securityFund = ResourceSpec(
  id: 'security-fund',
  title: 'সিকিউরিটি ফান্ড',
  path: 'security-fund',
  icon: Icons.shield_outlined,
  permission: _view,
  listProp: 'accounts',
  titlePath: 'name',
  subtitlePaths: ['pin', 'branch'],
  statusPath: 'status',
  amountPath: 'total|snapshot.total',
  facts: _fundAccountFacts,
  summary: _fundSummary,
  filters: [
    FieldSpec('as_of', 'কোন তারিখ পর্যন্ত হিসাব', kind: FieldKind.date),
    FieldSpec('status', 'অ্যাকাউন্ট', kind: FieldKind.select, options: [Option('open', 'চালু'), Option('closed', 'বন্ধ')]),
    FieldSpec('employee_status', 'কর্মীর অবস্থা', kind: FieldKind.select, options: [Option('active', 'সক্রিয়'), Option('inactive', 'নিষ্ক্রিয়')]),
    FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches'),
    FieldSpec('department_id', 'বিভাগ', kind: FieldKind.select, optionsFrom: 'departments'),
  ],
  detailPath: 'security-fund/{id}/ledger',
  detailProp: 'account',
  sections: [
    SectionSpec('ব্যালেন্স', values: [
      ValueSpec('snapshot.principal', 'আসল জমা', format: _money),
      ValueSpec('snapshot.posted_interest', 'পোস্ট করা সুদ', format: _money),
      ValueSpec('snapshot.unposted_interest', 'পোস্ট বাকি সুদ', format: _money),
      ValueSpec('snapshot.total', 'সর্বমোট', format: _money),
      ValueSpec('snapshot.eligible_principal', 'সুদ পাচ্ছে এমন আসল', format: _money),
      ValueSpec('snapshot.pending_principal', 'এক বছর হয়নি এমন আসল', format: _money),
      ValueSpec('snapshot.interest_as_of', 'যে তারিখ পর্যন্ত সুদ'),
    ]),
    SectionSpec('লেনদেন', listPath: 'transactions', itemTitle: 'type', itemValues: _fundTransactionFacts),
  ],
  actions: [
    ActionSpec(
      id: 'deposit',
      label: 'জমা নিন',
      path: 'security-fund/{id}/deposits',
      icon: Icons.add_card_outlined,
      permission: _edit,
      primary: true,
      when: _fundOpen,
      fields: _depositFields,
      fixed: _requestKey,
      confirm: 'এই টাকা কর্মীর সিকিউরিটি ফান্ডের আসলে যোগ হবে।',
    ),
    ActionSpec(
      id: 'refund',
      label: 'টাকা ফেরত দিন',
      path: 'security-fund/{id}/refunds',
      icon: Icons.payments_outlined,
      permission: _edit,
      when: _fundOpen,
      fields: [
        FieldSpec('principal', 'আসল ফেরত', kind: FieldKind.money, required: true, min: 0, max: 99999999.99, initial: 0),
        FieldSpec('interest', 'সুদ ফেরত', kind: FieldKind.money, required: true, min: 0, max: 99999999.99, initial: 0),
        FieldSpec('transaction_date', 'ফেরতের তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
        FieldSpec('reference_no', 'রসিদ / ভাউচার নম্বর', help: 'খালি রাখলে নিজে থেকে তৈরি হবে।'),
        _notes,
      ],
      fixed: _requestKey,
      confirm: 'কর্মীকে টাকা ফেরত দেওয়া হয়েছে বলে লেখা হবে। ফেরত দেওয়া আসলে আর সুদ হবে না।',
    ),
    ActionSpec(
      id: 'reverse',
      label: 'লেনদেন উল্টে দিন',
      path: 'security-fund/{id}/transactions/{transaction}/reverse',
      icon: Icons.undo,
      permission: _edit,
      destructive: true,
      when: _hasReversible,
      fields: [
        // Empty parent keeps reversal lines out of the list.
        FieldSpec('_original', '', kind: FieldKind.hidden),
        FieldSpec('transaction', 'কোন লেনদেন', kind: FieldKind.select, required: true, optionsFrom: 'transactions', optionLabel: _fundEntryLabel, dependsOn: '_original', optionParent: 'reversal_of_id'),
        FieldSpec('reason', 'কারণ', kind: FieldKind.multiline, required: true, help: 'কমপক্ষে ৫ অক্ষর লিখুন।'),
      ],
      confirm: 'মূল লেনদেন থেকে যাবে, তার বিপরীতে একটি উল্টো লেনদেন যোগ হয়ে ব্যালেন্স ঠিক হবে।',
    ),
  ],
  keywords: 'security fund deposit refund ledger সিকিউরিটি ফান্ড জামানত জমা ফেরত',
);

const securityFundNew = ResourceSpec(
  id: 'security-fund-new',
  title: 'নতুন সিকিউরিটি অ্যাকাউন্ট',
  path: 'security-fund/employees/lookup',
  icon: Icons.person_add_alt,
  permission: _create,
  listProp: 'items',
  titlePath: 'name',
  subtitlePaths: ['pin', 'designation', 'branch'],
  facts: [ValueSpec('pin', 'PIN'), ValueSpec('designation', 'পদবি'), ValueSpec('branch', 'শাখা')],
  actions: [
    ActionSpec(
      id: 'create',
      label: 'অ্যাকাউন্ট খুলে জমা নিন',
      path: 'security-fund',
      icon: Icons.add_card_outlined,
      permission: _create,
      primary: true,
      fields: [_employeeHidden, ..._depositFields],
      fixed: _requestKey,
      confirm: 'এই কর্মীর নামে সিকিউরিটি ফান্ড অ্যাকাউন্ট খোলা হবে এবং প্রথম জমা লেখা হবে।',
    ),
  ],
  keywords: 'security fund new account open সিকিউরিটি ফান্ড নতুন অ্যাকাউন্ট',
);

const securityFundInterest = ResourceSpec(
  id: 'security-fund-interest',
  title: 'সিকিউরিটি ফান্ডের সুদ',
  path: 'security-fund/interest',
  icon: Icons.percent,
  permission: _view,
  listProp: 'rows',
  titlePath: 'name',
  subtitlePaths: ['pin', 'branch'],
  amountPath: 'unposted_interest',
  searchParam: null,
  facts: [
    ValueSpec('principal', 'আসল জমা', format: _money),
    ValueSpec('posted_interest', 'পোস্ট করা সুদ', format: _money),
    ValueSpec('interest_as_of', 'যে তারিখ পর্যন্ত সুদ'),
    ValueSpec('review_required', 'যাচাই দরকার'),
  ],
  summary: [ValueSpec('cutoffDate', 'হিসাবের তারিখ'), ..._fundSummary],
  filters: [FieldSpec('cutoff_date', 'কোন তারিখ পর্যন্ত সুদ', kind: FieldKind.date)],
  pageActions: [
    ActionSpec(
      id: 'post',
      label: 'সুদ পোস্ট করুন',
      path: 'security-fund/interest',
      icon: Icons.publish_outlined,
      permission: _edit,
      when: _fundInterestDue,
      fields: [
        FieldSpec('fingerprint', '', kind: FieldKind.hidden, required: true, initialFrom: 'fingerprint'),
        FieldSpec('cutoff_date', '', kind: FieldKind.hidden, initialFrom: 'cutoffDate'),
      ],
      fixed: _requestKey,
      confirm: 'তালিকায় দেখানো পোস্ট বাকি সুদ সব চালু অ্যাকাউন্টে যোগ হবে। যেগুলোর যাচাই দরকার, সেগুলো বাদ থাকবে।',
    ),
  ],
  keywords: 'security fund interest post সিকিউরিটি ফান্ড সুদ পোস্ট',
);

const securityFundImport = ResourceSpec(
  id: 'security-fund-import',
  title: 'Excel থেকে সিকিউরিটি জমা',
  path: 'security-fund/import',
  icon: Icons.upload_file_outlined,
  permission: _view,
  visible: _mayImport,
  listProp: 'rows',
  titlePath: 'name|pin',
  subtitlePaths: ['pin', 'deposit_date'],
  statusPath: 'status',
  amountPath: 'amount',
  searchParam: null,
  facts: [ValueSpec('message', 'ফলাফল')],
  summary: [
    ValueSpec('result.imported', 'যোগ হয়েছে'),
    ValueSpec('result.skipped', 'বাদ পড়েছে'),
    ValueSpec('result.failed', 'সমস্যা হয়েছে'),
  ],
  filters: [
    FieldSpec('status', 'ফলাফল', kind: FieldKind.select, options: [Option('all', 'সব'), Option('imported', 'যোগ হয়েছে'), Option('skipped', 'বাদ পড়েছে'), Option('failed', 'সমস্যা হয়েছে')]),
  ],
  create: ActionSpec(
    id: 'upload',
    label: 'ফাইল আপলোড',
    path: 'security-fund/import',
    icon: Icons.upload_file_outlined,
    fields: [FieldSpec('file', 'Excel ফাইল (.xlsx)', kind: FieldKind.file, required: true, help: 'সর্বোচ্চ ১০ MB ও ২,০০০ সারি। আগে নমুনা ফাইল নামিয়ে নিন।')],
    confirm: 'ফাইলের প্রতিটি সঠিক সারি সঙ্গে সঙ্গে কর্মীর সিকিউরিটি ফান্ডে জমা হবে। একই তারিখ ও টাকার জমা দুবার হবে না।',
  ),
  pageActions: [
    ActionSpec(id: 'template', label: 'নমুনা ফাইল নামান', path: 'security-fund/import/template', method: 'GET', icon: Icons.download_outlined, download: true),
    ActionSpec(id: 'failures', label: 'সমস্যার সারিগুলো নামান', path: 'security-fund/import/{result.id}/failures', method: 'GET', icon: Icons.error_outline, download: true, when: _importFailed),
  ],
  keywords: 'security fund excel import upload সিকিউরিটি ফান্ড এক্সেল আপলোড',
);

// ---------------------------------------------------------------- final payment

const finalPayments = ResourceSpec(
  id: 'final-payments',
  title: 'চূড়ান্ত পাওনা',
  path: 'final-payments',
  icon: Icons.handshake_outlined,
  permission: _view,
  listProp: 'records',
  titlePath: 'employee.name_bn|employee.name_en',
  subtitlePaths: ['employee.pin', 'employee.designation.name'],
  statusPath: 'status',
  amountPath: 'net_payable',
  facts: [
    ValueSpec('separation.separation_date', 'চাকরি শেষ', format: ValueFormat.date),
    ValueSpec('pf_balance', 'PF', format: _money),
    ValueSpec('gratuity_amount', 'গ্র্যাচুইটি', format: _money),
    ValueSpec('loan_outstanding', 'ঋণ বাকি', format: _money),
    ValueSpec('payment_date', 'পরিশোধের তারিখ', format: ValueFormat.date),
  ],
  filters: [
    FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: [Option('all', 'সব'), Option('pending', 'অপেক্ষমাণ'), Option('paid', 'পরিশোধিত')]),
    FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches'),
  ],
  detailPath: 'final-payments/{id}',
  detailProp: 'finalPayment',
  sections: [
    SectionSpec('পাওনা', values: [
      ValueSpec('breakdown.components.pf_refund', 'PF ফেরত', format: _money),
      ValueSpec('breakdown.components.gratuity_payable', 'গ্র্যাচুইটি', format: _money),
      ValueSpec('security_principal', 'সিকিউরিটি ফান্ডের আসল', format: _money),
      ValueSpec('security_interest', 'সিকিউরিটি ফান্ডের সুদ', format: _money),
      ValueSpec('breakdown.components.loan_recovery', 'ঋণ বাবদ কাটা', format: _money),
      ValueSpec('net_payable', 'হাতে পাবেন', format: _money),
    ]),
    SectionSpec('কর্মী ও চাকরি শেষ', values: [
      ValueSpec('employee.pin', 'PIN'),
      ValueSpec('employee.designation.name', 'পদবি'),
      ValueSpec('employee.department.name', 'বিভাগ'),
      ValueSpec('employee.branch.name', 'শাখা'),
      ValueSpec('separation.separation_date', 'চাকরি শেষের তারিখ', format: ValueFormat.date),
      ValueSpec('separation.reason', 'কারণ'),
      ValueSpec('breakdown.gratuity.completed_years', 'পূর্ণ বছর'),
    ]),
    SectionSpec('পরিশোধ', values: [
      ValueSpec('payment_date', 'পরিশোধের তারিখ', format: ValueFormat.date),
      ValueSpec('payer.name', 'যিনি পরিশোধ করেছেন'),
      ValueSpec('notes', 'মন্তব্য'),
    ]),
    SectionSpec('ঋণ থেকে কাটা', listPath: 'breakdown.loans', itemTitle: 'loan_number', itemValues: [ValueSpec('outstanding_balance|outstanding', 'বাকি', format: _money)]),
    SectionSpec('যেসব হিসাব মেটানো হয়েছে', listPath: 'settlementDetails.items', itemTitle: 'label'),
  ],
  actions: [
    ActionSpec(
      id: 'mark-paid',
      label: 'পরিশোধ হয়েছে লিখুন',
      path: 'final-payments/{id}/mark-paid',
      icon: Icons.payments_outlined,
      permission: _edit,
      primary: true,
      when: _finalPending,
      fields: [
        FieldSpec('payment_date', 'পরিশোধের তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
        _notes,
      ],
      confirm: 'PF, গ্র্যাচুইটি ও সিকিউরিটি ফান্ডের হিসাব মিটে যাবে, ঋণের বাকি কেটে নেওয়া হবে এবং চূড়ান্ত পাওনা পরিশোধিত হবে। এরপর আর বদলানো যাবে না।',
    ),
    ActionSpec(
      id: 'refresh',
      label: 'আবার হিসাব করুন',
      path: 'final-payments/{id}/refresh',
      icon: Icons.refresh,
      permission: _edit,
      when: _finalPending,
      confirm: 'সর্বশেষ PF, গ্র্যাচুইটি, সিকিউরিটি ফান্ড ও ঋণ ধরে পাওনা আবার হিসাব হবে।',
    ),
    ActionSpec(
      id: 'statement',
      label: 'হিসাব বিবরণী দেখুন',
      path: 'employee-financial-statement/print?employee_id={employee_id}',
      method: 'GET',
      icon: Icons.print_outlined,
      permission: _view,
      download: true,
    ),
  ],
  keywords: 'final payment settlement separation চূড়ান্ত পাওনা পরিশোধ চাকরি শেষ',
);

const finalPaymentNew = ResourceSpec(
  id: 'final-payment-new',
  title: 'চূড়ান্ত পাওনা তৈরি',
  path: 'final-payments/employees/lookup',
  icon: Icons.person_search_outlined,
  permission: _edit,
  listProp: 'items',
  query: {'limit': 50},
  searchParam: 'q',
  titlePath: 'name_bn|name_en',
  subtitlePaths: ['pin', 'name_en'],
  statusPath: 'status',
  facts: [ValueSpec('pin', 'PIN'), ValueSpec('separation_date', 'চাকরি শেষের তারিখ', format: ValueFormat.date)],
  actions: [
    ActionSpec(
      id: 'generate',
      label: 'চূড়ান্ত পাওনা তৈরি করুন',
      path: 'final-payments/generate',
      icon: Icons.calculate_outlined,
      permission: _edit,
      primary: true,
      fields: [_employeeHidden],
      confirm: 'এই কর্মীর PF, গ্র্যাচুইটি, সিকিউরিটি ফান্ড ও ঋণ মিলিয়ে চূড়ান্ত পাওনার হিসাব তৈরি হবে। এখনই কোনো টাকা পরিশোধ হবে না।',
    ),
  ],
  keywords: 'generate final payment inactive employee চূড়ান্ত পাওনা তৈরি সাবেক কর্মী',
);

const financialStatement = ResourceSpec(
  id: 'financial-statement',
  title: 'কর্মীর আর্থিক বিবরণী',
  path: 'employee-financial-statement/lookup',
  icon: Icons.request_quote_outlined,
  permission: _view,
  listProp: 'items',
  query: {'limit': 100},
  searchParam: 'q',
  titlePath: 'name_bn|name_en',
  subtitlePaths: ['pin', 'designation', 'branch'],
  statusPath: 'status',
  facts: [ValueSpec('department', 'বিভাগ'), ValueSpec('joining_date', 'যোগদান')],
  detailPath: 'employee-financial-statement?employee_id={id}',
  detailProp: 'statement',
  sections: [
    SectionSpec('মোট হিসাব', values: [
      ValueSpec('summary.gross_entitlement', 'মোট পাওনা', format: _money),
      ValueSpec('summary.total_deductions', 'মোট কাটা', format: _money),
      ValueSpec('summary.net_payable', 'নিট পাওনা', format: _money),
    ]),
    SectionSpec('PF', values: [
      ValueSpec('pf.balance', 'ব্যালেন্স', format: _money),
      ValueSpec('pf.own_contribution', 'নিজ অংশ', format: _money),
      ValueSpec('pf.org_contribution', 'প্রতিষ্ঠানের অংশ', format: _money),
    ]),
    SectionSpec('গ্র্যাচুইটি', values: [
      ValueSpec('gratuity.amount', 'পরিমাণ', format: _money),
      ValueSpec('gratuity.eligible', 'পাওয়ার যোগ্য', format: ValueFormat.yesNo),
      ValueSpec('gratuity.completed_years', 'পূর্ণ বছর'),
      ValueSpec('gratuity.already_paid', 'আগেই পরিশোধ হয়েছে', format: ValueFormat.yesNo),
    ]),
    SectionSpec('সিকিউরিটি ফান্ড', values: [
      ValueSpec('security_fund.principal', 'আসল জমা', format: _money),
      ValueSpec('security_fund.interest', 'সুদ', format: _money),
      ValueSpec('security_fund.total', 'মোট', format: _money),
    ]),
    SectionSpec('চাকরি', values: [
      ValueSpec('employee.joining_date', 'যোগদান'),
      ValueSpec('employee.confirmation_date', 'স্থায়ীকরণ'),
      ValueSpec('employee.separation_date', 'চাকরি শেষ'),
      ValueSpec('employee.basic_salary', 'মূল বেতন', format: _money),
      ValueSpec('employee.gross_salary', 'মোট বেতন', format: _money),
      ValueSpec('existing_record.status', 'চূড়ান্ত পাওনার অবস্থা', format: ValueFormat.status),
    ]),
    SectionSpec('চালু ঋণ', listPath: 'loans.items', itemTitle: 'loan_number', itemValues: [
      ValueSpec('type_label', 'ধরন'),
      ValueSpec('principal_amount', 'ঋণের পরিমাণ', format: _money),
      ValueSpec('paid_amount', 'পরিশোধ', format: _money),
      ValueSpec('outstanding_balance', 'বাকি', format: _money),
    ]),
  ],
  actions: [
    ActionSpec(
      id: 'print',
      label: 'বিবরণী প্রিন্ট করুন',
      path: 'employee-financial-statement/print?employee_id={id}',
      method: 'GET',
      icon: Icons.print_outlined,
      permission: _view,
      primary: true,
      download: true,
    ),
  ],
  keywords: 'employee financial statement pf gratuity loan আর্থিক বিবরণী হিসাব কর্মী',
);
