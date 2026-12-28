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
  'Employee account',
  kind: FieldKind.employee,
  optionsFrom: 'employees',
  optionLabel: _employeeWithEmail,
  initialFrom: 'user.employee_id',
  help: 'When you pick an employee, the name comes from the profile and the email below must exactly match the profile email.',
);
const _userName = FieldSpec('name', 'Name', required: true, initialFrom: 'user.name');
const _userEmail = FieldSpec('email', 'Email', required: true, initialFrom: 'user.email');
const _userAccess = [
  FieldSpec('role_ids', 'Role', kind: FieldKind.multiSelect, required: true, optionsFrom: 'roles', initialFrom: 'user.roles'),
  FieldSpec('primary_role_id', 'Primary Role', kind: FieldKind.select, optionsFrom: 'roles', initialFrom: 'user.role_id', help: 'Choose one of the roles selected above. If left blank, the first one is used.'),
  FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches', initialFrom: 'user.branch_id'),
  FieldSpec('active_status', 'Active', kind: FieldKind.toggle, initial: true, initialFrom: 'user.active_status'),
];

const _users = ResourceSpec(
  id: 'users',
  title: 'Users',
  path: 'admin/users',
  icon: Icons.manage_accounts_outlined,
  permission: 'users.view',
  visible: _isAdmin,
  listProp: 'users',
  subtitlePaths: ['username', 'email'],
  statusPath: 'active_status',
  facts: [
    ValueSpec('roles', 'Role'),
    ValueSpec('employee.employee_id', 'PIN', format: ValueFormat.text),
    ValueSpec('branch.name', 'Branch'),
  ],
  create: ActionSpec(
    id: 'create',
    label: 'New User',
    path: 'admin/users',
    permission: 'users.create',
    formPath: 'admin/users/create',
    fields: [
      _userEmployee,
      _userName,
      FieldSpec('username', 'Username', required: true, visibleWhen: _withoutEmployee),
      _userEmail,
      FieldSpec('password', 'Password', kind: FieldKind.password, required: true, help: 'At least 4 characters.'),
      FieldSpec('password_confirmation', 'Confirm Password', kind: FieldKind.password, required: true),
      ..._userAccess,
    ],
  ),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'Edit',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'admin/users/{id}',
      permission: 'users.edit',
      formPath: 'admin/users/{id}/edit',
      fields: [
        _userEmployee,
        _userName,
        FieldSpec('username', 'Username', required: true, initialFrom: 'user.username'),
        _userEmail,
        FieldSpec('password', 'New Password', kind: FieldKind.password, help: 'Leave blank to keep the current one.'),
        FieldSpec('password_confirmation', 'Confirm New Password', kind: FieldKind.password),
        ..._userAccess,
      ],
    ),
    ActionSpec(id: 'activate', label: 'Activate', icon: Icons.toggle_on_outlined, method: 'PUT', path: 'admin/users/{id}', permission: 'users.edit', primary: true, when: _inactive, fixed: {'active_status': true}, confirm: 'The user will be able to log in again.'),
    ActionSpec(id: 'deactivate', label: 'Deactivate', icon: Icons.toggle_off_outlined, method: 'PUT', path: 'admin/users/{id}', permission: 'users.edit', destructive: true, when: _active, fixed: {'active_status': false}, confirm: 'The user will no longer be able to log in.'),
    ActionSpec(id: 'delete', label: 'Delete', icon: Icons.delete_outline, method: 'DELETE', path: 'admin/users/{id}', permission: 'users.delete', destructive: true, confirm: 'The user account will be permanently deleted.'),
  ],
  pageActions: [
    ActionSpec(
      id: 'bulk-email',
      label: 'Send Bulk Email',
      icon: Icons.forward_to_inbox_outlined,
      path: 'admin/users/bulk-email/send',
      permission: _admin,
      formPath: 'admin/users/bulk-email/form',
      confirm: 'The email will be sent to everyone selected right away.',
      fields: [
        FieldSpec('user_ids', 'Recipients', kind: FieldKind.multiSelect, required: true, optionsFrom: 'users', optionLabel: _userWithEmail),
        FieldSpec('email_type', 'Email Type', kind: FieldKind.select, required: true, initial: 'welcome', options: [
          Option('welcome', 'Welcome Email'),
          Option('account_info', 'Account Details'),
          Option('custom', 'Custom Message'),
        ]),
        FieldSpec('custom_subject', 'Subject', required: true, visibleWhen: _customEmail),
        FieldSpec('custom_message', 'Message', kind: FieldKind.multiline, required: true, visibleWhen: _customEmail),
      ],
    ),
    ActionSpec(id: 'sync-branches', label: 'Sync Branch from Posting', icon: Icons.sync, path: 'admin/users/sync-branches', permission: 'users.edit', confirm: 'The branch of every user will be updated from the current posting of the employee.'),
  ],
  keywords: 'user account login password role ইউজার অ্যাকাউন্ট লগইন',
);

/// These pages need admin.access as well as their own view permission.
bool _isAdmin(Access access) => access.can(_admin);

// ---------------------------------------------------------------- roles

const _roleDescription = FieldSpec('description', 'Description', kind: FieldKind.multiline, initialFrom: 'role.description');
const _roleAccess = [
  FieldSpec('permissions', 'Permissions', kind: FieldKind.multiSelect, optionsFrom: 'permissions', initialFrom: 'role.permissions', help: 'You can search by module name, e.g. Leave, Payroll, Asset.'),
  FieldSpec('blocked_sections', 'Blocked Modules', kind: FieldKind.multiSelect, optionsFrom: 'sections', initialFrom: 'role.blocked_sections'),
  FieldSpec('block_payroll_module', 'Block Payroll Module', kind: FieldKind.toggle, initialFrom: 'role.block_payroll_module'),
];

const _roles = ResourceSpec(
  id: 'roles',
  title: 'Roles & Permissions',
  path: 'admin/roles',
  icon: Icons.admin_panel_settings_outlined,
  permission: 'roles.view',
  visible: _isAdmin,
  listProp: 'roles',
  subtitlePaths: ['description'],
  facts: [
    ValueSpec('users_count', 'Users', format: ValueFormat.number),
    ValueSpec('permission_count', 'Permissions', format: ValueFormat.number),
    ValueSpec('is_default', 'System Role', format: ValueFormat.yesNo),
  ],
  detailPath: 'admin/roles/{id}',
  detailProp: 'role',
  sections: [
    SectionSpec('Summary', values: [
      ValueSpec('users_count', 'Users', format: ValueFormat.number),
      ValueSpec('total_permissions', 'Permissions', format: ValueFormat.number),
      ValueSpec('is_default', 'System Role', format: ValueFormat.yesNo),
      ValueSpec('block_payroll_module', 'Payroll Blocked', format: ValueFormat.yesNo),
      ValueSpec('blocked_sections', 'Blocked Modules'),
    ]),
    SectionSpec('Permissions', values: [
      ValueSpec('grouped_permissions.other', 'Permissions'),
      ValueSpec('grouped_permissions.organogram', 'Responsibility Level'),
    ]),
  ],
  create: ActionSpec(
    id: 'create',
    label: 'New Role',
    path: 'admin/roles',
    permission: 'roles.create',
    formPath: 'admin/roles/create',
    fields: [FieldSpec('name', 'Role Name', required: true), _roleDescription, ..._roleAccess],
  ),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'Edit',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'admin/roles/{id}',
      permission: 'roles.edit',
      when: _customRole,
      formPath: 'admin/roles/{id}/edit',
      fields: [FieldSpec('name', 'Role Name', required: true, initialFrom: 'role.name'), _roleDescription, ..._roleAccess],
    ),
    ActionSpec(
      id: 'edit-default',
      label: 'Edit Permissions',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'admin/roles/{id}',
      permission: 'roles.edit',
      when: _defaultRole,
      formPath: 'admin/roles/{id}/edit',
      confirm: 'This is a system role, so it cannot be renamed.',
      fields: [FieldSpec('name', 'Role Name', kind: FieldKind.hidden, required: true, initialFrom: 'role.name'), _roleDescription, ..._roleAccess],
    ),
    ActionSpec(id: 'delete', label: 'Delete', icon: Icons.delete_outline, method: 'DELETE', path: 'admin/roles/{id}', permission: 'roles.delete', destructive: true, closes: true, when: _removableRole, confirm: 'The role will be permanently deleted.'),
  ],
  pageActions: [
    ActionSpec(id: 'sync-line-roles', label: 'Assign Roles by Responsibility', icon: Icons.group_add_outlined, path: 'admin/roles/sync-line-roles', permission: 'roles.edit', confirm: 'Branch, regional and zonal manager roles will be added based on designation and responsibility.'),
    ActionSpec(id: 'sync-defaults', label: 'Sync System Roles', icon: Icons.sync, path: 'admin/roles/sync-defaults', permission: 'roles.edit', confirm: 'Missing system roles will be created. Existing permissions will not change.'),
    ActionSpec(
      id: 'reset-defaults',
      label: 'Restore Default Permissions',
      icon: Icons.settings_backup_restore,
      path: 'admin/roles/reset-defaults',
      permission: 'roles.edit',
      destructive: true,
      fixed: {'confirmed': true},
      confirm: 'All system role permissions will return to their defaults. Any changes made so far will be lost.',
    ),
  ],
  keywords: 'role permission access রোল পারমিশন অনুমতি',
);

// ---------------------------------------------------------------- monitoring

const _sessions = ResourceSpec(
  id: 'sessions',
  title: 'Active Sessions',
  path: 'admin/sessions',
  icon: Icons.devices_outlined,
  permission: 'users.view',
  listProp: 'sessions',
  titlePath: 'user_name',
  subtitlePaths: ['email', 'branch_name'],
  facts: [
    ValueSpec('device_summary', 'Device', format: ValueFormat.text),
    ValueSpec('ip_address', 'IP', format: ValueFormat.text),
    ValueSpec('last_activity', 'Last Used', format: ValueFormat.dateTime),
    ValueSpec('is_current', 'This session', format: ValueFormat.yesNo),
  ],
  summary: [
    ValueSpec('stats.active_users', 'Users', format: ValueFormat.number),
    ValueSpec('stats.active_sessions', 'Login', format: ValueFormat.number),
  ],
  actions: [
    ActionSpec(id: 'end', label: 'End Session', icon: Icons.logout, method: 'DELETE', path: 'admin/sessions/{session_id}', permission: _admin, destructive: true, primary: true, confirm: 'The user will be logged out of this device.'),
    ActionSpec(id: 'end-all', label: 'Log Out All Devices', icon: Icons.phonelink_erase, method: 'DELETE', path: 'admin/sessions/user/{user_id}', permission: _admin, destructive: true, confirm: 'This user will be logged out of all devices.'),
  ],
  keywords: 'session login device logout সেশন ডিভাইস',
);

const _activityLogs = ResourceSpec(
  id: 'activity-logs',
  title: 'Activity Logs',
  path: 'admin/activity-logs',
  icon: Icons.manage_search,
  permission: _admin,
  listProp: 'activities',
  titlePath: 'summary',
  subtitlePaths: ['actor_name', 'actor_employee_id'],
  statusPath: 'event',
  facts: [ValueSpec('created_at', 'Time', format: ValueFormat.dateTime)],
  sections: [
    SectionSpec('Details', values: [
      ValueSpec('actor_name', 'Performed By', format: ValueFormat.text),
      ValueSpec('record_type', 'Record Type', format: ValueFormat.text),
      ValueSpec('record_label', 'Record', format: ValueFormat.text),
      ValueSpec('created_at', 'Time', format: ValueFormat.dateTime),
    ]),
    SectionSpec('Changes', listPath: 'changes', itemTitle: 'label', itemValues: [
      ValueSpec('from', 'Before', format: ValueFormat.text),
      ValueSpec('to', 'After', format: ValueFormat.text),
    ]),
  ],
  summary: [
    ValueSpec('stats.updates', 'Updated', format: ValueFormat.number),
    ValueSpec('stats.deletes', 'Deleted', format: ValueFormat.number),
  ],
  filters: [
    FieldSpec('from_date', 'Start Date', kind: FieldKind.date),
    FieldSpec('to_date', 'End Date', kind: FieldKind.date),
    FieldSpec('causer_id', 'Performed By', kind: FieldKind.select, optionsFrom: 'causers'),
    FieldSpec('event', 'Action', kind: FieldKind.select, options: [Option('updated', 'Updated'), Option('deleted', 'Deleted')]),
    FieldSpec('subject_type', 'Record Type', kind: FieldKind.select, optionsFrom: 'modules', optionValue: 'value'),
  ],
  keywords: 'activity log audit history কার্যক্রম ইতিহাস',
);

// ---------------------------------------------------------------- notices

const _noticeTypes = [Option('info', 'General'), Option('success', 'Good News'), Option('warning', 'Warning'), Option('error', 'Urgent')];
const _audiences = [Option('all', 'Everyone'), Option('departments', 'Specific Departments'), Option('users', 'Specific Users')];

const _notices = ResourceSpec(
  id: 'notices',
  title: 'Send Notices',
  path: 'admin/notices',
  icon: Icons.campaign_outlined,
  permission: _admin,
  listProp: 'notices',
  titlePath: 'title',
  subtitlePaths: ['message'],
  facts: [
    ValueSpec('created_at', 'Sent', format: ValueFormat.dateTime),
    ValueSpec('recipient_count', 'Recipients', format: ValueFormat.number),
    ValueSpec('sender.name', 'Sender'),
  ],
  filters: [
    FieldSpec('type', 'Type', kind: FieldKind.select, options: _noticeTypes),
    FieldSpec('audience', 'Audience', kind: FieldKind.select, options: _audiences),
  ],
  detailPath: 'admin/notices/{id}',
  detailProp: 'notice',
  sections: [
    SectionSpec('Notice Details', values: [
      ValueSpec('created_at', 'Sent At', format: ValueFormat.dateTime),
      ValueSpec('sender.name', 'Sender'),
      ValueSpec('recipient_count', 'Recipients', format: ValueFormat.number),
      ValueSpec('push_sent', 'Push Sent', format: ValueFormat.yesNo),
      ValueSpec('link', 'Link', format: ValueFormat.text),
      ValueSpec('attachment_original_name', 'Attachment', format: ValueFormat.text),
    ]),
    SectionSpec('Sent to Departments', listPath: 'departments', itemTitle: 'name'),
    SectionSpec('Sent to Users', listPath: 'users', itemTitle: 'name', itemValues: [ValueSpec('email', 'Email', format: ValueFormat.text)]),
  ],
  create: ActionSpec(
    id: 'create',
    label: 'New Notice',
    path: 'admin/notices',
    permission: _admin,
    formPath: 'admin/notices/create',
    confirm: 'The notice will be sent to the recipients as soon as you submit.',
    fields: [
      FieldSpec('title', 'Title', required: true),
      FieldSpec('message', 'Notice', kind: FieldKind.multiline, required: true),
      FieldSpec('type', 'Type', kind: FieldKind.select, options: _noticeTypes, initial: 'info'),
      FieldSpec('audience', 'Audience', kind: FieldKind.select, required: true, options: _audiences, initial: 'all'),
      FieldSpec('department_ids', 'Department', kind: FieldKind.multiSelect, required: true, optionsFrom: 'departments', visibleWhen: _toDepartments),
      FieldSpec('user_ids', 'Users', kind: FieldKind.multiSelect, required: true, optionsFrom: 'users', optionLabel: _userWithEmail, visibleWhen: _toUsers),
      FieldSpec('link', 'Link', help: 'Leave blank if none.'),
      FieldSpec('attachment', 'Attachment', kind: FieldKind.file, help: 'Maximum 15 MB.'),
    ],
  ),
  actions: [
    ActionSpec(id: 'delete', label: 'Delete', icon: Icons.delete_outline, method: 'DELETE', path: 'admin/notices/{id}', permission: _admin, destructive: true, closes: true, confirm: 'The notice will be removed from this list. People who already received it will keep it.'),
  ],
  keywords: 'notice announcement broadcast বিজ্ঞপ্তি ঘোষণা',
);

const administrationModule = ModuleSpec(
  id: 'administration',
  title: 'Administration',
  subtitle: 'Users, permissions, notices and logs',
  icon: Icons.admin_panel_settings_outlined,
  color: Color(0xFF4A5A73),
  groups: [
    ModuleGroup(title: 'Users', resources: [_users, _roles, _sessions]),
    ModuleGroup(title: 'Notices & Logs', resources: [_notices, _activityLogs]),
  ],
);
