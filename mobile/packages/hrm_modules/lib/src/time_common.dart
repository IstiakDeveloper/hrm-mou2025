import 'package:resource_kit/resource_kit.dart';

/// Pieces shared by the attendance, movement and leave specs.

const employeeTitle = 'employee.name_bn|employee.name_en|employee.name';
const employeePlace = ['employee.designation.name', 'employee.branch.name'];

const branchFilter = FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches');
const departmentFilter = FieldSpec('department_id', 'বিভাগ', kind: FieldKind.select, optionsFrom: 'departments');
const projectFilter = FieldSpec('project_id', 'প্রকল্প', kind: FieldKind.select, optionsFrom: 'projects');
const employeeFilter = FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, optionsFrom: 'employees');
const zoneFilter = FieldSpec('zone_id', 'জোন', kind: FieldKind.select, optionsFrom: 'zones');
const regionFilter = FieldSpec('regional_office_id', 'আঞ্চলিক অফিস', kind: FieldKind.select, optionsFrom: 'regionalOffices');
const fromDateFilter = FieldSpec('from_date', 'শুরুর তারিখ', kind: FieldKind.date, initialFrom: 'filters.from_date');
const toDateFilter = FieldSpec('to_date', 'শেষ তারিখ', kind: FieldKind.date, initialFrom: 'filters.to_date');

const monthOptions = [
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

/// `কর্মীর নাম · PIN` with the workplace, so two people with one name can be told apart.
String employeeOption(Record row) {
  final name = readFirst(row, 'name_bn|name_en|name') ?? row['id'];
  final pin = readFirst(row, 'pin|employee_code|employee_id');
  final place = readFirst(row, 'branch_name|branch.name|department.name');
  return [name, ?pin, ?place].join(' · ');
}

bool isPending(Record r) => r['status'] == 'pending';
bool superAdminOnly(Access access) => access.isSuperAdmin;
bool notSuperAdmin(Access access) => !access.isSuperAdmin;
