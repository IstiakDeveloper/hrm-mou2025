import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'time_common.dart';

const _admin = 'attendance.admin';

const _deviceFields = [
  FieldSpec('device_id', 'Device ID', required: true, initialFrom: 'device.device_id'),
  FieldSpec('name', 'Device Name', required: true, initialFrom: 'device.name'),
  FieldSpec('ip_address', 'IP Address', required: true, initialFrom: 'device.ip_address'),
  FieldSpec('port', 'Port', kind: FieldKind.number, required: true, min: 1, max: 65535, initialFrom: 'device.port', initial: 4370),
  FieldSpec('serial_number', 'Serial Number', initialFrom: 'device.serial_number', help: 'The serial number printed on the device.'),
  FieldSpec('branch_id', 'Branch', kind: FieldKind.select, required: true, optionsFrom: 'branches', initialFrom: 'device.branch_id'),
  FieldSpec(
    'status',
    'Status',
    kind: FieldKind.select,
    required: true,
    options: [Option('active', 'Active'), Option('inactive', 'Inactive'), Option('maintenance', 'Under Maintenance')],
    initialFrom: 'device.status',
    initial: 'active',
  ),
  ..._deviceFlags,
];

const _deviceFlags = [
  FieldSpec('adms_enabled', 'Direct attendance (ADMS)', kind: FieldKind.toggle, initialFrom: 'device.adms_enabled|adms_enabled', help: 'The device sends attendance to the server itself.'),
  FieldSpec('agent_sync_enabled', 'Attendance from office PC', kind: FieldKind.toggle, initialFrom: 'device.agent_sync_enabled|agent_sync_enabled', initial: true),
];

const deviceResource = ResourceSpec(
  id: 'attendance-devices',
  title: 'Attendance Devices',
  path: 'attendance/devices',
  icon: Icons.sensors,
  permission: _admin,
  listProp: 'devices',
  subtitlePaths: ['branch.name', 'device_id'],
  statusPath: 'status',
  facts: [
    ValueSpec('ip_address', 'IP', format: ValueFormat.text),
    ValueSpec('adms_enabled', 'ADMS', format: ValueFormat.yesNo),
    ValueSpec('last_adms_at', 'Last Contact', format: ValueFormat.dateTime),
  ],
  filters: [
    branchFilter,
    FieldSpec('status', 'Status', kind: FieldKind.select, options: [Option('active', 'Active'), Option('inactive', 'Inactive'), Option('maintenance', 'Under Maintenance')]),
  ],
  sections: [
    SectionSpec('Device', values: [
      ValueSpec('device_id', 'Device ID', format: ValueFormat.text),
      ValueSpec('serial_number', 'Serial Number', format: ValueFormat.text),
      ValueSpec('branch.name', 'Branch'),
      ValueSpec('ip_address', 'IP Address', format: ValueFormat.text),
      ValueSpec('port', 'Port', format: ValueFormat.text),
    ]),
    SectionSpec('Connection', values: [
      ValueSpec('adms_enabled', 'Direct attendance (ADMS)', format: ValueFormat.yesNo),
      ValueSpec('agent_sync_enabled', 'Attendance from office PC', format: ValueFormat.yesNo),
      ValueSpec('last_adms_at', 'Last ADMS Contact', format: ValueFormat.dateTime),
      ValueSpec('last_sync_at', 'Last Sync', format: ValueFormat.dateTime),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'Add Device', path: 'attendance/devices', icon: Icons.add, permission: _admin, formPath: 'attendance/devices/create', fields: _deviceFields),
  actions: [
    ActionSpec(id: 'test', label: 'Check Connection', path: 'attendance/devices/{id}/test-connection', icon: Icons.network_check, permission: _admin, primary: true, confirm: 'Checks whether the device has contacted the server.'),
    ActionSpec(id: 'flags', label: 'Attendance Sending Method', path: 'attendance/devices/{id}/sync-flags', method: 'PATCH', icon: Icons.sync_alt, permission: _admin, fields: _deviceFlags),
    ActionSpec(id: 'edit', label: 'Edit Device', path: 'attendance/devices/{id}', method: 'PUT', icon: Icons.edit_outlined, permission: _admin, formPath: 'attendance/devices/{id}/edit', fields: _deviceFields),
    ActionSpec(id: 'delete', label: 'Delete Device', path: 'attendance/devices/{id}', method: 'DELETE', icon: Icons.delete_outline, permission: _admin, confirm: 'It cannot be deleted if it has attendance records.', destructive: true, closes: true),
  ],
  pageActions: [
    ActionSpec(
      id: 'sync-settings',
      label: 'Office PC Attendance On/Off',
      path: 'attendance/devices/sync-settings',
      method: 'PUT',
      icon: Icons.computer_outlined,
      permission: _admin,
      confirm: 'Applies to all devices.',
      fields: [FieldSpec('agent_sync_enabled', 'Collect attendance from office PC', kind: FieldKind.toggle, initialFrom: 'syncSettings.agent_sync_enabled')],
    ),
    ActionSpec(
      id: 'log-keep',
      label: 'Days to Keep Attendance on Device',
      path: 'attendance/settings/device-log-keep',
      method: 'PUT',
      icon: Icons.history,
      permission: _admin,
      formPath: 'attendance/settings',
      fields: [FieldSpec('attlog_keep_days', 'Days to Keep', kind: FieldKind.number, required: true, min: 1, max: 90, initialFrom: 'attlogKeepDays', help: 'Names, fingerprints and face photos are not deleted.')],
    ),
  ],
  keywords: 'device zkteco machine adms sync মেশিন ডিভাইস ফিঙ্গারপ্রিন্ট',
);

String _pushOption(Record row) {
  final state = row['on_device'] == true ? 'On Device' : (row['queued'] == true ? 'Waiting' : (row['can_push'] == true ? 'Can Be Sent' : 'No Device Number'));
  return '${row['name']} · ${row['employee_code']} · $state';
}

bool _acceptsPush(Record row) => row['adms_enabled'] == true;

const devicePushResource = ResourceSpec(
  id: 'attendance-device-push',
  title: 'Send Employees to Device',
  path: 'attendance/settings',
  icon: Icons.person_add_alt_outlined,
  permission: _admin,
  listProp: 'devicePushes',
  searchParam: null,
  subtitlePaths: ['branch_name'],
  facts: [
    ValueSpec('known_users', 'On Device'),
    ValueSpec('missing_users', 'Pending'),
    ValueSpec('pending_commands', 'Waiting'),
    ValueSpec('last_adms_at', 'Last Contact', format: ValueFormat.dateTime),
  ],
  actions: [
    ActionSpec(
      id: 'push',
      label: 'Send Employees',
      path: 'attendance/settings/devices/{id}/push-missing',
      icon: Icons.send_to_mobile_outlined,
      permission: _admin,
      primary: true,
      when: _acceptsPush,
      fields: [FieldSpec('employee_ids', 'Employees', kind: FieldKind.multiSelect, required: true, optionsFrom: 'employees', optionLabel: _pushOption, help: 'Only the name and number are sent. Existing ones are not sent again.')],
    ),
  ],
  keywords: 'push employee device enroll মেশিন কর্মী পাঠানো',
);

const biometricIdResource = ResourceSpec(
  id: 'attendance-biometric-ids',
  title: 'Biometric IDs',
  path: 'attendance/devices/biometric-ids',
  icon: Icons.badge_outlined,
  permission: _admin,
  listProp: 'employees',
  titlePath: 'name_en',
  searchParam: null,
  subtitlePaths: ['designation.name', 'branch.name'],
  facts: [ValueSpec('employee_id', 'Employee ID', format: ValueFormat.text), ValueSpec('biometric_id', 'Device Number', format: ValueFormat.text)],
  actions: [
    ActionSpec(
      id: 'set',
      label: 'Set Device Number',
      path: 'attendance/employees/{id}/biometric-id',
      method: 'PUT',
      icon: Icons.fingerprint,
      permission: 'attendance.edit',
      primary: true,
      fields: [FieldSpec('biometric_id', 'Device Number', required: true, initialFrom: 'biometric_id')],
    ),
  ],
  keywords: 'biometric id fingerprint number বায়োমেট্রিক আঙুলের ছাপ নম্বর',
);

const _weekdays = [
  Option(0, 'Sunday'),
  Option(1, 'Monday'),
  Option(2, 'Tuesday'),
  Option(3, 'Wednesday'),
  Option(4, 'Thursday'),
  Option(5, 'Friday'),
  Option(6, 'Saturday'),
];

const _settingFields = [
  FieldSpec('branch_id', 'Branch', kind: FieldKind.select, required: true, optionsFrom: 'branches', initialFrom: 'setting.branch_id'),
  FieldSpec('work_start_time', 'Office Start', kind: FieldKind.time, required: true, initialFrom: 'setting.work_start_time', initial: '09:00'),
  FieldSpec('work_end_time', 'Office End', kind: FieldKind.time, required: true, initialFrom: 'setting.work_end_time', initial: '17:00'),
  FieldSpec('late_threshold_minutes', 'Late Grace (minutes)', kind: FieldKind.number, required: true, min: 0, initialFrom: 'setting.late_threshold_minutes', initial: 15),
  FieldSpec('half_day_hours', 'Half Day Hours', kind: FieldKind.number, required: true, min: 1, initialFrom: 'setting.half_day_hours', initial: 4),
  FieldSpec('weekend_days', 'Weekend', kind: FieldKind.multiSelect, required: true, options: _weekdays, initialFrom: 'setting.weekend_days', initial: [5, 6], help: 'To open the office for a single day, use "Office Open Dates".'),
  FieldSpec('allow_multi_day_movement', 'Multi-day movement', kind: FieldKind.toggle, initialFrom: 'setting.allow_multi_day_movement'),
];

const attendanceSettingResource = ResourceSpec(
  id: 'attendance-settings',
  title: 'Branch Office Times',
  path: 'attendance/settings',
  icon: Icons.schedule,
  permission: _admin,
  listProp: 'settings',
  titlePath: 'branch.name',
  searchParam: null,
  facts: [
    ValueSpec('work_start_time', 'Start', format: ValueFormat.time),
    ValueSpec('work_end_time', 'Completed', format: ValueFormat.time),
    ValueSpec('late_threshold_minutes', 'Late Grace (minutes)'),
    ValueSpec('half_day_hours', 'Half Day (hours)'),
    ValueSpec('allow_multi_day_movement', 'Multi-day movement', format: ValueFormat.yesNo),
  ],
  create: ActionSpec(id: 'create', label: 'Set Branch Time', path: 'attendance/settings', icon: Icons.add, permission: _admin, formPath: 'attendance/settings/create', fields: _settingFields),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit Time', path: 'attendance/settings/{id}', method: 'PUT', icon: Icons.edit_outlined, permission: _admin, formPath: 'attendance/settings/{id}/edit', fields: _settingFields),
    ActionSpec(id: 'delete', label: 'Delete', path: 'attendance/settings/{id}', method: 'DELETE', icon: Icons.delete_outline, permission: _admin, confirm: 'This branch will use the general office time.', destructive: true, closes: true),
  ],
  pageActions: [
    ActionSpec(
      id: 'guard-shift',
      label: 'Security Guard Shift',
      path: 'attendance/settings/guard-shift',
      method: 'PUT',
      icon: Icons.shield_outlined,
      permission: _admin,
      formPath: 'attendance/settings',
      fields: [
        FieldSpec('is_enabled', 'Shift Enabled', kind: FieldKind.toggle, initialFrom: 'guardShift.is_enabled'),
        FieldSpec('work_on_weekend', 'Works on weekends', kind: FieldKind.toggle, initialFrom: 'guardShift.work_on_weekend'),
        FieldSpec('day_start', 'Day Shift Start', kind: FieldKind.time, required: true, initialFrom: 'guardShift.day_start'),
        FieldSpec('day_end', 'Day Shift End', kind: FieldKind.time, required: true, initialFrom: 'guardShift.day_end'),
        FieldSpec('night_start', 'Night Shift Start', kind: FieldKind.time, required: true, initialFrom: 'guardShift.night_start'),
        FieldSpec('night_end', 'Night Shift End', kind: FieldKind.time, required: true, initialFrom: 'guardShift.night_end'),
        FieldSpec('grace_minutes', 'Late Grace (minutes)', kind: FieldKind.number, required: true, min: 0, max: 180, initialFrom: 'guardShift.grace_minutes'),
        FieldSpec('designation_ids', 'For Designations', kind: FieldKind.multiSelect, optionsFrom: 'designations', initialFrom: 'guardShift.designation_ids'),
      ],
    ),
  ],
  keywords: 'attendance settings office time weekend guard shift অফিস সময় সাপ্তাহিক ছুটি প্রহরী শিফট',
);

bool _hasCustomTime(Record row) => row['custom_attendance_time'] != null;

const employeeTimeResource = ResourceSpec(
  id: 'attendance-employee-times',
  title: 'Employee Office Times',
  path: 'attendance/settings/employee-times',
  icon: Icons.manage_accounts_outlined,
  permission: _admin,
  listProp: 'employees',
  titlePath: 'name_en|name_bn',
  subtitlePaths: ['designation.name', 'branch.name'],
  facts: [
    ValueSpec('employee_id', 'Employee ID', format: ValueFormat.text),
    ValueSpec('custom_attendance_time.work_start_time', 'Custom Start', format: ValueFormat.time),
    ValueSpec('custom_attendance_time.work_end_time', 'Custom End', format: ValueFormat.time),
  ],
  filters: [FieldSpec('custom_only', 'Only those with custom times', kind: FieldKind.toggle)],
  summary: [
    ValueSpec('globalSettings.work_start_time', 'General Start', format: ValueFormat.time),
    ValueSpec('globalSettings.work_end_time', 'General End', format: ValueFormat.time),
  ],
  sections: [
    SectionSpec('Custom Time', values: [
      ValueSpec('custom_attendance_time.work_start_time', 'Office Start', format: ValueFormat.time),
      ValueSpec('custom_attendance_time.work_end_time', 'Office End', format: ValueFormat.time),
      ValueSpec('custom_attendance_time.late_threshold_minutes', 'Late Grace (minutes)'),
      ValueSpec('custom_attendance_time.half_day_hours', 'Half Day (hours)'),
      ValueSpec('custom_attendance_time.is_active', 'Open', format: ValueFormat.yesNo),
      ValueSpec('custom_attendance_time.remarks', 'Remarks'),
    ]),
  ],
  actions: [
    ActionSpec(
      id: 'set',
      label: 'Set Custom Time',
      path: 'attendance/settings/employee-times/{id}',
      method: 'PUT',
      icon: Icons.more_time,
      permission: _admin,
      primary: true,
      confirm: 'Past attendance of this employee will also be recalculated with the new time.',
      fields: [
        FieldSpec('work_start_time', 'Office Start', kind: FieldKind.time, required: true, initialFrom: 'custom_attendance_time.work_start_time', initial: '09:00'),
        FieldSpec('work_end_time', 'Office End', kind: FieldKind.time, required: true, initialFrom: 'custom_attendance_time.work_end_time', initial: '17:00'),
        FieldSpec('late_threshold_minutes', 'Late Grace (minutes)', kind: FieldKind.number, min: 0, max: 180, initialFrom: 'custom_attendance_time.late_threshold_minutes'),
        FieldSpec('half_day_hours', 'Half Day Hours', kind: FieldKind.number, min: 1, max: 12, initialFrom: 'custom_attendance_time.half_day_hours'),
        FieldSpec('is_active', 'Open', kind: FieldKind.toggle, initialFrom: 'custom_attendance_time.is_active', initial: true),
        FieldSpec('remarks', 'Remarks', kind: FieldKind.multiline, initialFrom: 'custom_attendance_time.remarks'),
      ],
    ),
    ActionSpec(
      id: 'remove',
      label: 'Remove Custom Time',
      path: 'attendance/settings/employee-times/{id}',
      method: 'DELETE',
      icon: Icons.delete_outline,
      permission: _admin,
      when: _hasCustomTime,
      confirm: 'This employee will use the general office time.',
      destructive: true,
      closes: true,
    ),
  ],
  keywords: 'employee attendance time custom কর্মী আলাদা সময়',
);

const officeOpenDateResource = ResourceSpec(
  id: 'attendance-office-open-dates',
  title: 'Office Open Dates',
  path: 'attendance/settings',
  icon: Icons.event_available_outlined,
  permission: _admin,
  listProp: 'officeOpenDates',
  titlePath: 'date',
  searchParam: null,
  subtitlePaths: ['note'],
  create: ActionSpec(
    id: 'create',
    label: 'Add Date',
    path: 'attendance/settings/office-open-dates',
    icon: Icons.add,
    permission: _admin,
    confirm: 'The office is treated as open on this date even if it is a weekend.',
    fields: [
      FieldSpec('date', 'Date', kind: FieldKind.date, required: true),
      FieldSpec('note', 'Reason'),
    ],
  ),
  actions: [
    ActionSpec(id: 'delete', label: 'Remove', path: 'attendance/settings/office-open-dates/{id}', method: 'DELETE', icon: Icons.delete_outline, permission: _admin, confirm: 'This date will follow the weekend rule again.', destructive: true, closes: true),
  ],
  keywords: 'office open date weekend working day অফিস খোলা দিন',
);

const multiDayBranchResource = ResourceSpec(
  id: 'attendance-multi-day-branches',
  title: 'Multi-Day Movement Branches',
  path: 'attendance/settings',
  icon: Icons.date_range_outlined,
  permission: _admin,
  listProp: 'branches',
  searchParam: null,
  facts: [
    ValueSpec('branch_code', 'Code', format: ValueFormat.text),
    ValueSpec('allow_multi_day_movement', 'Open', format: ValueFormat.yesNo),
  ],
  actions: [
    ActionSpec(
      id: 'toggle',
      label: 'Turn On or Off',
      path: 'attendance/settings/toggle-multi-day-movement',
      icon: Icons.toggle_on_outlined,
      permission: _admin,
      primary: true,
      fields: [
        FieldSpec('branch_id', 'Branch', kind: FieldKind.hidden, required: true, initialFrom: 'id'),
        FieldSpec('enabled', 'Multi-day movement', kind: FieldKind.toggle, initialFrom: 'allow_multi_day_movement'),
      ],
    ),
  ],
  pageActions: [
    ActionSpec(id: 'enable-all', label: 'Turn On for All Branches', path: 'attendance/settings/toggle-multi-day-movement', icon: Icons.done_all, permission: _admin, fixed: {'all': true, 'enabled': true}, confirm: 'Multi-day movement will be enabled for all branches.'),
    ActionSpec(id: 'disable-all', label: 'Turn Off for All Branches', path: 'attendance/settings/toggle-multi-day-movement', icon: Icons.block, permission: _admin, fixed: {'all': true, 'enabled': false}, confirm: 'Multi-day movement will be disabled for all branches.', destructive: true),
  ],
  keywords: 'multi day movement branch একাধিক দিন মুভমেন্ট শাখা',
);

const employeeBranchResource = ResourceSpec(
  id: 'attendance-employee-branches',
  title: 'Employee Extra Attendance Branches',
  path: 'attendance/settings',
  icon: Icons.person_pin_circle_outlined,
  permission: _admin,
  listProp: 'multiBranchPermissions.employees',
  searchParam: null,
  subtitlePaths: ['designation', 'primary_branch.name'],
  facts: [ValueSpec('pin', 'PIN', format: ValueFormat.text), ValueSpec('branches', 'Extra Branches')],
  create: ActionSpec(
    id: 'create',
    label: 'Set Employee Branches',
    path: 'attendance/settings/employee-branches',
    icon: Icons.add,
    permission: _admin,
    formPath: 'attendance/settings',
    fields: [
      FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, required: true, optionsFrom: 'multiBranchPermissions.allEmployees', optionLabel: employeeOption),
      FieldSpec('branch_ids', 'Branch', kind: FieldKind.multiSelect, required: true, optionsFrom: 'branches', help: 'Existing branches will be replaced by the new list.'),
    ],
  ),
  actions: [
    ActionSpec(id: 'delete', label: 'Remove Permission', path: 'attendance/settings/employee-branches/{employee_id}', method: 'DELETE', icon: Icons.delete_outline, permission: _admin, confirm: 'The employee can give attendance only at the own branch.', destructive: true, closes: true),
  ],
  keywords: 'employee multi branch attendance কর্মী বাড়তি শাখা হাজিরা',
);

const projectBranchResource = ResourceSpec(
  id: 'attendance-project-branches',
  title: 'Project Attendance Branches',
  path: 'attendance/settings',
  icon: Icons.hub_outlined,
  permission: _admin,
  listProp: 'multiBranchPermissions.projects',
  titlePath: 'project_name',
  searchParam: null,
  facts: [ValueSpec('staff_count', 'Employees'), ValueSpec('branches', 'Branch')],
  create: ActionSpec(
    id: 'create',
    label: 'Set Project Branches',
    path: 'attendance/settings/project-branches',
    icon: Icons.add,
    permission: _admin,
    formPath: 'attendance/settings',
    fields: [
      FieldSpec('project_id', 'Project', kind: FieldKind.select, required: true, optionsFrom: 'multiBranchPermissions.allProjects'),
      FieldSpec('branch_ids', 'Branch', kind: FieldKind.multiSelect, required: true, optionsFrom: 'branches', help: 'Existing branches will be replaced by the new list.'),
    ],
  ),
  actions: [
    ActionSpec(id: 'delete', label: 'Remove Permission', path: 'attendance/settings/project-branches/{project_id}', method: 'DELETE', icon: Icons.delete_outline, permission: _admin, confirm: 'Project employees can give attendance only at their own branch.', destructive: true, closes: true),
  ],
  keywords: 'project multi branch attendance প্রকল্প শাখা হাজিরা',
);

const _ruleEnabled = FieldSpec('is_enabled', 'Create attendance from movement', kind: FieldKind.toggle, initial: true);

bool _isEmployeeRule(Record row) => row['scope_type'] == 'employee';
bool _isGroupRule(Record row) => row['scope_type'] != 'employee';

const movementAutoAttendanceResource = ResourceSpec(
  id: 'attendance-movement-auto',
  title: 'Attendance from Movement',
  path: 'attendance/settings',
  icon: Icons.rule,
  permission: _admin,
  listProp: 'movementAutoAttendance.rules',
  searchParam: null,
  subtitlePaths: ['code', 'branch_name'],
  statusPath: 'is_enabled',
  facts: [ValueSpec('affected_count', 'Employees'), ValueSpec('default_note', 'Rules')],
  summary: [
    ValueSpec('movementAutoAttendance.defaults.total_default_enabled', 'On by Default'),
    ValueSpec('movementAutoAttendance.defaults.total_active_employees', 'Total Employees'),
  ],
  actions: [
    ActionSpec(id: 'delete', label: 'Remove Rule', path: 'attendance/settings/movement-auto-attendance/rules/{id}', method: 'DELETE', icon: Icons.delete_outline, permission: _admin, when: _isGroupRule, confirm: 'The general rule will apply again.', destructive: true, closes: true),
    ActionSpec(id: 'reset', label: 'Remove Rule', path: 'attendance/settings/movement-auto-attendance/{scope_id}', method: 'PUT', icon: Icons.delete_outline, permission: _admin, when: _isEmployeeRule, fixed: {'mode': 'default'}, confirm: 'The general rule will apply to this employee again.', destructive: true, closes: true),
  ],
  pageActions: [
    ActionSpec(
      id: 'branch-rule',
      label: 'Branch Rules',
      path: 'attendance/settings/movement-auto-attendance/rules',
      icon: Icons.store_outlined,
      permission: _admin,
      fixed: {'scope_type': 'branch'},
      fields: [FieldSpec('scope_ids', 'Branch', kind: FieldKind.multiSelect, required: true, optionsFrom: 'movementAutoAttendance.branches'), _ruleEnabled],
    ),
    ActionSpec(
      id: 'project-rule',
      label: 'Project Rules',
      path: 'attendance/settings/movement-auto-attendance/rules',
      icon: Icons.hub_outlined,
      permission: _admin,
      fixed: {'scope_type': 'project'},
      fields: [FieldSpec('scope_ids', 'Project', kind: FieldKind.multiSelect, required: true, optionsFrom: 'movementAutoAttendance.projects'), _ruleEnabled],
    ),
    ActionSpec(
      id: 'department-rule',
      label: 'Department Rules',
      path: 'attendance/settings/movement-auto-attendance/rules',
      icon: Icons.apartment_outlined,
      permission: _admin,
      fixed: {'scope_type': 'department'},
      fields: [FieldSpec('scope_ids', 'Department', kind: FieldKind.multiSelect, required: true, optionsFrom: 'movementAutoAttendance.departments'), _ruleEnabled],
    ),
    ActionSpec(
      id: 'employee-rule',
      label: 'Employee Rules',
      path: 'attendance/settings/movement-auto-attendance/{employee}',
      method: 'PUT',
      icon: Icons.person_outline,
      permission: _admin,
      fields: [
        // Fills `{employee}` in the path; the server reads only `mode`.
        FieldSpec('employee', 'Employee', kind: FieldKind.employee, required: true, optionsFrom: 'multiBranchPermissions.allEmployees', optionLabel: employeeOption),
        FieldSpec('mode', 'Rules', kind: FieldKind.select, required: true, options: [Option('default', 'General Rule'), Option('enabled', 'Creates attendance'), Option('disabled', 'Does not create attendance')], initial: 'enabled'),
      ],
    ),
  ],
  keywords: 'movement auto attendance rule মুভমেন্ট হাজিরা নিয়ম',
);

/// Only the super admin may change this; the server refuses everyone else.
const bulkAttendanceSwitchResource = ResourceSpec(
  id: 'attendance-bulk-switch',
  title: 'Bulk Attendance Feature',
  path: 'attendance/settings',
  icon: Icons.toggle_on_outlined,
  permission: _admin,
  visible: superAdminOnly,
  listProp: 'settings',
  titlePath: 'branch.name',
  searchParam: null,
  summary: [ValueSpec('isBulkAttendanceEnabled', 'Feature Enabled', format: ValueFormat.yesNo)],
  pageActions: [
    ActionSpec(
      id: 'toggle',
      label: 'Turn On or Off',
      path: 'attendance/settings/toggle-bulk-attendance',
      icon: Icons.toggle_on_outlined,
      permission: _admin,
      fields: [FieldSpec('enable_bulk_attendance', 'Bulk Attendance', kind: FieldKind.toggle, initialFrom: 'isBulkAttendanceEnabled')],
    ),
  ],
  keywords: 'bulk attendance toggle একসঙ্গে হাজিরা',
);
