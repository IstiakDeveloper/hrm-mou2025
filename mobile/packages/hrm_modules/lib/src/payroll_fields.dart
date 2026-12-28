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

String stepOption(Record option) => 'Step ${option['step_number']} · Basic ${money(option['basic_salary'])}';

String headTypeOption(Record option) => '${option['name']} · ${option['type'] == 'deduction' ? 'Deduction' : 'Earning'}';

String standardAmountOption(Record option) => '${option['name']} · Regular ${money(option['standard_computed'])}';

String arrearEmployeeOption(Record option) {
  final due = num.tryParse('${option['suggested']}') ?? 0;
  final now = num.tryParse('${option['amount']}') ?? 0;
  return [
    '${option['name']} · ${option['pin']} · ${option['branch']}',
    if (due > 0) 'Proposed ${money(option['suggested'])}',
    if (now > 0) 'Current ${money(option['amount'])}',
    if (option['withheld'] == true) 'Salary Withheld',
  ].join(' · ');
}

String arrearOrderOption(Record option) {
  final orders = option['orders'];
  return orders is List && orders.isNotEmpty ? '${orders.join(', ')} · ${money(option['suggested'])}' : 'No increment arrear';
}

String payslipOption(Record option) => '${option['name']} · ${option['pin']} · ${option['branch_label']} · ${money(option['net'])}';

String branchRunOption(Record option) => '${option['branch']} · ${option['employee_count']} employees · ${statusLabel(option['status'])}';

String overrideOption(Record option) => '${option['name']} · ${option['pin']}';

// Button conditions.

bool canEditRun(Record record) => record['canEdit'] == true;

bool canProcess(Record props) => props['canProcess'] == true;

bool isInactive(Record record) => record['is_active'] != true;

bool hasRows(Record props) => props['rows'] is List && (props['rows'] as List).isNotEmpty;

bool hasOpenArrearRun(Record props) => props['canEdit'] == true && props['rows'] is List && (props['rows'] as List).any((row) => row is Map && row['open'] == true);

bool canResetOverrides(Record props) => props['canResetOverrides'] == true && props['customOverrides'] is List && (props['customOverrides'] as List).isNotEmpty;

// Options.

const activeOptions = [Option('1', 'Active'), Option('0', 'Inactive')];
const amountTypeOptions = [Option('percentage', 'Percentage of Basic (%)'), Option('fixed', 'Fixed Amount')];
const headTypeOptions = [Option('earning', 'Earning'), Option('deduction', 'Deduction')];
const payTypeOptions = [Option('salary', 'Monthly Salary'), Option('bonus', 'Bonus')];
const holdTypeOptions = [Option('salary', 'Monthly Salary'), Option('bonus', 'Bonus'), Option('arrear', 'Arrear')];

// Filters.

const yearFilter = FieldSpec('year', 'Year', kind: FieldKind.select, optionsFrom: 'years');
const monthFilter = FieldSpec('month', 'Month', kind: FieldKind.select, optionsFrom: 'months', optionLabel: monthOption);
const branchFilter = FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches');
const departmentFilter = FieldSpec('department_id', 'Department', kind: FieldKind.select, optionsFrom: 'departments');
const designationFilter = FieldSpec('designation_id', 'Designation', kind: FieldKind.select, optionsFrom: 'designations');
const projectFilter = FieldSpec('project_id', 'Project', kind: FieldKind.select, optionsFrom: 'projects');
const activeFilter = FieldSpec('is_active', 'Status', kind: FieldKind.select, options: activeOptions);
const periodFilters = [yearFilter, monthFilter, branchFilter];
const orgFilters = [branchFilter, departmentFilter, designationFilter, projectFilter];
const rollbackFilters = [
  FieldSpec('year', 'Year (required)', kind: FieldKind.select, optionsFrom: 'years'),
  FieldSpec('month', 'Month (required)', kind: FieldKind.select, optionsFrom: 'months', optionLabel: monthOption),
  FieldSpec('salary_type', 'Type', kind: FieldKind.select, options: payTypeOptions),
  branchFilter,
  departmentFilter,
  designationFilter,
  projectFilter,
];

// Form inputs.

const _yearField = FieldSpec('year', 'Year', kind: FieldKind.select, required: true, optionsFrom: 'years', initialFrom: 'filters.year');
const _monthField = FieldSpec('month', 'Month', kind: FieldKind.select, required: true, optionsFrom: 'months', optionLabel: monthOption, initialFrom: 'filters.month');
const _processDateField = FieldSpec('process_date', 'Calculation Date', kind: FieldKind.date, required: true, initial: 'today', help: 'For a past month, enter the last day of that month.');
const _bonusSetupField = FieldSpec('bonus_configuration_id', 'Bonus Configuration', kind: FieldKind.select, required: true, optionsFrom: 'configurations');
const _employeeIdField = FieldSpec('employee_id', 'Employee', kind: FieldKind.hidden, initialFrom: 'id');

const _scopeFields = [
  FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches', initialFrom: 'filters.branch_id', help: 'Leave blank to process all branches.'),
  FieldSpec('department_id', 'Department', kind: FieldKind.select, optionsFrom: 'departments'),
  FieldSpec('designation_id', 'Designation', kind: FieldKind.select, optionsFrom: 'designations'),
  FieldSpec('program_id', 'Program', kind: FieldKind.select, optionsFrom: 'programs'),
  FieldSpec('project_id', 'Project', kind: FieldKind.select, optionsFrom: 'projects', initialFrom: 'filters.project_id', help: 'Leave blank to include employees of all projects.'),
];

const salaryProcessFields = [
  _yearField,
  _monthField,
  FieldSpec('salary_type', 'Type', kind: FieldKind.select, required: true, options: payTypeOptions, initial: 'salary'),
  _processDateField,
  ..._scopeFields,
];

const bonusProcessFields = [
  _bonusSetupField,
  FieldSpec('year', 'Year', kind: FieldKind.select, required: true, optionsFrom: 'years', help: 'Must match the year of the bonus configuration.'),
  FieldSpec('month', 'Month', kind: FieldKind.select, required: true, optionsFrom: 'months', optionLabel: monthOption, help: 'Must match the month of the bonus configuration.'),
  _processDateField,
  ..._scopeFields,
];

const employeeSalaryProcessFields = [_employeeIdField, _yearField, _monthField, _processDateField];
const employeeBonusProcessFields = [_employeeIdField, _bonusSetupField, _yearField, _monthField, _processDateField];

const _holdDetailFields = [
  FieldSpec('year', 'Year', kind: FieldKind.select, required: true, optionsFrom: 'years', initialFrom: 'filters.year'),
  FieldSpec('month', 'Month', kind: FieldKind.select, required: true, optionsFrom: 'months', optionLabel: monthOption, initialFrom: 'filters.month'),
  FieldSpec('salary_type', 'What to Withhold', kind: FieldKind.select, required: true, options: holdTypeOptions, initial: 'salary'),
  FieldSpec('reason', 'Reason', kind: FieldKind.multiline),
];
const employeeHoldFields = [_employeeIdField, ..._holdDetailFields];
const holdFields = [
  FieldSpec('employee_id', 'Employee', kind: FieldKind.select, required: true, optionsFrom: 'items', help: 'The first 50 employees are listed. If the name is missing, search by PIN in “Employee Payroll Actions”.'),
  ..._holdDetailFields,
];

const payscaleFields = [
  FieldSpec('name', 'Pay Scale Name', required: true, initialFrom: 'payscale.name'),
  // The edit page gives dd-mm-yyyy, which a date input cannot read; the list row keeps the real date.
  FieldSpec('effective_from', 'Effective Date', kind: FieldKind.date, initialFrom: 'effective_from'),
  FieldSpec('description', 'Description', kind: FieldKind.multiline, initialFrom: 'payscale.description'),
  FieldSpec('is_active', 'Active Pay Scale', kind: FieldKind.toggle, initialFrom: 'payscale.is_active', help: 'Only one can be active. Turning this on deactivates the previous one.'),
];

const gradeFields = [
  FieldSpec('payscale_id', 'Pay Scale', kind: FieldKind.select, required: true, optionsFrom: 'payscales', initialFrom: 'grade.payscale_id'),
  FieldSpec('name', 'Grade Name', required: true, initialFrom: 'grade.name'),
  FieldSpec('sort_order', 'Rank', kind: FieldKind.number, min: 0, initialFrom: 'grade.sort_order'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initialFrom: 'grade.is_active', initial: true),
];

const stepFields = [
  FieldSpec('salary_grade_id', 'Grade', kind: FieldKind.select, required: true, optionsFrom: 'grades', optionLabel: gradeOption, initialFrom: 'step.salary_grade_id'),
  FieldSpec('step_number', 'Step Number', kind: FieldKind.number, required: true, min: 0, max: 99, initialFrom: 'step.step_number'),
  FieldSpec('basic_salary', 'Basic Salary', kind: FieldKind.money, required: true, min: 0, initialFrom: 'step.basic_salary'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initialFrom: 'step.is_active', initial: true),
];

const headFields = [
  FieldSpec('name', 'Head Name (English)', required: true, initialFrom: 'head.name'),
  FieldSpec('name_bn', 'Head Name (Bangla)', initialFrom: 'head.name_bn'),
  FieldSpec('type', 'Type', kind: FieldKind.select, required: true, options: headTypeOptions, initialFrom: 'head.type', initial: 'earning'),
  FieldSpec('default_amount_type', 'Calculation Rule', kind: FieldKind.select, required: true, options: amountTypeOptions, initialFrom: 'head.default_amount_type', initial: 'percentage'),
  FieldSpec('default_amount', 'Percentage or Amount', kind: FieldKind.number, required: true, min: 0, initialFrom: 'head.default_amount'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initialFrom: 'head.is_active', initial: true),
];

const _structureHead = FieldSpec('salary_head_id', 'Salary Heads', kind: FieldKind.select, required: true, optionsFrom: 'salaryHeads', optionLabel: headTypeOption, initialFrom: 'id');
const _structureType = FieldSpec('amount_type', 'Calculation Rule', kind: FieldKind.select, required: true, options: amountTypeOptions, initial: 'fixed');

const structureCreateFields = [
  FieldSpec('payscale_id', 'Pay Scale', kind: FieldKind.select, required: true, optionsFrom: 'payscales'),
  FieldSpec('salary_grade_id', 'Grade', kind: FieldKind.select, required: true, optionsFrom: 'grades', dependsOn: 'payscale_id', optionParent: 'payscale_id'),
  FieldSpec('salary_step_id', 'Step', kind: FieldKind.select, required: true, optionsFrom: 'steps', optionLabel: stepOption, dependsOn: 'salary_grade_id', optionParent: 'salary_grade_id'),
  FieldSpec('basic_salary', 'Basic Salary', kind: FieldKind.money, required: true, min: 0, help: 'Usually the basic salary of the step.'),
  FieldSpec('lines', 'Earning & Deduction Heads', kind: FieldKind.rows, required: true, initialFrom: 'salaryHeads', columns: [
    _structureHead,
    _structureType,
    FieldSpec('amount', 'Quantity', kind: FieldKind.number, required: true, min: 0, initial: '0'),
  ]),
];

/// Amounts start empty on purpose: saving replaces every line, so nobody should overwrite a saved one with 0 unseen.
const structureRewriteFields = [
  FieldSpec('payscale_id', 'Pay Scale', kind: FieldKind.hidden, initialFrom: 'payscale_id'),
  FieldSpec('salary_grade_id', 'Grade', kind: FieldKind.hidden, initialFrom: 'salary_grade_id'),
  FieldSpec('salary_step_id', 'Step', kind: FieldKind.hidden, initialFrom: 'salary_step_id'),
  FieldSpec('basic_salary', 'Basic Salary', kind: FieldKind.money, required: true, min: 0, initialFrom: 'basic_salary'),
  FieldSpec('lines', 'Earning & Deduction Heads', kind: FieldKind.rows, required: true, initialFrom: 'salaryHeads', columns: [
    _structureHead,
    _structureType,
    FieldSpec('amount', 'Quantity', kind: FieldKind.number, required: true, min: 0),
  ]),
];

const _modifiedType = FieldSpec('amount_type', 'Calculation Rule', kind: FieldKind.select, required: true, options: amountTypeOptions, initialFrom: 'amount_type', initial: 'fixed');
const _modifiedAmount = FieldSpec('amount', 'Quantity', kind: FieldKind.number, required: true, min: 0, initialFrom: 'amount');
const _modifiedFlag = FieldSpec('is_modified', 'Custom for this employee', kind: FieldKind.toggle, initialFrom: 'is_modified', help: 'If off, the regular amount is used.');
const _modificationReason = FieldSpec('reason', 'Reason', kind: FieldKind.multiline, initialFrom: 'filters.reason');
const _newModificationDate = FieldSpec('effective_from', 'Effective Date', kind: FieldKind.date, required: true, help: 'Usually the 1st of the month.');
const _savedModificationDate = FieldSpec('effective_from', 'Effective Date', kind: FieldKind.date, required: true, initialFrom: 'effective_from_raw');
const _savedModificationEmployee = FieldSpec('employee_id', 'Employee', kind: FieldKind.hidden, initialFrom: 'employee_id');

const _allowanceItems = FieldSpec('items', 'Earning Heads', kind: FieldKind.rows, required: true, initialFrom: 'allowances', columns: [
  FieldSpec('salary_head_id', 'Head', kind: FieldKind.select, required: true, optionsFrom: 'allowances', optionValue: 'salary_head_id', optionLabel: standardAmountOption, initialFrom: 'salary_head_id'),
  _modifiedType,
  _modifiedAmount,
  _modifiedFlag,
]);
const _deductionItems = FieldSpec('items', 'Deduction Heads', kind: FieldKind.rows, required: true, initialFrom: 'deductions', columns: [
  FieldSpec('salary_head_id', 'Head', kind: FieldKind.select, required: true, optionsFrom: 'deductions', optionValue: 'salary_head_id', optionLabel: standardAmountOption, initialFrom: 'salary_head_id'),
  _modifiedType,
  _modifiedAmount,
  _modifiedFlag,
]);

const newAllowanceFields = [_employeeIdField, _newModificationDate, _modificationReason, _allowanceItems];
const newDeductionFields = [_employeeIdField, _newModificationDate, _modificationReason, _deductionItems];
const savedAllowanceFields = [_savedModificationEmployee, _savedModificationDate, _modificationReason, _allowanceItems];
const savedDeductionFields = [_savedModificationEmployee, _savedModificationDate, _modificationReason, _deductionItems];

const probationRuleFields = [
  FieldSpec('rules', 'Rules', kind: FieldKind.rows, required: true, initialFrom: 'rules', columns: [
    FieldSpec('max_service_months', 'Up to Service Month', kind: FieldKind.number, required: true, min: 1, max: 999, initialFrom: 'max_service_months'),
    FieldSpec('salary_amount', 'Monthly Salary', kind: FieldKind.money, required: true, min: 0, initialFrom: 'salary_amount'),
    FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initialFrom: 'is_active', initial: true),
  ]),
];

const _bankFields = [
  FieldSpec('bank_name', 'Bank Name', kind: FieldKind.select, required: true, optionsFrom: 'banks', initialFrom: 'record.bank_name'),
  FieldSpec('bank_branch_name', 'Bank Branch', initialFrom: 'record.bank_branch_name'),
  FieldSpec('account_no', 'Account Number', initialFrom: 'record.account_no'),
  FieldSpec('account_type', 'Account Type', kind: FieldKind.select, options: [Option('current', 'Current'), Option('savings', 'Savings')], initialFrom: 'record.account_type'),
  FieldSpec('notes', 'Remarks', kind: FieldKind.multiline, initialFrom: 'record.notes'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initialFrom: 'record.is_active', initial: true),
];
const bankCreateFields = [
  FieldSpec('branch_id', 'Branch', kind: FieldKind.select, required: true, optionsFrom: 'branches', help: 'Only branches without a bank are listed.'),
  ..._bankFields,
];
const bankEditFields = _bankFields;

const _bonusTypeFields = [
  FieldSpec('name', 'Bonus Name (English)', required: true, initialFrom: 'bonusType.name'),
  FieldSpec('name_bn', 'Bonus Name (Bangla)', initialFrom: 'bonusType.name_bn'),
  FieldSpec('description', 'Description', kind: FieldKind.multiline, initialFrom: 'bonusType.description'),
  FieldSpec('sort_order', 'Rank', kind: FieldKind.number, min: 0, initialFrom: 'bonusType.sort_order'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initialFrom: 'bonusType.is_active', initial: true),
];
const bonusTypeCreateFields = [FieldSpec('code', 'Code', help: 'Created from the name if left blank.'), ..._bonusTypeFields];
const bonusTypeEditFields = [FieldSpec('code', 'Code', required: true, initialFrom: 'bonusType.code'), ..._bonusTypeFields];

const bonusSetupFields = [
  FieldSpec('bonus_type_id', 'Bonus Type', kind: FieldKind.select, required: true, optionsFrom: 'bonusTypes', initialFrom: 'configuration.bonus_type_id'),
  FieldSpec('name', 'Name', required: true, initialFrom: 'configuration.name', help: 'e.g. Eid-ul-Fitr 2026'),
  FieldSpec('year', 'Year', kind: FieldKind.select, required: true, optionsFrom: 'years', initialFrom: 'configuration.year'),
  FieldSpec('month', 'Month', kind: FieldKind.select, required: true, optionsFrom: 'months', optionLabel: monthOption, initialFrom: 'configuration.month'),
  FieldSpec('basic_percentage', 'Percentage of Basic', kind: FieldKind.number, required: true, min: 0, max: 1000, initialFrom: 'configuration.basic_percentage'),
  FieldSpec('payscale_id', 'Pay Scale', kind: FieldKind.select, optionsFrom: 'payscales', initialFrom: 'configuration.payscale_id', help: 'Leave blank for everyone.'),
  FieldSpec('salary_grade_id', 'Grade', kind: FieldKind.select, optionsFrom: 'salaryGrades', dependsOn: 'payscale_id', optionParent: 'payscale_id', initialFrom: 'configuration.salary_grade_id'),
  FieldSpec('notes', 'Remarks', kind: FieldKind.multiline, initialFrom: 'configuration.notes'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initialFrom: 'configuration.is_active', initial: true),
];

const arrearFields = [
  FieldSpec('rows', 'Employee Arrears', kind: FieldKind.rows, required: true, columns: [
    FieldSpec('payslip_id', 'Employee', kind: FieldKind.select, required: true, optionsFrom: 'rows', optionValue: 'payslip_id', optionLabel: arrearEmployeeOption),
    FieldSpec('amount', 'Arrear Amount', kind: FieldKind.money, required: true, min: 0.01),
    FieldSpec('line_ids', 'Arrear of Increment', kind: FieldKind.select, optionsFrom: 'rows', optionValue: 'line_ids', optionLabel: arrearOrderOption, dependsOn: 'payslip_id', optionParent: 'payslip_id', help: 'Select this if you pay a proposed arrear. Otherwise the same arrear will appear again.'),
    FieldSpec('note', 'Remarks'),
  ]),
];
const clearArrearFields = [
  FieldSpec('clear_payslip_ids', 'Employees', kind: FieldKind.multiSelect, required: true, optionsFrom: 'rows', optionValue: 'payslip_id', optionLabel: arrearEmployeeOption),
];

const bonusAmountFields = [
  FieldSpec('lines', 'Employee Bonus', kind: FieldKind.rows, required: true, initialFrom: 'payslips', columns: [
    FieldSpec('id', 'Lines', kind: FieldKind.hidden, initialFrom: 'bonus_review.line_id'),
    // Shown so the user knows whose amount this is; the server ignores it.
    FieldSpec('name', 'Employee (changing has no effect)', initialFrom: 'name'),
    FieldSpec('computed_amount', 'Bonus Amount', kind: FieldKind.money, required: true, min: 0, initialFrom: 'bonus_review.bonus_amount'),
  ]),
];

// Cards and sections.

const batchFacts = [
  ValueSpec('branch_count', 'Branch', format: ValueFormat.number),
  ValueSpec('employee_count', 'Employees', format: ValueFormat.number),
  ValueSpec('processed_at', 'Calculated', format: ValueFormat.number),
];
const postedBatchFacts = [
  ValueSpec('branch_count', 'Branch', format: ValueFormat.number),
  ValueSpec('employee_count', 'Employees', format: ValueFormat.number),
  ValueSpec('posted_at', 'Posted', format: ValueFormat.number),
];
const batchBranches = SectionSpec('By Branch', listPath: 'branches', itemTitle: 'branch', itemValues: [
  ValueSpec('employee_count', 'Employees', format: ValueFormat.number),
  ValueSpec('total_net', 'Net Salary', format: ValueFormat.money),
]);
const batchBonusBranches = SectionSpec('By Branch', listPath: 'branches', itemTitle: 'branch', itemValues: [
  ValueSpec('employee_count', 'Employees', format: ValueFormat.number),
  ValueSpec('total_net', 'Total Bonus', format: ValueFormat.money),
]);
const periodSections = [
  SectionSpec('Monthly Calculation', values: [
    ValueSpec('summary.branch_count', 'Branch', format: ValueFormat.number),
    ValueSpec('summary.employee_count', 'Employees', format: ValueFormat.number),
    ValueSpec('summary.total_gross', 'Total Salary', format: ValueFormat.money),
    ValueSpec('summary.total_deduction', 'Total Deduction', format: ValueFormat.money),
    ValueSpec('summary.total_net', 'Net Salary', format: ValueFormat.money),
  ]),
  batchBranches,
];
const bonusPeriodSections = [
  SectionSpec('Monthly Calculation', values: [
    ValueSpec('bonus_label', 'Bonus'),
    ValueSpec('summary.branch_count', 'Branch', format: ValueFormat.number),
    ValueSpec('summary.employee_count', 'Employees', format: ValueFormat.number),
    ValueSpec('summary.total_net', 'Total Bonus', format: ValueFormat.money),
  ]),
  batchBonusBranches,
];
const runFacts = [ValueSpec('employee_count', 'Employees', format: ValueFormat.number), ValueSpec('processed_at', 'Calculated', format: ValueFormat.number)];
const postedRunFacts = [ValueSpec('employee_count', 'Employees', format: ValueFormat.number), ValueSpec('posted_at', 'Posted', format: ValueFormat.number)];
const runSections = [
  SectionSpec('Branch Calculation', values: [
    ValueSpec('year', 'Year', format: ValueFormat.number),
    ValueSpec('month', 'Month', format: ValueFormat.number),
    ValueSpec('employee_count', 'Employees', format: ValueFormat.number),
    ValueSpec('total_gross', 'Total Salary', format: ValueFormat.money),
    ValueSpec('total_deduction', 'Total Deduction', format: ValueFormat.money),
    ValueSpec('total_net', 'Net Salary', format: ValueFormat.money),
  ]),
  SectionSpec('Employee Payslips', listPath: 'payslips', itemTitle: 'name', itemValues: [
    ValueSpec('pin', 'PIN'),
    ValueSpec('designation', 'Designation'),
    ValueSpec('grade', 'Grade'),
    ValueSpec('step', 'Step', format: ValueFormat.number),
    ValueSpec('basic', 'Basic Salary', format: ValueFormat.money),
    ValueSpec('gross', 'Total Salary', format: ValueFormat.money),
    ValueSpec('deduction', 'Deduction', format: ValueFormat.money),
    ValueSpec('net', 'Net Salary', format: ValueFormat.money),
    ValueSpec('is_withheld', 'Salary Withheld', format: ValueFormat.yesNo),
    ValueSpec('payroll_remark', 'Remarks'),
  ]),
];
const bonusRunSections = [
  SectionSpec('Branch Calculation', values: [
    ValueSpec('bonusConfig.name', 'Bonus'),
    ValueSpec('bonusConfig.basic_percentage', 'Share of Basic', format: ValueFormat.percent),
    ValueSpec('year', 'Year', format: ValueFormat.number),
    ValueSpec('month', 'Month', format: ValueFormat.number),
    ValueSpec('employee_count', 'Employees', format: ValueFormat.number),
    ValueSpec('total_net', 'Total Bonus', format: ValueFormat.money),
  ]),
  SectionSpec('Employee Bonuses', listPath: 'payslips', itemTitle: 'name', itemValues: [
    ValueSpec('pin', 'PIN'),
    ValueSpec('designation', 'Designation'),
    ValueSpec('grade', 'Grade'),
    ValueSpec('step', 'Step', format: ValueFormat.number),
    ValueSpec('basic', 'Basic Salary', format: ValueFormat.money),
    ValueSpec('bonus_review.bonus_amount', 'Bonus', format: ValueFormat.money),
    ValueSpec('is_withheld', 'Bonus Withheld', format: ValueFormat.yesNo),
  ]),
];
