import 'package:resource_kit/resource_kit.dart';

/// Pieces shared by the attendance, movement and leave specs.

const employeeTitle = 'employee.name_en|employee.name_bn|employee.name';
const employeePlace = ['employee.designation.name', 'employee.branch.name'];

const branchFilter = FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches');
const departmentFilter = FieldSpec('department_id', 'Department', kind: FieldKind.select, optionsFrom: 'departments');
const projectFilter = FieldSpec('project_id', 'Project', kind: FieldKind.select, optionsFrom: 'projects');
const employeeFilter = FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, optionsFrom: 'employees');
const zoneFilter = FieldSpec('zone_id', 'Zone', kind: FieldKind.select, optionsFrom: 'zones');
const regionFilter = FieldSpec('regional_office_id', 'Regional Office', kind: FieldKind.select, optionsFrom: 'regionalOffices');
const fromDateFilter = FieldSpec('from_date', 'Start Date', kind: FieldKind.date, initialFrom: 'filters.from_date');
const toDateFilter = FieldSpec('to_date', 'End Date', kind: FieldKind.date, initialFrom: 'filters.to_date');

const monthOptions = [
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

/// `Name · PIN` with the workplace, so two people with one name can be told apart.
String employeeOption(Record row) {
  final name = readFirst(row, 'name_en|name_bn|name') ?? row['id'];
  final pin = readFirst(row, 'pin|employee_code|employee_id');
  final place = readFirst(row, 'branch_name|branch.name|department.name');
  return [name, ?pin, ?place].join(' · ');
}

bool isPending(Record r) => r['status'] == 'pending';
bool superAdminOnly(Access access) => access.isSuperAdmin;
bool notSuperAdmin(Access access) => !access.isSuperAdmin;
