import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

const _view = 'inventory.view';
const _create = 'inventory.create';
const _edit = 'inventory.edit';
const _delete = 'inventory.delete';

bool _hasRows(Object? value) => value is List && value.isNotEmpty;

/// The page sends branches and head office as two lists; a branch login gets only its own.
bool _hasBranches(Record r) => _hasRows(readPath(r, 'branches.branches'));
bool _hasHeadOffice(Record r) => _hasRows(readPath(r, 'branches.headOffice'));
bool _hasFilteredBranch(Record r) => '${readPath(r, 'filters.branch_id') ?? ''}'.isNotEmpty;

bool _isIn(Record r) => r['type'] == 'in';
bool _isOutToEmployee(Record r) => r['type'] == 'out' && readPath(r, 'recipient.employee_id') != null;
bool _isOutToOther(Record r) => r['type'] == 'out' && readPath(r, 'recipient.employee_id') == null;

bool _isNewProduct(Record v) => v['product_id'] == null;
bool _hasNewProduct(Record v) => _isNewProduct(v) && '${v['new_product_name'] ?? ''}'.trim().isNotEmpty;

const _branch = FieldSpec('branch_id', 'Branch', kind: FieldKind.select, required: true, optionsFrom: 'branches.branches', initialFrom: 'branchScope.branch_id');
const _headOffice = FieldSpec('branch_id', 'Head Office', kind: FieldKind.select, required: true, optionsFrom: 'branches.headOffice', initialFrom: 'branches.headOffice.0.id');
const _product = FieldSpec('product_id', 'Product', kind: FieldKind.select, required: true, optionsFrom: 'products', initialFrom: 'product_id');
const _quantity = FieldSpec('quantity', 'Quantity', kind: FieldKind.number, required: true, min: 1, initialFrom: 'quantity');
const _date = FieldSpec('movement_date', 'Date', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'movement_date');
const _remarks = FieldSpec('remarks', 'Remarks', kind: FieldKind.multiline, initialFrom: 'remarks');

/// Editing keeps the entry in its branch.
const _sameBranch = FieldSpec('branch_id', 'Branch', kind: FieldKind.hidden, required: true, initialFrom: 'branch_id');

const _stockInFields = [
  FieldSpec('product_id', 'Product', kind: FieldKind.select, optionsFrom: 'products', help: 'If it is not in the list, leave this blank and enter the new product name below.'),
  FieldSpec('new_product_name', 'New Product Name', visibleWhen: _isNewProduct),
  FieldSpec('new_product_unit', 'New Product Unit', kind: FieldKind.select, optionsFrom: 'units', initial: 'pcs', visibleWhen: _hasNewProduct),
  _quantity,
  _date,
  _remarks,
];

/// The web field `recipient_key` is `e:{employee}`, so it travels in the action path.
const _recipientEmployee = FieldSpec('employee_id', 'Recipient Employee', kind: FieldKind.employee, required: true, optionsFrom: 'employees', dependsOn: 'branch_id', optionParent: 'current_branch_id', initialFrom: 'recipient.employee_id');
const _disburseFields = [_product, _quantity, _recipientEmployee, _date, _remarks];

const _stockIn = ActionSpec(id: 'stock-in', label: 'Stock In', path: 'inventory/operations/stock-in', permission: _create, when: _hasBranches, fields: [_branch, ..._stockInFields]);
const _stockInHeadOffice = ActionSpec(
  id: 'stock-in-head-office',
  label: 'Stock In at Head Office',
  icon: Icons.add_business_outlined,
  path: 'inventory/operations/stock-in',
  permission: _create,
  when: _hasHeadOffice,
  fields: [_headOffice, ..._stockInFields],
);

const _disburse = ActionSpec(id: 'disburse', label: 'Disburse', path: 'inventory/operations/disburse?recipient_key=e:{employee_id}', permission: _create, when: _hasBranches, fields: [_branch, ..._disburseFields]);
const _disburseHeadOffice = ActionSpec(
  id: 'disburse-head-office',
  label: 'Disburse from Head Office',
  icon: Icons.outbox_outlined,
  path: 'inventory/operations/disburse?recipient_key=e:{employee_id}',
  permission: _create,
  when: _hasHeadOffice,
  fields: [_headOffice, ..._disburseFields],
);

// People who are not employees are saved per branch, so these two need the branch chosen in the filter.
const _filteredBranch = FieldSpec('branch_id', 'Branch', kind: FieldKind.hidden, required: true, initialFrom: 'filters.branch_id');
const _addRecipient = ActionSpec(
  id: 'add-recipient',
  label: 'Add Non-Employee Recipient',
  icon: Icons.person_add_alt,
  path: 'inventory/operations/recipients',
  permission: _create,
  when: _hasFilteredBranch,
  confirm: 'The name will be added to the recipients of the branch selected in the filter.',
  fields: [_filteredBranch, FieldSpec('name', 'Recipient Name', required: true)],
);
const _disburseToOther = ActionSpec(
  id: 'disburse-other',
  label: 'Disburse to Other Recipient',
  icon: Icons.outbox_outlined,
  path: 'inventory/operations/disburse?recipient_key=r:{recipient_id}',
  permission: _create,
  when: _hasFilteredBranch,
  formPath: 'inventory/operations/recipients?branch_id={filters.branch_id}',
  confirm: 'Stock will be taken from the branch selected in the filter.',
  fields: [
    _filteredBranch,
    FieldSpec('recipient_id', 'Recipients', kind: FieldKind.select, required: true, optionsFrom: 'saved', help: 'If the name is missing, add it first with “Add Non-Employee Recipient”.'),
    _product,
    _quantity,
    _date,
    _remarks,
  ],
);

const _movementActions = [
  ActionSpec(
    id: 'edit-in',
    label: 'Edit',
    icon: Icons.edit_outlined,
    method: 'PUT',
    path: 'inventory/operations/movements/{id}',
    permission: _edit,
    when: _isIn,
    formPath: 'inventory/operations',
    fields: [_sameBranch, _product, _quantity, _date, _remarks],
  ),
  ActionSpec(
    id: 'edit-out',
    label: 'Edit',
    icon: Icons.edit_outlined,
    method: 'PUT',
    path: 'inventory/operations/movements/{id}?recipient_key=e:{employee_id}',
    permission: _edit,
    when: _isOutToEmployee,
    formPath: 'inventory/operations',
    fields: [_sameBranch, ..._disburseFields],
  ),
  ActionSpec(
    id: 'edit-out-other',
    label: 'Edit',
    icon: Icons.edit_outlined,
    method: 'PUT',
    path: 'inventory/operations/movements/{id}?recipient_key=r:{recipient_id}',
    permission: _edit,
    when: _isOutToOther,
    formPath: 'inventory/operations',
    fields: [_sameBranch, _product, _quantity, _date, _remarks],
  ),
  ActionSpec(
    id: 'delete',
    label: 'Delete',
    icon: Icons.delete_outline,
    method: 'DELETE',
    path: 'inventory/operations/movements/{id}',
    permission: _delete,
    destructive: true,
    confirm: 'The entry will be deleted and the stock will change.',
  ),
];

const _movementFacts = [
  ValueSpec('quantity', 'Quantity', format: ValueFormat.number),
  ValueSpec('product.unit', 'Unit', format: ValueFormat.text),
  ValueSpec('movement_date', 'Date', format: ValueFormat.date),
  ValueSpec('remarks', 'Remarks', format: ValueFormat.text),
  ValueSpec('creator.name', 'Recorded By'),
];
const _movementSubtitles = ['branch.name', 'recipient.employee.name_bn|recipient.name'];
const _movementFilters = [
  FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches.branches'),
  FieldSpec('branch_id', 'Head Office', kind: FieldKind.select, optionsFrom: 'branches.headOffice'),
  FieldSpec('product_id', 'Product', kind: FieldKind.select, optionsFrom: 'products'),
  FieldSpec('date_from', 'Start Date', kind: FieldKind.date),
  FieldSpec('date_to', 'End Date', kind: FieldKind.date),
];

const _stockInList = ResourceSpec(
  id: 'inventory-stock-in',
  title: 'Stock In',
  path: 'inventory/operations',
  query: {'tab': 'in'},
  icon: Icons.move_to_inbox_outlined,
  permission: _view,
  listProp: 'movements',
  searchParam: null,
  titlePath: 'product.name',
  subtitlePaths: _movementSubtitles,
  statusPath: 'type',
  facts: _movementFacts,
  filters: _movementFilters,
  create: _stockIn,
  pageActions: [_stockInHeadOffice],
  actions: _movementActions,
  keywords: 'stock in receive add মাল গ্রহণ স্টক যোগ',
);

const _disburseList = ResourceSpec(
  id: 'inventory-disburse',
  title: 'Disburse',
  path: 'inventory/operations',
  query: {'tab': 'out'},
  icon: Icons.outbox_outlined,
  permission: _view,
  listProp: 'movements',
  searchParam: null,
  titlePath: 'product.name',
  subtitlePaths: _movementSubtitles,
  statusPath: 'type',
  facts: _movementFacts,
  filters: _movementFilters,
  create: _disburse,
  pageActions: [_disburseHeadOffice, _disburseToOther, _addRecipient],
  actions: _movementActions,
  keywords: 'disburse issue give out বিতরণ দেওয়া',
);

const _ledger = ResourceSpec(
  id: 'inventory-operations',
  title: 'Stock Transactions',
  path: 'inventory/operations',
  icon: Icons.swap_vert,
  permission: _view,
  listProp: 'movements',
  searchParam: null,
  titlePath: 'product.name',
  subtitlePaths: _movementSubtitles,
  statusPath: 'type',
  facts: _movementFacts,
  filters: [
    FieldSpec('tab', 'Type', kind: FieldKind.select, options: [Option('in', 'Received'), Option('out', 'Disbursed')]),
    ..._movementFilters,
  ],
  pageActions: [_stockIn, _stockInHeadOffice, _disburse, _disburseHeadOffice],
  actions: _movementActions,
  keywords: 'operations ledger movement history লেনদেন খতিয়ান',
);

const _currentStock = ResourceSpec(
  id: 'inventory-current-stock',
  title: 'Current Stock',
  path: 'inventory/operations',
  icon: Icons.warehouse_outlined,
  permission: _view,
  listProp: 'stocks',
  searchParam: null,
  titlePath: 'product_name',
  subtitlePaths: ['branch_name'],
  facts: [ValueSpec('balance', 'Available', format: ValueFormat.number)],
  filters: [
    FieldSpec('branch_id', 'Branch', kind: FieldKind.select, optionsFrom: 'branches.branches'),
    FieldSpec('branch_id', 'Head Office', kind: FieldKind.select, optionsFrom: 'branches.headOffice'),
  ],
  keywords: 'current stock balance available মজুদ বাকি',
);

const _productFields = [
  FieldSpec('name', 'Product Name', required: true, initialFrom: 'name'),
  FieldSpec('code', 'Code', initialFrom: 'code'),
  FieldSpec('unit', 'Unit', kind: FieldKind.select, required: true, optionsFrom: 'units', initial: 'pcs', initialFrom: 'unit'),
  FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initial: true, initialFrom: 'is_active'),
];

const _products = ResourceSpec(
  id: 'inventory-products',
  title: 'Products',
  path: 'inventory/products',
  icon: Icons.shopping_bag_outlined,
  permission: _view,
  listProp: 'products',
  subtitlePaths: ['code'],
  statusPath: 'is_active',
  facts: [ValueSpec('unit', 'Unit', format: ValueFormat.text)],
  create: ActionSpec(id: 'create', label: 'New Product', path: 'inventory/products', permission: _create, fields: _productFields),
  actions: [
    ActionSpec(id: 'edit', label: 'Edit', icon: Icons.edit_outlined, method: 'PUT', path: 'inventory/products/{id}', permission: _edit, formPath: 'inventory/products', fields: _productFields),
    ActionSpec(id: 'delete', label: 'Delete', icon: Icons.delete_outline, method: 'DELETE', path: 'inventory/products/{id}', permission: _delete, destructive: true, confirm: 'The product will be deleted. It cannot be deleted if it has stock transactions.'),
  ],
  keywords: 'product item goods পণ্য মালামাল',
);

const inventoryModule = ModuleSpec(
  id: 'inventory',
  title: 'Inventory',
  subtitle: 'Products, stock in and disbursement',
  icon: Icons.warehouse_outlined,
  color: Color(0xFF2F6F8F),
  groups: [
    ModuleGroup(title: 'Stock', resources: [_currentStock, _stockInList, _disburseList, _ledger]),
    ModuleGroup(title: 'Product', resources: [_products]),
  ],
);
