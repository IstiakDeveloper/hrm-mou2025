import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'time_common.dart';

const _admin = 'attendance.admin';

const _deviceFields = [
  FieldSpec('device_id', 'মেশিনের ID', required: true, initialFrom: 'device.device_id'),
  FieldSpec('name', 'মেশিনের নাম', required: true, initialFrom: 'device.name'),
  FieldSpec('ip_address', 'IP ঠিকানা', required: true, initialFrom: 'device.ip_address'),
  FieldSpec('port', 'পোর্ট', kind: FieldKind.number, required: true, min: 1, max: 65535, initialFrom: 'device.port', initial: 4370),
  FieldSpec('serial_number', 'সিরিয়াল নম্বর', initialFrom: 'device.serial_number', help: 'মেশিনের গায়ে লেখা সিরিয়াল নম্বর।'),
  FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, required: true, optionsFrom: 'branches', initialFrom: 'device.branch_id'),
  FieldSpec(
    'status',
    'অবস্থা',
    kind: FieldKind.select,
    required: true,
    options: [Option('active', 'সক্রিয়'), Option('inactive', 'নিষ্ক্রিয়'), Option('maintenance', 'মেরামতে')],
    initialFrom: 'device.status',
    initial: 'active',
  ),
  ..._deviceFlags,
];

const _deviceFlags = [
  FieldSpec('adms_enabled', 'সরাসরি হাজিরা (ADMS)', kind: FieldKind.toggle, initialFrom: 'device.adms_enabled|adms_enabled', help: 'মেশিন নিজে সার্ভারে হাজিরা পাঠাবে।'),
  FieldSpec('agent_sync_enabled', 'অফিসের PC থেকে হাজিরা', kind: FieldKind.toggle, initialFrom: 'device.agent_sync_enabled|agent_sync_enabled', initial: true),
];

const deviceResource = ResourceSpec(
  id: 'attendance-devices',
  title: 'হাজিরা মেশিন',
  path: 'attendance/devices',
  icon: Icons.sensors,
  permission: _admin,
  listProp: 'devices',
  subtitlePaths: ['branch.name', 'device_id'],
  statusPath: 'status',
  facts: [
    ValueSpec('ip_address', 'IP', format: ValueFormat.text),
    ValueSpec('adms_enabled', 'ADMS', format: ValueFormat.yesNo),
    ValueSpec('last_adms_at', 'শেষ যোগাযোগ', format: ValueFormat.dateTime),
  ],
  filters: [
    branchFilter,
    FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: [Option('active', 'সক্রিয়'), Option('inactive', 'নিষ্ক্রিয়'), Option('maintenance', 'মেরামতে')]),
  ],
  sections: [
    SectionSpec('মেশিন', values: [
      ValueSpec('device_id', 'মেশিনের ID', format: ValueFormat.text),
      ValueSpec('serial_number', 'সিরিয়াল নম্বর', format: ValueFormat.text),
      ValueSpec('branch.name', 'শাখা'),
      ValueSpec('ip_address', 'IP ঠিকানা', format: ValueFormat.text),
      ValueSpec('port', 'পোর্ট', format: ValueFormat.text),
    ]),
    SectionSpec('সংযোগ', values: [
      ValueSpec('adms_enabled', 'সরাসরি হাজিরা (ADMS)', format: ValueFormat.yesNo),
      ValueSpec('agent_sync_enabled', 'অফিসের PC থেকে হাজিরা', format: ValueFormat.yesNo),
      ValueSpec('last_adms_at', 'শেষ ADMS যোগাযোগ', format: ValueFormat.dateTime),
      ValueSpec('last_sync_at', 'শেষ হাজিরা আনা', format: ValueFormat.dateTime),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'মেশিন যোগ করুন', path: 'attendance/devices', icon: Icons.add, permission: _admin, formPath: 'attendance/devices/create', fields: _deviceFields),
  actions: [
    ActionSpec(id: 'test', label: 'সংযোগ দেখুন', path: 'attendance/devices/{id}/test-connection', icon: Icons.network_check, permission: _admin, primary: true, confirm: 'মেশিন সার্ভারে যোগাযোগ করেছে কি না দেখা হবে।'),
    ActionSpec(id: 'flags', label: 'হাজিরা পাঠানোর পথ', path: 'attendance/devices/{id}/sync-flags', method: 'PATCH', icon: Icons.sync_alt, permission: _admin, fields: _deviceFlags),
    ActionSpec(id: 'edit', label: 'মেশিন সংশোধন', path: 'attendance/devices/{id}', method: 'PUT', icon: Icons.edit_outlined, permission: _admin, formPath: 'attendance/devices/{id}/edit', fields: _deviceFields),
    ActionSpec(id: 'delete', label: 'মেশিন মুছুন', path: 'attendance/devices/{id}', method: 'DELETE', icon: Icons.delete_outline, permission: _admin, confirm: 'এই মেশিনের হাজিরা থাকলে মোছা যাবে না।', destructive: true, closes: true),
  ],
  pageActions: [
    ActionSpec(
      id: 'sync-settings',
      label: 'অফিসের PC থেকে হাজিরা চালু/বন্ধ',
      path: 'attendance/devices/sync-settings',
      method: 'PUT',
      icon: Icons.computer_outlined,
      permission: _admin,
      confirm: 'সব মেশিনের জন্য প্রযোজ্য হবে।',
      fields: [FieldSpec('agent_sync_enabled', 'অফিসের PC থেকে হাজিরা নেওয়া', kind: FieldKind.toggle, initialFrom: 'syncSettings.agent_sync_enabled')],
    ),
    ActionSpec(
      id: 'log-keep',
      label: 'মেশিনে হাজিরা রাখার দিন',
      path: 'attendance/settings/device-log-keep',
      method: 'PUT',
      icon: Icons.history,
      permission: _admin,
      formPath: 'attendance/settings',
      fields: [FieldSpec('attlog_keep_days', 'কত দিন থাকবে', kind: FieldKind.number, required: true, min: 1, max: 90, initialFrom: 'attlogKeepDays', help: 'নাম, আঙুলের ছাপ ও মুখের ছবি মুছবে না।')],
    ),
  ],
  keywords: 'device zkteco machine adms sync মেশিন ডিভাইস ফিঙ্গারপ্রিন্ট',
);

String _pushOption(Record row) {
  final state = row['on_device'] == true ? 'মেশিনে আছে' : (row['queued'] == true ? 'অপেক্ষায়' : (row['can_push'] == true ? 'পাঠানো যাবে' : 'মেশিন নম্বর নেই'));
  return '${row['name']} · ${row['employee_code']} · $state';
}

bool _acceptsPush(Record row) => row['adms_enabled'] == true;

const devicePushResource = ResourceSpec(
  id: 'attendance-device-push',
  title: 'মেশিনে কর্মী পাঠানো',
  path: 'attendance/settings',
  icon: Icons.person_add_alt_outlined,
  permission: _admin,
  listProp: 'devicePushes',
  searchParam: null,
  subtitlePaths: ['branch_name'],
  facts: [
    ValueSpec('known_users', 'মেশিনে আছে'),
    ValueSpec('missing_users', 'বাকি'),
    ValueSpec('pending_commands', 'অপেক্ষায়'),
    ValueSpec('last_adms_at', 'শেষ যোগাযোগ', format: ValueFormat.dateTime),
  ],
  actions: [
    ActionSpec(
      id: 'push',
      label: 'কর্মী পাঠান',
      path: 'attendance/settings/devices/{id}/push-missing',
      icon: Icons.send_to_mobile_outlined,
      permission: _admin,
      primary: true,
      when: _acceptsPush,
      fields: [FieldSpec('employee_ids', 'কর্মী', kind: FieldKind.multiSelect, required: true, optionsFrom: 'employees', optionLabel: _pushOption, help: 'শুধু নাম ও নম্বর যাবে। আগে থেকে থাকলে আবার যাবে না।')],
    ),
  ],
  keywords: 'push employee device enroll মেশিন কর্মী পাঠানো',
);

const biometricIdResource = ResourceSpec(
  id: 'attendance-biometric-ids',
  title: 'মেশিনের কর্মী নম্বর',
  path: 'attendance/devices/biometric-ids',
  icon: Icons.badge_outlined,
  permission: _admin,
  listProp: 'employees',
  titlePath: 'name_en',
  searchParam: null,
  subtitlePaths: ['designation.name', 'branch.name'],
  facts: [ValueSpec('employee_id', 'কর্মী ID', format: ValueFormat.text), ValueSpec('biometric_id', 'মেশিন নম্বর', format: ValueFormat.text)],
  actions: [
    ActionSpec(
      id: 'set',
      label: 'মেশিন নম্বর দিন',
      path: 'attendance/employees/{id}/biometric-id',
      method: 'PUT',
      icon: Icons.fingerprint,
      permission: 'attendance.edit',
      primary: true,
      fields: [FieldSpec('biometric_id', 'মেশিন নম্বর', required: true, initialFrom: 'biometric_id')],
    ),
  ],
  keywords: 'biometric id fingerprint number বায়োমেট্রিক আঙুলের ছাপ নম্বর',
);

const _weekdays = [
  Option(0, 'রবিবার'),
  Option(1, 'সোমবার'),
  Option(2, 'মঙ্গলবার'),
  Option(3, 'বুধবার'),
  Option(4, 'বৃহস্পতিবার'),
  Option(5, 'শুক্রবার'),
  Option(6, 'শনিবার'),
];

const _settingFields = [
  FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, required: true, optionsFrom: 'branches', initialFrom: 'setting.branch_id'),
  FieldSpec('work_start_time', 'অফিস শুরু', kind: FieldKind.time, required: true, initialFrom: 'setting.work_start_time', initial: '09:00'),
  FieldSpec('work_end_time', 'অফিস শেষ', kind: FieldKind.time, required: true, initialFrom: 'setting.work_end_time', initial: '17:00'),
  FieldSpec('late_threshold_minutes', 'কত মিনিট পর্যন্ত বিলম্ব ধরা হবে না', kind: FieldKind.number, required: true, min: 0, initialFrom: 'setting.late_threshold_minutes', initial: 15),
  FieldSpec('half_day_hours', 'অর্ধদিবসের ঘণ্টা', kind: FieldKind.number, required: true, min: 1, initialFrom: 'setting.half_day_hours', initial: 4),
  FieldSpec('weekend_days', 'সাপ্তাহিক ছুটি', kind: FieldKind.multiSelect, required: true, options: _weekdays, initialFrom: 'setting.weekend_days', initial: [5, 6], help: 'এক দিনের জন্য অফিস খোলা রাখতে "অফিস খোলা রাখার দিন" ব্যবহার করুন।'),
  FieldSpec('allow_multi_day_movement', 'একাধিক দিনের মুভমেন্ট', kind: FieldKind.toggle, initialFrom: 'setting.allow_multi_day_movement'),
];

const attendanceSettingResource = ResourceSpec(
  id: 'attendance-settings',
  title: 'শাখার অফিস সময়',
  path: 'attendance/settings',
  icon: Icons.schedule,
  permission: _admin,
  listProp: 'settings',
  titlePath: 'branch.name',
  searchParam: null,
  facts: [
    ValueSpec('work_start_time', 'শুরু', format: ValueFormat.time),
    ValueSpec('work_end_time', 'শেষ', format: ValueFormat.time),
    ValueSpec('late_threshold_minutes', 'বিলম্বের ছাড় (মিনিট)'),
    ValueSpec('half_day_hours', 'অর্ধদিবস (ঘণ্টা)'),
    ValueSpec('allow_multi_day_movement', 'একাধিক দিনের মুভমেন্ট', format: ValueFormat.yesNo),
  ],
  create: ActionSpec(id: 'create', label: 'শাখার সময় দিন', path: 'attendance/settings', icon: Icons.add, permission: _admin, formPath: 'attendance/settings/create', fields: _settingFields),
  actions: [
    ActionSpec(id: 'edit', label: 'সময় সংশোধন', path: 'attendance/settings/{id}', method: 'PUT', icon: Icons.edit_outlined, permission: _admin, formPath: 'attendance/settings/{id}/edit', fields: _settingFields),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'attendance/settings/{id}', method: 'DELETE', icon: Icons.delete_outline, permission: _admin, confirm: 'এই শাখায় সাধারণ অফিস সময় চলবে।', destructive: true, closes: true),
  ],
  pageActions: [
    ActionSpec(
      id: 'guard-shift',
      label: 'নিরাপত্তা প্রহরীর শিফট',
      path: 'attendance/settings/guard-shift',
      method: 'PUT',
      icon: Icons.shield_outlined,
      permission: _admin,
      formPath: 'attendance/settings',
      fields: [
        FieldSpec('is_enabled', 'শিফট চালু', kind: FieldKind.toggle, initialFrom: 'guardShift.is_enabled'),
        FieldSpec('work_on_weekend', 'সাপ্তাহিক ছুটিতেও কাজ', kind: FieldKind.toggle, initialFrom: 'guardShift.work_on_weekend'),
        FieldSpec('day_start', 'দিনের শিফট শুরু', kind: FieldKind.time, required: true, initialFrom: 'guardShift.day_start'),
        FieldSpec('day_end', 'দিনের শিফট শেষ', kind: FieldKind.time, required: true, initialFrom: 'guardShift.day_end'),
        FieldSpec('night_start', 'রাতের শিফট শুরু', kind: FieldKind.time, required: true, initialFrom: 'guardShift.night_start'),
        FieldSpec('night_end', 'রাতের শিফট শেষ', kind: FieldKind.time, required: true, initialFrom: 'guardShift.night_end'),
        FieldSpec('grace_minutes', 'বিলম্বের ছাড় (মিনিট)', kind: FieldKind.number, required: true, min: 0, max: 180, initialFrom: 'guardShift.grace_minutes'),
        FieldSpec('designation_ids', 'কোন পদবির জন্য', kind: FieldKind.multiSelect, optionsFrom: 'designations', initialFrom: 'guardShift.designation_ids'),
      ],
    ),
  ],
  keywords: 'attendance settings office time weekend guard shift অফিস সময় সাপ্তাহিক ছুটি প্রহরী শিফট',
);

bool _hasCustomTime(Record row) => row['custom_attendance_time'] != null;

const employeeTimeResource = ResourceSpec(
  id: 'attendance-employee-times',
  title: 'কর্মীর আলাদা অফিস সময়',
  path: 'attendance/settings/employee-times',
  icon: Icons.manage_accounts_outlined,
  permission: _admin,
  listProp: 'employees',
  titlePath: 'name_bn|name_en',
  subtitlePaths: ['designation.name', 'branch.name'],
  facts: [
    ValueSpec('employee_id', 'কর্মী ID', format: ValueFormat.text),
    ValueSpec('custom_attendance_time.work_start_time', 'আলাদা শুরু', format: ValueFormat.time),
    ValueSpec('custom_attendance_time.work_end_time', 'আলাদা শেষ', format: ValueFormat.time),
  ],
  filters: [FieldSpec('custom_only', 'শুধু যাদের আলাদা সময় আছে', kind: FieldKind.toggle)],
  summary: [
    ValueSpec('globalSettings.work_start_time', 'সাধারণ শুরু', format: ValueFormat.time),
    ValueSpec('globalSettings.work_end_time', 'সাধারণ শেষ', format: ValueFormat.time),
  ],
  sections: [
    SectionSpec('আলাদা সময়', values: [
      ValueSpec('custom_attendance_time.work_start_time', 'অফিস শুরু', format: ValueFormat.time),
      ValueSpec('custom_attendance_time.work_end_time', 'অফিস শেষ', format: ValueFormat.time),
      ValueSpec('custom_attendance_time.late_threshold_minutes', 'বিলম্বের ছাড় (মিনিট)'),
      ValueSpec('custom_attendance_time.half_day_hours', 'অর্ধদিবস (ঘণ্টা)'),
      ValueSpec('custom_attendance_time.is_active', 'চালু', format: ValueFormat.yesNo),
      ValueSpec('custom_attendance_time.remarks', 'মন্তব্য'),
    ]),
  ],
  actions: [
    ActionSpec(
      id: 'set',
      label: 'আলাদা সময় দিন',
      path: 'attendance/settings/employee-times/{id}',
      method: 'PUT',
      icon: Icons.more_time,
      permission: _admin,
      primary: true,
      confirm: 'এই কর্মীর আগের হাজিরার অবস্থাও নতুন সময় ধরে আবার হিসাব হবে।',
      fields: [
        FieldSpec('work_start_time', 'অফিস শুরু', kind: FieldKind.time, required: true, initialFrom: 'custom_attendance_time.work_start_time', initial: '09:00'),
        FieldSpec('work_end_time', 'অফিস শেষ', kind: FieldKind.time, required: true, initialFrom: 'custom_attendance_time.work_end_time', initial: '17:00'),
        FieldSpec('late_threshold_minutes', 'বিলম্বের ছাড় (মিনিট)', kind: FieldKind.number, min: 0, max: 180, initialFrom: 'custom_attendance_time.late_threshold_minutes'),
        FieldSpec('half_day_hours', 'অর্ধদিবসের ঘণ্টা', kind: FieldKind.number, min: 1, max: 12, initialFrom: 'custom_attendance_time.half_day_hours'),
        FieldSpec('is_active', 'চালু', kind: FieldKind.toggle, initialFrom: 'custom_attendance_time.is_active', initial: true),
        FieldSpec('remarks', 'মন্তব্য', kind: FieldKind.multiline, initialFrom: 'custom_attendance_time.remarks'),
      ],
    ),
    ActionSpec(
      id: 'remove',
      label: 'আলাদা সময় বাদ দিন',
      path: 'attendance/settings/employee-times/{id}',
      method: 'DELETE',
      icon: Icons.delete_outline,
      permission: _admin,
      when: _hasCustomTime,
      confirm: 'এই কর্মীর জন্য সাধারণ অফিস সময় চলবে।',
      destructive: true,
      closes: true,
    ),
  ],
  keywords: 'employee attendance time custom কর্মী আলাদা সময়',
);

const officeOpenDateResource = ResourceSpec(
  id: 'attendance-office-open-dates',
  title: 'অফিস খোলা রাখার দিন',
  path: 'attendance/settings',
  icon: Icons.event_available_outlined,
  permission: _admin,
  listProp: 'officeOpenDates',
  titlePath: 'date',
  searchParam: null,
  subtitlePaths: ['note'],
  create: ActionSpec(
    id: 'create',
    label: 'দিন যোগ করুন',
    path: 'attendance/settings/office-open-dates',
    icon: Icons.add,
    permission: _admin,
    confirm: 'সাপ্তাহিক ছুটি হলেও এই দিন অফিস খোলা ধরা হবে।',
    fields: [
      FieldSpec('date', 'তারিখ', kind: FieldKind.date, required: true),
      FieldSpec('note', 'কারণ'),
    ],
  ),
  actions: [
    ActionSpec(id: 'delete', label: 'বাদ দিন', path: 'attendance/settings/office-open-dates/{id}', method: 'DELETE', icon: Icons.delete_outline, permission: _admin, confirm: 'এই দিন আবার সাপ্তাহিক ছুটির নিয়মে চলবে।', destructive: true, closes: true),
  ],
  keywords: 'office open date weekend working day অফিস খোলা দিন',
);

const multiDayBranchResource = ResourceSpec(
  id: 'attendance-multi-day-branches',
  title: 'একাধিক দিনের মুভমেন্টের শাখা',
  path: 'attendance/settings',
  icon: Icons.date_range_outlined,
  permission: _admin,
  listProp: 'branches',
  searchParam: null,
  facts: [
    ValueSpec('branch_code', 'কোড', format: ValueFormat.text),
    ValueSpec('allow_multi_day_movement', 'চালু', format: ValueFormat.yesNo),
  ],
  actions: [
    ActionSpec(
      id: 'toggle',
      label: 'চালু বা বন্ধ করুন',
      path: 'attendance/settings/toggle-multi-day-movement',
      icon: Icons.toggle_on_outlined,
      permission: _admin,
      primary: true,
      fields: [
        FieldSpec('branch_id', 'শাখা', kind: FieldKind.hidden, required: true, initialFrom: 'id'),
        FieldSpec('enabled', 'একাধিক দিনের মুভমেন্ট', kind: FieldKind.toggle, initialFrom: 'allow_multi_day_movement'),
      ],
    ),
  ],
  pageActions: [
    ActionSpec(id: 'enable-all', label: 'সব শাখায় চালু করুন', path: 'attendance/settings/toggle-multi-day-movement', icon: Icons.done_all, permission: _admin, fixed: {'all': true, 'enabled': true}, confirm: 'সব শাখায় একাধিক দিনের মুভমেন্ট চালু হবে।'),
    ActionSpec(id: 'disable-all', label: 'সব শাখায় বন্ধ করুন', path: 'attendance/settings/toggle-multi-day-movement', icon: Icons.block, permission: _admin, fixed: {'all': true, 'enabled': false}, confirm: 'সব শাখায় একাধিক দিনের মুভমেন্ট বন্ধ হবে।', destructive: true),
  ],
  keywords: 'multi day movement branch একাধিক দিন মুভমেন্ট শাখা',
);

const employeeBranchResource = ResourceSpec(
  id: 'attendance-employee-branches',
  title: 'কর্মীর বাড়তি হাজিরা শাখা',
  path: 'attendance/settings',
  icon: Icons.person_pin_circle_outlined,
  permission: _admin,
  listProp: 'multiBranchPermissions.employees',
  searchParam: null,
  subtitlePaths: ['designation', 'primary_branch.name'],
  facts: [ValueSpec('pin', 'PIN', format: ValueFormat.text), ValueSpec('branches', 'বাড়তি শাখা')],
  create: ActionSpec(
    id: 'create',
    label: 'কর্মীর শাখা দিন',
    path: 'attendance/settings/employee-branches',
    icon: Icons.add,
    permission: _admin,
    formPath: 'attendance/settings',
    fields: [
      FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'multiBranchPermissions.allEmployees', optionLabel: employeeOption),
      FieldSpec('branch_ids', 'শাখা', kind: FieldKind.multiSelect, required: true, optionsFrom: 'branches', help: 'আগে শাখা দেওয়া থাকলে নতুন তালিকা দিয়ে বদলে যাবে।'),
    ],
  ),
  actions: [
    ActionSpec(id: 'delete', label: 'অনুমতি বাদ দিন', path: 'attendance/settings/employee-branches/{employee_id}', method: 'DELETE', icon: Icons.delete_outline, permission: _admin, confirm: 'কর্মী শুধু নিজের শাখায় হাজিরা দিতে পারবেন।', destructive: true, closes: true),
  ],
  keywords: 'employee multi branch attendance কর্মী বাড়তি শাখা হাজিরা',
);

const projectBranchResource = ResourceSpec(
  id: 'attendance-project-branches',
  title: 'প্রকল্পের হাজিরা শাখা',
  path: 'attendance/settings',
  icon: Icons.hub_outlined,
  permission: _admin,
  listProp: 'multiBranchPermissions.projects',
  titlePath: 'project_name',
  searchParam: null,
  facts: [ValueSpec('staff_count', 'কর্মী'), ValueSpec('branches', 'শাখা')],
  create: ActionSpec(
    id: 'create',
    label: 'প্রকল্পের শাখা দিন',
    path: 'attendance/settings/project-branches',
    icon: Icons.add,
    permission: _admin,
    formPath: 'attendance/settings',
    fields: [
      FieldSpec('project_id', 'প্রকল্প', kind: FieldKind.select, required: true, optionsFrom: 'multiBranchPermissions.allProjects'),
      FieldSpec('branch_ids', 'শাখা', kind: FieldKind.multiSelect, required: true, optionsFrom: 'branches', help: 'আগে শাখা দেওয়া থাকলে নতুন তালিকা দিয়ে বদলে যাবে।'),
    ],
  ),
  actions: [
    ActionSpec(id: 'delete', label: 'অনুমতি বাদ দিন', path: 'attendance/settings/project-branches/{project_id}', method: 'DELETE', icon: Icons.delete_outline, permission: _admin, confirm: 'প্রকল্পের কর্মীরা শুধু নিজের শাখায় হাজিরা দিতে পারবেন।', destructive: true, closes: true),
  ],
  keywords: 'project multi branch attendance প্রকল্প শাখা হাজিরা',
);

const _ruleEnabled = FieldSpec('is_enabled', 'মুভমেন্ট থেকে হাজিরা হবে', kind: FieldKind.toggle, initial: true);

bool _isEmployeeRule(Record row) => row['scope_type'] == 'employee';
bool _isGroupRule(Record row) => row['scope_type'] != 'employee';

const movementAutoAttendanceResource = ResourceSpec(
  id: 'attendance-movement-auto',
  title: 'মুভমেন্ট থেকে হাজিরা',
  path: 'attendance/settings',
  icon: Icons.rule,
  permission: _admin,
  listProp: 'movementAutoAttendance.rules',
  searchParam: null,
  subtitlePaths: ['code', 'branch_name'],
  statusPath: 'is_enabled',
  facts: [ValueSpec('affected_count', 'কর্মী'), ValueSpec('default_note', 'নিয়ম')],
  summary: [
    ValueSpec('movementAutoAttendance.defaults.total_default_enabled', 'শুরু থেকেই চালু'),
    ValueSpec('movementAutoAttendance.defaults.total_active_employees', 'মোট কর্মী'),
  ],
  actions: [
    ActionSpec(id: 'delete', label: 'নিয়ম বাদ দিন', path: 'attendance/settings/movement-auto-attendance/rules/{id}', method: 'DELETE', icon: Icons.delete_outline, permission: _admin, when: _isGroupRule, confirm: 'সাধারণ নিয়ম আবার চলবে।', destructive: true, closes: true),
    ActionSpec(id: 'reset', label: 'নিয়ম বাদ দিন', path: 'attendance/settings/movement-auto-attendance/{scope_id}', method: 'PUT', icon: Icons.delete_outline, permission: _admin, when: _isEmployeeRule, fixed: {'mode': 'default'}, confirm: 'এই কর্মীর জন্য সাধারণ নিয়ম আবার চলবে।', destructive: true, closes: true),
  ],
  pageActions: [
    ActionSpec(
      id: 'branch-rule',
      label: 'শাখার নিয়ম',
      path: 'attendance/settings/movement-auto-attendance/rules',
      icon: Icons.store_outlined,
      permission: _admin,
      fixed: {'scope_type': 'branch'},
      fields: [FieldSpec('scope_ids', 'শাখা', kind: FieldKind.multiSelect, required: true, optionsFrom: 'movementAutoAttendance.branches'), _ruleEnabled],
    ),
    ActionSpec(
      id: 'project-rule',
      label: 'প্রকল্পের নিয়ম',
      path: 'attendance/settings/movement-auto-attendance/rules',
      icon: Icons.hub_outlined,
      permission: _admin,
      fixed: {'scope_type': 'project'},
      fields: [FieldSpec('scope_ids', 'প্রকল্প', kind: FieldKind.multiSelect, required: true, optionsFrom: 'movementAutoAttendance.projects'), _ruleEnabled],
    ),
    ActionSpec(
      id: 'department-rule',
      label: 'বিভাগের নিয়ম',
      path: 'attendance/settings/movement-auto-attendance/rules',
      icon: Icons.apartment_outlined,
      permission: _admin,
      fixed: {'scope_type': 'department'},
      fields: [FieldSpec('scope_ids', 'বিভাগ', kind: FieldKind.multiSelect, required: true, optionsFrom: 'movementAutoAttendance.departments'), _ruleEnabled],
    ),
    ActionSpec(
      id: 'employee-rule',
      label: 'একজন কর্মীর নিয়ম',
      path: 'attendance/settings/movement-auto-attendance/{employee}',
      method: 'PUT',
      icon: Icons.person_outline,
      permission: _admin,
      fields: [
        // Fills `{employee}` in the path; the server reads only `mode`.
        FieldSpec('employee', 'কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'multiBranchPermissions.allEmployees', optionLabel: employeeOption),
        FieldSpec('mode', 'নিয়ম', kind: FieldKind.select, required: true, options: [Option('default', 'সাধারণ নিয়ম'), Option('enabled', 'হাজিরা হবে'), Option('disabled', 'হাজিরা হবে না')], initial: 'enabled'),
      ],
    ),
  ],
  keywords: 'movement auto attendance rule মুভমেন্ট হাজিরা নিয়ম',
);

/// Only the super admin may change this; the server refuses everyone else.
const bulkAttendanceSwitchResource = ResourceSpec(
  id: 'attendance-bulk-switch',
  title: 'একসঙ্গে হাজিরা দেওয়ার সুবিধা',
  path: 'attendance/settings',
  icon: Icons.toggle_on_outlined,
  permission: _admin,
  visible: superAdminOnly,
  listProp: 'settings',
  titlePath: 'branch.name',
  searchParam: null,
  summary: [ValueSpec('isBulkAttendanceEnabled', 'সুবিধাটি চালু', format: ValueFormat.yesNo)],
  pageActions: [
    ActionSpec(
      id: 'toggle',
      label: 'চালু বা বন্ধ করুন',
      path: 'attendance/settings/toggle-bulk-attendance',
      icon: Icons.toggle_on_outlined,
      permission: _admin,
      fields: [FieldSpec('enable_bulk_attendance', 'একসঙ্গে অনেকের হাজিরা', kind: FieldKind.toggle, initialFrom: 'isBulkAttendanceEnabled')],
    ),
  ],
  keywords: 'bulk attendance toggle একসঙ্গে হাজিরা',
);
