import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'hr_shared.dart';

// Branches ------------------------------------------------------------------

const _branchFields = [
  FieldSpec('name', 'শাখার নাম', required: true, initialFrom: 'branch.name'),
  FieldSpec('branch_code', 'শাখা কোড', required: true, initialFrom: 'branch.branch_code'),
  FieldSpec('regional_office_id', 'আঞ্চলিক অফিস', kind: FieldKind.select, optionsFrom: 'regionalOffices', initialFrom: 'branch.regional_office_id'),
  FieldSpec('address', 'ঠিকানা', kind: FieldKind.multiline, initialFrom: 'branch.address'),
  FieldSpec('contact_number', 'ফোন', initialFrom: 'branch.contact_number'),
  FieldSpec('email', 'ইমেইল', initialFrom: 'branch.email'),
  FieldSpec('branch_head_designation_id', 'শাখা প্রধানের পদবি', kind: FieldKind.select, optionsFrom: 'designations', initialFrom: 'branch.branch_head_designation_id'),
  FieldSpec('is_head_office', 'এটি প্রধান কার্যালয়', kind: FieldKind.toggle, initialFrom: 'branch.is_head_office'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initial: true, initialFrom: 'branch.is_active'),
  FieldSpec('geofence_enabled', 'GPS সীমানা চালু', kind: FieldKind.toggle, initialFrom: 'branch.geofence_enabled', help: 'চালু থাকলে শাখার সীমানার ভেতর থেকে হাজিরা দিতে হবে।'),
  FieldSpec('geofence_latitude', 'অক্ষাংশ (Latitude)', kind: FieldKind.number, min: -90, max: 90, initialFrom: 'branch.geofence_latitude'),
  FieldSpec('geofence_longitude', 'দ্রাঘিমাংশ (Longitude)', kind: FieldKind.number, min: -180, max: 180, initialFrom: 'branch.geofence_longitude'),
  FieldSpec('geofence_radius_meters', 'সীমানার ব্যাসার্ধ (মিটার)', kind: FieldKind.number, min: 1, max: 5000, initialFrom: 'branch.geofence_radius_meters'),
  FieldSpec('geofence_max_accuracy_meters', 'GPS-এর গ্রহণযোগ্য ভুল (মিটার)', kind: FieldKind.number, min: 1, max: 500, initial: 150, initialFrom: 'branch.geofence_max_accuracy_meters'),
];

const _branches = ResourceSpec(
  id: 'branches',
  title: 'শাখা',
  path: 'branches',
  icon: Icons.store_outlined,
  permission: 'branches.view',
  listProp: 'branches',
  subtitlePaths: ['branch_code', 'address'],
  facts: [ValueSpec('contact_number', 'ফোন'), ValueSpec('is_head_office', 'প্রধান কার্যালয়', format: ValueFormat.yesNo)],
  detailPath: 'branches/{id}',
  detailProp: 'branch',
  sections: [
    SectionSpec('শাখার তথ্য', values: [
      ValueSpec('branch_code', 'শাখা কোড'),
      ValueSpec('contact_number', 'ফোন'),
      ValueSpec('email', 'ইমেইল'),
      ValueSpec('address', 'ঠিকানা'),
      ValueSpec('headEmployee.name_bn|headEmployee.name_en', 'শাখা প্রধান'),
      ValueSpec('branch_head_designation.name', 'শাখা প্রধানের পদবি'),
      ValueSpec('is_head_office', 'প্রধান কার্যালয়', format: ValueFormat.yesNo),
      ValueSpec('is_active', 'সক্রিয়', format: ValueFormat.yesNo),
    ]),
    SectionSpec('GPS সীমানা', values: [
      ValueSpec('geofence_enabled', 'চালু আছে', format: ValueFormat.yesNo),
      ValueSpec('geofence_latitude', 'অক্ষাংশ'),
      ValueSpec('geofence_longitude', 'দ্রাঘিমাংশ'),
      ValueSpec('geofence_radius_meters', 'ব্যাসার্ধ (মিটার)'),
      ValueSpec('geofence_max_accuracy_meters', 'গ্রহণযোগ্য ভুল (মিটার)'),
    ]),
    SectionSpec('কর্মী', listPath: 'employees', itemTitle: 'name_bn|name_en', itemValues: [ValueSpec('pin', 'PIN', format: ValueFormat.text), ValueSpec('designation.name', 'পদবি')]),
  ],
  create: ActionSpec(id: 'create', label: 'নতুন শাখা', path: 'branches', permission: 'branches.create', formPath: 'branches/create', fields: [
    ..._branchFields,
    FieldSpec('login_pin', 'লগইন PIN', kind: FieldKind.password, help: '৪ থেকে ১২টি সংখ্যা। খালি রাখলে শাখা কোডই PIN হবে।'),
  ]),
  actions: [
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'branches/{id}', method: 'PUT', icon: editIcon, permission: 'branches.edit', formPath: 'branches/{id}/edit', fields: [
      ..._branchFields,
      FieldSpec('login_pin', 'নতুন লগইন PIN', kind: FieldKind.password, help: '৪ থেকে ১২টি সংখ্যা। খালি রাখলে আগের PIN থাকবে।'),
    ]),
    ActionSpec(id: 'region', label: 'আঞ্চলিক অফিস বদলান', path: 'organization-structure/branches/{id}/regional-office', method: 'PATCH', icon: Icons.account_tree_outlined, permission: 'branches.edit', when: _notHeadOffice, formPath: 'branches/{id}/edit', fields: [
      FieldSpec('regional_office_id', 'আঞ্চলিক অফিস', kind: FieldKind.select, optionsFrom: 'regionalOffices', initialFrom: 'branch.regional_office_id'),
    ]),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'branches/{id}', method: 'DELETE', icon: deleteIcon, permission: 'branches.delete', destructive: true, closes: true, confirm: 'শাখাটি মুছে ফেলা হবে। কর্মী থাকলে মোছা যাবে না।'),
  ],
  keywords: 'branch office geofence gps pin শাখা অফিস জিওফেন্স',
);

bool _notHeadOffice(Record r) => r['is_head_office'] != true;

// Zones and regional offices ------------------------------------------------

const _zoneFields = [
  FieldSpec('name', 'জোনের নাম', required: true, initialFrom: 'zone.name'),
  FieldSpec('code', 'কোড', required: true, initialFrom: 'zone.code'),
  FieldSpec('zone_manager_employee_id', 'জোনাল ব্যবস্থাপক', kind: FieldKind.employee, optionsFrom: 'employees', initialFrom: 'zone.zone_manager_employee_id'),
  FieldSpec('description', 'বিবরণ', kind: FieldKind.multiline, initialFrom: 'zone.description'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initial: true, initialFrom: 'zone.is_active'),
];

const _zones = ResourceSpec(
  id: 'zones',
  title: 'জোন',
  path: 'zones',
  icon: Icons.public_outlined,
  permission: 'zones.view',
  listProp: 'zones',
  subtitlePaths: ['code'],
  statusPath: 'is_active',
  facts: [ValueSpec('zone_manager.name_bn|zone_manager.name_en', 'জোনাল ব্যবস্থাপক'), ValueSpec('description', 'বিবরণ')],
  create: ActionSpec(id: 'create', label: 'নতুন জোন', path: 'zones', permission: 'zones.create', formPath: 'zones/create', fields: _zoneFields),
  actions: [
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'zones/{id}', method: 'PUT', icon: editIcon, permission: 'zones.edit', formPath: 'zones/{id}/edit', fields: _zoneFields),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'zones/{id}', method: 'DELETE', icon: deleteIcon, permission: 'zones.delete', destructive: true, closes: true, confirm: 'জোনটি মুছে ফেলা হবে।'),
  ],
  keywords: 'zone zonal জোন জোনাল',
);

const _regionFields = [
  FieldSpec('zone_id', 'জোন', kind: FieldKind.select, required: true, optionsFrom: 'zones', initialFrom: 'regionalOffice.zone_id'),
  FieldSpec('name', 'আঞ্চলিক অফিসের নাম', required: true, initialFrom: 'regionalOffice.name'),
  FieldSpec('code', 'কোড', required: true, initialFrom: 'regionalOffice.code'),
  FieldSpec('regional_manager_employee_id', 'আঞ্চলিক ব্যবস্থাপক', kind: FieldKind.employee, optionsFrom: 'employees', initialFrom: 'regionalOffice.regional_manager_employee_id'),
  FieldSpec('description', 'বিবরণ', kind: FieldKind.multiline, initialFrom: 'regionalOffice.description'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initial: true, initialFrom: 'regionalOffice.is_active'),
];

const _regionalOffices = ResourceSpec(
  id: 'regional-offices',
  title: 'আঞ্চলিক অফিস',
  path: 'regional-offices',
  icon: Icons.map_outlined,
  permission: 'regional-offices.view',
  listProp: 'regionalOffices',
  subtitlePaths: ['code', 'zone.name'],
  statusPath: 'is_active',
  facts: [ValueSpec('regional_manager.name_bn|regional_manager.name_en', 'আঞ্চলিক ব্যবস্থাপক'), ValueSpec('zone.name', 'জোন'), ValueSpec('description', 'বিবরণ')],
  filters: [FieldSpec('zone_id', 'জোন', kind: FieldKind.select, optionsFrom: 'zones')],
  create: ActionSpec(id: 'create', label: 'নতুন আঞ্চলিক অফিস', path: 'regional-offices', permission: 'regional-offices.create', formPath: 'regional-offices/create', fields: _regionFields),
  actions: [
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'regional-offices/{id}', method: 'PUT', icon: editIcon, permission: 'regional-offices.edit', formPath: 'regional-offices/{id}/edit', fields: _regionFields),
    ActionSpec(id: 'zone', label: 'জোন বদলান', path: 'organization-structure/regional-offices/{id}/zone', method: 'PATCH', icon: Icons.account_tree_outlined, permission: 'regional-offices.edit', formPath: 'regional-offices/{id}/edit', fields: [
      FieldSpec('zone_id', 'জোন', kind: FieldKind.select, required: true, optionsFrom: 'zones', initialFrom: 'regionalOffice.zone_id'),
    ]),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'regional-offices/{id}', method: 'DELETE', icon: deleteIcon, permission: 'regional-offices.delete', destructive: true, closes: true, confirm: 'আঞ্চলিক অফিসটি মুছে ফেলা হবে।'),
  ],
  keywords: 'regional office region আঞ্চলিক অঞ্চল',
);

// Departments and designations ----------------------------------------------

const _departmentFields = [
  FieldSpec('name', 'বিভাগের নাম', required: true, initialFrom: 'department.name'),
  FieldSpec('head_employee_id', 'বিভাগীয় প্রধান', kind: FieldKind.employee, optionsFrom: 'employees', initialFrom: 'department.head_employee_id'),
  FieldSpec('parent_department_id', 'মূল বিভাগ', kind: FieldKind.select, optionsFrom: 'departments', initialFrom: 'department.parent_department_id'),
  FieldSpec('description', 'বিবরণ', kind: FieldKind.multiline, initialFrom: 'department.description'),
];

const _departments = ResourceSpec(
  id: 'departments',
  title: 'বিভাগ',
  path: 'departments',
  icon: Icons.apartment_outlined,
  permission: 'departments.view',
  listProp: 'departments',
  subtitlePaths: ['headEmployee.name_bn|headEmployee.name_en'],
  facts: [ValueSpec('parent_department.name', 'মূল বিভাগ')],
  detailPath: 'departments/{id}',
  detailProp: 'department',
  sections: [
    SectionSpec('বিভাগের তথ্য', values: [
      ValueSpec('headEmployee.name_bn|headEmployee.name_en', 'বিভাগীয় প্রধান'),
      ValueSpec('parent_department.name', 'মূল বিভাগ'),
      ValueSpec('description', 'বিবরণ'),
    ]),
    SectionSpec('কর্মী', listPath: 'employees', itemTitle: 'name_bn|name_en', itemValues: [ValueSpec('pin', 'PIN', format: ValueFormat.text), ValueSpec('designation.name', 'পদবি')]),
  ],
  create: ActionSpec(id: 'create', label: 'নতুন বিভাগ', path: 'departments', permission: 'departments.create', formPath: 'departments/create', fields: _departmentFields),
  actions: [
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'departments/{id}', method: 'PUT', icon: editIcon, permission: 'departments.edit', formPath: 'departments/{id}/edit', fields: _departmentFields),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'departments/{id}', method: 'DELETE', icon: deleteIcon, permission: 'departments.delete', destructive: true, closes: true, confirm: 'বিভাগটি মুছে ফেলা হবে। কর্মী বা উপবিভাগ থাকলে মোছা যাবে না।'),
  ],
  keywords: 'department division বিভাগ',
);

const _designationFields = [
  FieldSpec('name', 'পদবির নাম', required: true, initialFrom: 'designation.name'),
  FieldSpec('rank', 'ক্রম (Rank)', kind: FieldKind.number, required: true, min: 0, initial: 0, initialFrom: 'designation.rank'),
  FieldSpec('description', 'বিবরণ', kind: FieldKind.multiline, initialFrom: 'designation.description'),
];

const _designations = ResourceSpec(
  id: 'designations',
  title: 'পদবি',
  path: 'designations',
  icon: Icons.badge_outlined,
  permission: 'designations.view',
  listProp: 'designations',
  facts: [ValueSpec('rank', 'ক্রম'), ValueSpec('description', 'বিবরণ')],
  create: ActionSpec(id: 'create', label: 'নতুন পদবি', path: 'designations', permission: 'designations.create', fields: _designationFields),
  actions: [
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'designations/{id}', method: 'PUT', icon: editIcon, permission: 'designations.edit', formPath: 'designations/{id}/edit', fields: _designationFields),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'designations/{id}', method: 'DELETE', icon: deleteIcon, permission: 'designations.delete', destructive: true, closes: true, confirm: 'পদবিটি মুছে ফেলা হবে। এই পদে কর্মী থাকলে মোছা যাবে না।'),
  ],
  keywords: 'designation post rank পদবি পদ',
);

// Employee types, programs, projects ----------------------------------------

const _typeFields = [
  FieldSpec('name', 'ধরনের নাম', required: true, initialFrom: 'employeeType.name'),
  FieldSpec('probation_months', 'শিক্ষানবিশকাল (মাস)', kind: FieldKind.number, required: true, min: 0, max: 120, initial: 0, initialFrom: 'employeeType.probation_months', help: 'স্থায়ী কর্মীর জন্য ০ দিন।'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initial: true, initialFrom: 'employeeType.is_active'),
];

const _employeeTypes = ResourceSpec(
  id: 'employee-types',
  title: 'কর্মীর ধরন',
  path: 'employee-types',
  icon: Icons.category_outlined,
  permission: 'departments.view',
  listProp: 'employeeTypes',
  statusPath: 'is_active',
  facts: [ValueSpec('probation_months', 'শিক্ষানবিশকাল (মাস)')],
  create: ActionSpec(id: 'create', label: 'নতুন ধরন', path: 'employee-types', permission: 'employees.create', fields: _typeFields),
  actions: [
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'employee-types/{id}', method: 'PUT', icon: editIcon, permission: 'employees.edit', formPath: 'employee-types/{id}/edit', fields: _typeFields),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'employee-types/{id}', method: 'DELETE', icon: deleteIcon, permission: 'employees.delete', destructive: true, closes: true, confirm: 'ধরনটি মুছে ফেলা হবে।'),
  ],
  keywords: 'employee type permanent probation স্থায়ী শিক্ষানবিশ ধরন',
);

const _programTypes = [Option('core', 'মূল কর্মসূচি'), Option('project', 'প্রকল্প')];
const _programFields = [
  FieldSpec('name', 'কর্মসূচির নাম', required: true, initialFrom: 'program.name'),
  FieldSpec('type', 'ধরন', kind: FieldKind.select, required: true, options: _programTypes, initial: 'core', initialFrom: 'program.type'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initial: true, initialFrom: 'program.is_active'),
];

const _programs = ResourceSpec(
  id: 'programs',
  title: 'কর্মসূচি',
  path: 'programs',
  icon: Icons.hub_outlined,
  permission: 'departments.view',
  listProp: 'programs',
  statusPath: 'is_active',
  facts: [ValueSpec('type', 'ধরন')],
  create: ActionSpec(id: 'create', label: 'নতুন কর্মসূচি', path: 'programs', permission: 'employees.create', fields: _programFields),
  actions: [
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'programs/{id}', method: 'PUT', icon: editIcon, permission: 'employees.edit', formPath: 'programs/{id}/edit', fields: _programFields),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'programs/{id}', method: 'DELETE', icon: deleteIcon, permission: 'employees.delete', destructive: true, closes: true, confirm: 'কর্মসূচিটি মুছে ফেলা হবে।'),
  ],
  keywords: 'program core কর্মসূচি',
);

const _projectFields = [
  FieldSpec('name', 'প্রকল্পের নাম', required: true, initialFrom: 'project.name'),
  FieldSpec('code', 'কোড', initialFrom: 'project.code'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initial: true, initialFrom: 'project.is_active'),
];

const _projects = ResourceSpec(
  id: 'projects',
  title: 'প্রকল্প',
  path: 'projects',
  icon: Icons.work_outline,
  permission: 'departments.view',
  listProp: 'projects',
  subtitlePaths: ['code'],
  statusPath: 'is_active',
  create: ActionSpec(id: 'create', label: 'নতুন প্রকল্প', path: 'projects', permission: 'employees.create', fields: _projectFields),
  actions: [
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'projects/{id}', method: 'PUT', icon: editIcon, permission: 'employees.edit', formPath: 'projects/{id}/edit', fields: _projectFields),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'projects/{id}', method: 'DELETE', icon: deleteIcon, permission: 'employees.delete', destructive: true, closes: true, confirm: 'প্রকল্পটি মুছে ফেলা হবে।'),
  ],
  keywords: 'project প্রকল্প',
);

// Structure -----------------------------------------------------------------

const _structure = ResourceSpec(
  id: 'organization-structure',
  title: 'প্রতিষ্ঠানের কাঠামো',
  path: 'organization-structure',
  icon: Icons.account_tree_outlined,
  permission: 'branches.view',
  listProp: 'zones',
  subtitlePaths: ['code'],
  statusPath: 'is_active',
  facts: [ValueSpec('zone_manager.name_bn|zone_manager.name_en', 'জোনাল ব্যবস্থাপক')],
  sections: [
    SectionSpec('জোন', values: [ValueSpec('code', 'কোড'), ValueSpec('zone_manager.name_bn|zone_manager.name_en', 'জোনাল ব্যবস্থাপক')]),
    SectionSpec('আঞ্চলিক অফিস ও শাখা', listPath: 'regional_offices', itemTitle: 'name', itemValues: [
      ValueSpec('code', 'কোড'),
      ValueSpec('regional_manager.name_bn|regional_manager.name_en', 'আঞ্চলিক ব্যবস্থাপক'),
      ValueSpec('branches', 'শাখা'),
    ]),
  ],
  pageActions: [
    ActionSpec(id: 'sync', label: 'কাঠামো মিলিয়ে নিন', path: 'organization-structure/sync-hierarchy', icon: Icons.sync, permission: 'branches.edit', confirm: 'পদবি ও কর্মস্থল অনুযায়ী শাখা, অঞ্চল ও জোনের প্রধান এবং কার অধীনে কে কাজ করেন তা নতুন করে বসবে।'),
  ],
  keywords: 'organization structure hierarchy কাঠামো জোন অঞ্চল শাখা',
);

const _chart = ResourceSpec(
  id: 'organization-chart',
  title: 'অর্গানোগ্রাম: মাঠ',
  path: 'organization-chart',
  icon: Icons.schema_outlined,
  permission: 'employees.view',
  listProp: 'zones',
  searchParam: null,
  subtitlePaths: ['code'],
  facts: [ValueSpec('employee_count', 'কর্মী'), ValueSpec('zone_manager.name_bn|zone_manager.name_en', 'জোনাল ব্যবস্থাপক')],
  sections: [
    SectionSpec('জোন', values: [ValueSpec('employee_count', 'মোট কর্মী'), ValueSpec('zone_manager.name_bn|zone_manager.name_en', 'জোনাল ব্যবস্থাপক')]),
    SectionSpec('আঞ্চলিক অফিস', listPath: 'regional_offices', itemTitle: 'name', itemValues: [
      ValueSpec('regional_manager.name_bn|regional_manager.name_en', 'আঞ্চলিক ব্যবস্থাপক'),
      ValueSpec('employee_count', 'কর্মী'),
      ValueSpec('branches', 'শাখা'),
    ]),
  ],
  keywords: 'organogram chart অর্গানোগ্রাম',
);

const _headOfficeChart = ResourceSpec(
  id: 'head-office-chart',
  title: 'অর্গানোগ্রাম: প্রধান কার্যালয়',
  path: 'organization-chart',
  icon: Icons.corporate_fare_outlined,
  permission: 'employees.view',
  listProp: 'headOfficeTiers',
  searchParam: null,
  titlePath: 'label',
  facts: [ValueSpec('level', 'স্তর')],
  sections: [
    SectionSpec('কর্মী', listPath: 'employees', itemTitle: 'name_bn|name_en', itemValues: [ValueSpec('pin', 'PIN', format: ValueFormat.text), ValueSpec('designation.name', 'পদবি')]),
  ],
  keywords: 'organogram head office chart প্রধান কার্যালয় অর্গানোগ্রাম',
);

// Holidays ------------------------------------------------------------------

/// Values come from the list row: the website's edit page crashes for holidays tied to branches.
const _holidayFields = [
  FieldSpec('title', 'ছুটির নাম', required: true, initialFrom: 'title'),
  FieldSpec('date', 'তারিখ', kind: FieldKind.date, required: true, initialFrom: 'date'),
  FieldSpec('is_recurring', 'প্রতি বছর একই দিনে', kind: FieldKind.toggle, initialFrom: 'is_recurring'),
  FieldSpec('applicable_branches', 'যেসব শাখায় প্রযোজ্য', kind: FieldKind.multiSelect, optionsFrom: 'branches', initialFrom: 'applicable_branches', help: 'কিছু না বাছলে সব শাখায় ছুটি।'),
  FieldSpec('description', 'বিবরণ', kind: FieldKind.multiline, initialFrom: 'description'),
];

const holidaysResource = ResourceSpec(
  id: 'holidays',
  title: 'সরকারি ও সাধারণ ছুটি',
  path: 'holidays',
  icon: Icons.celebration_outlined,
  permission: 'holidays.view',
  listProp: 'holidays',
  titlePath: 'title',
  subtitlePaths: ['date'],
  facts: [ValueSpec('is_recurring', 'প্রতি বছর', format: ValueFormat.yesNo), ValueSpec('description', 'বিবরণ')],
  filters: [FieldSpec('year', 'বছর', kind: FieldKind.select, optionsFrom: 'years')],
  create: ActionSpec(id: 'create', label: 'নতুন ছুটি', path: 'holidays', permission: 'holidays.create', formPath: 'holidays/create', fields: _holidayFields),
  actions: [
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'holidays/{id}', method: 'PUT', icon: editIcon, permission: 'holidays.edit', formPath: 'holidays/create', fields: _holidayFields),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'holidays/{id}', method: 'DELETE', icon: deleteIcon, permission: 'holidays.delete', destructive: true, closes: true, confirm: 'ছুটিটি মুছে ফেলা হবে।'),
  ],
  keywords: 'holiday calendar ছুটির দিন ক্যালেন্ডার',
);

const organizationResources = [_structure, _chart, _headOfficeChart, _branches, _regionalOffices, _zones, _departments, _designations, _employeeTypes, _programs, _projects];
