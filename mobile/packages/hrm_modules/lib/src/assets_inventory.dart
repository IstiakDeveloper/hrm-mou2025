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

const _branch = FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, required: true, optionsFrom: 'branches.branches', initialFrom: 'branchScope.branch_id');
const _headOffice = FieldSpec('branch_id', 'প্রধান কার্যালয়', kind: FieldKind.select, required: true, optionsFrom: 'branches.headOffice', initialFrom: 'branches.headOffice.0.id');
const _product = FieldSpec('product_id', 'পণ্য', kind: FieldKind.select, required: true, optionsFrom: 'products', initialFrom: 'product_id');
const _quantity = FieldSpec('quantity', 'পরিমাণ', kind: FieldKind.number, required: true, min: 1, initialFrom: 'quantity');
const _date = FieldSpec('movement_date', 'তারিখ', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'movement_date');
const _remarks = FieldSpec('remarks', 'মন্তব্য', kind: FieldKind.multiline, initialFrom: 'remarks');

/// Editing keeps the entry in its branch.
const _sameBranch = FieldSpec('branch_id', 'শাখা', kind: FieldKind.hidden, required: true, initialFrom: 'branch_id');

const _stockInFields = [
  FieldSpec('product_id', 'পণ্য', kind: FieldKind.select, optionsFrom: 'products', help: 'তালিকায় না থাকলে খালি রেখে নিচে নতুন পণ্যের নাম লিখুন।'),
  FieldSpec('new_product_name', 'নতুন পণ্যের নাম', visibleWhen: _isNewProduct),
  FieldSpec('new_product_unit', 'নতুন পণ্যের একক', kind: FieldKind.select, optionsFrom: 'units', initial: 'pcs', visibleWhen: _hasNewProduct),
  _quantity,
  _date,
  _remarks,
];

/// The web field `recipient_key` is `e:{employee}`, so it travels in the action path.
const _recipientEmployee = FieldSpec('employee_id', 'প্রাপক কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'employees', dependsOn: 'branch_id', optionParent: 'current_branch_id', initialFrom: 'recipient.employee_id');
const _disburseFields = [_product, _quantity, _recipientEmployee, _date, _remarks];

const _stockIn = ActionSpec(id: 'stock-in', label: 'স্টক যোগ', path: 'inventory/operations/stock-in', permission: _create, when: _hasBranches, fields: [_branch, ..._stockInFields]);
const _stockInHeadOffice = ActionSpec(
  id: 'stock-in-head-office',
  label: 'প্রধান কার্যালয়ে স্টক যোগ',
  icon: Icons.add_business_outlined,
  path: 'inventory/operations/stock-in',
  permission: _create,
  when: _hasHeadOffice,
  fields: [_headOffice, ..._stockInFields],
);

const _disburse = ActionSpec(id: 'disburse', label: 'বিতরণ করুন', path: 'inventory/operations/disburse?recipient_key=e:{employee_id}', permission: _create, when: _hasBranches, fields: [_branch, ..._disburseFields]);
const _disburseHeadOffice = ActionSpec(
  id: 'disburse-head-office',
  label: 'প্রধান কার্যালয় থেকে বিতরণ',
  icon: Icons.outbox_outlined,
  path: 'inventory/operations/disburse?recipient_key=e:{employee_id}',
  permission: _create,
  when: _hasHeadOffice,
  fields: [_headOffice, ..._disburseFields],
);

// People who are not employees are saved per branch, so these two need the branch chosen in the filter.
const _filteredBranch = FieldSpec('branch_id', 'শাখা', kind: FieldKind.hidden, required: true, initialFrom: 'filters.branch_id');
const _addRecipient = ActionSpec(
  id: 'add-recipient',
  label: 'কর্মী নন এমন প্রাপক যোগ',
  icon: Icons.person_add_alt,
  path: 'inventory/operations/recipients',
  permission: _create,
  when: _hasFilteredBranch,
  confirm: 'ফিল্টারে বাছাই করা শাখার প্রাপক তালিকায় নামটি যোগ হবে।',
  fields: [_filteredBranch, FieldSpec('name', 'প্রাপকের নাম', required: true)],
);
const _disburseToOther = ActionSpec(
  id: 'disburse-other',
  label: 'অন্য প্রাপককে বিতরণ',
  icon: Icons.outbox_outlined,
  path: 'inventory/operations/disburse?recipient_key=r:{recipient_id}',
  permission: _create,
  when: _hasFilteredBranch,
  formPath: 'inventory/operations/recipients?branch_id={filters.branch_id}',
  confirm: 'ফিল্টারে বাছাই করা শাখার স্টক থেকে যাবে।',
  fields: [
    _filteredBranch,
    FieldSpec('recipient_id', 'প্রাপক', kind: FieldKind.select, required: true, optionsFrom: 'saved', help: 'নাম না পেলে আগে “কর্মী নন এমন প্রাপক যোগ” থেকে যোগ করুন।'),
    _product,
    _quantity,
    _date,
    _remarks,
  ],
);

const _movementActions = [
  ActionSpec(
    id: 'edit-in',
    label: 'সম্পাদনা',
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
    label: 'সম্পাদনা',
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
    label: 'সম্পাদনা',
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
    label: 'মুছে ফেলুন',
    icon: Icons.delete_outline,
    method: 'DELETE',
    path: 'inventory/operations/movements/{id}',
    permission: _delete,
    destructive: true,
    confirm: 'এন্ট্রিটি মুছে যাবে এবং স্টকের হিসাব বদলে যাবে।',
  ),
];

const _movementFacts = [
  ValueSpec('quantity', 'পরিমাণ', format: ValueFormat.number),
  ValueSpec('product.unit', 'একক', format: ValueFormat.text),
  ValueSpec('movement_date', 'তারিখ', format: ValueFormat.date),
  ValueSpec('remarks', 'মন্তব্য', format: ValueFormat.text),
  ValueSpec('creator.name', 'লিখেছেন'),
];
const _movementSubtitles = ['branch.name', 'recipient.employee.name_bn|recipient.name'];
const _movementFilters = [
  FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches.branches'),
  FieldSpec('branch_id', 'প্রধান কার্যালয়', kind: FieldKind.select, optionsFrom: 'branches.headOffice'),
  FieldSpec('product_id', 'পণ্য', kind: FieldKind.select, optionsFrom: 'products'),
  FieldSpec('date_from', 'শুরুর তারিখ', kind: FieldKind.date),
  FieldSpec('date_to', 'শেষ তারিখ', kind: FieldKind.date),
];

const _stockInList = ResourceSpec(
  id: 'inventory-stock-in',
  title: 'স্টক গ্রহণ',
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
  title: 'পণ্য বিতরণ',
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
  title: 'স্টক লেনদেন',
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
    FieldSpec('tab', 'ধরন', kind: FieldKind.select, options: [Option('in', 'গ্রহণ'), Option('out', 'বিতরণ')]),
    ..._movementFilters,
  ],
  pageActions: [_stockIn, _stockInHeadOffice, _disburse, _disburseHeadOffice],
  actions: _movementActions,
  keywords: 'operations ledger movement history লেনদেন খতিয়ান',
);

const _currentStock = ResourceSpec(
  id: 'inventory-current-stock',
  title: 'বর্তমান স্টক',
  path: 'inventory/operations',
  icon: Icons.warehouse_outlined,
  permission: _view,
  listProp: 'stocks',
  searchParam: null,
  titlePath: 'product_name',
  subtitlePaths: ['branch_name'],
  facts: [ValueSpec('balance', 'আছে', format: ValueFormat.number)],
  filters: [
    FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches.branches'),
    FieldSpec('branch_id', 'প্রধান কার্যালয়', kind: FieldKind.select, optionsFrom: 'branches.headOffice'),
  ],
  keywords: 'current stock balance available মজুদ বাকি',
);

const _productFields = [
  FieldSpec('name', 'পণ্যের নাম', required: true, initialFrom: 'name'),
  FieldSpec('code', 'কোড', initialFrom: 'code'),
  FieldSpec('unit', 'একক', kind: FieldKind.select, required: true, optionsFrom: 'units', initial: 'pcs', initialFrom: 'unit'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initial: true, initialFrom: 'is_active'),
];

const _products = ResourceSpec(
  id: 'inventory-products',
  title: 'পণ্য',
  path: 'inventory/products',
  icon: Icons.shopping_bag_outlined,
  permission: _view,
  listProp: 'products',
  subtitlePaths: ['code'],
  statusPath: 'is_active',
  facts: [ValueSpec('unit', 'একক', format: ValueFormat.text)],
  create: ActionSpec(id: 'create', label: 'নতুন পণ্য', path: 'inventory/products', permission: _create, fields: _productFields),
  actions: [
    ActionSpec(id: 'edit', label: 'সম্পাদনা', icon: Icons.edit_outlined, method: 'PUT', path: 'inventory/products/{id}', permission: _edit, formPath: 'inventory/products', fields: _productFields),
    ActionSpec(id: 'delete', label: 'মুছে ফেলুন', icon: Icons.delete_outline, method: 'DELETE', path: 'inventory/products/{id}', permission: _delete, destructive: true, confirm: 'পণ্যটি মুছে যাবে। এর স্টক লেনদেন থাকলে মোছা যাবে না।'),
  ],
  keywords: 'product item goods পণ্য মালামাল',
);

const inventoryModule = ModuleSpec(
  id: 'inventory',
  title: 'ইনভেন্টরি',
  subtitle: 'পণ্য, স্টক গ্রহণ ও বিতরণ',
  icon: Icons.warehouse_outlined,
  color: Color(0xFF2F6F8F),
  groups: [
    ModuleGroup(title: 'স্টক', resources: [_currentStock, _stockInList, _disburseList, _ledger]),
    ModuleGroup(title: 'পণ্য', resources: [_products]),
  ],
);
