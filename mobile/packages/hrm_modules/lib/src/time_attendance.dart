import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'time_common.dart';

const _statusOptions = [
  Option('present', 'Present'),
  Option('late', 'Late'),
  Option('half_day', 'Half Day'),
  Option('absent', 'Absent'),
  Option('leave', 'Leave'),
];

const _device = FieldSpec('device_id', 'Attendance Devices', kind: FieldKind.select, optionsFrom: 'devices', initialFrom: 'attendance.device_id');
const _remarks = FieldSpec('remarks', 'Remarks', kind: FieldKind.multiline, initialFrom: 'attendance.remarks');

const _createFields = [
  FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, required: true, optionsFrom: 'employees', optionLabel: employeeOption),
  FieldSpec('date', 'Date', kind: FieldKind.date, required: true, initialFrom: 'date', initial: 'today'),
  FieldSpec('check_in', 'Check-in Time', kind: FieldKind.time),
  FieldSpec('check_out', 'Check-out Time', kind: FieldKind.time),
  FieldSpec('status', 'Status', kind: FieldKind.select, required: true, options: _statusOptions),
  _device,
  _remarks,
];

const _editFields = [
  FieldSpec('check_in', 'Check-in Time', kind: FieldKind.time, initialFrom: 'check_in'),
  FieldSpec('check_out', 'Check-out Time', kind: FieldKind.time, initialFrom: 'check_out'),
  FieldSpec('status', 'Status', kind: FieldKind.select, required: true, options: _statusOptions, initialFrom: 'attendance.status'),
  _device,
  _remarks,
];

/// The website hides team entry from people who only have their own record.
bool _managesTeam(Record props) {
  final flags = props['userPermissions'];
  return flags is Map && (flags['isEmployee'] != true || flags['isBranchManager'] == true || flags['isDepartmentHead'] == true);
}

bool _mayBulk(Record props) {
  final flags = props['userPermissions'];
  return flags is Map && flags['isSuperAdmin'] == true && flags['isBulkAttendanceEnabled'] == true;
}

/// Rows without a saved punch are calculated by the server and cannot be edited.
bool _isSaved(Record row) => row['attendance_record_id'] != null;

const attendanceResource = ResourceSpec(
  id: 'attendance',
  title: 'Daily Attendance',
  path: 'attendance',
  icon: Icons.how_to_reg_outlined,
  permission: 'attendance.view',
  listProp: 'attendances',
  titlePath: employeeTitle,
  subtitlePaths: employeePlace,
  statusPath: 'status',
  facts: [
    ValueSpec('check_in', 'In', format: ValueFormat.time),
    ValueSpec('check_out', 'Out', format: ValueFormat.time),
    ValueSpec('date', 'Date', format: ValueFormat.date),
  ],
  filters: [
    FieldSpec('date', 'Date', kind: FieldKind.date),
    FieldSpec(
      'status',
      'Status',
      kind: FieldKind.select,
      options: [..._statusOptions, Option('on_duty', 'On Duty'), Option('holiday', 'Holiday'), Option('weekend', 'Weekend')],
    ),
    FieldSpec('movement_filter', 'Movement', kind: FieldKind.select, options: [Option('with-movement', 'Has movement'), Option('without-movement', 'No movement')]),
    branchFilter,
    departmentFilter,
    projectFilter,
  ],
  sections: [
    SectionSpec('Attendance', values: [
      ValueSpec('date', 'Date', format: ValueFormat.date),
      ValueSpec('check_in', 'Check-in Time', format: ValueFormat.time),
      ValueSpec('check_out', 'Check-out Time', format: ValueFormat.time),
      ValueSpec('device.name', 'Attendance Devices'),
      ValueSpec('remarks|auto_remarks', 'Remarks'),
    ]),
    SectionSpec('Employee', values: [
      ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
      ValueSpec('employee.designation.name', 'Designation'),
      ValueSpec('employee.department.name', 'Department'),
      ValueSpec('employee.branch.name', 'Branch'),
    ]),
    SectionSpec('Movement', listPath: 'movements', itemTitle: 'purpose', itemValues: [
      ValueSpec('movement_type', 'Type', format: ValueFormat.status),
      ValueSpec('destination', 'Destination'),
      ValueSpec('from_datetime', 'Start', format: ValueFormat.dateTime),
      ValueSpec('actual_return_datetime', 'Returned', format: ValueFormat.dateTime),
    ]),
  ],
  create: ActionSpec(
    id: 'create',
    label: 'Add Attendance',
    path: 'attendance',
    icon: Icons.add,
    permission: 'attendance.create',
    when: _managesTeam,
    formPath: 'attendance/create',
    fields: _createFields,
  ),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'Edit Attendance',
      path: 'attendance/{attendance_record_id}',
      method: 'PUT',
      icon: Icons.edit_outlined,
      permission: 'attendance.edit',
      when: _isSaved,
      formPath: 'attendance/{attendance_record_id}/edit',
      fields: _editFields,
    ),
    ActionSpec(
      id: 'delete',
      label: 'Delete Attendance',
      path: 'attendance/{attendance_record_id}',
      method: 'DELETE',
      icon: Icons.delete_outline,
      permission: 'attendance.delete',
      when: _isSaved,
      confirm: 'Attendance for this day will be deleted and cannot be restored.',
      destructive: true,
      closes: true,
    ),
  ],
  pageActions: [
    ActionSpec(
      id: 'bulk',
      label: 'Bulk Attendance',
      path: 'attendance/bulk-store',
      icon: Icons.group_add_outlined,
      permission: 'attendance.view',
      when: _mayBulk,
      formPath: 'attendance/create',
      confirm: 'Existing attendance will be replaced with the new times.',
      fields: [
        FieldSpec('date', 'Date', kind: FieldKind.date, required: true, initialFrom: 'date', initial: 'today'),
        FieldSpec('attendances', 'Employee Attendance', kind: FieldKind.rows, required: true, columns: [
          FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, required: true, optionsFrom: 'employees', optionLabel: employeeOption),
          FieldSpec('check_in', 'Check-in Time', kind: FieldKind.time, required: true, initial: '09:00'),
          FieldSpec('check_out', 'Check-out Time', kind: FieldKind.time, initial: '17:00'),
          FieldSpec('remarks', 'Remarks'),
        ]),
      ],
    ),
    ActionSpec(
      id: 'sync-devices',
      label: 'Fetch from Devices',
      path: 'attendance/sync-devices',
      icon: Icons.sync,
      permission: 'attendance.sync',
      when: _managesTeam,
      confirm: 'Attendance devices will be synced now.',
    ),
  ],
  keywords: 'attendance team daily check in out present absent late হাজিরা উপস্থিতি অনুপস্থিত বিলম্ব দল',
);

const _counts = [
  ValueSpec('present', 'Present'),
  ValueSpec('late', 'Late'),
  ValueSpec('half_day', 'Half Day'),
  ValueSpec('absent', 'Absent'),
  ValueSpec('leave', 'Leave'),
  ValueSpec('on_duty', 'On Duty'),
  ValueSpec('weekend', 'Weekend'),
  ValueSpec('holiday', 'Holiday'),
];

const _s = ValueFormat.status;

/// `dailyStatusByEmployee` holds one day-to-status map per person.
const _days = [
  ValueSpec('1.status', 'Day 1', format: _s),
  ValueSpec('2.status', 'Day 2', format: _s),
  ValueSpec('3.status', 'Day 3', format: _s),
  ValueSpec('4.status', 'Day 4', format: _s),
  ValueSpec('5.status', 'Day 5', format: _s),
  ValueSpec('6.status', 'Day 6', format: _s),
  ValueSpec('7.status', 'Day 7', format: _s),
  ValueSpec('8.status', 'Day 8', format: _s),
  ValueSpec('9.status', 'Day 9', format: _s),
  ValueSpec('10.status', 'Day 10', format: _s),
  ValueSpec('11.status', 'Day 11', format: _s),
  ValueSpec('12.status', 'Day 12', format: _s),
  ValueSpec('13.status', 'Day 13', format: _s),
  ValueSpec('14.status', 'Day 14', format: _s),
  ValueSpec('15.status', 'Day 15', format: _s),
  ValueSpec('16.status', 'Day 16', format: _s),
  ValueSpec('17.status', 'Day 17', format: _s),
  ValueSpec('18.status', 'Day 18', format: _s),
  ValueSpec('19.status', 'Day 19', format: _s),
  ValueSpec('20.status', 'Day 20', format: _s),
  ValueSpec('21.status', 'Day 21', format: _s),
  ValueSpec('22.status', 'Day 22', format: _s),
  ValueSpec('23.status', 'Day 23', format: _s),
  ValueSpec('24.status', 'Day 24', format: _s),
  ValueSpec('25.status', 'Day 25', format: _s),
  ValueSpec('26.status', 'Day 26', format: _s),
  ValueSpec('27.status', 'Day 27', format: _s),
  ValueSpec('28.status', 'Day 28', format: _s),
  ValueSpec('29.status', 'Day 29', format: _s),
  ValueSpec('30.status', 'Day 30', format: _s),
  ValueSpec('31.status', 'Day 31', format: _s),
];

/// Current month only: a detail path cannot carry the list's month filter.
const monthlyAttendanceResource = ResourceSpec(
  id: 'attendance-monthly',
  title: 'Attendance This Month',
  path: 'attendance/monthly',
  icon: Icons.calendar_month_outlined,
  permission: 'attendance.view',
  listProp: 'employees',
  titlePath: 'name_en|name_bn',
  subtitlePaths: ['designation.name', 'branch.name'],
  facts: [ValueSpec('pin', 'PIN', format: ValueFormat.text), ValueSpec('department.name', 'Department')],
  filters: [branchFilter, departmentFilter, projectFilter],
  detailPath: 'attendance/monthly?search={employee_id}',
  sections: [
    SectionSpec('Monthly Calculation', listPath: 'summaryByEmployee', itemValues: _counts),
    SectionSpec('Day by Day', listPath: 'dailyStatusByEmployee', itemValues: _days),
  ],
  keywords: 'monthly attendance sheet month মাসিক হাজিরা মাস দিন',
);

const _person = [
  ValueSpec('designation', 'Designation'),
  ValueSpec('department', 'Department'),
  ValueSpec('check_in', 'In', format: ValueFormat.time),
  ValueSpec('check_out', 'Out', format: ValueFormat.time),
];

const dailyBranchSummaryResource = ResourceSpec(
  id: 'attendance-daily-branch-summary',
  title: 'Daily Branch Summary',
  path: 'attendance/daily-branch-summary',
  icon: Icons.account_tree_outlined,
  permission: 'attendance.view',
  listProp: 'branchesSummary',
  facts: [
    ValueSpec('counts.present', 'Present'),
    ValueSpec('counts.late', 'Late'),
    ValueSpec('counts.absent', 'Absent'),
    ValueSpec('counts.leave', 'Leave'),
    ValueSpec('counts.on_duty', 'On Duty'),
    ValueSpec('movementCount', 'Movement'),
  ],
  filters: [FieldSpec('date', 'Date', kind: FieldKind.date), branchFilter, departmentFilter],
  sections: [
    SectionSpec('Count', values: [
      ValueSpec('counts.present', 'Present'),
      ValueSpec('counts.late', 'Late'),
      ValueSpec('counts.half_day', 'Half Day'),
      ValueSpec('counts.absent', 'Absent'),
      ValueSpec('counts.leave', 'Leave'),
      ValueSpec('counts.on_duty', 'On Duty'),
      ValueSpec('counts.weekend', 'Weekend'),
      ValueSpec('counts.holiday', 'Holiday'),
      ValueSpec('movementCount', 'Movement'),
    ]),
    SectionSpec('Absent', listPath: 'employeesByStatus.absent', itemTitle: 'name', itemValues: _person),
    SectionSpec('Late', listPath: 'employeesByStatus.late', itemTitle: 'name', itemValues: _person),
    SectionSpec('Half Day', listPath: 'employeesByStatus.half_day', itemTitle: 'name', itemValues: _person),
    SectionSpec('On Leave', listPath: 'employeesByStatus.leave', itemTitle: 'name', itemValues: [ValueSpec('designation', 'Designation'), ValueSpec('leave_type', 'Leave Type')]),
    SectionSpec('On Duty', listPath: 'employeesByStatus.on_duty', itemTitle: 'name', itemValues: _person),
    SectionSpec('Present', listPath: 'employeesByStatus.present', itemTitle: 'name', itemValues: _person),
  ],
  pageActions: [
    ActionSpec(id: 'print', label: 'Print Summary', path: 'attendance/daily-branch-summary', method: 'GET', icon: Icons.print_outlined, permission: 'attendance.view', print: PrintOptions()),
  ],
  keywords: 'branch daily summary শাখা দৈনিক সারাংশ উপস্থিতি',
);
