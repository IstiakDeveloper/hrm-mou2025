import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'hr_shared.dart';

// Branches ------------------------------------------------------------------

const _branchFields = [
  FieldSpec('name', 'Branch Name', required: true, initialFrom: 'branch.name'),
  FieldSpec('branch_code', 'Branch Code', required: true, initialFrom: 'branch.branch_code'),
  FieldSpec('regional_office_id', 'Regional Office', kind: FieldKind.select, optionsFrom: 'regionalOffices', initialFrom: 'branch.regional_office_id'),
  FieldSpec('address', 'Address', kind: FieldKind.multiline, initialFrom: 'branch.address'),
  FieldSpec('contact_number', 'Phone', initialFrom: 'branch.contact_number'),
  FieldSpec('email', 'Email', initialFrom: 'branch.email'),
  FieldSpec('branch_head_designation_id', 'Branch Head Designation', kind: FieldKind.select, optionsFrom: 'designations', initialFrom: 'branch.branch_head_designation_id'),
  FieldSpec('is_head_office', 'This is the Head Office', kind: FieldKind.toggle, initialFrom: 'branch.is_head_office'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initial: true, initialFrom: 'branch.is_active'),
  FieldSpec('geofence_enabled', 'GPS Area Enabled', kind: FieldKind.toggle, initialFrom: 'branch.geofence_enabled', help: 'When enabled, attendance must be given from inside the branch area.'),
  FieldSpec('geofence_latitude', 'Latitude', kind: FieldKind.number, min: -90, max: 90, initialFrom: 'branch.geofence_latitude'),
  FieldSpec('geofence_longitude', 'Longitude', kind: FieldKind.number, min: -180, max: 180, initialFrom: 'branch.geofence_longitude'),
  FieldSpec('geofence_radius_meters', 'Area Radius (meters)', kind: FieldKind.number, min: 1, max: 5000, initialFrom: 'branch.geofence_radius_meters'),
  FieldSpec('geofence_max_accuracy_meters', 'Accepted GPS Error (meters)', kind: FieldKind.number, min: 1, max: 500, initial: 150, initialFrom: 'branch.geofence_max_accuracy_meters'),
];

const _branches = ResourceSpec(
  id: 'branches',
  title: 'Branches',
  path: 'branches',
  icon: Icons.store_outlined,
  permission: 'branches.view',
  listProp: 'branches',
  subtitlePaths: ['branch_code', 'address'],
  facts: [ValueSpec('contact_number', 'Phone'), ValueSpec('is_head_office', 'Head Office', format: ValueFormat.yesNo)],
  detailPath: 'branches/{id}',
  detailProp: 'branch',
  sections: [
    SectionSpec('Branch Details', values: [
      ValueSpec('branch_code', 'Branch Code'),
      ValueSpec('contact_number', 'Phone'),
      ValueSpec('email', 'Email'),
      ValueSpec('address', 'Address'),
      ValueSpec('headEmployee.name_en|headEmployee.name_bn', 'Branch Head'),
      ValueSpec('branch_head_designation.name', 'Branch Head Designation'),
      ValueSpec('is_head_office', 'Head Office', format: ValueFormat.yesNo),
      ValueSpec('is_active', 'Active', format: ValueFormat.yesNo),
    ]),
    SectionSpec('GPS Area', values: [
      ValueSpec('geofence_enabled', 'Enabled', format: ValueFormat.yesNo),
      ValueSpec('geofence_latitude', 'Latitude'),
      ValueSpec('geofence_longitude', 'Longitude'),
      ValueSpec('geofence_radius_meters', 'Radius (meters)'),
      ValueSpec('geofence_max_accuracy_meters', 'Accepted Error (meters)'),
    ]),
    SectionSpec('Employees', listPath: 'employees', itemTitle: 'name_en|name_bn', itemValues: [ValueSpec('pin', 'PIN', format: ValueFormat.text), ValueSpec('designation.name', 'Designation')]),
  ],
  create: ActionSpec(id: 'create', label: 'New Branch', path: 'branches', permission: 'branches.create', formPath: 'branches/create', fields: [
    ..._branchFields,
    FieldSpec('login_pin', 'Login PIN', kind: FieldKind.password, help: '4 to 12 digits. If left blank, the branch code is the PIN.'),
  ]),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit', path: 'branches/{id}', method: 'PUT', icon: editIcon, permission: 'branches.edit', formPath: 'branches/{id}/edit', fields: [
      ..._branchFields,
      FieldSpec('login_pin', 'New Login PIN', kind: FieldKind.password, help: '4 to 12 digits. Leave blank to keep the current PIN.'),
    ]),
    ActionSpec(id: 'region', label: 'Change Regional Office', path: 'organization-structure/branches/{id}/regional-office', method: 'PATCH', icon: Icons.account_tree_outlined, permission: 'branches.edit', when: _notHeadOffice, formPath: 'branches/{id}/edit', fields: [
      FieldSpec('regional_office_id', 'Regional Office', kind: FieldKind.select, optionsFrom: 'regionalOffices', initialFrom: 'branch.regional_office_id'),
    ]),
    ActionSpec(id: 'delete', label: 'Delete', path: 'branches/{id}', method: 'DELETE', icon: deleteIcon, permission: 'branches.delete', destructive: true, closes: true, confirm: 'The branch will be deleted. It cannot be deleted if it has employees.'),
  ],
  keywords: 'branch office geofence gps pin শাখা অফিস জিওফেন্স',
);

bool _notHeadOffice(Record r) => r['is_head_office'] != true;

// Zones and regional offices ------------------------------------------------

const _zoneFields = [
  FieldSpec('name', 'Zone Name', required: true, initialFrom: 'zone.name'),
  FieldSpec('code', 'Code', required: true, initialFrom: 'zone.code'),
  FieldSpec('zone_manager_employee_id', 'Zonal Manager', kind: FieldKind.employee, optionsFrom: 'employees', initialFrom: 'zone.zone_manager_employee_id'),
  FieldSpec('description', 'Description', kind: FieldKind.multiline, initialFrom: 'zone.description'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initial: true, initialFrom: 'zone.is_active'),
];

const _zones = ResourceSpec(
  id: 'zones',
  title: 'Zones',
  path: 'zones',
  icon: Icons.public_outlined,
  permission: 'zones.view',
  listProp: 'zones',
  subtitlePaths: ['code'],
  statusPath: 'is_active',
  facts: [ValueSpec('zone_manager.name_en|zone_manager.name_bn', 'Zonal Manager'), ValueSpec('description', 'Description')],
  create: ActionSpec(id: 'create', label: 'New Zone', path: 'zones', permission: 'zones.create', formPath: 'zones/create', fields: _zoneFields),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit', path: 'zones/{id}', method: 'PUT', icon: editIcon, permission: 'zones.edit', formPath: 'zones/{id}/edit', fields: _zoneFields),
    ActionSpec(id: 'delete', label: 'Delete', path: 'zones/{id}', method: 'DELETE', icon: deleteIcon, permission: 'zones.delete', destructive: true, closes: true, confirm: 'The zone will be deleted.'),
  ],
  keywords: 'zone zonal জোন জোনাল',
);

const _regionFields = [
  FieldSpec('zone_id', 'Zone', kind: FieldKind.select, required: true, optionsFrom: 'zones', initialFrom: 'regionalOffice.zone_id'),
  FieldSpec('name', 'Regional Office Name', required: true, initialFrom: 'regionalOffice.name'),
  FieldSpec('code', 'Code', required: true, initialFrom: 'regionalOffice.code'),
  FieldSpec('regional_manager_employee_id', 'Regional Manager', kind: FieldKind.employee, optionsFrom: 'employees', initialFrom: 'regionalOffice.regional_manager_employee_id'),
  FieldSpec('description', 'Description', kind: FieldKind.multiline, initialFrom: 'regionalOffice.description'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initial: true, initialFrom: 'regionalOffice.is_active'),
];

const _regionalOffices = ResourceSpec(
  id: 'regional-offices',
  title: 'Regional Offices',
  path: 'regional-offices',
  icon: Icons.map_outlined,
  permission: 'regional-offices.view',
  listProp: 'regionalOffices',
  subtitlePaths: ['code', 'zone.name'],
  statusPath: 'is_active',
  facts: [ValueSpec('regional_manager.name_en|regional_manager.name_bn', 'Regional Manager'), ValueSpec('zone.name', 'Zone'), ValueSpec('description', 'Description')],
  filters: [FieldSpec('zone_id', 'Zone', kind: FieldKind.select, optionsFrom: 'zones')],
  create: ActionSpec(id: 'create', label: 'New Regional Office', path: 'regional-offices', permission: 'regional-offices.create', formPath: 'regional-offices/create', fields: _regionFields),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit', path: 'regional-offices/{id}', method: 'PUT', icon: editIcon, permission: 'regional-offices.edit', formPath: 'regional-offices/{id}/edit', fields: _regionFields),
    ActionSpec(id: 'zone', label: 'Change Zone', path: 'organization-structure/regional-offices/{id}/zone', method: 'PATCH', icon: Icons.account_tree_outlined, permission: 'regional-offices.edit', formPath: 'regional-offices/{id}/edit', fields: [
      FieldSpec('zone_id', 'Zone', kind: FieldKind.select, required: true, optionsFrom: 'zones', initialFrom: 'regionalOffice.zone_id'),
    ]),
    ActionSpec(id: 'delete', label: 'Delete', path: 'regional-offices/{id}', method: 'DELETE', icon: deleteIcon, permission: 'regional-offices.delete', destructive: true, closes: true, confirm: 'The regional office will be deleted.'),
  ],
  keywords: 'regional office region আঞ্চলিক অঞ্চল',
);

// Departments and designations ----------------------------------------------

const _departmentFields = [
  FieldSpec('name', 'Category Name', required: true, initialFrom: 'department.name'),
  FieldSpec('head_employee_id', 'Department Head', kind: FieldKind.employee, optionsFrom: 'employees', initialFrom: 'department.head_employee_id'),
  FieldSpec('parent_department_id', 'Parent Department', kind: FieldKind.select, optionsFrom: 'departments', initialFrom: 'department.parent_department_id'),
  FieldSpec('description', 'Description', kind: FieldKind.multiline, initialFrom: 'department.description'),
];

const _departments = ResourceSpec(
  id: 'departments',
  title: 'Departments',
  path: 'departments',
  icon: Icons.apartment_outlined,
  permission: 'departments.view',
  listProp: 'departments',
  subtitlePaths: ['headEmployee.name_en|headEmployee.name_bn'],
  facts: [ValueSpec('parent_department.name', 'Parent Department')],
  detailPath: 'departments/{id}',
  detailProp: 'department',
  sections: [
    SectionSpec('Department Details', values: [
      ValueSpec('headEmployee.name_en|headEmployee.name_bn', 'Department Head'),
      ValueSpec('parent_department.name', 'Parent Department'),
      ValueSpec('description', 'Description'),
    ]),
    SectionSpec('Employees', listPath: 'employees', itemTitle: 'name_en|name_bn', itemValues: [ValueSpec('pin', 'PIN', format: ValueFormat.text), ValueSpec('designation.name', 'Designation')]),
  ],
  create: ActionSpec(id: 'create', label: 'New Category', path: 'departments', permission: 'departments.create', formPath: 'departments/create', fields: _departmentFields),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit', path: 'departments/{id}', method: 'PUT', icon: editIcon, permission: 'departments.edit', formPath: 'departments/{id}/edit', fields: _departmentFields),
    ActionSpec(id: 'delete', label: 'Delete', path: 'departments/{id}', method: 'DELETE', icon: deleteIcon, permission: 'departments.delete', destructive: true, closes: true, confirm: 'The department will be deleted. It cannot be deleted if it has employees or sub departments.'),
  ],
  keywords: 'department division বিভাগ',
);

const _designationFields = [
  FieldSpec('name', 'Designation Name', required: true, initialFrom: 'designation.name'),
  FieldSpec('rank', 'Rank', kind: FieldKind.number, required: true, min: 0, initial: 0, initialFrom: 'designation.rank'),
  FieldSpec('description', 'Description', kind: FieldKind.multiline, initialFrom: 'designation.description'),
];

const _designations = ResourceSpec(
  id: 'designations',
  title: 'Designations',
  path: 'designations',
  icon: Icons.badge_outlined,
  permission: 'designations.view',
  listProp: 'designations',
  facts: [ValueSpec('rank', 'Rank'), ValueSpec('description', 'Description')],
  create: ActionSpec(id: 'create', label: 'New Designation', path: 'designations', permission: 'designations.create', fields: _designationFields),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit', path: 'designations/{id}', method: 'PUT', icon: editIcon, permission: 'designations.edit', formPath: 'designations/{id}/edit', fields: _designationFields),
    ActionSpec(id: 'delete', label: 'Delete', path: 'designations/{id}', method: 'DELETE', icon: deleteIcon, permission: 'designations.delete', destructive: true, closes: true, confirm: 'The designation will be deleted. It cannot be deleted if employees hold it.'),
  ],
  keywords: 'designation post rank পদবি পদ',
);

// Employee types, programs, projects ----------------------------------------

const _typeFields = [
  FieldSpec('name', 'Type Name', required: true, initialFrom: 'employeeType.name'),
  FieldSpec('probation_months', 'Probation Period (months)', kind: FieldKind.number, required: true, min: 0, max: 120, initial: 0, initialFrom: 'employeeType.probation_months', help: '0 for permanent employees.'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initial: true, initialFrom: 'employeeType.is_active'),
];

const _employeeTypes = ResourceSpec(
  id: 'employee-types',
  title: 'Employee Types',
  path: 'employee-types',
  icon: Icons.category_outlined,
  permission: 'departments.view',
  listProp: 'employeeTypes',
  statusPath: 'is_active',
  facts: [ValueSpec('probation_months', 'Probation Period (months)')],
  create: ActionSpec(id: 'create', label: 'New Type', path: 'employee-types', permission: 'employees.create', fields: _typeFields),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit', path: 'employee-types/{id}', method: 'PUT', icon: editIcon, permission: 'employees.edit', formPath: 'employee-types/{id}/edit', fields: _typeFields),
    ActionSpec(id: 'delete', label: 'Delete', path: 'employee-types/{id}', method: 'DELETE', icon: deleteIcon, permission: 'employees.delete', destructive: true, closes: true, confirm: 'The type will be deleted.'),
  ],
  keywords: 'employee type permanent probation স্থায়ী শিক্ষানবিশ ধরন',
);

const _programTypes = [Option('core', 'Parent Program'), Option('project', 'Project')];
const _programFields = [
  FieldSpec('name', 'Program Name', required: true, initialFrom: 'program.name'),
  FieldSpec('type', 'Type', kind: FieldKind.select, required: true, options: _programTypes, initial: 'core', initialFrom: 'program.type'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initial: true, initialFrom: 'program.is_active'),
];

const _programs = ResourceSpec(
  id: 'programs',
  title: 'Programs',
  path: 'programs',
  icon: Icons.hub_outlined,
  permission: 'departments.view',
  listProp: 'programs',
  statusPath: 'is_active',
  facts: [ValueSpec('type', 'Type')],
  create: ActionSpec(id: 'create', label: 'New Program', path: 'programs', permission: 'employees.create', fields: _programFields),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit', path: 'programs/{id}', method: 'PUT', icon: editIcon, permission: 'employees.edit', formPath: 'programs/{id}/edit', fields: _programFields),
    ActionSpec(id: 'delete', label: 'Delete', path: 'programs/{id}', method: 'DELETE', icon: deleteIcon, permission: 'employees.delete', destructive: true, closes: true, confirm: 'The program will be deleted.'),
  ],
  keywords: 'program core কর্মসূচি',
);

const _projectFields = [
  FieldSpec('name', 'Project Name', required: true, initialFrom: 'project.name'),
  FieldSpec('code', 'Code', initialFrom: 'project.code'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initial: true, initialFrom: 'project.is_active'),
];

const _projects = ResourceSpec(
  id: 'projects',
  title: 'Projects',
  path: 'projects',
  icon: Icons.work_outline,
  permission: 'departments.view',
  listProp: 'projects',
  subtitlePaths: ['code'],
  statusPath: 'is_active',
  create: ActionSpec(id: 'create', label: 'New Project', path: 'projects', permission: 'employees.create', fields: _projectFields),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit', path: 'projects/{id}', method: 'PUT', icon: editIcon, permission: 'employees.edit', formPath: 'projects/{id}/edit', fields: _projectFields),
    ActionSpec(id: 'delete', label: 'Delete', path: 'projects/{id}', method: 'DELETE', icon: deleteIcon, permission: 'employees.delete', destructive: true, closes: true, confirm: 'The project will be deleted.'),
  ],
  keywords: 'project প্রকল্প',
);

// Structure -----------------------------------------------------------------

const _structure = ResourceSpec(
  id: 'organization-structure',
  title: 'Organization Structure',
  path: 'organization-structure',
  icon: Icons.account_tree_outlined,
  permission: 'branches.view',
  listProp: 'zones',
  subtitlePaths: ['code'],
  statusPath: 'is_active',
  facts: [ValueSpec('zone_manager.name_en|zone_manager.name_bn', 'Zonal Manager')],
  sections: [
    SectionSpec('Zone', values: [ValueSpec('code', 'Code'), ValueSpec('zone_manager.name_en|zone_manager.name_bn', 'Zonal Manager')]),
    SectionSpec('Regional Offices & Branches', listPath: 'regional_offices', itemTitle: 'name', itemValues: [
      ValueSpec('code', 'Code'),
      ValueSpec('regional_manager.name_en|regional_manager.name_bn', 'Regional Manager'),
      ValueSpec('branches', 'Branch'),
    ]),
  ],
  pageActions: [
    ActionSpec(id: 'sync', label: 'Sync Structure', path: 'organization-structure/sync-hierarchy', icon: Icons.sync, permission: 'branches.edit', confirm: 'Branch, region and zone heads and reporting lines will be set again from designation and workplace.'),
  ],
  keywords: 'organization structure hierarchy কাঠামো জোন অঞ্চল শাখা',
);

const _chart = ResourceSpec(
  id: 'organization-chart',
  title: 'Organogram: Field',
  path: 'organization-chart',
  icon: Icons.schema_outlined,
  permission: 'employees.view',
  listProp: 'zones',
  searchParam: null,
  subtitlePaths: ['code'],
  facts: [ValueSpec('employee_count', 'Employees'), ValueSpec('zone_manager.name_en|zone_manager.name_bn', 'Zonal Manager')],
  sections: [
    SectionSpec('Zone', values: [ValueSpec('employee_count', 'Total Employees'), ValueSpec('zone_manager.name_en|zone_manager.name_bn', 'Zonal Manager')]),
    SectionSpec('Regional Office', listPath: 'regional_offices', itemTitle: 'name', itemValues: [
      ValueSpec('regional_manager.name_en|regional_manager.name_bn', 'Regional Manager'),
      ValueSpec('employee_count', 'Employees'),
      ValueSpec('branches', 'Branch'),
    ]),
  ],
  keywords: 'organogram chart অর্গানোগ্রাম',
);

const _headOfficeChart = ResourceSpec(
  id: 'head-office-chart',
  title: 'Organogram: Head Office',
  path: 'organization-chart',
  icon: Icons.corporate_fare_outlined,
  permission: 'employees.view',
  listProp: 'headOfficeTiers',
  searchParam: null,
  titlePath: 'label',
  facts: [ValueSpec('level', 'Level')],
  sections: [
    SectionSpec('Employees', listPath: 'employees', itemTitle: 'name_en|name_bn', itemValues: [ValueSpec('pin', 'PIN', format: ValueFormat.text), ValueSpec('designation.name', 'Designation')]),
  ],
  keywords: 'organogram head office chart প্রধান কার্যালয় অর্গানোগ্রাম',
);

// Holidays ------------------------------------------------------------------

/// Values come from the list row: the website's edit page crashes for holidays tied to branches.
const _holidayFields = [
  FieldSpec('title', 'Holiday Name', required: true, initialFrom: 'title'),
  FieldSpec('date', 'Date', kind: FieldKind.date, required: true, initialFrom: 'date'),
  FieldSpec('is_recurring', 'Repeats every year', kind: FieldKind.toggle, initialFrom: 'is_recurring'),
  FieldSpec('applicable_branches', 'Applicable Branches', kind: FieldKind.multiSelect, optionsFrom: 'branches', initialFrom: 'applicable_branches', help: 'If none is selected, the holiday applies to all branches.'),
  FieldSpec('description', 'Description', kind: FieldKind.multiline, initialFrom: 'description'),
];

const holidaysResource = ResourceSpec(
  id: 'holidays',
  title: 'Public & General Holidays',
  path: 'holidays',
  icon: Icons.celebration_outlined,
  permission: 'holidays.view',
  listProp: 'holidays',
  titlePath: 'title',
  subtitlePaths: ['date'],
  facts: [ValueSpec('is_recurring', 'Yearly', format: ValueFormat.yesNo), ValueSpec('description', 'Description')],
  filters: [FieldSpec('year', 'Year', kind: FieldKind.select, optionsFrom: 'years')],
  create: ActionSpec(id: 'create', label: 'New Holiday', path: 'holidays', permission: 'holidays.create', formPath: 'holidays/create', fields: _holidayFields),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit', path: 'holidays/{id}', method: 'PUT', icon: editIcon, permission: 'holidays.edit', formPath: 'holidays/create', fields: _holidayFields),
    ActionSpec(id: 'delete', label: 'Delete', path: 'holidays/{id}', method: 'DELETE', icon: deleteIcon, permission: 'holidays.delete', destructive: true, closes: true, confirm: 'The holiday will be deleted.'),
  ],
  keywords: 'holiday calendar ছুটির দিন ক্যালেন্ডার',
);

const organizationResources = [_structure, _chart, _headOfficeChart, _branches, _regionalOffices, _zones, _departments, _designations, _employeeTypes, _programs, _projects];
