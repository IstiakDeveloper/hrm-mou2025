import 'package:resource_kit/resource_kit.dart';

/// Inputs, option labels and button conditions shared by the payroll specs.

const payrollView = 'payroll.view';
const payrollCreate = 'payroll.create';
const payrollEdit = 'payroll.edit';
const payrollDelete = 'payroll.delete';

// Option labels.

String monthOption(Record option) => monthName(int.parse('${option['value']}'));

String gradeOption(Record option) {
  final scale = readPath(option, 'payscale.name');
  return scale == null ? '${option['name']}' : '${option['name']} · $scale';
}

String stepOption(Record option) => 'Step ${bn(option['step_number'])} · মূল বেতন ${money(option['basic_salary'])}';

String headTypeOption(Record option) => '${option['name']} · ${option['type'] == 'deduction' ? 'কর্তন' : 'আয়'}';

String standardAmountOption(Record option) => '${option['name']} · নিয়মিত ${money(option['standard_computed'])}';

String arrearEmployeeOption(Record option) {
  final due = num.tryParse('${option['suggested']}') ?? 0;
  final now = num.tryParse('${option['amount']}') ?? 0;
  return [
    '${option['name']} · ${option['pin']} · ${option['branch']}',
    if (due > 0) 'প্রস্তাবিত ${money(option['suggested'])}',
    if (now > 0) 'এখন আছে ${money(option['amount'])}',
    if (option['withheld'] == true) 'বেতন আটকানো',
  ].join(' · ');
}

String arrearOrderOption(Record option) {
  final orders = option['orders'];
  return orders is List && orders.isNotEmpty ? '${orders.join(', ')} · ${money(option['suggested'])}' : 'ইনক্রিমেন্টের কোনো বকেয়া নেই';
}

String payslipOption(Record option) => '${option['name']} · ${option['pin']} · ${option['branch_label']} · ${money(option['net'])}';

String branchRunOption(Record option) => '${option['branch']} · ${bn(option['employee_count'])} জন · ${statusLabel(option['status'])}';

String overrideOption(Record option) => '${option['name']} · ${option['pin']}';

// Button conditions.

bool canEditRun(Record record) => record['canEdit'] == true;

bool canProcess(Record props) => props['canProcess'] == true;

bool isInactive(Record record) => record['is_active'] != true;

bool hasRows(Record props) => props['rows'] is List && (props['rows'] as List).isNotEmpty;

bool hasOpenArrearRun(Record props) => props['canEdit'] == true && props['rows'] is List && (props['rows'] as List).any((row) => row is Map && row['open'] == true);

bool canResetOverrides(Record props) => props['canResetOverrides'] == true && props['customOverrides'] is List && (props['customOverrides'] as List).isNotEmpty;

// Options.

const activeOptions = [Option('1', 'সক্রিয়'), Option('0', 'নিষ্ক্রিয়')];
const amountTypeOptions = [Option('percentage', 'মূল বেতনের শতাংশ (%)'), Option('fixed', 'নির্দিষ্ট টাকা')];
const headTypeOptions = [Option('earning', 'আয়'), Option('deduction', 'কর্তন')];
const payTypeOptions = [Option('salary', 'মাসিক বেতন'), Option('bonus', 'বোনাস')];
const holdTypeOptions = [Option('salary', 'মাসিক বেতন'), Option('bonus', 'বোনাস'), Option('arrear', 'বকেয়া')];

// Filters.

const yearFilter = FieldSpec('year', 'বছর', kind: FieldKind.select, optionsFrom: 'years');
const monthFilter = FieldSpec('month', 'মাস', kind: FieldKind.select, optionsFrom: 'months', optionLabel: monthOption);
const branchFilter = FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches');
const departmentFilter = FieldSpec('department_id', 'বিভাগ', kind: FieldKind.select, optionsFrom: 'departments');
const designationFilter = FieldSpec('designation_id', 'পদবি', kind: FieldKind.select, optionsFrom: 'designations');
const projectFilter = FieldSpec('project_id', 'প্রকল্প', kind: FieldKind.select, optionsFrom: 'projects');
const activeFilter = FieldSpec('is_active', 'অবস্থা', kind: FieldKind.select, options: activeOptions);
const periodFilters = [yearFilter, monthFilter, branchFilter];
const orgFilters = [branchFilter, departmentFilter, designationFilter, projectFilter];
const rollbackFilters = [
  FieldSpec('year', 'বছর (আবশ্যক)', kind: FieldKind.select, optionsFrom: 'years'),
  FieldSpec('month', 'মাস (আবশ্যক)', kind: FieldKind.select, optionsFrom: 'months', optionLabel: monthOption),
  FieldSpec('salary_type', 'ধরন', kind: FieldKind.select, options: payTypeOptions),
  branchFilter,
  departmentFilter,
  designationFilter,
  projectFilter,
];

// Form inputs.

const _yearField = FieldSpec('year', 'বছর', kind: FieldKind.select, required: true, optionsFrom: 'years', initialFrom: 'filters.year');
const _monthField = FieldSpec('month', 'মাস', kind: FieldKind.select, required: true, optionsFrom: 'months', optionLabel: monthOption, initialFrom: 'filters.month');
const _processDateField = FieldSpec('process_date', 'হিসাবের তারিখ', kind: FieldKind.date, required: true, initial: 'today', help: 'আগের মাসের হিসাব হলে সেই মাসের শেষ দিন দিন।');
const _bonusSetupField = FieldSpec('bonus_configuration_id', 'বোনাস সেটিং', kind: FieldKind.select, required: true, optionsFrom: 'configurations');
const _employeeIdField = FieldSpec('employee_id', 'কর্মী', kind: FieldKind.hidden, initialFrom: 'id');

const _scopeFields = [
  FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches', initialFrom: 'filters.branch_id', help: 'খালি রাখলে সব শাখার হিসাব হবে।'),
  FieldSpec('department_id', 'বিভাগ', kind: FieldKind.select, optionsFrom: 'departments'),
  FieldSpec('designation_id', 'পদবি', kind: FieldKind.select, optionsFrom: 'designations'),
  FieldSpec('program_id', 'কর্মসূচি', kind: FieldKind.select, optionsFrom: 'programs'),
  FieldSpec('project_id', 'প্রকল্প', kind: FieldKind.select, optionsFrom: 'projects', initialFrom: 'filters.project_id', help: 'খালি রাখলে সব প্রকল্পের কর্মী ধরা হবে।'),
];

const salaryProcessFields = [
  _yearField,
  _monthField,
  FieldSpec('salary_type', 'ধরন', kind: FieldKind.select, required: true, options: payTypeOptions, initial: 'salary'),
  _processDateField,
  ..._scopeFields,
];

const bonusProcessFields = [
  _bonusSetupField,
  FieldSpec('year', 'বছর', kind: FieldKind.select, required: true, optionsFrom: 'years', help: 'বোনাস সেটিংয়ের বছরের সঙ্গে মিলতে হবে।'),
  FieldSpec('month', 'মাস', kind: FieldKind.select, required: true, optionsFrom: 'months', optionLabel: monthOption, help: 'বোনাস সেটিংয়ের মাসের সঙ্গে মিলতে হবে।'),
  _processDateField,
  ..._scopeFields,
];

const employeeSalaryProcessFields = [_employeeIdField, _yearField, _monthField, _processDateField];
const employeeBonusProcessFields = [_employeeIdField, _bonusSetupField, _yearField, _monthField, _processDateField];

const _holdDetailFields = [
  FieldSpec('year', 'বছর', kind: FieldKind.select, required: true, optionsFrom: 'years', initialFrom: 'filters.year'),
  FieldSpec('month', 'মাস', kind: FieldKind.select, required: true, optionsFrom: 'months', optionLabel: monthOption, initialFrom: 'filters.month'),
  FieldSpec('salary_type', 'কী আটকাবেন', kind: FieldKind.select, required: true, options: holdTypeOptions, initial: 'salary'),
  FieldSpec('reason', 'কারণ', kind: FieldKind.multiline),
];
const employeeHoldFields = [_employeeIdField, ..._holdDetailFields];
const holdFields = [
  FieldSpec('employee_id', 'কর্মী', kind: FieldKind.select, required: true, optionsFrom: 'items', help: 'এখানে প্রথম ৫০ জন আছেন। নাম না পেলে “কর্মী ধরে বেতনের কাজ” থেকে PIN দিয়ে খুঁজে আটকান।'),
  ..._holdDetailFields,
];

const payscaleFields = [
  FieldSpec('name', 'পে-স্কেলের নাম', required: true, initialFrom: 'payscale.name'),
  // The edit page gives dd-mm-yyyy, which a date input cannot read; the list row keeps the real date.
  FieldSpec('effective_from', 'কার্যকর তারিখ', kind: FieldKind.date, initialFrom: 'effective_from'),
  FieldSpec('description', 'বিবরণ', kind: FieldKind.multiline, initialFrom: 'payscale.description'),
  FieldSpec('is_active', 'সক্রিয় পে-স্কেল', kind: FieldKind.toggle, initialFrom: 'payscale.is_active', help: 'একসঙ্গে একটিই সক্রিয় থাকে। এটি চালু করলে আগেরটি নিষ্ক্রিয় হবে।'),
];

const gradeFields = [
  FieldSpec('payscale_id', 'পে-স্কেল', kind: FieldKind.select, required: true, optionsFrom: 'payscales', initialFrom: 'grade.payscale_id'),
  FieldSpec('name', 'Grade-এর নাম', required: true, initialFrom: 'grade.name'),
  FieldSpec('sort_order', 'ক্রম', kind: FieldKind.number, min: 0, initialFrom: 'grade.sort_order'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initialFrom: 'grade.is_active', initial: true),
];

const stepFields = [
  FieldSpec('salary_grade_id', 'Grade', kind: FieldKind.select, required: true, optionsFrom: 'grades', optionLabel: gradeOption, initialFrom: 'step.salary_grade_id'),
  FieldSpec('step_number', 'Step নম্বর', kind: FieldKind.number, required: true, min: 0, max: 99, initialFrom: 'step.step_number'),
  FieldSpec('basic_salary', 'মূল বেতন', kind: FieldKind.money, required: true, min: 0, initialFrom: 'step.basic_salary'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initialFrom: 'step.is_active', initial: true),
];

const headFields = [
  FieldSpec('name', 'খাতের নাম (ইংরেজি)', required: true, initialFrom: 'head.name'),
  FieldSpec('name_bn', 'খাতের নাম (বাংলা)', initialFrom: 'head.name_bn'),
  FieldSpec('type', 'ধরন', kind: FieldKind.select, required: true, options: headTypeOptions, initialFrom: 'head.type', initial: 'earning'),
  FieldSpec('default_amount_type', 'হিসাবের নিয়ম', kind: FieldKind.select, required: true, options: amountTypeOptions, initialFrom: 'head.default_amount_type', initial: 'percentage'),
  FieldSpec('default_amount', 'শতাংশ বা টাকার পরিমাণ', kind: FieldKind.number, required: true, min: 0, initialFrom: 'head.default_amount'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initialFrom: 'head.is_active', initial: true),
];

const _structureHead = FieldSpec('salary_head_id', 'বেতনের খাত', kind: FieldKind.select, required: true, optionsFrom: 'salaryHeads', optionLabel: headTypeOption, initialFrom: 'id');
const _structureType = FieldSpec('amount_type', 'হিসাবের নিয়ম', kind: FieldKind.select, required: true, options: amountTypeOptions, initial: 'fixed');

const structureCreateFields = [
  FieldSpec('payscale_id', 'পে-স্কেল', kind: FieldKind.select, required: true, optionsFrom: 'payscales'),
  FieldSpec('salary_grade_id', 'Grade', kind: FieldKind.select, required: true, optionsFrom: 'grades', dependsOn: 'payscale_id', optionParent: 'payscale_id'),
  FieldSpec('salary_step_id', 'Step', kind: FieldKind.select, required: true, optionsFrom: 'steps', optionLabel: stepOption, dependsOn: 'salary_grade_id', optionParent: 'salary_grade_id'),
  FieldSpec('basic_salary', 'মূল বেতন', kind: FieldKind.money, required: true, min: 0, help: 'সাধারণত step-এর মূল বেতন।'),
  FieldSpec('lines', 'আয় ও কর্তনের খাত', kind: FieldKind.rows, required: true, initialFrom: 'salaryHeads', columns: [
    _structureHead,
    _structureType,
    FieldSpec('amount', 'পরিমাণ', kind: FieldKind.number, required: true, min: 0, initial: '0'),
  ]),
];

/// Amounts start empty on purpose: saving replaces every line, so nobody should overwrite a saved one with 0 unseen.
const structureRewriteFields = [
  FieldSpec('payscale_id', 'পে-স্কেল', kind: FieldKind.hidden, initialFrom: 'payscale_id'),
  FieldSpec('salary_grade_id', 'Grade', kind: FieldKind.hidden, initialFrom: 'salary_grade_id'),
  FieldSpec('salary_step_id', 'Step', kind: FieldKind.hidden, initialFrom: 'salary_step_id'),
  FieldSpec('basic_salary', 'মূল বেতন', kind: FieldKind.money, required: true, min: 0, initialFrom: 'basic_salary'),
  FieldSpec('lines', 'আয় ও কর্তনের খাত', kind: FieldKind.rows, required: true, initialFrom: 'salaryHeads', columns: [
    _structureHead,
    _structureType,
    FieldSpec('amount', 'পরিমাণ', kind: FieldKind.number, required: true, min: 0),
  ]),
];

const _modifiedType = FieldSpec('amount_type', 'হিসাবের নিয়ম', kind: FieldKind.select, required: true, options: amountTypeOptions, initialFrom: 'amount_type', initial: 'fixed');
const _modifiedAmount = FieldSpec('amount', 'পরিমাণ', kind: FieldKind.number, required: true, min: 0, initialFrom: 'amount');
const _modifiedFlag = FieldSpec('is_modified', 'এই কর্মীর জন্য আলাদা', kind: FieldKind.toggle, initialFrom: 'is_modified', help: 'বন্ধ রাখলে নিয়মিত পরিমাণই চলবে।');
const _modificationReason = FieldSpec('reason', 'কারণ', kind: FieldKind.multiline, initialFrom: 'filters.reason');
const _newModificationDate = FieldSpec('effective_from', 'কার্যকর তারিখ', kind: FieldKind.date, required: true, help: 'সাধারণত মাসের ১ তারিখ।');
const _savedModificationDate = FieldSpec('effective_from', 'কার্যকর তারিখ', kind: FieldKind.date, required: true, initialFrom: 'effective_from_raw');
const _savedModificationEmployee = FieldSpec('employee_id', 'কর্মী', kind: FieldKind.hidden, initialFrom: 'employee_id');

const _allowanceItems = FieldSpec('items', 'আয়ের খাত', kind: FieldKind.rows, required: true, initialFrom: 'allowances', columns: [
  FieldSpec('salary_head_id', 'খাত', kind: FieldKind.select, required: true, optionsFrom: 'allowances', optionValue: 'salary_head_id', optionLabel: standardAmountOption, initialFrom: 'salary_head_id'),
  _modifiedType,
  _modifiedAmount,
  _modifiedFlag,
]);
const _deductionItems = FieldSpec('items', 'কর্তনের খাত', kind: FieldKind.rows, required: true, initialFrom: 'deductions', columns: [
  FieldSpec('salary_head_id', 'খাত', kind: FieldKind.select, required: true, optionsFrom: 'deductions', optionValue: 'salary_head_id', optionLabel: standardAmountOption, initialFrom: 'salary_head_id'),
  _modifiedType,
  _modifiedAmount,
  _modifiedFlag,
]);

const newAllowanceFields = [_employeeIdField, _newModificationDate, _modificationReason, _allowanceItems];
const newDeductionFields = [_employeeIdField, _newModificationDate, _modificationReason, _deductionItems];
const savedAllowanceFields = [_savedModificationEmployee, _savedModificationDate, _modificationReason, _allowanceItems];
const savedDeductionFields = [_savedModificationEmployee, _savedModificationDate, _modificationReason, _deductionItems];

const probationRuleFields = [
  FieldSpec('rules', 'নিয়ম', kind: FieldKind.rows, required: true, initialFrom: 'rules', columns: [
    FieldSpec('max_service_months', 'চাকরির সর্বোচ্চ মাস', kind: FieldKind.number, required: true, min: 1, max: 999, initialFrom: 'max_service_months'),
    FieldSpec('salary_amount', 'মাসিক বেতন', kind: FieldKind.money, required: true, min: 0, initialFrom: 'salary_amount'),
    FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initialFrom: 'is_active', initial: true),
  ]),
];

const _bankFields = [
  FieldSpec('bank_name', 'ব্যাংকের নাম', kind: FieldKind.select, required: true, optionsFrom: 'banks', initialFrom: 'record.bank_name'),
  FieldSpec('bank_branch_name', 'ব্যাংকের শাখা', initialFrom: 'record.bank_branch_name'),
  FieldSpec('account_no', 'হিসাব নম্বর', initialFrom: 'record.account_no'),
  FieldSpec('account_type', 'হিসাবের ধরন', kind: FieldKind.select, options: [Option('current', 'চলতি'), Option('savings', 'সঞ্চয়ী')], initialFrom: 'record.account_type'),
  FieldSpec('notes', 'মন্তব্য', kind: FieldKind.multiline, initialFrom: 'record.notes'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initialFrom: 'record.is_active', initial: true),
];
const bankCreateFields = [
  FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, required: true, optionsFrom: 'branches', help: 'যে শাখার ব্যাংক এখনো দেওয়া হয়নি শুধু সেগুলো আছে।'),
  ..._bankFields,
];
const bankEditFields = _bankFields;

const _bonusTypeFields = [
  FieldSpec('name', 'বোনাসের নাম (ইংরেজি)', required: true, initialFrom: 'bonusType.name'),
  FieldSpec('name_bn', 'বোনাসের নাম (বাংলা)', initialFrom: 'bonusType.name_bn'),
  FieldSpec('description', 'বিবরণ', kind: FieldKind.multiline, initialFrom: 'bonusType.description'),
  FieldSpec('sort_order', 'ক্রম', kind: FieldKind.number, min: 0, initialFrom: 'bonusType.sort_order'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initialFrom: 'bonusType.is_active', initial: true),
];
const bonusTypeCreateFields = [FieldSpec('code', 'কোড', help: 'খালি রাখলে নাম থেকে তৈরি হবে।'), ..._bonusTypeFields];
const bonusTypeEditFields = [FieldSpec('code', 'কোড', required: true, initialFrom: 'bonusType.code'), ..._bonusTypeFields];

const bonusSetupFields = [
  FieldSpec('bonus_type_id', 'বোনাসের ধরন', kind: FieldKind.select, required: true, optionsFrom: 'bonusTypes', initialFrom: 'configuration.bonus_type_id'),
  FieldSpec('name', 'নাম', required: true, initialFrom: 'configuration.name', help: 'যেমন: ঈদুল ফিতর ২০২৬'),
  FieldSpec('year', 'বছর', kind: FieldKind.select, required: true, optionsFrom: 'years', initialFrom: 'configuration.year'),
  FieldSpec('month', 'মাস', kind: FieldKind.select, required: true, optionsFrom: 'months', optionLabel: monthOption, initialFrom: 'configuration.month'),
  FieldSpec('basic_percentage', 'মূল বেতনের শতাংশ', kind: FieldKind.number, required: true, min: 0, max: 1000, initialFrom: 'configuration.basic_percentage'),
  FieldSpec('payscale_id', 'পে-স্কেল', kind: FieldKind.select, optionsFrom: 'payscales', initialFrom: 'configuration.payscale_id', help: 'খালি রাখলে সবার জন্য।'),
  FieldSpec('salary_grade_id', 'Grade', kind: FieldKind.select, optionsFrom: 'salaryGrades', dependsOn: 'payscale_id', optionParent: 'payscale_id', initialFrom: 'configuration.salary_grade_id'),
  FieldSpec('notes', 'মন্তব্য', kind: FieldKind.multiline, initialFrom: 'configuration.notes'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initialFrom: 'configuration.is_active', initial: true),
];

const arrearFields = [
  FieldSpec('rows', 'কর্মীর বকেয়া', kind: FieldKind.rows, required: true, columns: [
    FieldSpec('payslip_id', 'কর্মী', kind: FieldKind.select, required: true, optionsFrom: 'rows', optionValue: 'payslip_id', optionLabel: arrearEmployeeOption),
    FieldSpec('amount', 'বকেয়ার পরিমাণ', kind: FieldKind.money, required: true, min: 0.01),
    FieldSpec('line_ids', 'কোন ইনক্রিমেন্টের বকেয়া', kind: FieldKind.select, optionsFrom: 'rows', optionValue: 'line_ids', optionLabel: arrearOrderOption, dependsOn: 'payslip_id', optionParent: 'payslip_id', help: 'প্রস্তাবিত বকেয়া দিলে এটি অবশ্যই বাছুন। না বাছলে একই বকেয়া পরে আবার আসবে।'),
    FieldSpec('note', 'মন্তব্য'),
  ]),
];
const clearArrearFields = [
  FieldSpec('clear_payslip_ids', 'কর্মী', kind: FieldKind.multiSelect, required: true, optionsFrom: 'rows', optionValue: 'payslip_id', optionLabel: arrearEmployeeOption),
];

const bonusAmountFields = [
  FieldSpec('lines', 'কর্মীর বোনাস', kind: FieldKind.rows, required: true, initialFrom: 'payslips', columns: [
    FieldSpec('id', 'লাইন', kind: FieldKind.hidden, initialFrom: 'bonus_review.line_id'),
    // Shown so the user knows whose amount this is; the server ignores it.
    FieldSpec('name', 'কর্মী (বদলালে কিছু হবে না)', initialFrom: 'name'),
    FieldSpec('computed_amount', 'বোনাসের পরিমাণ', kind: FieldKind.money, required: true, min: 0, initialFrom: 'bonus_review.bonus_amount'),
  ]),
];

// Cards and sections.

const batchFacts = [
  ValueSpec('branch_count', 'শাখা', format: ValueFormat.number),
  ValueSpec('employee_count', 'কর্মী', format: ValueFormat.number),
  ValueSpec('processed_at', 'হিসাব হয়েছে', format: ValueFormat.number),
];
const postedBatchFacts = [
  ValueSpec('branch_count', 'শাখা', format: ValueFormat.number),
  ValueSpec('employee_count', 'কর্মী', format: ValueFormat.number),
  ValueSpec('posted_at', 'পোস্ট হয়েছে', format: ValueFormat.number),
];
const batchBranches = SectionSpec('শাখা অনুযায়ী', listPath: 'branches', itemTitle: 'branch', itemValues: [
  ValueSpec('employee_count', 'কর্মী', format: ValueFormat.number),
  ValueSpec('total_net', 'নিট বেতন', format: ValueFormat.money),
]);
const batchBonusBranches = SectionSpec('শাখা অনুযায়ী', listPath: 'branches', itemTitle: 'branch', itemValues: [
  ValueSpec('employee_count', 'কর্মী', format: ValueFormat.number),
  ValueSpec('total_net', 'মোট বোনাস', format: ValueFormat.money),
]);
const periodSections = [
  SectionSpec('মাসের হিসাব', values: [
    ValueSpec('summary.branch_count', 'শাখা', format: ValueFormat.number),
    ValueSpec('summary.employee_count', 'কর্মী', format: ValueFormat.number),
    ValueSpec('summary.total_gross', 'মোট বেতন', format: ValueFormat.money),
    ValueSpec('summary.total_deduction', 'মোট কর্তন', format: ValueFormat.money),
    ValueSpec('summary.total_net', 'নিট বেতন', format: ValueFormat.money),
  ]),
  batchBranches,
];
const bonusPeriodSections = [
  SectionSpec('মাসের হিসাব', values: [
    ValueSpec('bonus_label', 'বোনাস'),
    ValueSpec('summary.branch_count', 'শাখা', format: ValueFormat.number),
    ValueSpec('summary.employee_count', 'কর্মী', format: ValueFormat.number),
    ValueSpec('summary.total_net', 'মোট বোনাস', format: ValueFormat.money),
  ]),
  batchBonusBranches,
];
const runFacts = [ValueSpec('employee_count', 'কর্মী', format: ValueFormat.number), ValueSpec('processed_at', 'হিসাব হয়েছে', format: ValueFormat.number)];
const postedRunFacts = [ValueSpec('employee_count', 'কর্মী', format: ValueFormat.number), ValueSpec('posted_at', 'পোস্ট হয়েছে', format: ValueFormat.number)];
const runSections = [
  SectionSpec('শাখার হিসাব', values: [
    ValueSpec('year', 'বছর', format: ValueFormat.number),
    ValueSpec('month', 'মাস', format: ValueFormat.number),
    ValueSpec('employee_count', 'কর্মী', format: ValueFormat.number),
    ValueSpec('total_gross', 'মোট বেতন', format: ValueFormat.money),
    ValueSpec('total_deduction', 'মোট কর্তন', format: ValueFormat.money),
    ValueSpec('total_net', 'নিট বেতন', format: ValueFormat.money),
  ]),
  SectionSpec('কর্মীদের পে-স্লিপ', listPath: 'payslips', itemTitle: 'name', itemValues: [
    ValueSpec('pin', 'PIN'),
    ValueSpec('designation', 'পদবি'),
    ValueSpec('grade', 'Grade'),
    ValueSpec('step', 'Step', format: ValueFormat.number),
    ValueSpec('basic', 'মূল বেতন', format: ValueFormat.money),
    ValueSpec('gross', 'মোট বেতন', format: ValueFormat.money),
    ValueSpec('deduction', 'কর্তন', format: ValueFormat.money),
    ValueSpec('net', 'নিট বেতন', format: ValueFormat.money),
    ValueSpec('is_withheld', 'বেতন আটকানো', format: ValueFormat.yesNo),
    ValueSpec('payroll_remark', 'মন্তব্য'),
  ]),
];
const bonusRunSections = [
  SectionSpec('শাখার হিসাব', values: [
    ValueSpec('bonusConfig.name', 'বোনাস'),
    ValueSpec('bonusConfig.basic_percentage', 'মূল বেতনের অংশ', format: ValueFormat.percent),
    ValueSpec('year', 'বছর', format: ValueFormat.number),
    ValueSpec('month', 'মাস', format: ValueFormat.number),
    ValueSpec('employee_count', 'কর্মী', format: ValueFormat.number),
    ValueSpec('total_net', 'মোট বোনাস', format: ValueFormat.money),
  ]),
  SectionSpec('কর্মীদের বোনাস', listPath: 'payslips', itemTitle: 'name', itemValues: [
    ValueSpec('pin', 'PIN'),
    ValueSpec('designation', 'পদবি'),
    ValueSpec('grade', 'Grade'),
    ValueSpec('step', 'Step', format: ValueFormat.number),
    ValueSpec('basic', 'মূল বেতন', format: ValueFormat.money),
    ValueSpec('bonus_review.bonus_amount', 'বোনাস', format: ValueFormat.money),
    ValueSpec('is_withheld', 'বোনাস আটকানো', format: ValueFormat.yesNo),
  ]),
];
