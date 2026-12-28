import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

const _admin = 'admin.access';

bool _active(Record r) => r['active_status'] == true;
bool _inactive(Record r) => !_active(r);
bool _customRole(Record r) => r['is_default'] != true;
bool _defaultRole(Record r) => !_customRole(r);
bool _removableRole(Record r) => _customRole(r) && r['name'] != 'Super Admin' && (num.tryParse('${r['users_count']}') ?? 0) == 0;

bool _withoutEmployee(Record v) => v['employee_id'] == null;
bool _customEmail(Record v) => v['email_type'] == 'custom';
bool _toDepartments(Record v) => v['audience'] == 'departments';
bool _toUsers(Record v) => v['audience'] == 'users';

/// The account email must equal the employee's email, so it is shown beside the name.
String _employeeWithEmail(Record e) => [e['name_en'], e['employee_id'], e['email']].where((part) => part != null && '$part'.isNotEmpty).join(' · ');
String _userWithEmail(Record u) => [u['name'], u['email']].where((part) => part != null && '$part'.isNotEmpty).join(' · ');

// ---------------------------------------------------------------- users

const _userEmployee = FieldSpec(
  'employee_id',
  'কোন কর্মীর অ্যাকাউন্ট',
  kind: FieldKind.employee,
  optionsFrom: 'employees',
  optionLabel: _employeeWithEmail,
  initialFrom: 'user.employee_id',
  help: 'কর্মী বাছলে নাম প্রোফাইল থেকে বসবে, আর নিচের ইমেইল কর্মীর প্রোফাইলের ইমেইলের সঙ্গে হুবহু মিলতে হবে।',
);
const _userName = FieldSpec('name', 'নাম', required: true, initialFrom: 'user.name');
const _userEmail = FieldSpec('email', 'ইমেইল', required: true, initialFrom: 'user.email');
const _userAccess = [
  FieldSpec('role_ids', 'ভূমিকা (Role)', kind: FieldKind.multiSelect, required: true, optionsFrom: 'roles', initialFrom: 'user.roles'),
  FieldSpec('primary_role_id', 'প্রধান ভূমিকা', kind: FieldKind.select, optionsFrom: 'roles', initialFrom: 'user.role_id', help: 'উপরে বাছাই করা ভূমিকার মধ্য থেকে একটি দিন। খালি রাখলে প্রথমটি ধরা হবে।'),
  FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches', initialFrom: 'user.branch_id'),
  FieldSpec('active_status', 'সক্রিয়', kind: FieldKind.toggle, initial: true, initialFrom: 'user.active_status'),
];

const _users = ResourceSpec(
  id: 'users',
  title: 'ব্যবহারকারী',
  path: 'admin/users',
  icon: Icons.manage_accounts_outlined,
  permission: 'users.view',
  visible: _isAdmin,
  listProp: 'users',
  subtitlePaths: ['username', 'email'],
  statusPath: 'active_status',
  facts: [
    ValueSpec('roles', 'ভূমিকা'),
    ValueSpec('employee.employee_id', 'PIN', format: ValueFormat.text),
    ValueSpec('branch.name', 'শাখা'),
  ],
  create: ActionSpec(
    id: 'create',
    label: 'নতুন ব্যবহারকারী',
    path: 'admin/users',
    permission: 'users.create',
    formPath: 'admin/users/create',
    fields: [
      _userEmployee,
      _userName,
      FieldSpec('username', 'লগইন নাম (Username)', required: true, visibleWhen: _withoutEmployee),
      _userEmail,
      FieldSpec('password', 'পাসওয়ার্ড', kind: FieldKind.password, required: true, help: 'কমপক্ষে ৪ অক্ষর।'),
      FieldSpec('password_confirmation', 'পাসওয়ার্ড আবার লিখুন', kind: FieldKind.password, required: true),
      ..._userAccess,
    ],
  ),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'সম্পাদনা',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'admin/users/{id}',
      permission: 'users.edit',
      formPath: 'admin/users/{id}/edit',
      fields: [
        _userEmployee,
        _userName,
        FieldSpec('username', 'লগইন নাম (Username)', required: true, initialFrom: 'user.username'),
        _userEmail,
        FieldSpec('password', 'নতুন পাসওয়ার্ড', kind: FieldKind.password, help: 'না বদলালে খালি রাখুন।'),
        FieldSpec('password_confirmation', 'নতুন পাসওয়ার্ড আবার লিখুন', kind: FieldKind.password),
        ..._userAccess,
      ],
    ),
    ActionSpec(id: 'activate', label: 'সক্রিয় করুন', icon: Icons.toggle_on_outlined, method: 'PUT', path: 'admin/users/{id}', permission: 'users.edit', primary: true, when: _inactive, fixed: {'active_status': true}, confirm: 'ব্যবহারকারী আবার লগইন করতে পারবেন।'),
    ActionSpec(id: 'deactivate', label: 'নিষ্ক্রিয় করুন', icon: Icons.toggle_off_outlined, method: 'PUT', path: 'admin/users/{id}', permission: 'users.edit', destructive: true, when: _active, fixed: {'active_status': false}, confirm: 'ব্যবহারকারী আর লগইন করতে পারবেন না।'),
    ActionSpec(id: 'delete', label: 'মুছে ফেলুন', icon: Icons.delete_outline, method: 'DELETE', path: 'admin/users/{id}', permission: 'users.delete', destructive: true, confirm: 'ব্যবহারকারীর অ্যাকাউন্ট স্থায়ীভাবে মুছে যাবে।'),
  ],
  pageActions: [
    ActionSpec(
      id: 'bulk-email',
      label: 'একসঙ্গে ইমেইল পাঠান',
      icon: Icons.forward_to_inbox_outlined,
      path: 'admin/users/bulk-email/send',
      permission: _admin,
      formPath: 'admin/users/bulk-email/form',
      confirm: 'বাছাই করা সবার কাছে এখনই ইমেইল যাবে।',
      fields: [
        FieldSpec('user_ids', 'প্রাপক', kind: FieldKind.multiSelect, required: true, optionsFrom: 'users', optionLabel: _userWithEmail),
        FieldSpec('email_type', 'ইমেইলের ধরন', kind: FieldKind.select, required: true, initial: 'welcome', options: [
          Option('welcome', 'স্বাগত ইমেইল'),
          Option('account_info', 'অ্যাকাউন্টের তথ্য'),
          Option('custom', 'নিজের লেখা বার্তা'),
        ]),
        FieldSpec('custom_subject', 'বিষয়', required: true, visibleWhen: _customEmail),
        FieldSpec('custom_message', 'বার্তা', kind: FieldKind.multiline, required: true, visibleWhen: _customEmail),
      ],
    ),
    ActionSpec(id: 'sync-branches', label: 'পোস্টিং থেকে শাখা মেলান', icon: Icons.sync, path: 'admin/users/sync-branches', permission: 'users.edit', confirm: 'কর্মীদের বর্তমান পোস্টিং দেখে সব ব্যবহারকারীর শাখা ঠিক করা হবে।'),
  ],
  keywords: 'user account login password role ইউজার অ্যাকাউন্ট লগইন',
);

/// These pages need admin.access as well as their own view permission.
bool _isAdmin(Access access) => access.can(_admin);

// ---------------------------------------------------------------- roles

const _roleDescription = FieldSpec('description', 'বিবরণ', kind: FieldKind.multiline, initialFrom: 'role.description');
const _roleAccess = [
  FieldSpec('permissions', 'অনুমতি', kind: FieldKind.multiSelect, optionsFrom: 'permissions', initialFrom: 'role.permissions', help: 'মডিউলের নাম লিখে খুঁজতে পারেন, যেমন Leave, Payroll, Asset।'),
  FieldSpec('blocked_sections', 'যে মডিউলগুলো বন্ধ থাকবে', kind: FieldKind.multiSelect, optionsFrom: 'sections', initialFrom: 'role.blocked_sections'),
  FieldSpec('block_payroll_module', 'বেতন মডিউল বন্ধ রাখুন', kind: FieldKind.toggle, initialFrom: 'role.block_payroll_module'),
];

const _roles = ResourceSpec(
  id: 'roles',
  title: 'ভূমিকা ও অনুমতি',
  path: 'admin/roles',
  icon: Icons.admin_panel_settings_outlined,
  permission: 'roles.view',
  visible: _isAdmin,
  listProp: 'roles',
  subtitlePaths: ['description'],
  facts: [
    ValueSpec('users_count', 'ব্যবহারকারী', format: ValueFormat.number),
    ValueSpec('permission_count', 'অনুমতি', format: ValueFormat.number),
    ValueSpec('is_default', 'সিস্টেমের ভূমিকা', format: ValueFormat.yesNo),
  ],
  detailPath: 'admin/roles/{id}',
  detailProp: 'role',
  sections: [
    SectionSpec('সারাংশ', values: [
      ValueSpec('users_count', 'ব্যবহারকারী', format: ValueFormat.number),
      ValueSpec('total_permissions', 'অনুমতি', format: ValueFormat.number),
      ValueSpec('is_default', 'সিস্টেমের ভূমিকা', format: ValueFormat.yesNo),
      ValueSpec('block_payroll_module', 'বেতন মডিউল বন্ধ', format: ValueFormat.yesNo),
      ValueSpec('blocked_sections', 'বন্ধ মডিউল'),
    ]),
    SectionSpec('অনুমতি', values: [
      ValueSpec('grouped_permissions.other', 'কাজের অনুমতি'),
      ValueSpec('grouped_permissions.organogram', 'দায়িত্বের স্তর'),
    ]),
  ],
  create: ActionSpec(
    id: 'create',
    label: 'নতুন ভূমিকা',
    path: 'admin/roles',
    permission: 'roles.create',
    formPath: 'admin/roles/create',
    fields: [FieldSpec('name', 'ভূমিকার নাম', required: true), _roleDescription, ..._roleAccess],
  ),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'সম্পাদনা',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'admin/roles/{id}',
      permission: 'roles.edit',
      when: _customRole,
      formPath: 'admin/roles/{id}/edit',
      fields: [FieldSpec('name', 'ভূমিকার নাম', required: true, initialFrom: 'role.name'), _roleDescription, ..._roleAccess],
    ),
    ActionSpec(
      id: 'edit-default',
      label: 'অনুমতি সম্পাদনা',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'admin/roles/{id}',
      permission: 'roles.edit',
      when: _defaultRole,
      formPath: 'admin/roles/{id}/edit',
      confirm: 'এটি সিস্টেমের ভূমিকা, তাই নাম বদলানো যাবে না।',
      fields: [FieldSpec('name', 'ভূমিকার নাম', kind: FieldKind.hidden, required: true, initialFrom: 'role.name'), _roleDescription, ..._roleAccess],
    ),
    ActionSpec(id: 'delete', label: 'মুছে ফেলুন', icon: Icons.delete_outline, method: 'DELETE', path: 'admin/roles/{id}', permission: 'roles.delete', destructive: true, closes: true, when: _removableRole, confirm: 'ভূমিকাটি স্থায়ীভাবে মুছে যাবে।'),
  ],
  pageActions: [
    ActionSpec(id: 'sync-line-roles', label: 'দায়িত্ব অনুযায়ী ভূমিকা দিন', icon: Icons.group_add_outlined, path: 'admin/roles/sync-line-roles', permission: 'roles.edit', confirm: 'পদবি ও দায়িত্ব দেখে শাখা, আঞ্চলিক ও জোনাল ব্যবস্থাপকের ভূমিকা যোগ করা হবে।'),
    ActionSpec(id: 'sync-defaults', label: 'সিস্টেমের ভূমিকা মিলিয়ে নিন', icon: Icons.sync, path: 'admin/roles/sync-defaults', permission: 'roles.edit', confirm: 'যে সিস্টেম ভূমিকা নেই, সেগুলো তৈরি হবে। আগের অনুমতি বদলাবে না।'),
    ActionSpec(
      id: 'reset-defaults',
      label: 'আগের অনুমতিতে ফেরান',
      icon: Icons.settings_backup_restore,
      path: 'admin/roles/reset-defaults',
      permission: 'roles.edit',
      destructive: true,
      fixed: {'confirmed': true},
      confirm: 'সিস্টেমের সব ভূমিকার অনুমতি শুরুর অবস্থায় ফিরে যাবে। এ পর্যন্ত করা পরিবর্তন হারিয়ে যাবে।',
    ),
  ],
  keywords: 'role permission access রোল পারমিশন অনুমতি',
);

// ---------------------------------------------------------------- monitoring

const _sessions = ResourceSpec(
  id: 'sessions',
  title: 'চালু লগইন',
  path: 'admin/sessions',
  icon: Icons.devices_outlined,
  permission: 'users.view',
  listProp: 'sessions',
  titlePath: 'user_name',
  subtitlePaths: ['email', 'branch_name'],
  facts: [
    ValueSpec('device_summary', 'ডিভাইস', format: ValueFormat.text),
    ValueSpec('ip_address', 'IP', format: ValueFormat.text),
    ValueSpec('last_activity', 'শেষ ব্যবহার', format: ValueFormat.dateTime),
    ValueSpec('is_current', 'এই লগইন', format: ValueFormat.yesNo),
  ],
  summary: [
    ValueSpec('stats.active_users', 'ব্যবহারকারী', format: ValueFormat.number),
    ValueSpec('stats.active_sessions', 'লগইন', format: ValueFormat.number),
  ],
  actions: [
    ActionSpec(id: 'end', label: 'লগইন বন্ধ করুন', icon: Icons.logout, method: 'DELETE', path: 'admin/sessions/{session_id}', permission: _admin, destructive: true, primary: true, confirm: 'এই ডিভাইস থেকে ব্যবহারকারী লগআউট হয়ে যাবেন।'),
    ActionSpec(id: 'end-all', label: 'সব ডিভাইস থেকে লগআউট', icon: Icons.phonelink_erase, method: 'DELETE', path: 'admin/sessions/user/{user_id}', permission: _admin, destructive: true, confirm: 'এই ব্যবহারকারী সব ডিভাইস থেকে লগআউট হয়ে যাবেন।'),
  ],
  keywords: 'session login device logout সেশন ডিভাইস',
);

const _activityLogs = ResourceSpec(
  id: 'activity-logs',
  title: 'কাজের লগ',
  path: 'admin/activity-logs',
  icon: Icons.manage_search,
  permission: _admin,
  listProp: 'activities',
  titlePath: 'summary',
  subtitlePaths: ['actor_name', 'actor_employee_id'],
  statusPath: 'event',
  facts: [ValueSpec('created_at', 'সময়', format: ValueFormat.dateTime)],
  sections: [
    SectionSpec('বিস্তারিত', values: [
      ValueSpec('actor_name', 'কে করেছেন', format: ValueFormat.text),
      ValueSpec('record_type', 'কোন তথ্য', format: ValueFormat.text),
      ValueSpec('record_label', 'রেকর্ড', format: ValueFormat.text),
      ValueSpec('created_at', 'সময়', format: ValueFormat.dateTime),
    ]),
    SectionSpec('যা বদলেছে', listPath: 'changes', itemTitle: 'label', itemValues: [
      ValueSpec('from', 'আগে', format: ValueFormat.text),
      ValueSpec('to', 'পরে', format: ValueFormat.text),
    ]),
  ],
  summary: [
    ValueSpec('stats.updates', 'পরিবর্তন', format: ValueFormat.number),
    ValueSpec('stats.deletes', 'মোছা', format: ValueFormat.number),
  ],
  filters: [
    FieldSpec('from_date', 'শুরুর তারিখ', kind: FieldKind.date),
    FieldSpec('to_date', 'শেষ তারিখ', kind: FieldKind.date),
    FieldSpec('causer_id', 'কে করেছেন', kind: FieldKind.select, optionsFrom: 'causers'),
    FieldSpec('event', 'কাজ', kind: FieldKind.select, options: [Option('updated', 'পরিবর্তন'), Option('deleted', 'মোছা')]),
    FieldSpec('subject_type', 'কোন তথ্য', kind: FieldKind.select, optionsFrom: 'modules', optionValue: 'value'),
  ],
  keywords: 'activity log audit history কার্যক্রম ইতিহাস',
);

// ---------------------------------------------------------------- notices

const _noticeTypes = [Option('info', 'সাধারণ'), Option('success', 'সুখবর'), Option('warning', 'সতর্কতা'), Option('error', 'জরুরি')];
const _audiences = [Option('all', 'সবাই'), Option('departments', 'নির্দিষ্ট বিভাগ'), Option('users', 'নির্দিষ্ট ব্যবহারকারী')];

const _notices = ResourceSpec(
  id: 'notices',
  title: 'নোটিশ পাঠানো',
  path: 'admin/notices',
  icon: Icons.campaign_outlined,
  permission: _admin,
  listProp: 'notices',
  titlePath: 'title',
  subtitlePaths: ['message'],
  facts: [
    ValueSpec('created_at', 'পাঠানো', format: ValueFormat.dateTime),
    ValueSpec('recipient_count', 'প্রাপক', format: ValueFormat.number),
    ValueSpec('sender.name', 'প্রেরক'),
  ],
  filters: [
    FieldSpec('type', 'ধরন', kind: FieldKind.select, options: _noticeTypes),
    FieldSpec('audience', 'কাদের জন্য', kind: FieldKind.select, options: _audiences),
  ],
  detailPath: 'admin/notices/{id}',
  detailProp: 'notice',
  sections: [
    SectionSpec('নোটিশের তথ্য', values: [
      ValueSpec('created_at', 'পাঠানোর সময়', format: ValueFormat.dateTime),
      ValueSpec('sender.name', 'প্রেরক'),
      ValueSpec('recipient_count', 'প্রাপক', format: ValueFormat.number),
      ValueSpec('push_sent', 'পুশ পাঠানো হয়েছে', format: ValueFormat.yesNo),
      ValueSpec('link', 'লিংক', format: ValueFormat.text),
      ValueSpec('attachment_original_name', 'সংযুক্ত ফাইল', format: ValueFormat.text),
    ]),
    SectionSpec('যে বিভাগে গেছে', listPath: 'departments', itemTitle: 'name'),
    SectionSpec('যাঁদের কাছে গেছে', listPath: 'users', itemTitle: 'name', itemValues: [ValueSpec('email', 'ইমেইল', format: ValueFormat.text)]),
  ],
  create: ActionSpec(
    id: 'create',
    label: 'নতুন নোটিশ',
    path: 'admin/notices',
    permission: _admin,
    formPath: 'admin/notices/create',
    confirm: 'জমা দিলে প্রাপকদের কাছে এখনই নোটিশ যাবে।',
    fields: [
      FieldSpec('title', 'শিরোনাম', required: true),
      FieldSpec('message', 'নোটিশ', kind: FieldKind.multiline, required: true),
      FieldSpec('type', 'ধরন', kind: FieldKind.select, options: _noticeTypes, initial: 'info'),
      FieldSpec('audience', 'কাদের জন্য', kind: FieldKind.select, required: true, options: _audiences, initial: 'all'),
      FieldSpec('department_ids', 'বিভাগ', kind: FieldKind.multiSelect, required: true, optionsFrom: 'departments', visibleWhen: _toDepartments),
      FieldSpec('user_ids', 'ব্যবহারকারী', kind: FieldKind.multiSelect, required: true, optionsFrom: 'users', optionLabel: _userWithEmail, visibleWhen: _toUsers),
      FieldSpec('link', 'লিংক', help: 'না থাকলে খালি রাখুন।'),
      FieldSpec('attachment', 'সংযুক্ত ফাইল', kind: FieldKind.file, help: 'সর্বোচ্চ ১৫ মেগাবাইট।'),
    ],
  ),
  actions: [
    ActionSpec(id: 'delete', label: 'মুছে ফেলুন', icon: Icons.delete_outline, method: 'DELETE', path: 'admin/notices/{id}', permission: _admin, destructive: true, closes: true, confirm: 'নোটিশটি এই তালিকা থেকে মুছে যাবে। যাঁরা আগে পেয়েছেন, তাঁদের কাছে থেকে যাবে।'),
  ],
  keywords: 'notice announcement broadcast বিজ্ঞপ্তি ঘোষণা',
);

const administrationModule = ModuleSpec(
  id: 'administration',
  title: 'প্রশাসন',
  subtitle: 'ব্যবহারকারী, অনুমতি, নোটিশ ও লগ',
  icon: Icons.admin_panel_settings_outlined,
  color: Color(0xFF4A5A73),
  groups: [
    ModuleGroup(title: 'ব্যবহারকারী', resources: [_users, _roles, _sessions]),
    ModuleGroup(title: 'নোটিশ ও লগ', resources: [_notices, _activityLogs]),
  ],
);
