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
String _pfEmployeeLabel(Record r) => '${r['label']} · Balance ${money(r['pf_balance'])}';
String _pfEntryLabel(Record r) => '${r['transaction_type_label']} · ${r['payroll_period'] ?? r['transaction_date'] ?? ''} · Own ${money(r['employee_contribution'])} · Organization ${money(r['employer_contribution'])}';

String _fundEntryLabel(Record r) {
  final type = switch (r['type']) { 'deposit' => 'Deposit', 'refund' => 'Refund', 'interest' => 'Interest', _ => '${r['type']}' };
  final amounts = [
    for (final key in const ['principal_credit', 'principal_debit', 'interest_credit', 'interest_debit'])
      if (_number(r[key]) != 0) money(r[key]),
  ];
  return '$type · ${date(r['transaction_date'])} · ${amounts.join(' + ')}';
}

// ---------------------------------------------------------------- own ledgers

const _pfTransactionFacts = [
  ValueSpec('payroll_period', 'Salary Month'),
  ValueSpec('employee_contribution', 'Own Share', format: _money),
  ValueSpec('employer_contribution', 'Organization Share', format: _money),
  ValueSpec('debit_amount', 'Withdrawal', format: _money),
  ValueSpec('balance_after', 'Balance After', format: _money),
  ValueSpec('reference_no', 'Reference'),
  ValueSpec('notes', 'Remarks'),
];

const _dateRange = [
  FieldSpec('from', 'Start Date', kind: FieldKind.date),
  FieldSpec('to', 'End Date', kind: FieldKind.date),
];

const myPf = ResourceSpec(
  id: 'my-pf',
  title: 'My PF',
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
    ValueSpec('employee.pf_balance', 'Total Balance', format: _money),
    ValueSpec('employee.own_contribution', 'Own Share', format: _money),
    ValueSpec('employee.org_contribution', 'Organization Share', format: _money),
  ],
  keywords: 'my pf provident fund ledger statement balance আমার পিএফ ভবিষ্য তহবিল ব্যালেন্স',
);

const _gratuityRecordFacts = [
  ValueSpec('service_end_date', 'Service End Date'),
  ValueSpec('completed_years', 'Completed Years'),
  ValueSpec('basic_multiplier', 'Times of Basic Salary'),
  ValueSpec('payment_date', 'Payment Date'),
  ValueSpec('payment_reference', 'Reference'),
];

const myGratuity = ResourceSpec(
  id: 'my-gratuity',
  title: 'My Gratuity',
  path: 'employee/staff-fund/gratuity',
  icon: Icons.card_giftcard_outlined,
  listProp: 'tiers',
  titlePath: 'min_years',
  searchParam: null,
  facts: [
    ValueSpec('min_years', 'Minimum Service Years'),
    ValueSpec('basic_multiplier', 'Times of Basic per Year'),
  ],
  summary: [
    ValueSpec('calculation.gratuity_amount', 'Payable as of Today', format: _money),
    ValueSpec('calculation.completed_years', 'Completed Years'),
    ValueSpec('calculation.basic_salary', 'Basic Salary', format: _money),
    ValueSpec('calculation.eligible', 'Eligible', format: ValueFormat.yesNo),
    ValueSpec('has_paid', 'Paid', format: ValueFormat.yesNo),
  ],
  filters: [FieldSpec('as_of', 'Calculate Up To', kind: FieldKind.date)],
  keywords: 'my gratuity entitlement আমার গ্র্যাচুইটি পাওনা',
);

const _fundTransactionFacts = [
  ValueSpec('transaction_date', 'Date', format: ValueFormat.date),
  ValueSpec('principal_credit', 'Principal Deposited', format: _money),
  ValueSpec('principal_debit', 'Principal Refunded', format: _money),
  ValueSpec('interest_credit', 'Interest Added', format: _money),
  ValueSpec('interest_debit', 'Interest Refunded', format: _money),
  ValueSpec('reference_no', 'Receipt / Voucher'),
  ValueSpec('notes', 'Remarks'),
];

const mySecurityFund = ResourceSpec(
  id: 'my-security-fund',
  title: 'My Security Fund',
  path: 'employee/staff-fund/security-fund',
  icon: Icons.shield_outlined,
  listProp: 'transactions',
  titlePath: 'type',
  subtitlePaths: ['reference_no'],
  searchParam: null,
  facts: _fundTransactionFacts,
  summary: [
    ValueSpec('snapshot.principal', 'Principal Deposited', format: _money),
    ValueSpec('snapshot.interest', 'Interest', format: _money),
    ValueSpec('snapshot.total', 'Total Receivable', format: _money),
  ],
  filters: [FieldSpec('as_of', 'Calculate Up To', kind: FieldKind.date)],
  keywords: 'my security fund deposit interest আমার সিকিউরিটি ফান্ড জামানত সুদ',
);

// ---------------------------------------------------------------- PF

const _months = [
  Option(1, 'January'),
  Option(2, 'February'),
  Option(3, 'March'),
  Option(4, 'April'),
  Option(5, 'May'),
  Option(6, 'June'),
  Option(7, 'July'),
  Option(8, 'August'),
  Option(9, 'September'),
  Option(10, 'October'),
  Option(11, 'November'),
  Option(12, 'December'),
];

const _employeeHidden = FieldSpec('employee_id', 'Employee', kind: FieldKind.hidden, required: true, initialFrom: 'id');
const _ownShare = FieldSpec('employee_amount', 'Own Share', kind: FieldKind.money, required: true, min: 0);
const _orgShare = FieldSpec('employer_amount', 'Organization Share', kind: FieldKind.money, required: true, min: 0);
const _year = FieldSpec('year', 'Year', kind: FieldKind.number, required: true, min: 2000, max: 2100);
const _month = FieldSpec('month', 'Month', kind: FieldKind.select, required: true, options: _months);
const _reference = FieldSpec('reference_no', 'Reference');
const _reason = FieldSpec('notes', 'Reason / Remarks', kind: FieldKind.multiline, required: true);
const _notes = FieldSpec('notes', 'Remarks', kind: FieldKind.multiline);

const _pfOpening = ActionSpec(
  id: 'opening',
  label: 'Add Opening Balance',
  path: 'provident-fund/opening-balance',
  icon: Icons.flag_outlined,
  permission: _edit,
  when: _noOpening,
  fields: [_employeeHidden, _ownShare, _orgShare, FieldSpec('transaction_date', 'Date', kind: FieldKind.date, required: true, initial: 'today'), _reference, _notes],
  confirm: 'PF saved before the system started will be added to the balance. This can be done once per employee.',
);

const _pfManual = ActionSpec(
  id: 'manual',
  label: 'Add Manual PF Deposit',
  path: 'provident-fund/manual',
  icon: Icons.add_card_outlined,
  permission: _edit,
  primary: true,
  fields: [_employeeHidden, _ownShare, _orgShare, _year, _month, _reference, _reason],
  confirm: 'This PF deposit outside payroll will be added to the balance of the employee.',
);

const _pfWithdraw = ActionSpec(
  id: 'withdraw',
  label: 'Record PF Payment',
  path: 'provident-fund/withdrawals',
  icon: Icons.payments_outlined,
  permission: _edit,
  when: _hasPf,
  fields: [
    _employeeHidden,
    FieldSpec('amount', 'Payment Amount', kind: FieldKind.money, required: true, min: 1, initialFrom: 'pf_balance', help: 'Cannot exceed the current balance.'),
    FieldSpec('transaction_date', 'Date', kind: FieldKind.date, required: true, initial: 'today'),
    _reference,
    _reason,
  ],
  confirm: 'The PF amount will be recorded as paid to the employee and the balance reduced.',
);

const _pfTransfer = ActionSpec(
  id: 'transfer',
  label: 'Transfer Full PF to Another Employee',
  path: 'provident-fund/transfer',
  icon: Icons.swap_horiz,
  permission: _edit,
  destructive: true,
  when: _hasPf,
  // The only page that lists every active employee for a picker.
  formPath: 'loan-transfer/create',
  fields: [
    FieldSpec('from_employee_id', 'From Employee', kind: FieldKind.hidden, required: true, initialFrom: 'id'),
    FieldSpec('to_employee_id', 'To Employee', kind: FieldKind.employee, required: true, optionsFrom: 'employees', optionLabel: _employeeLabel, help: 'The PF ledger of this employee must be empty.'),
    FieldSpec('reason', 'Reason for Transfer', kind: FieldKind.multiline, required: true),
    FieldSpec('password', 'Your Password', kind: FieldKind.password, required: true),
  ],
  confirm: 'All PF transactions and the full balance of this employee will move to the other employee. Payslips will not change.',
);

const _pfEditManual = ActionSpec(
  id: 'edit-manual',
  label: 'Edit Manual Deposit',
  path: 'provident-fund/transactions/{transaction}',
  method: 'PUT',
  icon: Icons.edit_note,
  permission: _edit,
  when: _hasManualPf,
  fields: [
    FieldSpec('_type', '', kind: FieldKind.hidden, initial: 'manual'),
    FieldSpec('transaction', 'Deposit', kind: FieldKind.select, required: true, optionsFrom: 'transactions', optionLabel: _pfEntryLabel, dependsOn: '_type', optionParent: 'transaction_type'),
    _ownShare,
    _orgShare,
    _year,
    _month,
    _reference,
    _reason,
  ],
  confirm: 'The selected deposit will be changed and the PF balance recalculated.',
);

const _pfDeleteEntry = ActionSpec(
  id: 'delete-entry',
  label: 'Delete PF Deposit',
  path: 'provident-fund/transactions/{transaction}',
  method: 'DELETE',
  icon: Icons.delete_outline,
  permission: _edit,
  destructive: true,
  when: _hasCorrectablePf,
  fields: [
    FieldSpec('_correctable', '', kind: FieldKind.hidden, initial: true),
    FieldSpec('transaction', 'Deposit', kind: FieldKind.select, required: true, optionsFrom: 'transactions', optionLabel: _pfEntryLabel, dependsOn: '_correctable', optionParent: 'can_correct'),
  ],
  confirm: 'The selected deposit will be permanently deleted and the PF balance recalculated.',
);

const _pfSections = [
  SectionSpec('Balance', values: [
    ValueSpec('pf_balance', 'Total Balance', format: _money),
    ValueSpec('own_contribution', 'Own Share', format: _money),
    ValueSpec('org_contribution', 'Organization Share', format: _money),
    ValueSpec('totals.credits', 'Total Deposit', format: _money),
    ValueSpec('totals.debits', 'Total Withdrawal', format: _money),
    ValueSpec('branch', 'Branch'),
    ValueSpec('department', 'Department'),
  ]),
  SectionSpec('PF Ledger', listPath: 'transactions', itemTitle: 'transaction_type_label', itemValues: [ValueSpec('transaction_date', 'Date'), ..._pfTransactionFacts]),
];

const pfRegister = ResourceSpec(
  id: 'pf-register',
  title: 'PF Register',
  path: 'provident-fund',
  icon: Icons.menu_book_outlined,
  permission: _view,
  listProp: 'pfList',
  titlePath: 'label',
  subtitlePaths: ['branch', 'department'],
  statusPath: 'status',
  amountPath: 'pf_balance',
  facts: [
    ValueSpec('own_contribution', 'Own Share', format: _money),
    ValueSpec('org_contribution', 'Organization Share', format: _money),
    ValueSpec('has_opening', 'Has Opening Balance', format: ValueFormat.yesNo),
  ],
  filters: [
    FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches'),
    FieldSpec('department_id', 'Department', kind: FieldKind.select, optionsFrom: 'departments'),
    FieldSpec('enrolled_only', 'PF enabled only', kind: FieldKind.toggle),
  ],
  detailPath: 'provident-fund/{id}/ledger',
  detailProp: 'employee',
  sections: _pfSections,
  actions: [
    _pfManual,
    _pfOpening,
    ActionSpec(
      id: 'edit-opening',
      label: 'Edit Opening Balance',
      path: 'provident-fund/transactions/{opening_transaction.id}',
      method: 'PUT',
      icon: Icons.edit_outlined,
      permission: _edit,
      when: _hasOpening,
      fields: [
        _employeeHidden,
        FieldSpec('employee_amount', 'Own Share', kind: FieldKind.money, required: true, min: 0, initialFrom: 'opening_transaction.employee_amount'),
        FieldSpec('employer_amount', 'Organization Share', kind: FieldKind.money, required: true, min: 0, initialFrom: 'opening_transaction.employer_amount'),
        FieldSpec('transaction_date', 'Date', kind: FieldKind.date, required: true, initialFrom: 'opening_transaction.transaction_date'),
        FieldSpec('reference_no', 'Reference', initialFrom: 'opening_transaction.reference_no'),
        FieldSpec('notes', 'Remarks', kind: FieldKind.multiline, initialFrom: 'opening_transaction.notes'),
      ],
      confirm: 'The opening balance will be changed and the PF balance recalculated.',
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
  title: 'PF Entry (find employee)',
  path: 'employees/lookup',
  icon: Icons.person_search_outlined,
  permission: _edit,
  visible: _mayLookUp,
  listProp: 'items',
  query: {'for_pf': 1, 'limit': 50},
  searchParam: 'q',
  titlePath: 'name_en|name_bn',
  subtitlePaths: ['pin', 'name_en'],
  statusPath: 'status',
  facts: [ValueSpec('pin', 'PIN'), ValueSpec('pf_balance', 'PF Balance', format: _money)],
  detailPath: 'provident-fund/{id}/ledger',
  detailProp: 'employee',
  sections: _pfSections,
  actions: [_pfManual, _pfOpening],
  keywords: 'pf entry opening manual employee পিএফ এন্ট্রি শুরুর ব্যালেন্স জমা কর্মী',
);

const pfWithdrawals = ResourceSpec(
  id: 'pf-withdrawals',
  title: 'PF Payments',
  path: 'provident-fund/withdrawals',
  icon: Icons.payments_outlined,
  permission: _view,
  listProp: 'records',
  titlePath: 'employee_label',
  subtitlePaths: ['transaction_date', 'reference_no'],
  amountPath: 'debit_amount',
  facts: [
    ValueSpec('own_amount', 'Own Share', format: _money),
    ValueSpec('org_amount', 'Organization Share', format: _money),
    ValueSpec('notes', 'Remarks'),
  ],
  create: ActionSpec(
    id: 'create',
    label: 'PF Payment',
    path: 'provident-fund/withdrawals',
    permission: _edit,
    formPath: 'provident-fund/withdrawals',
    fields: [
      FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, required: true, optionsFrom: 'pfEmployees', optionLabel: _pfEmployeeLabel),
      FieldSpec('amount', 'Payment Amount', kind: FieldKind.money, required: true, min: 1, help: 'Cannot exceed the current balance.'),
      FieldSpec('transaction_date', 'Date', kind: FieldKind.date, required: true, initial: 'today'),
      _reference,
      _reason,
    ],
    confirm: 'The PF amount will be recorded as paid to the employee and the balance reduced.',
  ),
  keywords: 'pf withdrawal payment পিএফ পরিশোধ উত্তোলন',
);

const pfTransfers = ResourceSpec(
  id: 'pf-transfers',
  title: 'PF Transfer History',
  path: 'provident-fund/transfer',
  icon: Icons.swap_horiz,
  permission: _view,
  listProp: 'history',
  titlePath: 'transfer_number',
  amountPath: 'amount',
  searchParam: null,
  facts: [
    ValueSpec('from_label', 'From Employee'),
    ValueSpec('to_label', 'To Employee'),
    ValueSpec('own_amount', 'Own Share', format: _money),
    ValueSpec('org_amount', 'Organization Share', format: _money),
    ValueSpec('transaction_count', 'Transactions'),
    ValueSpec('reason', 'Reason'),
    ValueSpec('created_by', 'Done By'),
    ValueSpec('created_at', 'Time'),
  ],
  keywords: 'pf transfer history পিএফ হস্তান্তর',
);

const pfInterestPreview = ResourceSpec(
  id: 'pf-interest-preview',
  title: 'PF Interest Calculation & Posting',
  path: 'provident-fund/interest',
  icon: Icons.calculate_outlined,
  permission: _edit,
  listProp: 'preview.rows',
  titlePath: 'label',
  amountPath: 'interest_total',
  searchParam: null,
  facts: [
    ValueSpec('pf_balance', 'PF Balance', format: _money),
    ValueSpec('own_amount', 'To Own Share', format: _money),
    ValueSpec('org_amount', 'To Organization Share', format: _money),
  ],
  summary: [
    ValueSpec('preview.year_label', 'Financial Year'),
    ValueSpec('preview.total_interest', 'Total Interest', format: _money),
    ValueSpec('preview.employee_count', 'Employees'),
    ValueSpec('preview.fund_total_before', 'Current Fund', format: _money),
    ValueSpec('preview.expected_fund_total_after', 'Fund After Interest', format: _money),
    ValueSpec('preview.already_posted', 'Already Posted', format: ValueFormat.yesNo),
  ],
  create: ActionSpec(
    id: 'preview',
    label: 'Calculate Interest',
    path: 'provident-fund/interest/preview',
    icon: Icons.calculate_outlined,
    permission: _edit,
    formPath: 'provident-fund/interest',
    fields: [
      FieldSpec('year', 'Financial Year', kind: FieldKind.select, required: true, optionsFrom: 'fiscalYears', optionValue: 'value', initialFrom: 'formDefaults.year'),
      FieldSpec('total_interest', 'Total Interest', kind: FieldKind.money, required: true, min: 1, initialFrom: 'preview.total_interest', help: 'Enter a whole taka amount.'),
      FieldSpec('transaction_date', 'Posting Date', kind: FieldKind.date, required: true, initialFrom: 'formDefaults.transaction_date'),
      FieldSpec('notes', 'Remarks', kind: FieldKind.multiline, initialFrom: 'preview.notes'),
    ],
    confirm: 'This only shows the calculation. No balance will change.',
  ),
  pageActions: [
    ActionSpec(
      id: 'post',
      label: 'Post Interest',
      path: 'provident-fund/interest',
      icon: Icons.publish_outlined,
      permission: _edit,
      when: _interestReady,
      fields: [
        FieldSpec('year', 'Financial Year', required: true, initialFrom: 'preview.year_label'),
        FieldSpec('total_interest', 'Total Interest', kind: FieldKind.money, required: true, min: 1, initialFrom: 'preview.total_interest'),
        FieldSpec('transaction_date', 'Posting Date', kind: FieldKind.date, required: true, initialFrom: 'preview.transaction_date'),
        FieldSpec('notes', 'Remarks', kind: FieldKind.multiline, initialFrom: 'preview.notes'),
      ],
      confirm: 'The calculated interest will be added to every PF balance, half to the own share and half to the organization share.',
    ),
  ],
  keywords: 'pf interest preview post পিএফ সুদ হিসাব পোস্ট',
);

const pfInterestRuns = ResourceSpec(
  id: 'pf-interest-runs',
  title: 'Posted PF Interest',
  path: 'provident-fund/interest',
  icon: Icons.percent,
  permission: _view,
  listProp: 'pastRuns',
  titlePath: 'interest_year_label',
  amountPath: 'total_interest',
  searchParam: null,
  facts: [
    ValueSpec('employee_count', 'Employees'),
    ValueSpec('total_pf_balance', 'Total PF at That Time', format: _money),
    ValueSpec('transaction_date', 'Date'),
    ValueSpec('created_by', 'Done By'),
    ValueSpec('created_at', 'Time'),
    ValueSpec('notes', 'Remarks'),
  ],
  actions: [
    ActionSpec(
      id: 'rollback',
      label: 'Roll Back Interest',
      path: 'provident-fund/interest/{id}/rollback',
      icon: Icons.settings_backup_restore,
      permission: _edit,
      destructive: true,
      confirm: 'The interest added for this financial year will be removed from every PF balance.',
    ),
  ],
  keywords: 'pf interest posted rollback পিএফ সুদ রোলব্যাক',
);

const _summaryFilters = [
  FieldSpec('year', 'Year', kind: FieldKind.number),
  FieldSpec('month', 'Month', kind: FieldKind.select, options: _months),
  FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches'),
];

const pfSummary = ResourceSpec(
  id: 'pf-summary',
  title: 'PF Balance Summary',
  path: 'provident-fund/summary',
  icon: Icons.summarize_outlined,
  permission: _view,
  listProp: 'balances',
  titlePath: 'employee_label',
  subtitlePaths: ['branch', 'department'],
  statusPath: 'status',
  amountPath: 'pf_balance',
  searchParam: null,
  facts: [ValueSpec('pf_enrolled', 'PF Enabled', format: ValueFormat.yesNo)],
  filters: [
    FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches'),
    FieldSpec('department_id', 'Department', kind: FieldKind.select, optionsFrom: 'departments'),
  ],
  keywords: 'pf summary balance পিএফ সারসংক্ষেপ ব্যালেন্স',
);

const pfMonthly = ResourceSpec(
  id: 'pf-monthly',
  title: 'Monthly PF Deposits',
  path: 'provident-fund/summary',
  icon: Icons.calendar_month_outlined,
  permission: _view,
  listProp: 'monthly.rows',
  titlePath: 'transaction_type',
  amountPath: 'credits',
  searchParam: null,
  facts: [
    ValueSpec('count', 'Deposits'),
    ValueSpec('employee_contribution', 'Own Share', format: _money),
    ValueSpec('employer_contribution', 'Organization Share', format: _money),
  ],
  summary: [
    ValueSpec('monthly.grand.employee_contribution', 'Own Share', format: _money),
    ValueSpec('monthly.grand.employer_contribution', 'Organization Share', format: _money),
    ValueSpec('monthly.grand.credits', 'Total Deposit', format: _money),
    ValueSpec('monthly.grand.debits', 'Total Withdrawal', format: _money),
  ],
  filters: _summaryFilters,
  keywords: 'pf monthly contribution মাসিক পিএফ জমা',
);

// ---------------------------------------------------------------- gratuity

const gratuityList = ResourceSpec(
  id: 'gratuity',
  title: 'Gratuity Payable',
  path: 'gratuity',
  icon: Icons.card_giftcard_outlined,
  permission: _view,
  listProp: 'rows',
  titlePath: 'label',
  subtitlePaths: ['designation', 'branch'],
  statusPath: 'payment_state',
  amountPath: 'gratuity_amount',
  facts: [
    ValueSpec('eligible', 'Eligible', format: ValueFormat.yesNo),
    ValueSpec('completed_years', 'Completed Years'),
    ValueSpec('basic_salary', 'Basic Salary', format: _money),
    ValueSpec('basic_multiplier', 'Times of Basic Salary'),
    ValueSpec('service_end_date', 'Calculation Date'),
  ],
  filters: [
    FieldSpec('as_of', 'Calculate Up To', kind: FieldKind.date),
    FieldSpec('eligibility', 'Eligibility', kind: FieldKind.select, options: [Option('all', 'All'), Option('eligible', 'Eligible'), Option('not_eligible', 'Not Eligible')]),
    FieldSpec('payment_status', 'Payment Status', kind: FieldKind.select, options: [Option('all', 'All'), Option('unpaid', 'Unpaid'), Option('pending', 'Pending'), Option('paid', 'Paid')]),
    FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches'),
    FieldSpec('department_id', 'Department', kind: FieldKind.select, optionsFrom: 'departments'),
  ],
  detailPath: 'gratuity/{id}',
  detailProp: 'employee',
  sections: [
    SectionSpec('Calculation', values: [
      ValueSpec('calculation.gratuity_amount', 'Gratuity Amount', format: _money),
      ValueSpec('calculation.eligible', 'Eligible', format: ValueFormat.yesNo),
      ValueSpec('calculation.completed_years', 'Completed Years'),
      ValueSpec('calculation.basic_salary', 'Basic Salary', format: _money),
      ValueSpec('calculation.basic_multiplier', 'Times of Basic Salary'),
      ValueSpec('calculation.service_start', 'Service Start'),
      ValueSpec('calculation.service_end', 'Service End'),
      ValueSpec('has_paid', 'Paid for This Period', format: ValueFormat.yesNo),
    ]),
    SectionSpec('Employee', values: [
      ValueSpec('branch', 'Branch'),
      ValueSpec('department', 'Department'),
      ValueSpec('joining_date', 'Joining'),
      ValueSpec('confirmation_date', 'Confirmation'),
      ValueSpec('employment_status', 'Employment Status', format: ValueFormat.status),
    ]),
    SectionSpec('Payment Records', listPath: 'payments', itemTitle: 'payment_date', itemValues: [
      ValueSpec('gratuity_amount', 'Quantity', format: _money),
      ..._gratuityRecordFacts,
      ValueSpec('status', 'Status', format: ValueFormat.status),
      ValueSpec('notes', 'Remarks'),
    ]),
  ],
  actions: [
    ActionSpec(
      id: 'pay',
      label: 'Record Gratuity Payment',
      path: 'gratuity/{id}/payments',
      icon: Icons.payments_outlined,
      permission: _edit,
      primary: true,
      when: _gratuityDue,
      fields: [
        FieldSpec('as_of', 'Service End Date', kind: FieldKind.date, required: true, initialFrom: 'filters.as_of'),
        FieldSpec('payment_date', 'Payment Date', kind: FieldKind.date, required: true, initial: 'today'),
        FieldSpec('payment_reference', 'Reference / Voucher'),
        _reason,
      ],
      confirm: 'The gratuity will be recorded as paid to the employee and shown as paid in the list.',
    ),
  ],
  keywords: 'gratuity entitlement eligible গ্র্যাচুইটি পাওনা',
);

const gratuityPayments = ResourceSpec(
  id: 'gratuity-payments',
  title: 'Gratuity Payments',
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
    FieldSpec('status', 'Status', kind: FieldKind.select, options: [Option('calculated', 'Calculated'), Option('approved', 'Approved'), Option('paid', 'Paid'), Option('cancelled', 'Cancelled')]),
  ],
  keywords: 'gratuity payment records গ্র্যাচুইটি পরিশোধ',
);

const gratuityRules = ResourceSpec(
  id: 'gratuity-rules',
  title: 'Gratuity Rules',
  path: 'gratuity/rules',
  icon: Icons.rule_outlined,
  permission: _view,
  listProp: 'tiers',
  titlePath: 'min_years',
  searchParam: null,
  facts: [
    ValueSpec('min_years', 'Minimum Service Years'),
    ValueSpec('basic_multiplier', 'Times of Basic per Year'),
  ],
  keywords: 'gratuity rules tiers গ্র্যাচুইটি নিয়ম',
);

// ---------------------------------------------------------------- security fund

const _depositFields = [
  FieldSpec('amount', 'Deposit Amount', kind: FieldKind.money, required: true, min: 0.01, max: 99999999.99),
  FieldSpec('transaction_date', 'Deposit Date', kind: FieldKind.date, required: true, initial: 'today', help: 'Future dates are not allowed.'),
  FieldSpec('reference_no', 'Receipt / Voucher Number', help: 'Created automatically if left blank.'),
  _notes,
];

const _fundAccountFacts = [
  ValueSpec('principal', 'Principal Deposited', format: _money),
  ValueSpec('interest', 'Total Interest', format: _money),
  ValueSpec('unposted_interest', 'Unposted Interest', format: _money),
  ValueSpec('opened_on', 'Start'),
  ValueSpec('review_required', 'Needs Review'),
];

const _fundSummary = [
  ValueSpec('summary.principal', 'Total Principal', format: _money),
  ValueSpec('summary.posted_interest', 'Posted Interest', format: _money),
  ValueSpec('summary.unposted_interest', 'Unposted Interest', format: _money),
  ValueSpec('summary.total', 'Grand Total', format: _money),
];

const securityFund = ResourceSpec(
  id: 'security-fund',
  title: 'Security Fund',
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
    FieldSpec('as_of', 'Calculate Up To', kind: FieldKind.date),
    FieldSpec('status', 'Account', kind: FieldKind.select, options: [Option('open', 'Open'), Option('closed', 'Closed')]),
    FieldSpec('employee_status', 'Employee Status', kind: FieldKind.select, options: [Option('active', 'Active'), Option('inactive', 'Inactive')]),
    FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches'),
    FieldSpec('department_id', 'Department', kind: FieldKind.select, optionsFrom: 'departments'),
  ],
  detailPath: 'security-fund/{id}/ledger',
  detailProp: 'account',
  sections: [
    SectionSpec('Balance', values: [
      ValueSpec('snapshot.principal', 'Principal Deposited', format: _money),
      ValueSpec('snapshot.posted_interest', 'Posted Interest', format: _money),
      ValueSpec('snapshot.unposted_interest', 'Unposted Interest', format: _money),
      ValueSpec('snapshot.total', 'Grand Total', format: _money),
      ValueSpec('snapshot.eligible_principal', 'Interest-Earning Principal', format: _money),
      ValueSpec('snapshot.pending_principal', 'Principal Under One Year', format: _money),
      ValueSpec('snapshot.interest_as_of', 'Interest Up To'),
    ]),
    SectionSpec('Transactions', listPath: 'transactions', itemTitle: 'type', itemValues: _fundTransactionFacts),
  ],
  actions: [
    ActionSpec(
      id: 'deposit',
      label: 'Receive Deposit',
      path: 'security-fund/{id}/deposits',
      icon: Icons.add_card_outlined,
      permission: _edit,
      primary: true,
      when: _fundOpen,
      fields: _depositFields,
      fixed: _requestKey,
      confirm: 'The amount will be added to the security fund principal of the employee.',
    ),
    ActionSpec(
      id: 'refund',
      label: 'Refund',
      path: 'security-fund/{id}/refunds',
      icon: Icons.payments_outlined,
      permission: _edit,
      when: _fundOpen,
      fields: [
        FieldSpec('principal', 'Principal Refunded', kind: FieldKind.money, required: true, min: 0, max: 99999999.99, initial: 0),
        FieldSpec('interest', 'Interest Refunded', kind: FieldKind.money, required: true, min: 0, max: 99999999.99, initial: 0),
        FieldSpec('transaction_date', 'Return Date', kind: FieldKind.date, required: true, initial: 'today'),
        FieldSpec('reference_no', 'Receipt / Voucher Number', help: 'Created automatically if left blank.'),
        _notes,
      ],
      fixed: _requestKey,
      confirm: 'The amount will be recorded as refunded to the employee. Refunded principal earns no more interest.',
    ),
    ActionSpec(
      id: 'reverse',
      label: 'Reverse Transaction',
      path: 'security-fund/{id}/transactions/{transaction}/reverse',
      icon: Icons.undo,
      permission: _edit,
      destructive: true,
      when: _hasReversible,
      fields: [
        // Empty parent keeps reversal lines out of the list.
        FieldSpec('_original', '', kind: FieldKind.hidden),
        FieldSpec('transaction', 'Transaction', kind: FieldKind.select, required: true, optionsFrom: 'transactions', optionLabel: _fundEntryLabel, dependsOn: '_original', optionParent: 'reversal_of_id'),
        FieldSpec('reason', 'Reason', kind: FieldKind.multiline, required: true, help: 'Enter at least 5 characters.'),
      ],
      confirm: 'The original transaction stays, and an opposite transaction is added to correct the balance.',
    ),
  ],
  keywords: 'security fund deposit refund ledger সিকিউরিটি ফান্ড জামানত জমা ফেরত',
);

const securityFundNew = ResourceSpec(
  id: 'security-fund-new',
  title: 'New Security Account',
  path: 'security-fund/employees/lookup',
  icon: Icons.person_add_alt,
  permission: _create,
  listProp: 'items',
  titlePath: 'name',
  subtitlePaths: ['pin', 'designation', 'branch'],
  facts: [ValueSpec('pin', 'PIN'), ValueSpec('designation', 'Designation'), ValueSpec('branch', 'Branch')],
  actions: [
    ActionSpec(
      id: 'create',
      label: 'Open Account & Receive Deposit',
      path: 'security-fund',
      icon: Icons.add_card_outlined,
      permission: _create,
      primary: true,
      fields: [_employeeHidden, ..._depositFields],
      fixed: _requestKey,
      confirm: 'A security fund account will be opened for this employee and the first deposit recorded.',
    ),
  ],
  keywords: 'security fund new account open সিকিউরিটি ফান্ড নতুন অ্যাকাউন্ট',
);

const securityFundInterest = ResourceSpec(
  id: 'security-fund-interest',
  title: 'Security Fund Interest',
  path: 'security-fund/interest',
  icon: Icons.percent,
  permission: _view,
  listProp: 'rows',
  titlePath: 'name',
  subtitlePaths: ['pin', 'branch'],
  amountPath: 'unposted_interest',
  searchParam: null,
  facts: [
    ValueSpec('principal', 'Principal Deposited', format: _money),
    ValueSpec('posted_interest', 'Posted Interest', format: _money),
    ValueSpec('interest_as_of', 'Interest Up To'),
    ValueSpec('review_required', 'Needs Review'),
  ],
  summary: [ValueSpec('cutoffDate', 'Calculation Date'), ..._fundSummary],
  filters: [FieldSpec('cutoff_date', 'Interest Up To Date', kind: FieldKind.date)],
  pageActions: [
    ActionSpec(
      id: 'post',
      label: 'Post Interest',
      path: 'security-fund/interest',
      icon: Icons.publish_outlined,
      permission: _edit,
      when: _fundInterestDue,
      fields: [
        FieldSpec('fingerprint', '', kind: FieldKind.hidden, required: true, initialFrom: 'fingerprint'),
        FieldSpec('cutoff_date', '', kind: FieldKind.hidden, initialFrom: 'cutoffDate'),
      ],
      fixed: _requestKey,
      confirm: 'The unposted interest shown will be added to all open accounts. Accounts that need review are skipped.',
    ),
  ],
  keywords: 'security fund interest post সিকিউরিটি ফান্ড সুদ পোস্ট',
);

const securityFundImport = ResourceSpec(
  id: 'security-fund-import',
  title: 'Security Deposits from Excel',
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
  facts: [ValueSpec('message', 'Result')],
  summary: [
    ValueSpec('result.imported', 'Imported'),
    ValueSpec('result.skipped', 'Skipped'),
    ValueSpec('result.failed', 'Failed'),
  ],
  filters: [
    FieldSpec('status', 'Result', kind: FieldKind.select, options: [Option('all', 'All'), Option('imported', 'Imported'), Option('skipped', 'Skipped'), Option('failed', 'Failed')]),
  ],
  create: ActionSpec(
    id: 'upload',
    label: 'Upload File',
    path: 'security-fund/import',
    icon: Icons.upload_file_outlined,
    fields: [FieldSpec('file', 'Excel File (.xlsx)', kind: FieldKind.file, required: true, help: 'Maximum 10 MB and 2,000 rows. Download the sample file first.')],
    confirm: 'Every valid row will be deposited to the security fund right away. The same date and amount is not added twice.',
  ),
  pageActions: [
    ActionSpec(id: 'template', label: 'Download Sample File', path: 'security-fund/import/template', method: 'GET', icon: Icons.download_outlined, download: true),
    ActionSpec(id: 'failures', label: 'Download Failed Rows', path: 'security-fund/import/{result.id}/failures', method: 'GET', icon: Icons.error_outline, download: true, when: _importFailed),
  ],
  keywords: 'security fund excel import upload সিকিউরিটি ফান্ড এক্সেল আপলোড',
);

// ---------------------------------------------------------------- final payment

const finalPayments = ResourceSpec(
  id: 'final-payments',
  title: 'Final Settlements',
  path: 'final-payments',
  icon: Icons.handshake_outlined,
  permission: _view,
  listProp: 'records',
  titlePath: 'employee.name_en|employee.name_bn',
  subtitlePaths: ['employee.pin', 'employee.designation.name'],
  statusPath: 'status',
  amountPath: 'net_payable',
  facts: [
    ValueSpec('separation.separation_date', 'Service End', format: ValueFormat.date),
    ValueSpec('pf_balance', 'PF', format: _money),
    ValueSpec('gratuity_amount', 'Gratuity', format: _money),
    ValueSpec('loan_outstanding', 'Loan Due', format: _money),
    ValueSpec('payment_date', 'Payment Date', format: ValueFormat.date),
  ],
  filters: [
    FieldSpec('status', 'Status', kind: FieldKind.select, options: [Option('all', 'All'), Option('pending', 'Pending'), Option('paid', 'Paid')]),
    FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches'),
  ],
  detailPath: 'final-payments/{id}',
  detailProp: 'finalPayment',
  sections: [
    SectionSpec('Receivable', values: [
      ValueSpec('breakdown.components.pf_refund', 'PF Refund', format: _money),
      ValueSpec('breakdown.components.gratuity_payable', 'Gratuity', format: _money),
      ValueSpec('security_principal', 'Security Fund Principal', format: _money),
      ValueSpec('security_interest', 'Security Fund Interest', format: _money),
      ValueSpec('breakdown.components.loan_recovery', 'Deducted for Loan', format: _money),
      ValueSpec('net_payable', 'Net Amount to Receive', format: _money),
    ]),
    SectionSpec('Employee & Separation', values: [
      ValueSpec('employee.pin', 'PIN'),
      ValueSpec('employee.designation.name', 'Designation'),
      ValueSpec('employee.department.name', 'Department'),
      ValueSpec('employee.branch.name', 'Branch'),
      ValueSpec('separation.separation_date', 'Service End Date', format: ValueFormat.date),
      ValueSpec('separation.reason', 'Reason'),
      ValueSpec('breakdown.gratuity.completed_years', 'Completed Years'),
    ]),
    SectionSpec('Payment', values: [
      ValueSpec('payment_date', 'Payment Date', format: ValueFormat.date),
      ValueSpec('payer.name', 'Paid By'),
      ValueSpec('notes', 'Remarks'),
    ]),
    SectionSpec('Deducted for Loan', listPath: 'breakdown.loans', itemTitle: 'loan_number', itemValues: [ValueSpec('outstanding_balance|outstanding', 'Pending', format: _money)]),
    SectionSpec('Settled Accounts', listPath: 'settlementDetails.items', itemTitle: 'label'),
  ],
  actions: [
    ActionSpec(
      id: 'mark-paid',
      label: 'Mark as Paid',
      path: 'final-payments/{id}/mark-paid',
      icon: Icons.payments_outlined,
      permission: _edit,
      primary: true,
      when: _finalPending,
      fields: [
        FieldSpec('payment_date', 'Payment Date', kind: FieldKind.date, required: true, initial: 'today'),
        _notes,
      ],
      confirm: 'PF, gratuity and security fund will be settled, loan dues deducted and the final settlement marked as paid. It cannot be changed afterwards.',
    ),
    ActionSpec(
      id: 'refresh',
      label: 'Recalculate',
      path: 'final-payments/{id}/refresh',
      icon: Icons.refresh,
      permission: _edit,
      when: _finalPending,
      confirm: 'The payable amount will be recalculated from the latest PF, gratuity, security fund and loan data.',
    ),
    ActionSpec(
      id: 'statement',
      label: 'Print Statement',
      path: 'employee-financial-statement/print?employee_id={employee_id}',
      method: 'GET',
      icon: Icons.print_outlined,
      permission: _view,
      print: PrintOptions(),
    ),
  ],
  keywords: 'final payment settlement separation চূড়ান্ত পাওনা পরিশোধ চাকরি শেষ',
);

const finalPaymentNew = ResourceSpec(
  id: 'final-payment-new',
  title: 'Create Final Settlement',
  path: 'final-payments/employees/lookup',
  icon: Icons.person_search_outlined,
  permission: _edit,
  listProp: 'items',
  query: {'limit': 50},
  searchParam: 'q',
  titlePath: 'name_en|name_bn',
  subtitlePaths: ['pin', 'name_en'],
  statusPath: 'status',
  facts: [ValueSpec('pin', 'PIN'), ValueSpec('separation_date', 'Service End Date', format: ValueFormat.date)],
  actions: [
    ActionSpec(
      id: 'generate',
      label: 'Create Final Settlement',
      path: 'final-payments/generate',
      icon: Icons.calculate_outlined,
      permission: _edit,
      primary: true,
      fields: [_employeeHidden],
      confirm: 'A final settlement will be calculated from the PF, gratuity, security fund and loans of this employee. No money is paid yet.',
    ),
  ],
  keywords: 'generate final payment inactive employee চূড়ান্ত পাওনা তৈরি সাবেক কর্মী',
);

const financialStatement = ResourceSpec(
  id: 'financial-statement',
  title: 'Employee Financial Statement',
  path: 'employee-financial-statement/lookup',
  icon: Icons.request_quote_outlined,
  permission: _view,
  listProp: 'items',
  query: {'limit': 100},
  searchParam: 'q',
  titlePath: 'name_en|name_bn',
  subtitlePaths: ['pin', 'designation', 'branch'],
  statusPath: 'status',
  facts: [ValueSpec('department', 'Department'), ValueSpec('joining_date', 'Joining')],
  detailPath: 'employee-financial-statement?employee_id={id}',
  detailProp: 'statement',
  sections: [
    SectionSpec('Total Accounts', values: [
      ValueSpec('summary.gross_entitlement', 'Total Receivable', format: _money),
      ValueSpec('summary.total_deductions', 'Total Deduction', format: _money),
      ValueSpec('summary.net_payable', 'Net Payable', format: _money),
    ]),
    SectionSpec('PF', values: [
      ValueSpec('pf.balance', 'Balance', format: _money),
      ValueSpec('pf.own_contribution', 'Own Share', format: _money),
      ValueSpec('pf.org_contribution', 'Organization Share', format: _money),
    ]),
    SectionSpec('Gratuity', values: [
      ValueSpec('gratuity.amount', 'Quantity', format: _money),
      ValueSpec('gratuity.eligible', 'Eligible', format: ValueFormat.yesNo),
      ValueSpec('gratuity.completed_years', 'Completed Years'),
      ValueSpec('gratuity.already_paid', 'Already Paid', format: ValueFormat.yesNo),
    ]),
    SectionSpec('Security Fund', values: [
      ValueSpec('security_fund.principal', 'Principal Deposited', format: _money),
      ValueSpec('security_fund.interest', 'Interest', format: _money),
      ValueSpec('security_fund.total', 'Total', format: _money),
    ]),
    SectionSpec('Job', values: [
      ValueSpec('employee.joining_date', 'Joining'),
      ValueSpec('employee.confirmation_date', 'Confirmation'),
      ValueSpec('employee.separation_date', 'Service End'),
      ValueSpec('employee.basic_salary', 'Basic Salary', format: _money),
      ValueSpec('employee.gross_salary', 'Total Salary', format: _money),
      ValueSpec('existing_record.status', 'Final Settlement Status', format: ValueFormat.status),
    ]),
    SectionSpec('Active Loans', listPath: 'loans.items', itemTitle: 'loan_number', itemValues: [
      ValueSpec('type_label', 'Type'),
      ValueSpec('principal_amount', 'Loan Amount', format: _money),
      ValueSpec('paid_amount', 'Payment', format: _money),
      ValueSpec('outstanding_balance', 'Pending', format: _money),
    ]),
  ],
  actions: [
    ActionSpec(
      id: 'print',
      label: 'Print Statement',
      path: 'employee-financial-statement/print?employee_id={id}',
      method: 'GET',
      icon: Icons.print_outlined,
      permission: _view,
      primary: true,
      print: PrintOptions(),
    ),
  ],
  keywords: 'employee financial statement pf gratuity loan আর্থিক বিবরণী হিসাব কর্মী',
);
