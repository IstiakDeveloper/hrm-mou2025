import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'time_common.dart';

const _statusOptions = [
  Option('present', 'উপস্থিত'),
  Option('late', 'বিলম্ব'),
  Option('half_day', 'অর্ধদিবস'),
  Option('absent', 'অনুপস্থিত'),
  Option('leave', 'ছুটি'),
];

const _device = FieldSpec('device_id', 'হাজিরা মেশিন', kind: FieldKind.select, optionsFrom: 'devices', initialFrom: 'attendance.device_id');
const _remarks = FieldSpec('remarks', 'মন্তব্য', kind: FieldKind.multiline, initialFrom: 'attendance.remarks');

const _createFields = [
  FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'employees', optionLabel: employeeOption),
  FieldSpec('date', 'তারিখ', kind: FieldKind.date, required: true, initialFrom: 'date', initial: 'today'),
  FieldSpec('check_in', 'প্রবেশের সময়', kind: FieldKind.time),
  FieldSpec('check_out', 'বের হওয়ার সময়', kind: FieldKind.time),
  FieldSpec('status', 'অবস্থা', kind: FieldKind.select, required: true, options: _statusOptions),
  _device,
  _remarks,
];

const _editFields = [
  FieldSpec('check_in', 'প্রবেশের সময়', kind: FieldKind.time, initialFrom: 'check_in'),
  FieldSpec('check_out', 'বের হওয়ার সময়', kind: FieldKind.time, initialFrom: 'check_out'),
  FieldSpec('status', 'অবস্থা', kind: FieldKind.select, required: true, options: _statusOptions, initialFrom: 'attendance.status'),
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
  title: 'দৈনিক হাজিরা',
  path: 'attendance',
  icon: Icons.how_to_reg_outlined,
  permission: 'attendance.view',
  listProp: 'attendances',
  titlePath: employeeTitle,
  subtitlePaths: employeePlace,
  statusPath: 'status',
  facts: [
    ValueSpec('check_in', 'প্রবেশ', format: ValueFormat.time),
    ValueSpec('check_out', 'বের', format: ValueFormat.time),
    ValueSpec('date', 'তারিখ', format: ValueFormat.date),
  ],
  filters: [
    FieldSpec('date', 'তারিখ', kind: FieldKind.date),
    FieldSpec(
      'status',
      'অবস্থা',
      kind: FieldKind.select,
      options: [..._statusOptions, Option('on_duty', 'দায়িত্বে'), Option('holiday', 'ছুটির দিন'), Option('weekend', 'সাপ্তাহিক ছুটি')],
    ),
    FieldSpec('movement_filter', 'মুভমেন্ট', kind: FieldKind.select, options: [Option('with-movement', 'মুভমেন্ট আছে'), Option('without-movement', 'মুভমেন্ট নেই')]),
    branchFilter,
    departmentFilter,
    projectFilter,
  ],
  sections: [
    SectionSpec('হাজিরা', values: [
      ValueSpec('date', 'তারিখ', format: ValueFormat.date),
      ValueSpec('check_in', 'প্রবেশের সময়', format: ValueFormat.time),
      ValueSpec('check_out', 'বের হওয়ার সময়', format: ValueFormat.time),
      ValueSpec('device.name', 'হাজিরা মেশিন'),
      ValueSpec('remarks|auto_remarks', 'মন্তব্য'),
    ]),
    SectionSpec('কর্মী', values: [
      ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
      ValueSpec('employee.designation.name', 'পদবি'),
      ValueSpec('employee.department.name', 'বিভাগ'),
      ValueSpec('employee.branch.name', 'শাখা'),
    ]),
    SectionSpec('মুভমেন্ট', listPath: 'movements', itemTitle: 'purpose', itemValues: [
      ValueSpec('movement_type', 'ধরন', format: ValueFormat.status),
      ValueSpec('destination', 'গন্তব্য'),
      ValueSpec('from_datetime', 'শুরু', format: ValueFormat.dateTime),
      ValueSpec('actual_return_datetime', 'ফেরা', format: ValueFormat.dateTime),
    ]),
  ],
  create: ActionSpec(
    id: 'create',
    label: 'হাজিরা দিন',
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
      label: 'হাজিরা সংশোধন',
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
      label: 'হাজিরা মুছুন',
      path: 'attendance/{attendance_record_id}',
      method: 'DELETE',
      icon: Icons.delete_outline,
      permission: 'attendance.delete',
      when: _isSaved,
      confirm: 'এই দিনের হাজিরা মুছে যাবে। আর ফেরানো যাবে না।',
      destructive: true,
      closes: true,
    ),
  ],
  pageActions: [
    ActionSpec(
      id: 'bulk',
      label: 'একসঙ্গে অনেকের হাজিরা',
      path: 'attendance/bulk-store',
      icon: Icons.group_add_outlined,
      permission: 'attendance.view',
      when: _mayBulk,
      formPath: 'attendance/create',
      confirm: 'আগে হাজিরা থাকলে নতুন সময় দিয়ে বদলে যাবে।',
      fields: [
        FieldSpec('date', 'তারিখ', kind: FieldKind.date, required: true, initialFrom: 'date', initial: 'today'),
        FieldSpec('attendances', 'কর্মীদের হাজিরা', kind: FieldKind.rows, required: true, columns: [
          FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'employees', optionLabel: employeeOption),
          FieldSpec('check_in', 'প্রবেশের সময়', kind: FieldKind.time, required: true, initial: '09:00'),
          FieldSpec('check_out', 'বের হওয়ার সময়', kind: FieldKind.time, initial: '17:00'),
          FieldSpec('remarks', 'মন্তব্য'),
        ]),
      ],
    ),
    ActionSpec(
      id: 'sync-devices',
      label: 'মেশিন থেকে হাজিরা আনুন',
      path: 'attendance/sync-devices',
      icon: Icons.sync,
      permission: 'attendance.sync',
      when: _managesTeam,
      confirm: 'হাজিরা মেশিনের তথ্য এখন মিলিয়ে নেওয়া হবে।',
    ),
  ],
  keywords: 'attendance team daily check in out present absent late হাজিরা উপস্থিতি অনুপস্থিত বিলম্ব দল',
);

const _counts = [
  ValueSpec('present', 'উপস্থিত'),
  ValueSpec('late', 'বিলম্ব'),
  ValueSpec('half_day', 'অর্ধদিবস'),
  ValueSpec('absent', 'অনুপস্থিত'),
  ValueSpec('leave', 'ছুটি'),
  ValueSpec('on_duty', 'দায়িত্বে'),
  ValueSpec('weekend', 'সাপ্তাহিক ছুটি'),
  ValueSpec('holiday', 'ছুটির দিন'),
];

const _s = ValueFormat.status;

/// `dailyStatusByEmployee` holds one day-to-status map per person.
const _days = [
  ValueSpec('1.status', '১ তারিখ', format: _s),
  ValueSpec('2.status', '২ তারিখ', format: _s),
  ValueSpec('3.status', '৩ তারিখ', format: _s),
  ValueSpec('4.status', '৪ তারিখ', format: _s),
  ValueSpec('5.status', '৫ তারিখ', format: _s),
  ValueSpec('6.status', '৬ তারিখ', format: _s),
  ValueSpec('7.status', '৭ তারিখ', format: _s),
  ValueSpec('8.status', '৮ তারিখ', format: _s),
  ValueSpec('9.status', '৯ তারিখ', format: _s),
  ValueSpec('10.status', '১০ তারিখ', format: _s),
  ValueSpec('11.status', '১১ তারিখ', format: _s),
  ValueSpec('12.status', '১২ তারিখ', format: _s),
  ValueSpec('13.status', '১৩ তারিখ', format: _s),
  ValueSpec('14.status', '১৪ তারিখ', format: _s),
  ValueSpec('15.status', '১৫ তারিখ', format: _s),
  ValueSpec('16.status', '১৬ তারিখ', format: _s),
  ValueSpec('17.status', '১৭ তারিখ', format: _s),
  ValueSpec('18.status', '১৮ তারিখ', format: _s),
  ValueSpec('19.status', '১৯ তারিখ', format: _s),
  ValueSpec('20.status', '২০ তারিখ', format: _s),
  ValueSpec('21.status', '২১ তারিখ', format: _s),
  ValueSpec('22.status', '২২ তারিখ', format: _s),
  ValueSpec('23.status', '২৩ তারিখ', format: _s),
  ValueSpec('24.status', '২৪ তারিখ', format: _s),
  ValueSpec('25.status', '২৫ তারিখ', format: _s),
  ValueSpec('26.status', '২৬ তারিখ', format: _s),
  ValueSpec('27.status', '২৭ তারিখ', format: _s),
  ValueSpec('28.status', '২৮ তারিখ', format: _s),
  ValueSpec('29.status', '২৯ তারিখ', format: _s),
  ValueSpec('30.status', '৩০ তারিখ', format: _s),
  ValueSpec('31.status', '৩১ তারিখ', format: _s),
];

/// Current month only: a detail path cannot carry the list's month filter.
const monthlyAttendanceResource = ResourceSpec(
  id: 'attendance-monthly',
  title: 'চলতি মাসের হাজিরা',
  path: 'attendance/monthly',
  icon: Icons.calendar_month_outlined,
  permission: 'attendance.view',
  listProp: 'employees',
  titlePath: 'name_bn|name_en',
  subtitlePaths: ['designation.name', 'branch.name'],
  facts: [ValueSpec('pin', 'PIN', format: ValueFormat.text), ValueSpec('department.name', 'বিভাগ')],
  filters: [branchFilter, departmentFilter, projectFilter],
  detailPath: 'attendance/monthly?search={employee_id}',
  sections: [
    SectionSpec('মাসের হিসাব', listPath: 'summaryByEmployee', itemValues: _counts),
    SectionSpec('দিনভিত্তিক হাজিরা', listPath: 'dailyStatusByEmployee', itemValues: _days),
  ],
  keywords: 'monthly attendance sheet month মাসিক হাজিরা মাস দিন',
);

const _person = [
  ValueSpec('designation', 'পদবি'),
  ValueSpec('department', 'বিভাগ'),
  ValueSpec('check_in', 'প্রবেশ', format: ValueFormat.time),
  ValueSpec('check_out', 'বের', format: ValueFormat.time),
];

const dailyBranchSummaryResource = ResourceSpec(
  id: 'attendance-daily-branch-summary',
  title: 'শাখার দৈনিক সারাংশ',
  path: 'attendance/daily-branch-summary',
  icon: Icons.account_tree_outlined,
  permission: 'attendance.view',
  listProp: 'branchesSummary',
  facts: [
    ValueSpec('counts.present', 'উপস্থিত'),
    ValueSpec('counts.late', 'বিলম্ব'),
    ValueSpec('counts.absent', 'অনুপস্থিত'),
    ValueSpec('counts.leave', 'ছুটি'),
    ValueSpec('counts.on_duty', 'দায়িত্বে'),
    ValueSpec('movementCount', 'মুভমেন্ট'),
  ],
  filters: [FieldSpec('date', 'তারিখ', kind: FieldKind.date), branchFilter, departmentFilter],
  sections: [
    SectionSpec('সংখ্যা', values: [
      ValueSpec('counts.present', 'উপস্থিত'),
      ValueSpec('counts.late', 'বিলম্ব'),
      ValueSpec('counts.half_day', 'অর্ধদিবস'),
      ValueSpec('counts.absent', 'অনুপস্থিত'),
      ValueSpec('counts.leave', 'ছুটি'),
      ValueSpec('counts.on_duty', 'দায়িত্বে'),
      ValueSpec('counts.weekend', 'সাপ্তাহিক ছুটি'),
      ValueSpec('counts.holiday', 'ছুটির দিন'),
      ValueSpec('movementCount', 'মুভমেন্ট'),
    ]),
    SectionSpec('অনুপস্থিত', listPath: 'employeesByStatus.absent', itemTitle: 'name', itemValues: _person),
    SectionSpec('বিলম্ব', listPath: 'employeesByStatus.late', itemTitle: 'name', itemValues: _person),
    SectionSpec('অর্ধদিবস', listPath: 'employeesByStatus.half_day', itemTitle: 'name', itemValues: _person),
    SectionSpec('ছুটিতে', listPath: 'employeesByStatus.leave', itemTitle: 'name', itemValues: [ValueSpec('designation', 'পদবি'), ValueSpec('leave_type', 'ছুটির ধরন')]),
    SectionSpec('দায়িত্বে', listPath: 'employeesByStatus.on_duty', itemTitle: 'name', itemValues: _person),
    SectionSpec('উপস্থিত', listPath: 'employeesByStatus.present', itemTitle: 'name', itemValues: _person),
  ],
  keywords: 'branch daily summary শাখা দৈনিক সারাংশ উপস্থিতি',
);
