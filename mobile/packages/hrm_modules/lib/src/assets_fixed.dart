import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

const _view = 'fixed-assets.view';
const _create = 'fixed-assets.create';
const _edit = 'fixed-assets.edit';
const _delete = 'fixed-assets.delete';

// Button conditions, copied from the website pages.
bool _notDisposed(Record r) => r['status'] != 'disposed';
bool _free(Record r) => _notDisposed(r) && r['pendingDisposal'] == null;
bool _unreleased(Record r) => r['released_date'] == null;
bool _pending(Record r) => r['status'] == 'pending';
bool _unusedReason(Record r) => r['disposals_count'] == 0;
bool _yearOpen(Record r) => r['is_closed'] != true;
bool _yearInactive(Record r) => r['is_active'] != true;
bool _yearCanActivate(Record r) => _yearOpen(r) && _yearInactive(r);
bool _canPost(Record r) => (num.tryParse('${readPath(r, 'summary.will_post')}') ?? 0) > 0 && readPath(r, 'financialYear.is_closed') != true;
bool _canRollback(Record r) => (num.tryParse('${r['entryCount']}') ?? 0) > 0;

bool _choosesCustodian(Record v) => v['release_only'] != true;
bool _marksDisposed(Record v) => v['status'] == 'disposed';

const _assetStatuses = [
  Option('active', 'Active'),
  Option('in_transit', 'In Transit'),
  Option('under_maintenance', 'Under Maintenance'),
  Option('not_in_use', 'Not in Use'),
  Option('disposed', 'Disposed'),
];
const _depreciationMethods = [
  Option('straight_line', 'Straight line'),
  Option('declining_balance', 'Declining balance'),
  Option('none', 'No depreciation'),
];
const _disposalMethods = [
  Option('sale', 'Sale'),
  Option('scrap', 'Scrap'),
  Option('donate', 'Donate'),
  Option('write_off', 'Write-off'),
  Option('other', 'Other'),
];
const _maintenanceTypes = [
  Option('preventive', 'Preventive Maintenance'),
  Option('corrective', 'Corrective'),
  Option('inspection', 'Inspection'),
  Option('other', 'Other'),
];
const _maintenanceStatuses = [
  Option('scheduled', 'Scheduled'),
  Option('in_progress', 'In Progress'),
  Option('completed', 'Completed'),
  Option('cancelled', 'Cancelled'),
];
const _purchaseTypes = [Option('new', 'New'), Option('old', 'Old')];
const _transferTypes = [Option('branch', 'Branch'), Option('project', 'Project'), Option('custodian', 'Custodian')];
const _months = [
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

const _branchFilter = FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches');
const _activeFilter = FieldSpec('is_active', 'Status', kind: FieldKind.select, options: [Option('1', 'Active'), Option('0', 'Inactive')]);
const _assetSelect = FieldSpec('fixed_asset_id', 'Asset', kind: FieldKind.select, required: true, optionsFrom: 'assets');

/// The asset whose detail screen the form was opened from.
const _thisAsset = FieldSpec('fixed_asset_id', 'Asset', kind: FieldKind.hidden, required: true, initialFrom: 'id');
const _notes = FieldSpec('notes', 'Remarks', kind: FieldKind.multiline);
const _reasonText = FieldSpec('reason', 'Reason');

// ---------------------------------------------------------------- register

const _assetFields = [
  FieldSpec('name', 'Asset Name', required: true, initialFrom: 'asset.name'),
  FieldSpec('asset_category_id', 'Category', kind: FieldKind.select, required: true, optionsFrom: 'categories', initialFrom: 'asset.asset_category_id'),
  FieldSpec('branch_id', 'Branch', kind: FieldKind.select, required: true, optionsFrom: 'branches', initialFrom: 'asset.branch_id|scopedBranchId'),
  FieldSpec('status', 'Status', kind: FieldKind.select, required: true, options: _assetStatuses, initial: 'active', initialFrom: 'asset.status'),
  FieldSpec('custodian_employee_id', 'Custodian', kind: FieldKind.employee, optionsFrom: 'employees', initialFrom: 'asset.custodian_employee_id'),
  FieldSpec('serial_number', 'Serial Number', initialFrom: 'asset.serial_number'),
  FieldSpec('model', 'Model', initialFrom: 'asset.model'),
  FieldSpec('manufacturer', 'Manufacturer', initialFrom: 'asset.manufacturer'),
  FieldSpec('description', 'Description', kind: FieldKind.multiline, initialFrom: 'asset.description'),
  FieldSpec('purchase_date', 'Purchase Date', kind: FieldKind.date, initialFrom: 'asset.purchase_date'),
  FieldSpec('purchase_cost', 'Purchase Cost', kind: FieldKind.money, min: 0, initialFrom: 'asset.purchase_cost'),
  FieldSpec('book_value', 'Current Value (Book value)', kind: FieldKind.money, min: 0, initialFrom: 'asset.book_value', help: 'If left blank, the purchase cost is used.'),
  FieldSpec('vendor', 'Vendor', initialFrom: 'asset.vendor'),
  FieldSpec('invoice_no', 'Invoice Number', initialFrom: 'asset.invoice_no'),
  FieldSpec('warranty_expiry', 'Warranty Expiry', kind: FieldKind.date, initialFrom: 'asset.warranty_expiry'),
  FieldSpec('useful_life_years', 'Useful Life (years)', kind: FieldKind.number, min: 1, max: 100, initialFrom: 'asset.useful_life_years'),
  FieldSpec('depreciation_method', 'Depreciation Method', kind: FieldKind.select, options: _depreciationMethods, initialFrom: 'asset.depreciation_method'),
  FieldSpec('salvage_value', 'Salvage Value', kind: FieldKind.money, min: 0, initialFrom: 'asset.salvage_value'),
  FieldSpec('depreciation_start_date', 'Depreciation Start Date', kind: FieldKind.date, initialFrom: 'asset.depreciation_start_date'),
];

const _assetDisposalFields = [
  FieldSpec('disposal_date', 'Disposal Date', kind: FieldKind.date, initialFrom: 'asset.disposal_date', visibleWhen: _marksDisposed),
  FieldSpec('disposal_amount', 'Disposal Value', kind: FieldKind.money, min: 0, initialFrom: 'asset.disposal_amount', visibleWhen: _marksDisposed),
  FieldSpec('disposal_notes', 'Disposal Remarks', kind: FieldKind.multiline, initialFrom: 'asset.disposal_notes', visibleWhen: _marksDisposed),
];

const _maintenanceFields = [
  FieldSpec('maintenance_type', 'Type', kind: FieldKind.select, required: true, options: _maintenanceTypes, initial: 'corrective', initialFrom: 'maintenance.maintenance_type'),
  FieldSpec('status', 'Status', kind: FieldKind.select, required: true, options: _maintenanceStatuses, initial: 'completed', initialFrom: 'maintenance.status'),
  FieldSpec('maintenance_date', 'Maintenance Date', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'maintenance.maintenance_date'),
  FieldSpec('completed_date', 'Completion Date', kind: FieldKind.date, initialFrom: 'maintenance.completed_date'),
  FieldSpec('next_due_date', 'Next Due Date', kind: FieldKind.date, initialFrom: 'maintenance.next_due_date'),
  FieldSpec('description', 'Work Description', kind: FieldKind.multiline, required: true, initialFrom: 'maintenance.description'),
  FieldSpec('cost', 'Cost', kind: FieldKind.money, min: 0, initialFrom: 'maintenance.cost'),
  FieldSpec('service_provider', 'Service Provider', initialFrom: 'maintenance.service_provider'),
];

const _disposalFields = [
  FieldSpec('asset_disposal_reason_id', 'Disposal Reason', kind: FieldKind.select, required: true, optionsFrom: 'reasons'),
  FieldSpec('disposal_method', 'Disposal Type', kind: FieldKind.select, required: true, options: _disposalMethods),
  FieldSpec('request_date', 'Request Date', kind: FieldKind.date, initial: 'today'),
  FieldSpec('disposal_date', 'Disposal Date', kind: FieldKind.date, required: true, initial: 'today'),
];
const _disposalAmount = FieldSpec('disposal_amount', 'Amount Received', kind: FieldKind.money, min: 0);
const _disposalPhoto = FieldSpec('photo', 'Photo', kind: FieldKind.file, help: 'Images only, maximum 5 MB.');

const _branchTransferFields = [
  FieldSpec('to_branch_id', 'To Branch', kind: FieldKind.select, required: true, optionsFrom: 'branches'),
  FieldSpec('transfer_date', 'Transfer Date', kind: FieldKind.date, required: true, initial: 'today'),
  _notes,
];

const _myAssets = ResourceSpec(
  id: 'my-assets',
  title: 'My Assets',
  path: 'my-assets',
  icon: Icons.devices_outlined,
  listProp: 'assets',
  searchParam: null,
  subtitlePaths: ['asset_tag', 'category.name'],
  statusPath: 'status',
  facts: [
    ValueSpec('assigned_date', 'Received On', format: ValueFormat.date),
    ValueSpec('serial_number', 'Serial Number', format: ValueFormat.text),
    ValueSpec('branch.name', 'Branch'),
  ],
  keywords: 'my assets laptop equipment আমার জিনিসপত্র ল্যাপটপ',
);

const _assets = ResourceSpec(
  id: 'fixed-assets',
  title: 'Asset Register',
  path: 'fixed-assets',
  icon: Icons.inventory_2_outlined,
  permission: _view,
  listProp: 'assets',
  subtitlePaths: ['asset_tag', 'category.name', 'branch.name'],
  statusPath: 'status',
  amountPath: 'book_value',
  facts: [
    ValueSpec('purchase_date', 'Purchase', format: ValueFormat.date),
    ValueSpec('custodian.name_en', 'Held by'),
  ],
  filters: [
    _branchFilter,
    FieldSpec('asset_category_id', 'Category', kind: FieldKind.select, optionsFrom: 'categories'),
    FieldSpec('status', 'Status', kind: FieldKind.select, options: _assetStatuses),
  ],
  detailPath: 'fixed-assets/{id}',
  detailProp: 'asset',
  sections: [
    SectionSpec('Identification', values: [
      ValueSpec('asset_tag', 'Asset Tag', format: ValueFormat.text),
      ValueSpec('category.name', 'Category'),
      ValueSpec('branch.name', 'Branch'),
      ValueSpec('custodian.name_en', 'Custodian'),
      ValueSpec('serial_number', 'Serial Number', format: ValueFormat.text),
      ValueSpec('model', 'Model', format: ValueFormat.text),
      ValueSpec('manufacturer', 'Manufacturer', format: ValueFormat.text),
      ValueSpec('description', 'Description', format: ValueFormat.text),
    ]),
    SectionSpec('Purchase & Value', values: [
      ValueSpec('purchase_date', 'Purchase Date', format: ValueFormat.date),
      ValueSpec('purchase_cost', 'Purchase Cost', format: ValueFormat.money),
      ValueSpec('accumulated_depreciation', 'Total Depreciation', format: ValueFormat.money),
      ValueSpec('book_value', 'Book Value', format: ValueFormat.money),
      ValueSpec('salvage_value', 'Salvage Value', format: ValueFormat.money),
      ValueSpec('depreciation_method', 'Depreciation Method', format: ValueFormat.status),
      ValueSpec('useful_life_years', 'Useful Life (years)', format: ValueFormat.number),
      ValueSpec('last_depreciation_date', 'Last Depreciation', format: ValueFormat.date),
      ValueSpec('vendor', 'Vendor', format: ValueFormat.text),
      ValueSpec('invoice_no', 'Invoice Number', format: ValueFormat.text),
      ValueSpec('warranty_expiry', 'Warranty Expiry', format: ValueFormat.date),
    ]),
    SectionSpec('Disposal', values: [
      ValueSpec('pendingDisposal.disposal_date', 'Pending Request Date', format: ValueFormat.date),
      ValueSpec('pendingDisposal.reason', 'Request Reason', format: ValueFormat.text),
      ValueSpec('pendingDisposal.requested_by.name', 'Requested By'),
      ValueSpec('disposal_date', 'Disposal Date', format: ValueFormat.date),
      ValueSpec('disposal_amount', 'Amount Received', format: ValueFormat.money),
      ValueSpec('disposal_notes', 'Remarks', format: ValueFormat.text),
    ]),
    SectionSpec('Held By History', listPath: 'assignments', itemTitle: 'employee.name_en', itemValues: [
      ValueSpec('assigned_date', 'Assigned', format: ValueFormat.date),
      ValueSpec('released_date', 'Returned', format: ValueFormat.date),
      ValueSpec('notes', 'Remarks', format: ValueFormat.text),
    ]),
    SectionSpec('Transfers', listPath: 'transfers', itemTitle: 'transfer_date', itemValues: [
      ValueSpec('from_branch.name', 'From Branch'),
      ValueSpec('to_branch.name', 'To Branch'),
      ValueSpec('transferred_by.name', 'Done By'),
      ValueSpec('notes', 'Remarks', format: ValueFormat.text),
    ]),
    SectionSpec('Maintenance', listPath: 'maintenances', itemTitle: 'description', itemValues: [
      ValueSpec('maintenance_date', 'Date', format: ValueFormat.date),
      ValueSpec('status', 'Status', format: ValueFormat.status),
      ValueSpec('cost', 'Cost', format: ValueFormat.money),
    ]),
    SectionSpec('Depreciation', listPath: 'depreciation_entries', itemValues: [
      ValueSpec('period_year', 'Year', format: ValueFormat.number),
      ValueSpec('period_month', 'Month', format: ValueFormat.number),
      ValueSpec('depreciation_amount', 'Depreciation', format: ValueFormat.money),
      ValueSpec('book_value_after', 'Value After', format: ValueFormat.money),
    ]),
    SectionSpec('Revaluation', listPath: 'revaluations', itemTitle: 'revaluation_date', itemValues: [
      ValueSpec('previous_book_value', 'Previous Value', format: ValueFormat.money),
      ValueSpec('new_book_value', 'New Value', format: ValueFormat.money),
      ValueSpec('reason', 'Reason', format: ValueFormat.text),
      ValueSpec('recorded_by.name', 'Done By'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'New Asset', path: 'fixed-assets', permission: _create, formPath: 'fixed-assets/create', fields: _assetFields),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'Edit',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'fixed-assets/{id}',
      permission: _edit,
      formPath: 'fixed-assets/{id}/edit',
      fields: [..._assetFields, ..._assetDisposalFields],
    ),
    ActionSpec(
      id: 'assign',
      label: 'Assign to Employee',
      icon: Icons.person_add_alt,
      path: 'asset-assignments',
      permission: _edit,
      when: _free,
      formPath: 'asset-assignments/employees?branch_id={branch_id}',
      fields: [
        _thisAsset,
        FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, required: true, optionsFrom: 'employees', help: 'Lists employees of the branch where the asset is located.'),
        FieldSpec('assigned_date', 'Assign Date', kind: FieldKind.date, required: true, initial: 'today'),
        _notes,
      ],
    ),
    ActionSpec(
      id: 'transfer',
      label: 'Transfer to Another Branch',
      icon: Icons.local_shipping_outlined,
      path: 'fixed-asset/transfer/branch',
      permission: _edit,
      when: _free,
      formPath: 'fixed-asset/transfer/branch/create',
      fields: [_thisAsset, ..._branchTransferFields],
    ),
    ActionSpec(
      id: 'maintenance',
      label: 'Add Maintenance',
      icon: Icons.build_outlined,
      path: 'asset-maintenances',
      permission: _edit,
      when: _free,
      fields: [_thisAsset, ..._maintenanceFields],
    ),
    ActionSpec(
      id: 'revalue',
      label: 'Revaluation',
      icon: Icons.price_change_outlined,
      path: 'fixed-assets/{id}/revaluation',
      permission: _edit,
      when: _notDisposed,
      fields: [
        FieldSpec('revaluation_date', 'Date', kind: FieldKind.date, required: true, initial: 'today'),
        FieldSpec('new_book_value', 'New Value', kind: FieldKind.money, required: true, min: 0, initialFrom: 'book_value'),
        FieldSpec('reason', 'Reason', kind: FieldKind.multiline),
      ],
    ),
    ActionSpec(
      id: 'disposal-request',
      label: 'Request Disposal',
      icon: Icons.recycling_outlined,
      path: 'fixed-asset/disposal/requests',
      permission: _edit,
      when: _free,
      formPath: 'fixed-asset/disposal/requests/create',
      fields: [_thisAsset, ..._disposalFields, _disposalAmount, _notes, _disposalPhoto],
    ),
    ActionSpec(
      id: 'delete',
      label: 'Delete',
      icon: Icons.delete_outline,
      method: 'DELETE',
      path: 'fixed-assets/{id}',
      permission: _delete,
      destructive: true,
      closes: true,
      confirm: 'The asset will be removed from the register. It cannot be deleted if it has transfer history.',
    ),
  ],
  keywords: 'fixed asset register list equipment furniture স্থায়ী সম্পদ তালিকা আসবাব যন্ত্রপাতি',
);

const _tracking = ResourceSpec(
  id: 'asset-tracking',
  title: 'Asset Location',
  path: 'fixed-asset/assets/tracking',
  icon: Icons.location_searching,
  permission: _view,
  listProp: 'assets',
  subtitlePaths: ['manual_asset_code|asset_tag', 'category.name', 'branch.name'],
  statusPath: 'status',
  facts: [
    ValueSpec('asset_custodian.name', 'Custodian'),
    ValueSpec('project.name', 'Project'),
    ValueSpec('floor_no', 'Floor', format: ValueFormat.text),
    ValueSpec('room_no', 'Room', format: ValueFormat.text),
  ],
  sections: [
    SectionSpec('Location', values: [
      ValueSpec('branch.name', 'Branch'),
      ValueSpec('project.name', 'Project'),
      ValueSpec('asset_custodian.name', 'Custodian'),
      ValueSpec('floor_no', 'Floor', format: ValueFormat.text),
      ValueSpec('room_no', 'Room', format: ValueFormat.text),
    ]),
    SectionSpec('Identification', values: [
      ValueSpec('asset_tag', 'Asset Tag', format: ValueFormat.text),
      ValueSpec('manual_asset_code', 'Asset Code', format: ValueFormat.text),
      ValueSpec('category.name', 'Category'),
      ValueSpec('sub_category.name', 'Sub Category'),
      ValueSpec('asset_vendor.name', 'Vendor'),
      ValueSpec('purchase_cost', 'Purchase Cost', format: ValueFormat.money),
      ValueSpec('book_value', 'Book Value', format: ValueFormat.money),
    ]),
  ],
  filters: [
    _branchFilter,
    FieldSpec('project_id', 'Project', kind: FieldKind.select, optionsFrom: 'projects'),
    FieldSpec('asset_category_id', 'Category', kind: FieldKind.select, optionsFrom: 'categories'),
    FieldSpec('asset_sub_category_id', 'Sub Category', kind: FieldKind.select, optionsFrom: 'subCategories'),
    FieldSpec('asset_custodian_id', 'Custodian', kind: FieldKind.select, optionsFrom: 'custodians'),
    FieldSpec('status', 'Status', kind: FieldKind.select, options: _assetStatuses),
  ],
  keywords: 'asset tracking location where অবস্থান খোঁজ',
);

const _assignments = ResourceSpec(
  id: 'asset-assignments',
  title: 'Assigned Assets',
  path: 'asset-assignments',
  icon: Icons.badge_outlined,
  permission: _view,
  listProp: 'assignments',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.asset_tag', 'employee.name_en'],
  facts: [
    ValueSpec('assigned_date', 'Assignment', format: ValueFormat.date),
    ValueSpec('released_date', 'Returned', format: ValueFormat.date),
    ValueSpec('fixed_asset.branch.name', 'Branch'),
    ValueSpec('assigned_by_user.name', 'Assigned By'),
    ValueSpec('notes', 'Remarks', format: ValueFormat.text),
  ],
  filters: [_branchFilter, FieldSpec('active_only', 'Show', kind: FieldKind.select, options: [Option('1', 'Currently assigned only')])],
  actions: [
    ActionSpec(
      id: 'release',
      label: 'Return Asset',
      icon: Icons.assignment_return_outlined,
      path: 'asset-assignments/{id}/release',
      permission: _edit,
      primary: true,
      when: _unreleased,
      fields: [FieldSpec('released_date', 'Return Date', kind: FieldKind.date, required: true, initial: 'today'), _notes],
    ),
  ],
  keywords: 'assign release employee custodian বরাদ্দ ফেরত',
);

const _maintenances = ResourceSpec(
  id: 'asset-maintenances',
  title: 'Maintenance',
  path: 'asset-maintenances',
  icon: Icons.build_outlined,
  permission: _view,
  listProp: 'maintenances',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.asset_tag', 'description'],
  statusPath: 'status',
  amountPath: 'cost',
  facts: [
    ValueSpec('maintenance_type', 'Type', format: ValueFormat.status),
    ValueSpec('maintenance_date', 'Date', format: ValueFormat.date),
    ValueSpec('completed_date', 'Completed', format: ValueFormat.date),
    ValueSpec('next_due_date', 'Next Due', format: ValueFormat.date),
    ValueSpec('service_provider', 'Service Provider', format: ValueFormat.text),
    ValueSpec('fixed_asset.branch.name', 'Branch'),
    ValueSpec('recorded_by_user.name', 'Recorded By'),
  ],
  filters: [_branchFilter, FieldSpec('status', 'Status', kind: FieldKind.select, options: _maintenanceStatuses)],
  create: ActionSpec(
    id: 'create',
    label: 'New Maintenance',
    path: 'asset-maintenances',
    permission: _edit,
    formPath: 'asset-maintenances/create',
    fields: [_assetSelect, ..._maintenanceFields],
  ),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'Edit',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'asset-maintenances/{id}',
      permission: _edit,
      formPath: 'asset-maintenances/{id}/edit',
      fields: [
        FieldSpec('fixed_asset_id', 'Asset', kind: FieldKind.select, required: true, optionsFrom: 'assets', initialFrom: 'maintenance.fixed_asset_id'),
        ..._maintenanceFields,
      ],
    ),
    ActionSpec(
      id: 'delete',
      label: 'Delete',
      icon: Icons.delete_outline,
      method: 'DELETE',
      path: 'asset-maintenances/{id}',
      permission: _delete,
      destructive: true,
      confirm: 'This maintenance record will be permanently deleted.',
    ),
  ],
  keywords: 'maintenance repair service মেরামত সার্ভিস',
);

// ---------------------------------------------------------------- cover records

const _recordAsset = FieldSpec('fixed_asset_id', 'Asset', kind: FieldKind.select, required: true, optionsFrom: 'assets', initialFrom: 'record.fixed_asset_id');
const _recordStart = FieldSpec('start_date', 'Start Date', kind: FieldKind.date, initialFrom: 'record.start_date');
const _recordEnd = FieldSpec('end_date', 'End Date', kind: FieldKind.date, initialFrom: 'record.end_date');
const _recordTerms = FieldSpec('terms', 'Terms', kind: FieldKind.multiline, initialFrom: 'record.terms');
const _recordNotes = FieldSpec('notes', 'Remarks', kind: FieldKind.multiline, initialFrom: 'record.notes');

const _insuranceFields = [
  _recordAsset,
  FieldSpec('provider', 'Insurance Company', required: true, initialFrom: 'record.provider'),
  FieldSpec('policy_no', 'Policy Number', initialFrom: 'record.policy_no'),
  _recordStart,
  _recordEnd,
  FieldSpec('premium_amount', 'Premium', kind: FieldKind.money, min: 0, initialFrom: 'record.premium_amount'),
  FieldSpec('coverage_amount', 'Insured Amount', kind: FieldKind.money, min: 0, initialFrom: 'record.coverage_amount'),
  _recordNotes,
];
const _warrantyFields = [
  _recordAsset,
  FieldSpec('provider', 'Warranty Provider', required: true, initialFrom: 'record.provider'),
  FieldSpec('warranty_no', 'Warranty Number', initialFrom: 'record.warranty_no'),
  _recordStart,
  _recordEnd,
  _recordTerms,
  _recordNotes,
];
const _guaranteeFields = [
  _recordAsset,
  FieldSpec('guarantor', 'Guarantee Provider', required: true, initialFrom: 'record.guarantor'),
  FieldSpec('guarantee_no', 'Guarantee Number', initialFrom: 'record.guarantee_no'),
  _recordStart,
  _recordEnd,
  _recordTerms,
  _recordNotes,
];

const _insurance = ResourceSpec(
  id: 'asset-insurance',
  title: 'Insurance',
  path: 'fixed-asset/assets/insurance',
  icon: Icons.health_and_safety_outlined,
  permission: _view,
  listProp: 'records',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.asset_tag', 'provider'],
  amountPath: 'coverage_amount',
  facts: [
    ValueSpec('policy_no', 'Policy Number', format: ValueFormat.text),
    ValueSpec('start_date', 'Start', format: ValueFormat.date),
    ValueSpec('end_date', 'Completed', format: ValueFormat.date),
    ValueSpec('premium_amount', 'Premium', format: ValueFormat.money),
    ValueSpec('fixed_asset.branch.name', 'Branch'),
    ValueSpec('notes', 'Remarks', format: ValueFormat.text),
  ],
  filters: [_branchFilter],
  create: ActionSpec(id: 'create', label: 'New Insurance', path: 'fixed-asset/assets/insurance', permission: _create, formPath: 'fixed-asset/assets/insurance/create', fields: _insuranceFields),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit', icon: Icons.edit_outlined, method: 'PUT', path: 'fixed-asset/assets/insurance/{id}', permission: _edit, formPath: 'fixed-asset/assets/insurance/{id}/edit', fields: _insuranceFields),
    ActionSpec(id: 'delete', label: 'Delete', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/assets/insurance/{id}', permission: _delete, destructive: true, confirm: 'This insurance record will be permanently deleted.'),
  ],
  keywords: 'insurance policy premium বীমা পলিসি',
);

const _warranties = ResourceSpec(
  id: 'asset-warranties',
  title: 'Warranty',
  path: 'fixed-asset/assets/warranties',
  icon: Icons.verified_user_outlined,
  permission: _view,
  listProp: 'records',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.asset_tag', 'provider'],
  facts: [
    ValueSpec('warranty_no', 'Warranty Number', format: ValueFormat.text),
    ValueSpec('start_date', 'Start', format: ValueFormat.date),
    ValueSpec('end_date', 'Completed', format: ValueFormat.date),
    ValueSpec('fixed_asset.branch.name', 'Branch'),
    ValueSpec('terms', 'Terms', format: ValueFormat.text),
    ValueSpec('notes', 'Remarks', format: ValueFormat.text),
  ],
  filters: [_branchFilter],
  create: ActionSpec(id: 'create', label: 'New Warranty', path: 'fixed-asset/assets/warranties', permission: _create, formPath: 'fixed-asset/assets/warranties/create', fields: _warrantyFields),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit', icon: Icons.edit_outlined, method: 'PUT', path: 'fixed-asset/assets/warranties/{id}', permission: _edit, formPath: 'fixed-asset/assets/warranties/{id}/edit', fields: _warrantyFields),
    ActionSpec(id: 'delete', label: 'Delete', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/assets/warranties/{id}', permission: _delete, destructive: true, confirm: 'This warranty record will be permanently deleted.'),
  ],
  keywords: 'warranty ওয়ারেন্টি মেয়াদ',
);

const _guarantees = ResourceSpec(
  id: 'asset-guarantees',
  title: 'Guarantee',
  path: 'fixed-asset/assets/guarantees',
  icon: Icons.workspace_premium_outlined,
  permission: _view,
  listProp: 'records',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.asset_tag', 'guarantor'],
  facts: [
    ValueSpec('guarantee_no', 'Guarantee Number', format: ValueFormat.text),
    ValueSpec('start_date', 'Start', format: ValueFormat.date),
    ValueSpec('end_date', 'Completed', format: ValueFormat.date),
    ValueSpec('fixed_asset.branch.name', 'Branch'),
    ValueSpec('terms', 'Terms', format: ValueFormat.text),
    ValueSpec('notes', 'Remarks', format: ValueFormat.text),
  ],
  filters: [_branchFilter],
  create: ActionSpec(id: 'create', label: 'New Guarantee', path: 'fixed-asset/assets/guarantees', permission: _create, formPath: 'fixed-asset/assets/guarantees/create', fields: _guaranteeFields),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit', icon: Icons.edit_outlined, method: 'PUT', path: 'fixed-asset/assets/guarantees/{id}', permission: _edit, formPath: 'fixed-asset/assets/guarantees/{id}/edit', fields: _guaranteeFields),
    ActionSpec(id: 'delete', label: 'Delete', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/assets/guarantees/{id}', permission: _delete, destructive: true, confirm: 'This guarantee record will be permanently deleted.'),
  ],
  keywords: 'guarantee guaranty গ্যারান্টি মেয়াদ',
);

const _notInUse = ResourceSpec(
  id: 'asset-not-in-use',
  title: 'Assets Not in Use',
  path: 'fixed-asset/assets/not-in-use',
  icon: Icons.pause_circle_outline,
  permission: _view,
  listProp: 'assets',
  subtitlePaths: ['asset_tag', 'category.name', 'branch.name'],
  statusPath: 'status',
  facts: [
    ValueSpec('status_logs.0.changed_at', 'Since', format: ValueFormat.date),
    ValueSpec('status_logs.0.reason', 'Reason', format: ValueFormat.text),
    ValueSpec('asset_custodian.name', 'Custodian'),
  ],
  filters: [_branchFilter],
  create: ActionSpec(
    id: 'mark',
    label: 'Mark Not in Use',
    icon: Icons.pause_circle_outline,
    path: 'fixed-asset/assets/not-in-use',
    permission: _edit,
    fields: [
      FieldSpec('fixed_asset_id', 'Asset', kind: FieldKind.select, required: true, optionsFrom: 'assetsForMark'),
      FieldSpec('changed_at', 'Date', kind: FieldKind.date, required: true, initial: 'today'),
      _reasonText,
      _notes,
    ],
  ),
  actions: [
    ActionSpec(
      id: 'restore',
      label: 'Put Back in Use',
      icon: Icons.restart_alt,
      path: 'fixed-asset/assets/not-in-use/{id}/restore',
      permission: _edit,
      primary: true,
      fields: [FieldSpec('changed_at', 'Date', kind: FieldKind.date, required: true, initial: 'today'), _reasonText, _notes],
    ),
  ],
  keywords: 'not in use idle restore অলস সম্পদ',
);

const _notInUseHistory = ResourceSpec(
  id: 'asset-not-in-use-history',
  title: 'Not-in-Use History',
  path: 'fixed-asset/assets/not-in-use/history',
  icon: Icons.history,
  permission: _view,
  listProp: 'logs',
  searchParam: null,
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.asset_tag', 'fixed_asset.branch.name'],
  statusPath: 'to_status',
  facts: [
    ValueSpec('changed_at', 'Date', format: ValueFormat.date),
    ValueSpec('from_status', 'Previous Status', format: ValueFormat.status),
    ValueSpec('reason', 'Reason', format: ValueFormat.text),
    ValueSpec('notes', 'Remarks', format: ValueFormat.text),
    ValueSpec('changed_by_user.name', 'Done By'),
  ],
  filters: [_branchFilter],
  keywords: 'status history log ইতিহাস',
);

// ---------------------------------------------------------------- purchases

const _purchaseFields = [
  FieldSpec('branch_id', 'Branch', kind: FieldKind.select, required: true, optionsFrom: 'branches', initialFrom: 'purchase.branch_id|scopedBranchId'),
  FieldSpec('purchase_date', 'Purchase Date', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'purchase.purchase_date'),
  FieldSpec('purchase_type', 'Purchase Type', kind: FieldKind.select, required: true, options: _purchaseTypes, initial: 'new', initialFrom: 'purchase.purchase_type'),
  FieldSpec('vendor_id', 'Vendor', kind: FieldKind.select, optionsFrom: 'vendors', initialFrom: 'purchase.vendor_id'),
  FieldSpec('project_id', 'Project', kind: FieldKind.select, optionsFrom: 'projects', initialFrom: 'purchase.project_id'),
  FieldSpec('voucher_no', 'Voucher Number', initialFrom: 'purchase.voucher_no'),
  FieldSpec('ledger_no', 'Ledger Number', initialFrom: 'purchase.ledger_no'),
  FieldSpec('account_head', 'Account Head', initialFrom: 'purchase.account_head'),
  FieldSpec('description', 'Description', kind: FieldKind.multiline, initialFrom: 'purchase.description'),
  FieldSpec('items', 'Purchased Assets', kind: FieldKind.rows, required: true, initialFrom: 'purchase.items', columns: [
    FieldSpec('id', '', kind: FieldKind.hidden, initialFrom: 'id'),
    FieldSpec('asset_category_id', 'Category', kind: FieldKind.select, required: true, optionsFrom: 'categories', initialFrom: 'asset_category_id'),
    FieldSpec('asset_sub_category_id', 'Sub Category', kind: FieldKind.select, optionsFrom: 'subCategories', dependsOn: 'asset_category_id', optionParent: 'asset_category_id', initialFrom: 'asset_sub_category_id'),
    FieldSpec('quantity', 'Quantity', kind: FieldKind.number, required: true, min: 1, max: 100, initial: 1, initialFrom: 'quantity'),
    FieldSpec('unit_purchase_amount', 'Unit Price', kind: FieldKind.money, required: true, min: 0, initialFrom: 'unit_purchase_amount'),
    FieldSpec('model_no', 'Model Number', initialFrom: 'model_no'),
    FieldSpec('asset_custodian_id', 'Custodian', kind: FieldKind.select, optionsFrom: 'custodians', initialFrom: 'asset_custodian_id'),
    FieldSpec('floor_no', 'Floor', initialFrom: 'floor_no'),
    FieldSpec('room_no', 'Room', initialFrom: 'room_no'),
    FieldSpec('is_insurance', 'Has Insurance', kind: FieldKind.toggle, initialFrom: 'is_insurance'),
    FieldSpec('is_warranty', 'Has Warranty', kind: FieldKind.toggle, initialFrom: 'is_warranty'),
    FieldSpec('is_guarantee', 'Has Guarantee', kind: FieldKind.toggle, initialFrom: 'is_guarantee'),
    FieldSpec('photo', 'Photo', kind: FieldKind.file, help: 'Images only, maximum 5 MB.'),
  ]),
];

const _purchases = ResourceSpec(
  id: 'asset-purchases',
  title: 'Asset Purchases',
  path: 'fixed-asset/purchases',
  icon: Icons.shopping_cart_outlined,
  permission: _view,
  listProp: 'purchases',
  titlePath: 'purchase_no',
  subtitlePaths: ['branch.name', 'vendor.name'],
  statusPath: 'purchase_type',
  amountPath: 'total_amount',
  facts: [
    ValueSpec('purchase_date', 'Date', format: ValueFormat.date),
    ValueSpec('items_count', 'Items', format: ValueFormat.number),
    ValueSpec('voucher_no', 'Voucher', format: ValueFormat.text),
  ],
  filters: [
    _branchFilter,
    FieldSpec('vendor_id', 'Vendor', kind: FieldKind.select, optionsFrom: 'vendors'),
    FieldSpec('purchase_type', 'Purchase Type', kind: FieldKind.select, options: _purchaseTypes),
  ],
  detailPath: 'fixed-asset/purchases/{id}',
  detailProp: 'purchase',
  sections: [
    SectionSpec('Purchase Details', values: [
      ValueSpec('purchase_date', 'Date', format: ValueFormat.date),
      ValueSpec('branch.name', 'Branch'),
      ValueSpec('vendor.name', 'Vendor'),
      ValueSpec('project.name', 'Project'),
      ValueSpec('voucher_no', 'Voucher Number', format: ValueFormat.text),
      ValueSpec('ledger_no', 'Ledger Number', format: ValueFormat.text),
      ValueSpec('account_head', 'Account Head', format: ValueFormat.text),
      ValueSpec('description', 'Description', format: ValueFormat.text),
      ValueSpec('creator.name', 'Recorded By'),
    ]),
    SectionSpec('Purchased Assets', listPath: 'items', itemTitle: 'category.name', itemValues: [
      ValueSpec('sub_category.name', 'Sub Category'),
      ValueSpec('model_no', 'Model', format: ValueFormat.text),
      ValueSpec('quantity', 'Quantity', format: ValueFormat.number),
      ValueSpec('unit_purchase_amount', 'Unit Price', format: ValueFormat.money),
      ValueSpec('total_amount', 'Total', format: ValueFormat.money),
      ValueSpec('depreciation_rate', 'Depreciation Rate', format: ValueFormat.percent),
      ValueSpec('custodian.name', 'Custodian'),
      ValueSpec('floor_no', 'Floor', format: ValueFormat.text),
      ValueSpec('room_no', 'Room', format: ValueFormat.text),
      ValueSpec('assets', 'Created Assets'),
    ]),
  ],
  create: ActionSpec(
    id: 'create',
    label: 'New Purchase',
    path: 'fixed-asset/purchases',
    permission: _create,
    formPath: 'fixed-asset/purchases/create',
    confirm: 'Assets will be created in the register for every item when you submit.',
    fields: _purchaseFields,
  ),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit', icon: Icons.edit_outlined, method: 'PUT', path: 'fixed-asset/purchases/{id}', permission: _edit, formPath: 'fixed-asset/purchases/{id}/edit', fields: _purchaseFields),
    ActionSpec(
      id: 'delete',
      label: 'Delete',
      icon: Icons.delete_outline,
      method: 'DELETE',
      path: 'fixed-asset/purchases/{id}',
      permission: _delete,
      destructive: true,
      closes: true,
      confirm: 'This purchase and all assets created from it will be deleted. This cannot be undone.',
    ),
  ],
  keywords: 'purchase buy vendor voucher কেনা ক্রয় ভাউচার',
);

// ---------------------------------------------------------------- stock

const _stockFilters = [
  FieldSpec('asset_category_id', 'Category', kind: FieldKind.select, optionsFrom: 'categories'),
  FieldSpec('asset_sub_category_id', 'Sub Category', kind: FieldKind.select, optionsFrom: 'subCategories'),
  FieldSpec('project_id', 'Project', kind: FieldKind.select, optionsFrom: 'projects'),
  FieldSpec('financial_year_id', 'Purchase Financial Year', kind: FieldKind.select, optionsFrom: 'financialYears'),
  FieldSpec('status', 'Status', kind: FieldKind.select, options: _assetStatuses),
  FieldSpec('include_disposed', 'Include disposed assets', kind: FieldKind.toggle),
];
const _stockFacts = [
  ValueSpec('asset_count', 'Count', format: ValueFormat.number),
  ValueSpec('purchase_total', 'Purchase Cost', format: ValueFormat.money),
];
const _stockSummary = [
  ValueSpec('totals.asset_count', 'Total Assets', format: ValueFormat.number),
  ValueSpec('totals.purchase_total', 'Total Purchase Cost', format: ValueFormat.money),
  ValueSpec('totals.book_total', 'Book Value', format: ValueFormat.money),
];

const _stockByCategory = ResourceSpec(
  id: 'asset-stock-category',
  title: 'Stock by Category',
  path: 'fixed-asset/stock/category-wise',
  icon: Icons.category_outlined,
  permission: _view,
  listProp: 'rows',
  searchParam: null,
  titlePath: 'category_name',
  subtitlePaths: ['sub_category_name', 'category_code'],
  amountPath: 'book_total',
  facts: _stockFacts,
  summary: _stockSummary,
  filters: [_branchFilter, ..._stockFilters],
  keywords: 'stock category summary মজুদ শ্রেণি',
);

const _stockByBranch = ResourceSpec(
  id: 'asset-stock-branch',
  title: 'Stock by Branch',
  path: 'fixed-asset/stock/branch-wise',
  icon: Icons.store_outlined,
  permission: _view,
  listProp: 'rows',
  searchParam: null,
  titlePath: 'branch_name',
  subtitlePaths: ['branch_code'],
  amountPath: 'book_total',
  facts: _stockFacts,
  summary: _stockSummary,
  filters: _stockFilters,
  keywords: 'stock branch summary মজুদ শাখা',
);

// ---------------------------------------------------------------- depreciation

const _periodFilters = [
  FieldSpec('financial_year_id', 'Financial Year', kind: FieldKind.select, optionsFrom: 'financialYears'),
  FieldSpec('year', 'Year', kind: FieldKind.number, min: 2000, max: 2100),
  FieldSpec('month', 'Month', kind: FieldKind.select, options: _months),
  _branchFilter,
];

/// The period shown on the list is the period the button acts on, as on the website.
const _periodFields = [
  FieldSpec('financial_year_id', 'Financial Year', kind: FieldKind.select, optionsFrom: 'financialYears', initialFrom: 'filters.financial_year_id'),
  FieldSpec('year', 'Year', kind: FieldKind.number, required: true, min: 2000, max: 2100, initialFrom: 'period.year'),
  FieldSpec('month', 'Month', kind: FieldKind.select, required: true, options: _months, initialFrom: 'period.month'),
];
const _periodBranch = FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches', initialFrom: 'filters.branch_id|scopedBranchId', help: 'Leave blank for all branches.');

const _periodSummary = [
  ValueSpec('financialYear.label', 'Financial Year', format: ValueFormat.number),
  ValueSpec('period.year', 'Year', format: ValueFormat.number),
  ValueSpec('period.month', 'Month', format: ValueFormat.number),
];
const _entryFacts = [
  ValueSpec('period_year', 'Year', format: ValueFormat.number),
  ValueSpec('period_month', 'Month', format: ValueFormat.number),
  ValueSpec('book_value_after', 'Value After', format: ValueFormat.money),
  ValueSpec('entry_type', 'Type', format: ValueFormat.status),
  ValueSpec('fixed_asset.branch.name', 'Branch'),
  ValueSpec('posted_by_user.name', 'Posted By'),
  ValueSpec('notes', 'Remarks', format: ValueFormat.text),
];

const _depreciationPosting = ResourceSpec(
  id: 'asset-depreciation-posting',
  title: 'Monthly Depreciation Posting',
  path: 'fixed-asset/depreciation/posting',
  icon: Icons.trending_down,
  permission: _view,
  listProp: 'entries',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.manual_asset_code|fixed_asset.asset_tag'],
  amountPath: 'depreciation_amount',
  facts: _entryFacts,
  summary: [
    ..._periodSummary,
    ValueSpec('summary.posted', 'Posted', format: ValueFormat.number),
    ValueSpec('summary.pending', 'Pending', format: ValueFormat.number),
    ValueSpec('summary.total_amount', 'Pending Depreciation', format: ValueFormat.money),
  ],
  filters: _periodFilters,
  pageActions: [
    ActionSpec(
      id: 'post',
      label: 'Post Depreciation',
      icon: Icons.playlist_add_check,
      path: 'fixed-asset/depreciation/posting',
      permission: _edit,
      primary: true,
      when: _canPost,
      confirm: 'Depreciation for the selected month will be calculated and asset book values will be reduced.',
      fields: [..._periodFields, _periodBranch],
    ),
  ],
  keywords: 'depreciation posting run monthly অবচয় মাসিক',
);

const _depreciationCalculation = ResourceSpec(
  id: 'asset-depreciation-calculation',
  title: 'Depreciation Calculation',
  path: 'fixed-asset/depreciation/calculation',
  icon: Icons.calculate_outlined,
  permission: _view,
  listProp: 'rows',
  searchParam: null,
  subtitlePaths: ['manual_asset_code|asset_tag', 'branch_name'],
  amountPath: 'amount',
  facts: [
    ValueSpec('will_post', 'To Be Posted', format: ValueFormat.yesNo),
    ValueSpec('skip_reason', 'Skip Reason', format: ValueFormat.text),
    ValueSpec('depreciation_method', 'Method', format: ValueFormat.status),
    ValueSpec('depreciation_rate', 'Rate', format: ValueFormat.percent),
  ],
  summary: [
    ..._periodSummary,
    ValueSpec('summary.eligible', 'Included', format: ValueFormat.number),
    ValueSpec('summary.will_post', 'To Be Posted', format: ValueFormat.number),
    ValueSpec('summary.skipped', 'Skipped', format: ValueFormat.number),
    ValueSpec('summary.total_amount', 'Total Depreciation', format: ValueFormat.money),
  ],
  filters: _periodFilters,
  keywords: 'depreciation calculation preview অবচয় হিসাব',
);

const _depreciationRollback = ResourceSpec(
  id: 'asset-depreciation-rollback',
  title: 'Depreciation Rollback',
  path: 'fixed-asset/depreciation/rollback',
  icon: Icons.undo,
  permission: _edit,
  listProp: 'entries',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.manual_asset_code|fixed_asset.asset_tag'],
  amountPath: 'depreciation_amount',
  facts: _entryFacts,
  summary: [..._periodSummary, ValueSpec('entryCount', 'Entries', format: ValueFormat.number)],
  filters: _periodFilters,
  pageActions: [
    ActionSpec(
      id: 'rollback',
      label: 'Roll Back',
      icon: Icons.undo,
      path: 'fixed-asset/depreciation/rollback',
      permission: _edit,
      destructive: true,
      when: _canRollback,
      confirm: 'Automatic depreciation entries for this month will be deleted and asset book values recalculated.',
      fields: [..._periodFields, _periodBranch],
    ),
  ],
  keywords: 'depreciation rollback reverse অবচয় ফেরত',
);

const _depreciationManual = ResourceSpec(
  id: 'asset-depreciation-manual',
  title: 'Manual Depreciation',
  path: 'fixed-asset/depreciation/manual',
  icon: Icons.edit_note,
  permission: _edit,
  listProp: 'entries',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.manual_asset_code|fixed_asset.asset_tag'],
  amountPath: 'depreciation_amount',
  facts: _entryFacts,
  filters: [FieldSpec('financial_year_id', 'Financial Year', kind: FieldKind.select, optionsFrom: 'financialYears'), _branchFilter],
  create: ActionSpec(
    id: 'create',
    label: 'Add Depreciation',
    path: 'fixed-asset/depreciation/manual',
    permission: _edit,
    confirm: 'The asset book value will be reduced when you post.',
    fields: [
      _assetSelect,
      ..._periodFields,
      FieldSpec('depreciation_amount', 'Depreciation Amount', kind: FieldKind.money, required: true, min: 0.01),
      _notes,
    ],
  ),
  keywords: 'manual depreciation entry অবচয় এন্ট্রি',
);

const _depreciationSchedule = ResourceSpec(
  id: 'asset-depreciation-schedule',
  title: 'Asset Depreciation Schedule',
  path: 'fixed-assets',
  icon: Icons.event_note_outlined,
  permission: _view,
  listProp: 'assets',
  subtitlePaths: ['asset_tag', 'category.name', 'branch.name'],
  amountPath: 'book_value',
  filters: [_branchFilter, FieldSpec('asset_category_id', 'Category', kind: FieldKind.select, optionsFrom: 'categories')],
  detailPath: 'fixed-asset/depreciation/schedule/{id}',
  detailProp: 'asset',
  sections: [
    SectionSpec('Summary', values: [
      ValueSpec('purchase_cost', 'Purchase Cost', format: ValueFormat.money),
      ValueSpec('accumulated_depreciation', 'Total Depreciation', format: ValueFormat.money),
      ValueSpec('salvage_value', 'Salvage Value', format: ValueFormat.money),
      ValueSpec('monthly_amount', 'Monthly Depreciation', format: ValueFormat.money),
      ValueSpec('useful_life_years', 'Useful Life (years)', format: ValueFormat.number),
      ValueSpec('depreciation_method', 'Method', format: ValueFormat.status),
      ValueSpec('depreciation_rate', 'Rate', format: ValueFormat.percent),
    ]),
    SectionSpec('Posted Depreciation', listPath: 'posted', itemValues: [
      ValueSpec('period_year', 'Year', format: ValueFormat.number),
      ValueSpec('period_month', 'Month', format: ValueFormat.number),
      ValueSpec('depreciation_amount', 'Depreciation', format: ValueFormat.money),
      ValueSpec('book_value_after', 'Value After', format: ValueFormat.money),
      ValueSpec('entry_type', 'Type', format: ValueFormat.status),
    ]),
    SectionSpec('Monthly Breakdown', listPath: 'projected', itemValues: [
      ValueSpec('year', 'Year', format: ValueFormat.number),
      ValueSpec('month', 'Month', format: ValueFormat.number),
      ValueSpec('amount', 'Depreciation', format: ValueFormat.money),
      ValueSpec('book_value', 'Value After', format: ValueFormat.money),
    ]),
  ],
  keywords: 'depreciation schedule projection অবচয় সূচি',
);

// ---------------------------------------------------------------- transfers

const _transferFacts = [
  ValueSpec('transfer_date', 'Date', format: ValueFormat.date),
  ValueSpec('from_branch.name|from_project.name|from_custodian.name', 'Before'),
  ValueSpec('to_branch.name|to_project.name|to_custodian.name', 'Current'),
  ValueSpec('reason', 'Reason', format: ValueFormat.text),
  ValueSpec('notes', 'Remarks', format: ValueFormat.text),
  ValueSpec('transferred_by_user.name', 'Done By'),
];
const _custodianMoveFields = [
  FieldSpec('release_only', 'Only release the custodian', kind: FieldKind.toggle, help: 'If turned on, the asset will have no custodian.'),
  FieldSpec('to_custodian_id', 'New Custodian', kind: FieldKind.select, required: true, optionsFrom: 'custodians', visibleWhen: _choosesCustodian),
];

const _branchTransfers = ResourceSpec(
  id: 'asset-branch-transfers',
  title: 'Branch Transfers',
  path: 'fixed-asset/transfer/branch',
  icon: Icons.local_shipping_outlined,
  permission: _view,
  listProp: 'transfers',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.manual_asset_code|fixed_asset.asset_tag'],
  facts: _transferFacts,
  filters: [_branchFilter],
  create: ActionSpec(
    id: 'create',
    label: 'Branch Transfer',
    path: 'fixed-asset/transfer/branch',
    permission: _edit,
    formPath: 'fixed-asset/transfer/branch/create',
    fields: [_assetSelect, ..._branchTransferFields],
  ),
  keywords: 'branch transfer move স্থানান্তর শাখা বদল',
);

const _transferHistory = ResourceSpec(
  id: 'asset-transfer-history',
  title: 'Transfer History',
  path: 'fixed-asset/transfer/history',
  icon: Icons.history,
  permission: _view,
  listProp: 'transfers',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.manual_asset_code|fixed_asset.asset_tag'],
  statusPath: 'transfer_type',
  facts: _transferFacts,
  filters: [_branchFilter, FieldSpec('transfer_type', 'Type', kind: FieldKind.select, options: _transferTypes)],
  pageActions: [
    ActionSpec(
      id: 'project-transfer',
      label: 'Change Project',
      icon: Icons.account_tree_outlined,
      path: 'fixed-asset/transfer/project',
      permission: _edit,
      formPath: 'fixed-asset/transfer/project/create',
      fields: [
        _assetSelect,
        FieldSpec('to_project_id', 'New Project', kind: FieldKind.select, optionsFrom: 'projects', help: 'If left blank, the asset will not belong to any project.'),
        FieldSpec('transfer_date', 'Date', kind: FieldKind.date, required: true, initial: 'today'),
        _reasonText,
        _notes,
      ],
    ),
    ActionSpec(
      id: 'custodian-transfer',
      label: 'Change Custodian',
      icon: Icons.switch_account_outlined,
      path: 'fixed-asset/transfer/custodian',
      permission: _edit,
      formPath: 'fixed-asset/transfer/custodian/create',
      fields: [_assetSelect, ..._custodianMoveFields, FieldSpec('transfer_date', 'Date', kind: FieldKind.date, required: true, initial: 'today'), _reasonText, _notes],
    ),
  ],
  keywords: 'transfer history project custodian স্থানান্তর প্রকল্প',
);

// ---------------------------------------------------------------- disposal

const _disposalFacts = [
  ValueSpec('disposal_method', 'Type', format: ValueFormat.status),
  ValueSpec('disposal_date', 'Disposal Date', format: ValueFormat.date),
  ValueSpec('disposal_amount', 'Amount Received', format: ValueFormat.money),
];
const _disposalSections = [
  SectionSpec('Disposal Details', values: [
    ..._disposalFacts,
    ValueSpec('request_date', 'Request Date', format: ValueFormat.date),
    ValueSpec('disposal_reason.name', 'Reason'),
    ValueSpec('notes', 'Remarks', format: ValueFormat.text),
    ValueSpec('batch_reference', 'Batch', format: ValueFormat.text),
    ValueSpec('fixed_asset.branch.name', 'Branch'),
    ValueSpec('fixed_asset.book_value', 'Book Value', format: ValueFormat.money),
    ValueSpec('requested_by_user.name', 'Requested By'),
    ValueSpec('reviewed_by_user.name', 'Decided By'),
    ValueSpec('review_notes', 'Decision Remarks', format: ValueFormat.text),
  ]),
];
const _disposalStatusFilter = FieldSpec('status', 'Status', kind: FieldKind.select, options: [Option('pending', 'Pending'), Option('approved', 'Approved'), Option('rejected', 'Rejected')]);

const _disposalRequests = ResourceSpec(
  id: 'asset-disposal-requests',
  title: 'Disposal Requests',
  path: 'fixed-asset/disposal/requests',
  icon: Icons.recycling_outlined,
  permission: _view,
  listProp: 'disposals',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.manual_asset_code|fixed_asset.asset_tag', 'disposal_reason.name'],
  statusPath: 'status',
  facts: _disposalFacts,
  sections: _disposalSections,
  summary: [ValueSpec('pendingCount', 'Pending', format: ValueFormat.number)],
  filters: [_branchFilter, _disposalStatusFilter],
  create: ActionSpec(
    id: 'create',
    label: 'New Request',
    path: 'fixed-asset/disposal/requests',
    permission: _edit,
    formPath: 'fixed-asset/disposal/requests/create',
    fields: [_assetSelect, ..._disposalFields, _disposalAmount, _notes, _disposalPhoto],
  ),
  actions: [
    ActionSpec(
      id: 'approve',
      label: 'Approve',
      icon: Icons.check_circle_outline,
      path: 'fixed-asset/disposal/requests/{id}/approve',
      permission: _delete,
      primary: true,
      when: _pending,
      confirm: 'On approval the asset will be marked as disposed and its value set to zero. This cannot be undone.',
    ),
    ActionSpec(
      id: 'reject',
      label: 'Reject',
      icon: Icons.cancel_outlined,
      path: 'fixed-asset/disposal/requests/{id}/reject',
      permission: _delete,
      primary: true,
      destructive: true,
      when: _pending,
      confirm: 'The request will be rejected. The asset stays as it is.',
      fields: [FieldSpec('review_notes', 'Rejection Reason', kind: FieldKind.multiline)],
    ),
  ],
  pageActions: [
    ActionSpec(
      id: 'dispose',
      label: 'Direct Disposal',
      icon: Icons.delete_sweep_outlined,
      path: 'fixed-asset/disposal/dispose',
      permission: _delete,
      destructive: true,
      formPath: 'fixed-asset/disposal/dispose/create',
      confirm: 'The asset will be disposed now without approval. This cannot be undone.',
      fields: [_assetSelect, ..._disposalFields, _disposalAmount, _notes, _disposalPhoto],
    ),
    ActionSpec(
      id: 'batch-dispose',
      label: 'Bulk Disposal',
      icon: Icons.layers_clear_outlined,
      path: 'fixed-asset/disposal/batch',
      permission: _delete,
      destructive: true,
      formPath: 'fixed-asset/disposal/batch/create',
      confirm: 'All selected assets will be disposed now. This cannot be undone.',
      fields: [
        FieldSpec('fixed_asset_ids', 'Assets', kind: FieldKind.multiSelect, required: true, optionsFrom: 'assets'),
        ..._disposalFields,
        _notes,
      ],
    ),
  ],
  keywords: 'disposal request approve reject dispose batch নিষ্পত্তি বাতিল মাল বিক্রি',
);

const _disposalRegister = ResourceSpec(
  id: 'asset-disposal-register',
  title: 'Disposal Register',
  path: 'fixed-asset/disposals',
  icon: Icons.fact_check_outlined,
  permission: _view,
  listProp: 'disposals',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.manual_asset_code|fixed_asset.asset_tag', 'disposal_reason.name'],
  statusPath: 'status',
  facts: _disposalFacts,
  sections: _disposalSections,
  filters: [_branchFilter, _disposalStatusFilter],
  keywords: 'disposal register history নিষ্পত্তি তালিকা',
);

const _disposalReasonFields = [
  FieldSpec('sl', 'Serial', kind: FieldKind.number, required: true, min: 1, initialFrom: 'reason.sl|nextSl'),
  FieldSpec('name', 'Reason', required: true, initialFrom: 'reason.name'),
  _reasonSort,
  _reasonActive,
];
const _reasonSort = FieldSpec('sort_order', 'Sort Order', kind: FieldKind.number, min: 0, initial: 0, initialFrom: 'reason.sort_order');
const _reasonActive = FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initial: true, initialFrom: 'reason.is_active');

const _disposalReasons = ResourceSpec(
  id: 'asset-disposal-reasons',
  title: 'Disposal Reasons',
  path: 'fixed-asset/disposal/reasons',
  icon: Icons.label_outline,
  permission: _view,
  listProp: 'reasons',
  subtitlePaths: ['code'],
  statusPath: 'is_active',
  facts: [ValueSpec('sl', 'Serial', format: ValueFormat.number), ValueSpec('disposals_count', 'Used', format: ValueFormat.number)],
  create: ActionSpec(id: 'create', label: 'New Reason', path: 'fixed-asset/disposal/reasons', permission: _create, formPath: 'fixed-asset/disposal/reasons/create', fields: [_newCode, ..._disposalReasonFields]),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'Edit',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'fixed-asset/disposal/reasons/{id}',
      permission: _edit,
      formPath: 'fixed-asset/disposal/reasons/{id}/edit',
      fields: [FieldSpec('code', 'Code', required: true, initialFrom: 'reason.code'), ..._disposalReasonFields],
    ),
    ActionSpec(id: 'delete', label: 'Delete', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/disposal/reasons/{id}', permission: _delete, destructive: true, when: _unusedReason, confirm: 'The reason will be removed from the list.'),
  ],
  keywords: 'disposal reason কারণ',
);

// ---------------------------------------------------------------- custodians

const _newCode = FieldSpec('code', 'Code', help: 'If left blank, the code is created from the name.');

const _custodianDepartmentFields = [
  FieldSpec('name', 'Category Name', required: true, initialFrom: 'department.name'),
  FieldSpec('sl', 'Serial', kind: FieldKind.number, min: 1, initialFrom: 'department.sl|nextSl'),
  FieldSpec('sort_order', 'Sort Order', kind: FieldKind.number, min: 0, initial: 0, initialFrom: 'department.sort_order'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initial: true, initialFrom: 'department.is_active'),
];
const _custodianDesignationFields = [
  FieldSpec('name', 'Designation Name', required: true, initialFrom: 'designation.name'),
  FieldSpec('sl', 'Serial', kind: FieldKind.number, min: 1, initialFrom: 'designation.sl|nextSl'),
  FieldSpec('sort_order', 'Sort Order', kind: FieldKind.number, min: 0, initial: 0, initialFrom: 'designation.sort_order'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initial: true, initialFrom: 'designation.is_active'),
];
const _custodianBranch = FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches', initialFrom: 'custodian.branch_id|scopedBranchId');
const _custodianContact = [
  FieldSpec('phone', 'Phone', initialFrom: 'custodian.phone'),
  FieldSpec('email', 'Email', initialFrom: 'custodian.email'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initial: true, initialFrom: 'custodian.is_active'),
];
const _custodianFields = [
  // Hidden so that saving keeps the link to the employee record.
  FieldSpec('employee_id', 'Employee', kind: FieldKind.hidden, initialFrom: 'custodian.employee_id'),
  FieldSpec('name', 'Name', required: true, initialFrom: 'custodian.name'),
  _custodianBranch,
  FieldSpec('asset_custodian_department_id', 'Department', kind: FieldKind.select, optionsFrom: 'departments', initialFrom: 'custodian.asset_custodian_department_id'),
  FieldSpec('asset_custodian_designation_id', 'Designation', kind: FieldKind.select, optionsFrom: 'designations', initialFrom: 'custodian.asset_custodian_designation_id'),
  ..._custodianContact,
];

const _custodianDepartments = ResourceSpec(
  id: 'asset-custodian-departments',
  title: 'Custodian Departments',
  path: 'fixed-asset/custodian/departments',
  icon: Icons.apartment_outlined,
  permission: _view,
  listProp: 'departments',
  subtitlePaths: ['code'],
  statusPath: 'is_active',
  facts: [ValueSpec('sl', 'Serial', format: ValueFormat.number), ValueSpec('custodians_count', 'Custodians', format: ValueFormat.number)],
  filters: [_activeFilter],
  create: ActionSpec(id: 'create', label: 'New Category', path: 'fixed-asset/custodian/departments', permission: _create, formPath: 'fixed-asset/custodian/departments/create', fields: [_newCode, ..._custodianDepartmentFields]),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'Edit',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'fixed-asset/custodian/departments/{id}',
      permission: _edit,
      formPath: 'fixed-asset/custodian/departments/{id}/edit',
      fields: [FieldSpec('code', 'Code', required: true, initialFrom: 'department.code'), ..._custodianDepartmentFields],
    ),
    ActionSpec(id: 'delete', label: 'Delete', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/custodian/departments/{id}', permission: _delete, destructive: true, confirm: 'The department will be deleted. It cannot be deleted if it has custodians.'),
  ],
  keywords: 'custodian department বিভাগ',
);

const _custodianDesignations = ResourceSpec(
  id: 'asset-custodian-designations',
  title: 'Custodian Designations',
  path: 'fixed-asset/custodian/designations',
  icon: Icons.work_outline,
  permission: _view,
  listProp: 'designations',
  subtitlePaths: ['code'],
  statusPath: 'is_active',
  facts: [ValueSpec('sl', 'Serial', format: ValueFormat.number), ValueSpec('custodians_count', 'Custodians', format: ValueFormat.number)],
  filters: [_activeFilter],
  create: ActionSpec(id: 'create', label: 'New Designation', path: 'fixed-asset/custodian/designations', permission: _create, formPath: 'fixed-asset/custodian/designations/create', fields: [_newCode, ..._custodianDesignationFields]),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'Edit',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'fixed-asset/custodian/designations/{id}',
      permission: _edit,
      formPath: 'fixed-asset/custodian/designations/{id}/edit',
      fields: [FieldSpec('code', 'Code', required: true, initialFrom: 'designation.code'), ..._custodianDesignationFields],
    ),
    ActionSpec(id: 'delete', label: 'Delete', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/custodian/designations/{id}', permission: _delete, destructive: true, confirm: 'The designation will be deleted. It cannot be deleted if it has custodians.'),
  ],
  keywords: 'custodian designation পদবি',
);

const _custodians = ResourceSpec(
  id: 'asset-custodians',
  title: 'Custodians',
  path: 'fixed-asset/custodian/custodians',
  icon: Icons.assignment_ind_outlined,
  permission: _view,
  listProp: 'custodians',
  subtitlePaths: ['designation.name', 'department.name', 'branch.name'],
  statusPath: 'is_active',
  facts: [
    ValueSpec('fixed_assets_count', 'Asset', format: ValueFormat.number),
    ValueSpec('employee.employee_id', 'Employee PIN', format: ValueFormat.text),
    ValueSpec('phone', 'Phone', format: ValueFormat.text),
    ValueSpec('email', 'Email', format: ValueFormat.text),
  ],
  filters: [_branchFilter, _activeFilter],
  create: ActionSpec(id: 'create', label: 'New Custodian', path: 'fixed-asset/custodian/custodians', permission: _create, formPath: 'fixed-asset/custodian/custodians/create', fields: _custodianFields),
  pageActions: [
    ActionSpec(
      id: 'create-from-employee',
      label: 'Make Employee a Custodian',
      icon: Icons.person_add_alt,
      path: 'fixed-asset/custodian/custodians',
      permission: _create,
      formPath: 'fixed-assets/create',
      fields: [
        FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, required: true, optionsFrom: 'employees'),
        FieldSpec('name', 'Custodian Name', required: true, help: 'The name shown in the list. Department and designation can be set later from Edit.'),
        FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches', initialFrom: 'scopedBranchId'),
        ..._custodianContact,
      ],
    ),
  ],
  actions: [
    ActionSpec(id: 'edit', label: 'Edit', icon: Icons.edit_outlined, method: 'PUT', path: 'fixed-asset/custodian/custodians/{id}', permission: _edit, formPath: 'fixed-asset/custodian/custodians/{id}/edit', fields: _custodianFields),
    ActionSpec(id: 'delete', label: 'Delete', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/custodian/custodians/{id}', permission: _delete, destructive: true, confirm: 'The custodian will be deleted. It cannot be deleted while assets are held.'),
  ],
  keywords: 'custodian keeper জিম্মাদার দায়িত্বপ্রাপ্ত',
);

const _custodianChanges = ResourceSpec(
  id: 'asset-custodian-changes',
  title: 'Custodian Changes',
  path: 'fixed-asset/custodian/changes',
  icon: Icons.switch_account_outlined,
  permission: _view,
  listProp: 'changes',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.asset_tag', 'fixed_asset.branch.name'],
  facts: [
    ValueSpec('change_date', 'Date', format: ValueFormat.date),
    ValueSpec('from_custodian.name', 'Before'),
    ValueSpec('to_custodian.name', 'Current'),
    ValueSpec('reason', 'Reason', format: ValueFormat.text),
    ValueSpec('notes', 'Remarks', format: ValueFormat.text),
    ValueSpec('changed_by_user.name', 'Done By'),
  ],
  filters: [_branchFilter],
  create: ActionSpec(
    id: 'create',
    label: 'Change Custodian',
    path: 'fixed-asset/custodian/changes',
    permission: _edit,
    formPath: 'fixed-asset/custodian/changes/create',
    fields: [_assetSelect, ..._custodianMoveFields, FieldSpec('change_date', 'Date', kind: FieldKind.date, required: true, initial: 'today'), _reasonText, _notes],
  ),
  keywords: 'custodian change release জিম্মা বদল ছাড়',
);

// ---------------------------------------------------------------- settings

const _yearFields = [
  FieldSpec('label', 'Financial Year', required: true, initialFrom: 'financialYear.label|suggested.label', help: 'e.g. 2026-27'),
  FieldSpec('start_date', 'Start', kind: FieldKind.date, required: true, initialFrom: 'financialYear.start_date|suggested.start_date'),
  FieldSpec('end_date', 'Completed', kind: FieldKind.date, required: true, initialFrom: 'financialYear.end_date|suggested.end_date'),
  FieldSpec('is_active', 'Current Financial Year', kind: FieldKind.toggle, initialFrom: 'financialYear.is_active'),
  FieldSpec('is_closed', 'Accounts Closed', kind: FieldKind.toggle, initialFrom: 'financialYear.is_closed', help: 'Once closed, it can no longer be edited.'),
];

const _financialYears = ResourceSpec(
  id: 'asset-financial-years',
  title: 'Financial Years',
  path: 'fixed-asset/settings/financial-years',
  icon: Icons.calendar_month_outlined,
  permission: _view,
  listProp: 'financialYears',
  titlePath: 'label',
  statusPath: 'is_active',
  facts: [
    ValueSpec('start_date', 'Start', format: ValueFormat.date),
    ValueSpec('end_date', 'Completed', format: ValueFormat.date),
    ValueSpec('is_closed', 'Accounts Closed', format: ValueFormat.yesNo),
  ],
  summary: [ValueSpec('currentYear.label', 'Current Financial Year', format: ValueFormat.number)],
  create: ActionSpec(id: 'create', label: 'New Financial Year', path: 'fixed-asset/settings/financial-years', permission: _create, formPath: 'fixed-asset/settings/financial-years/create', fields: _yearFields),
  actions: [
    ActionSpec(
      id: 'activate',
      label: 'Set as Current',
      icon: Icons.play_circle_outline,
      path: 'fixed-asset/settings/financial-years/{id}/activate',
      permission: _edit,
      primary: true,
      when: _yearCanActivate,
      confirm: 'This will become the current financial year, replacing the previous one.',
    ),
    ActionSpec(id: 'edit', label: 'Edit', icon: Icons.edit_outlined, method: 'PUT', path: 'fixed-asset/settings/financial-years/{id}', permission: _edit, when: _yearOpen, formPath: 'fixed-asset/settings/financial-years/{id}/edit', fields: _yearFields),
    ActionSpec(id: 'delete', label: 'Delete', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/settings/financial-years/{id}', permission: _delete, destructive: true, when: _yearInactive, confirm: 'The financial year will be deleted.'),
  ],
  keywords: 'financial year fiscal অর্থবছর',
);

const _vendorFields = [
  FieldSpec('name', 'Company Name', required: true, initialFrom: 'vendor.name'),
  FieldSpec('sl', 'Serial', kind: FieldKind.number, min: 1, initialFrom: 'vendor.sl|nextSl'),
  FieldSpec('contact_person', 'Contact Person', initialFrom: 'vendor.contact_person'),
  FieldSpec('phone', 'Phone', initialFrom: 'vendor.phone'),
  FieldSpec('email', 'Email', initialFrom: 'vendor.email'),
  FieldSpec('address', 'Address', kind: FieldKind.multiline, initialFrom: 'vendor.address'),
  FieldSpec('sort_order', 'Sort Order', kind: FieldKind.number, min: 0, initial: 0, initialFrom: 'vendor.sort_order'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initial: true, initialFrom: 'vendor.is_active'),
];

const _vendors = ResourceSpec(
  id: 'asset-vendors',
  title: 'Vendors',
  path: 'fixed-asset/settings/vendors',
  icon: Icons.storefront_outlined,
  permission: _view,
  listProp: 'vendors',
  subtitlePaths: ['code', 'contact_person'],
  statusPath: 'is_active',
  facts: [
    ValueSpec('phone', 'Phone', format: ValueFormat.text),
    ValueSpec('email', 'Email', format: ValueFormat.text),
    ValueSpec('address', 'Address', format: ValueFormat.text),
  ],
  filters: [_activeFilter],
  create: ActionSpec(id: 'create', label: 'New Vendor', path: 'fixed-asset/settings/vendors', permission: _create, formPath: 'fixed-asset/settings/vendors/create', fields: [_newCode, ..._vendorFields]),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'Edit',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'fixed-asset/settings/vendors/{id}',
      permission: _edit,
      formPath: 'fixed-asset/settings/vendors/{id}/edit',
      fields: [FieldSpec('code', 'Code', required: true, initialFrom: 'vendor.code'), ..._vendorFields],
    ),
    ActionSpec(id: 'delete', label: 'Delete', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/settings/vendors/{id}', permission: _delete, destructive: true, confirm: 'The vendor will be deleted.'),
  ],
  keywords: 'vendor supplier ভেন্ডর বিক্রেতা',
);

const _categoryFields = [
  FieldSpec('name', 'Category Name', required: true, initialFrom: 'category.name'),
  FieldSpec('name_bn', 'Name (Bangla)', initialFrom: 'category.name_bn'),
  FieldSpec('sl', 'Serial', kind: FieldKind.number, min: 1, initialFrom: 'category.sl|nextSl'),
  FieldSpec('depreciation_method', 'Depreciation Method', kind: FieldKind.select, options: _depreciationMethods, initialFrom: 'category.depreciation_method'),
  FieldSpec('depreciation_rate', 'Depreciation Rate (%)', kind: FieldKind.number, min: 0, max: 100, initialFrom: 'category.depreciation_rate', help: 'Enter a whole number.'),
  FieldSpec('default_useful_life_years', 'Default Useful Life (years)', kind: FieldKind.number, min: 1, max: 100, initialFrom: 'category.default_useful_life_years'),
  FieldSpec('description', 'Description', kind: FieldKind.multiline, initialFrom: 'category.description'),
  FieldSpec('sort_order', 'Sort Order', kind: FieldKind.number, min: 0, initial: 0, initialFrom: 'category.sort_order'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initial: true, initialFrom: 'category.is_active'),
];

const _categories = ResourceSpec(
  id: 'asset-categories',
  title: 'Asset Categories',
  path: 'fixed-asset/settings/categories',
  icon: Icons.category_outlined,
  permission: _view,
  listProp: 'categories',
  titlePath: 'name_bn|name',
  subtitlePaths: ['code', 'name'],
  statusPath: 'is_active',
  facts: [
    ValueSpec('depreciation_method', 'Method', format: ValueFormat.status),
    ValueSpec('depreciation_rate', 'Rate', format: ValueFormat.percent),
    ValueSpec('default_useful_life_years', 'Useful Life (years)', format: ValueFormat.number),
    ValueSpec('fixed_assets_count', 'Asset', format: ValueFormat.number),
  ],
  filters: [_activeFilter],
  create: ActionSpec(id: 'create', label: 'New Category', path: 'fixed-asset/settings/categories', permission: _create, formPath: 'fixed-asset/settings/categories/create', fields: [_newCode, ..._categoryFields]),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'Edit',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'fixed-asset/settings/categories/{id}',
      permission: _edit,
      formPath: 'fixed-asset/settings/categories/{id}/edit',
      fields: [FieldSpec('code', 'Code', required: true, initialFrom: 'category.code'), ..._categoryFields],
    ),
    ActionSpec(id: 'delete', label: 'Delete', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/settings/categories/{id}', permission: _delete, destructive: true, confirm: 'The category will be deleted. It cannot be deleted if it has assets.'),
  ],
  keywords: 'category type depreciation rate ক্যাটাগরি শ্রেণি',
);

const _subCategoryFields = [
  FieldSpec('asset_category_id', 'Parent Category', kind: FieldKind.select, required: true, optionsFrom: 'categories', initialFrom: 'subCategory.asset_category_id'),
  FieldSpec('name', 'Sub Category Name', required: true, initialFrom: 'subCategory.name'),
  FieldSpec('code', 'Code', required: true, initialFrom: 'subCategory.code'),
  FieldSpec('depreciation_rate', 'Depreciation Rate (%)', kind: FieldKind.number, min: 0, max: 100, initialFrom: 'subCategory.depreciation_rate', help: 'If left blank, the parent category rate is used.'),
  FieldSpec('sort_order', 'Sort Order', kind: FieldKind.number, min: 0, initial: 0, initialFrom: 'subCategory.sort_order'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initial: true, initialFrom: 'subCategory.is_active'),
];

const _subCategories = ResourceSpec(
  id: 'asset-sub-categories',
  title: 'Asset Sub Categories',
  path: 'fixed-asset/settings/sub-categories',
  icon: Icons.account_tree_outlined,
  permission: _view,
  listProp: 'subCategories',
  subtitlePaths: ['code', 'category.name'],
  statusPath: 'is_active',
  facts: [ValueSpec('depreciation_rate', 'Depreciation Rate', format: ValueFormat.percent)],
  filters: [FieldSpec('asset_category_id', 'Parent Category', kind: FieldKind.select, optionsFrom: 'categories'), _activeFilter],
  create: ActionSpec(id: 'create', label: 'New Sub Category', path: 'fixed-asset/settings/sub-categories', permission: _create, formPath: 'fixed-asset/settings/sub-categories/create', fields: _subCategoryFields),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit', icon: Icons.edit_outlined, method: 'PUT', path: 'fixed-asset/settings/sub-categories/{id}', permission: _edit, formPath: 'fixed-asset/settings/sub-categories/{id}/edit', fields: _subCategoryFields),
    ActionSpec(id: 'delete', label: 'Delete', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/settings/sub-categories/{id}', permission: _delete, destructive: true, confirm: 'The sub category will be deleted.'),
  ],
  keywords: 'sub category উপশ্রেণি',
);

const fixedAssetModule = ModuleSpec(
  id: 'fixed-asset',
  title: 'Fixed Assets',
  subtitle: 'Assets, purchases, transfers, depreciation and disposal',
  icon: Icons.inventory_2_outlined,
  color: Color(0xFF7A5C2E),
  groups: [
    ModuleGroup(title: 'Asset', resources: [_myAssets, _assets, _tracking, _assignments, _maintenances, _notInUse, _notInUseHistory]),
    ModuleGroup(title: 'Purchase & Stock', resources: [_purchases, _stockByCategory, _stockByBranch]),
    ModuleGroup(title: 'Transfers & Custodians', resources: [_branchTransfers, _transferHistory, _custodianChanges, _custodians]),
    ModuleGroup(title: 'Depreciation', resources: [_depreciationPosting, _depreciationCalculation, _depreciationSchedule, _depreciationManual, _depreciationRollback]),
    ModuleGroup(title: 'Disposal', resources: [_disposalRequests, _disposalRegister, _disposalReasons]),
    ModuleGroup(title: 'Insurance & Warranty', resources: [_insurance, _warranties, _guarantees]),
    ModuleGroup(title: 'Settings', resources: [_financialYears, _vendors, _categories, _subCategories, _custodianDepartments, _custodianDesignations]),
  ],
);
