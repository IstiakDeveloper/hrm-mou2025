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
  Option('active', 'সক্রিয়'),
  Option('in_transit', 'স্থানান্তরের পথে'),
  Option('under_maintenance', 'মেরামতে'),
  Option('not_in_use', 'অব্যবহৃত'),
  Option('disposed', 'নিষ্পত্তি হয়েছে'),
];
const _depreciationMethods = [
  Option('straight_line', 'সরলরৈখিক (Straight line)'),
  Option('declining_balance', 'ক্রমহ্রাসমান (Declining balance)'),
  Option('none', 'অবচয় নেই'),
];
const _disposalMethods = [
  Option('sale', 'বিক্রি'),
  Option('scrap', 'স্ক্র্যাপ'),
  Option('donate', 'দান'),
  Option('write_off', 'রাইট-অফ'),
  Option('other', 'অন্যান্য'),
];
const _maintenanceTypes = [
  Option('preventive', 'নিয়মিত রক্ষণাবেক্ষণ'),
  Option('corrective', 'মেরামত'),
  Option('inspection', 'পরিদর্শন'),
  Option('other', 'অন্যান্য'),
];
const _maintenanceStatuses = [
  Option('scheduled', 'নির্ধারিত'),
  Option('in_progress', 'চলছে'),
  Option('completed', 'সম্পন্ন'),
  Option('cancelled', 'বাতিল'),
];
const _purchaseTypes = [Option('new', 'নতুন'), Option('old', 'পুরোনো')];
const _transferTypes = [Option('branch', 'শাখা'), Option('project', 'প্রকল্প'), Option('custodian', 'জিম্মাদার')];
const _months = [
  Option(1, 'জানুয়ারি'),
  Option(2, 'ফেব্রুয়ারি'),
  Option(3, 'মার্চ'),
  Option(4, 'এপ্রিল'),
  Option(5, 'মে'),
  Option(6, 'জুন'),
  Option(7, 'জুলাই'),
  Option(8, 'আগস্ট'),
  Option(9, 'সেপ্টেম্বর'),
  Option(10, 'অক্টোবর'),
  Option(11, 'নভেম্বর'),
  Option(12, 'ডিসেম্বর'),
];

const _branchFilter = FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches');
const _activeFilter = FieldSpec('is_active', 'অবস্থা', kind: FieldKind.select, options: [Option('1', 'সক্রিয়'), Option('0', 'নিষ্ক্রিয়')]);
const _assetSelect = FieldSpec('fixed_asset_id', 'সম্পদ', kind: FieldKind.select, required: true, optionsFrom: 'assets');

/// The asset whose detail screen the form was opened from.
const _thisAsset = FieldSpec('fixed_asset_id', 'সম্পদ', kind: FieldKind.hidden, required: true, initialFrom: 'id');
const _notes = FieldSpec('notes', 'মন্তব্য', kind: FieldKind.multiline);
const _reasonText = FieldSpec('reason', 'কারণ');

// ---------------------------------------------------------------- register

const _assetFields = [
  FieldSpec('name', 'সম্পদের নাম', required: true, initialFrom: 'asset.name'),
  FieldSpec('asset_category_id', 'শ্রেণি', kind: FieldKind.select, required: true, optionsFrom: 'categories', initialFrom: 'asset.asset_category_id'),
  FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, required: true, optionsFrom: 'branches', initialFrom: 'asset.branch_id|scopedBranchId'),
  FieldSpec('status', 'অবস্থা', kind: FieldKind.select, required: true, options: _assetStatuses, initial: 'active', initialFrom: 'asset.status'),
  FieldSpec('custodian_employee_id', 'যাঁর জিম্মায়', kind: FieldKind.employee, optionsFrom: 'employees', initialFrom: 'asset.custodian_employee_id'),
  FieldSpec('serial_number', 'সিরিয়াল নম্বর', initialFrom: 'asset.serial_number'),
  FieldSpec('model', 'মডেল', initialFrom: 'asset.model'),
  FieldSpec('manufacturer', 'প্রস্তুতকারক', initialFrom: 'asset.manufacturer'),
  FieldSpec('description', 'বিবরণ', kind: FieldKind.multiline, initialFrom: 'asset.description'),
  FieldSpec('purchase_date', 'ক্রয়ের তারিখ', kind: FieldKind.date, initialFrom: 'asset.purchase_date'),
  FieldSpec('purchase_cost', 'ক্রয়মূল্য', kind: FieldKind.money, min: 0, initialFrom: 'asset.purchase_cost'),
  FieldSpec('book_value', 'বর্তমান মূল্য (Book value)', kind: FieldKind.money, min: 0, initialFrom: 'asset.book_value', help: 'খালি রাখলে ক্রয়মূল্য ধরা হবে।'),
  FieldSpec('vendor', 'সরবরাহকারী', initialFrom: 'asset.vendor'),
  FieldSpec('invoice_no', 'ইনভয়েস নম্বর', initialFrom: 'asset.invoice_no'),
  FieldSpec('warranty_expiry', 'ওয়ারেন্টির শেষ তারিখ', kind: FieldKind.date, initialFrom: 'asset.warranty_expiry'),
  FieldSpec('useful_life_years', 'ব্যবহারযোগ্য আয়ু (বছর)', kind: FieldKind.number, min: 1, max: 100, initialFrom: 'asset.useful_life_years'),
  FieldSpec('depreciation_method', 'অবচয় পদ্ধতি', kind: FieldKind.select, options: _depreciationMethods, initialFrom: 'asset.depreciation_method'),
  FieldSpec('salvage_value', 'অবশিষ্ট মূল্য (Salvage value)', kind: FieldKind.money, min: 0, initialFrom: 'asset.salvage_value'),
  FieldSpec('depreciation_start_date', 'অবচয় শুরুর তারিখ', kind: FieldKind.date, initialFrom: 'asset.depreciation_start_date'),
];

const _assetDisposalFields = [
  FieldSpec('disposal_date', 'নিষ্পত্তির তারিখ', kind: FieldKind.date, initialFrom: 'asset.disposal_date', visibleWhen: _marksDisposed),
  FieldSpec('disposal_amount', 'নিষ্পত্তির মূল্য', kind: FieldKind.money, min: 0, initialFrom: 'asset.disposal_amount', visibleWhen: _marksDisposed),
  FieldSpec('disposal_notes', 'নিষ্পত্তির মন্তব্য', kind: FieldKind.multiline, initialFrom: 'asset.disposal_notes', visibleWhen: _marksDisposed),
];

const _maintenanceFields = [
  FieldSpec('maintenance_type', 'ধরন', kind: FieldKind.select, required: true, options: _maintenanceTypes, initial: 'corrective', initialFrom: 'maintenance.maintenance_type'),
  FieldSpec('status', 'অবস্থা', kind: FieldKind.select, required: true, options: _maintenanceStatuses, initial: 'completed', initialFrom: 'maintenance.status'),
  FieldSpec('maintenance_date', 'কাজের তারিখ', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'maintenance.maintenance_date'),
  FieldSpec('completed_date', 'শেষ হওয়ার তারিখ', kind: FieldKind.date, initialFrom: 'maintenance.completed_date'),
  FieldSpec('next_due_date', 'পরবর্তী কাজের তারিখ', kind: FieldKind.date, initialFrom: 'maintenance.next_due_date'),
  FieldSpec('description', 'কাজের বিবরণ', kind: FieldKind.multiline, required: true, initialFrom: 'maintenance.description'),
  FieldSpec('cost', 'খরচ', kind: FieldKind.money, min: 0, initialFrom: 'maintenance.cost'),
  FieldSpec('service_provider', 'সেবাদাতা প্রতিষ্ঠান', initialFrom: 'maintenance.service_provider'),
];

const _disposalFields = [
  FieldSpec('asset_disposal_reason_id', 'নিষ্পত্তির কারণ', kind: FieldKind.select, required: true, optionsFrom: 'reasons'),
  FieldSpec('disposal_method', 'নিষ্পত্তির ধরন', kind: FieldKind.select, required: true, options: _disposalMethods),
  FieldSpec('request_date', 'আবেদনের তারিখ', kind: FieldKind.date, initial: 'today'),
  FieldSpec('disposal_date', 'নিষ্পত্তির তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
];
const _disposalAmount = FieldSpec('disposal_amount', 'প্রাপ্ত মূল্য', kind: FieldKind.money, min: 0);
const _disposalPhoto = FieldSpec('photo', 'ছবি', kind: FieldKind.file, help: 'শুধু ছবি, সর্বোচ্চ ৫ মেগাবাইট।');

const _branchTransferFields = [
  FieldSpec('to_branch_id', 'যে শাখায় যাবে', kind: FieldKind.select, required: true, optionsFrom: 'branches'),
  FieldSpec('transfer_date', 'স্থানান্তরের তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
  _notes,
];

const _myAssets = ResourceSpec(
  id: 'my-assets',
  title: 'আমার সম্পদ',
  path: 'my-assets',
  icon: Icons.devices_outlined,
  listProp: 'assets',
  searchParam: null,
  subtitlePaths: ['asset_tag', 'category.name'],
  statusPath: 'status',
  facts: [
    ValueSpec('assigned_date', 'বুঝে নেওয়ার তারিখ', format: ValueFormat.date),
    ValueSpec('serial_number', 'সিরিয়াল নম্বর', format: ValueFormat.text),
    ValueSpec('branch.name', 'শাখা'),
  ],
  keywords: 'my assets laptop equipment আমার জিনিসপত্র ল্যাপটপ',
);

const _assets = ResourceSpec(
  id: 'fixed-assets',
  title: 'সম্পদ রেজিস্টার',
  path: 'fixed-assets',
  icon: Icons.inventory_2_outlined,
  permission: _view,
  listProp: 'assets',
  subtitlePaths: ['asset_tag', 'category.name', 'branch.name'],
  statusPath: 'status',
  amountPath: 'book_value',
  facts: [
    ValueSpec('purchase_date', 'ক্রয়', format: ValueFormat.date),
    ValueSpec('custodian.name_en', 'জিম্মায়'),
  ],
  filters: [
    _branchFilter,
    FieldSpec('asset_category_id', 'শ্রেণি', kind: FieldKind.select, optionsFrom: 'categories'),
    FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: _assetStatuses),
  ],
  detailPath: 'fixed-assets/{id}',
  detailProp: 'asset',
  sections: [
    SectionSpec('পরিচিতি', values: [
      ValueSpec('asset_tag', 'সম্পদ নম্বর', format: ValueFormat.text),
      ValueSpec('category.name', 'শ্রেণি'),
      ValueSpec('branch.name', 'শাখা'),
      ValueSpec('custodian.name_en', 'যাঁর জিম্মায়'),
      ValueSpec('serial_number', 'সিরিয়াল নম্বর', format: ValueFormat.text),
      ValueSpec('model', 'মডেল', format: ValueFormat.text),
      ValueSpec('manufacturer', 'প্রস্তুতকারক', format: ValueFormat.text),
      ValueSpec('description', 'বিবরণ', format: ValueFormat.text),
    ]),
    SectionSpec('ক্রয় ও মূল্য', values: [
      ValueSpec('purchase_date', 'ক্রয়ের তারিখ', format: ValueFormat.date),
      ValueSpec('purchase_cost', 'ক্রয়মূল্য', format: ValueFormat.money),
      ValueSpec('accumulated_depreciation', 'মোট অবচয়', format: ValueFormat.money),
      ValueSpec('book_value', 'বর্তমান মূল্য', format: ValueFormat.money),
      ValueSpec('salvage_value', 'অবশিষ্ট মূল্য', format: ValueFormat.money),
      ValueSpec('depreciation_method', 'অবচয় পদ্ধতি', format: ValueFormat.status),
      ValueSpec('useful_life_years', 'আয়ু (বছর)', format: ValueFormat.number),
      ValueSpec('last_depreciation_date', 'সর্বশেষ অবচয়', format: ValueFormat.date),
      ValueSpec('vendor', 'সরবরাহকারী', format: ValueFormat.text),
      ValueSpec('invoice_no', 'ইনভয়েস নম্বর', format: ValueFormat.text),
      ValueSpec('warranty_expiry', 'ওয়ারেন্টির শেষ তারিখ', format: ValueFormat.date),
    ]),
    SectionSpec('নিষ্পত্তি', values: [
      ValueSpec('pendingDisposal.disposal_date', 'অপেক্ষমাণ আবেদনের তারিখ', format: ValueFormat.date),
      ValueSpec('pendingDisposal.reason', 'আবেদনের কারণ', format: ValueFormat.text),
      ValueSpec('pendingDisposal.requested_by.name', 'আবেদনকারী'),
      ValueSpec('disposal_date', 'নিষ্পত্তির তারিখ', format: ValueFormat.date),
      ValueSpec('disposal_amount', 'প্রাপ্ত মূল্য', format: ValueFormat.money),
      ValueSpec('disposal_notes', 'মন্তব্য', format: ValueFormat.text),
    ]),
    SectionSpec('কার কাছে ছিল', listPath: 'assignments', itemTitle: 'employee.name_en', itemValues: [
      ValueSpec('assigned_date', 'বুঝে নেওয়া', format: ValueFormat.date),
      ValueSpec('released_date', 'ফেরত', format: ValueFormat.date),
      ValueSpec('notes', 'মন্তব্য', format: ValueFormat.text),
    ]),
    SectionSpec('স্থানান্তর', listPath: 'transfers', itemTitle: 'transfer_date', itemValues: [
      ValueSpec('from_branch.name', 'যে শাখা থেকে'),
      ValueSpec('to_branch.name', 'যে শাখায়'),
      ValueSpec('transferred_by.name', 'করেছেন'),
      ValueSpec('notes', 'মন্তব্য', format: ValueFormat.text),
    ]),
    SectionSpec('রক্ষণাবেক্ষণ', listPath: 'maintenances', itemTitle: 'description', itemValues: [
      ValueSpec('maintenance_date', 'তারিখ', format: ValueFormat.date),
      ValueSpec('status', 'অবস্থা', format: ValueFormat.status),
      ValueSpec('cost', 'খরচ', format: ValueFormat.money),
    ]),
    SectionSpec('অবচয়', listPath: 'depreciation_entries', itemValues: [
      ValueSpec('period_year', 'বছর', format: ValueFormat.number),
      ValueSpec('period_month', 'মাস', format: ValueFormat.number),
      ValueSpec('depreciation_amount', 'অবচয়', format: ValueFormat.money),
      ValueSpec('book_value_after', 'এরপর মূল্য', format: ValueFormat.money),
    ]),
    SectionSpec('পুনর্মূল্যায়ন', listPath: 'revaluations', itemTitle: 'revaluation_date', itemValues: [
      ValueSpec('previous_book_value', 'আগের মূল্য', format: ValueFormat.money),
      ValueSpec('new_book_value', 'নতুন মূল্য', format: ValueFormat.money),
      ValueSpec('reason', 'কারণ', format: ValueFormat.text),
      ValueSpec('recorded_by.name', 'করেছেন'),
    ]),
  ],
  create: ActionSpec(id: 'create', label: 'নতুন সম্পদ', path: 'fixed-assets', permission: _create, formPath: 'fixed-assets/create', fields: _assetFields),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'সম্পাদনা',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'fixed-assets/{id}',
      permission: _edit,
      formPath: 'fixed-assets/{id}/edit',
      fields: [..._assetFields, ..._assetDisposalFields],
    ),
    ActionSpec(
      id: 'assign',
      label: 'কর্মীকে বুঝিয়ে দিন',
      icon: Icons.person_add_alt,
      path: 'asset-assignments',
      permission: _edit,
      when: _free,
      formPath: 'asset-assignments/employees?branch_id={branch_id}',
      fields: [
        _thisAsset,
        FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'employees', help: 'সম্পদটি যে শাখায় আছে, সেই শাখার কর্মীদের তালিকা।'),
        FieldSpec('assigned_date', 'বুঝিয়ে দেওয়ার তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
        _notes,
      ],
    ),
    ActionSpec(
      id: 'transfer',
      label: 'অন্য শাখায় পাঠান',
      icon: Icons.local_shipping_outlined,
      path: 'fixed-asset/transfer/branch',
      permission: _edit,
      when: _free,
      formPath: 'fixed-asset/transfer/branch/create',
      fields: [_thisAsset, ..._branchTransferFields],
    ),
    ActionSpec(
      id: 'maintenance',
      label: 'রক্ষণাবেক্ষণ লিখুন',
      icon: Icons.build_outlined,
      path: 'asset-maintenances',
      permission: _edit,
      when: _free,
      fields: [_thisAsset, ..._maintenanceFields],
    ),
    ActionSpec(
      id: 'revalue',
      label: 'পুনর্মূল্যায়ন',
      icon: Icons.price_change_outlined,
      path: 'fixed-assets/{id}/revaluation',
      permission: _edit,
      when: _notDisposed,
      fields: [
        FieldSpec('revaluation_date', 'তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
        FieldSpec('new_book_value', 'নতুন মূল্য', kind: FieldKind.money, required: true, min: 0, initialFrom: 'book_value'),
        FieldSpec('reason', 'কারণ', kind: FieldKind.multiline),
      ],
    ),
    ActionSpec(
      id: 'disposal-request',
      label: 'নিষ্পত্তির আবেদন',
      icon: Icons.recycling_outlined,
      path: 'fixed-asset/disposal/requests',
      permission: _edit,
      when: _free,
      formPath: 'fixed-asset/disposal/requests/create',
      fields: [_thisAsset, ..._disposalFields, _disposalAmount, _notes, _disposalPhoto],
    ),
    ActionSpec(
      id: 'delete',
      label: 'মুছে ফেলুন',
      icon: Icons.delete_outline,
      method: 'DELETE',
      path: 'fixed-assets/{id}',
      permission: _delete,
      destructive: true,
      closes: true,
      confirm: 'সম্পদটি রেজিস্টার থেকে মুছে যাবে। স্থানান্তরের ইতিহাস থাকলে মোছা যাবে না।',
    ),
  ],
  keywords: 'fixed asset register list equipment furniture স্থায়ী সম্পদ তালিকা আসবাব যন্ত্রপাতি',
);

const _tracking = ResourceSpec(
  id: 'asset-tracking',
  title: 'সম্পদ কোথায় আছে',
  path: 'fixed-asset/assets/tracking',
  icon: Icons.location_searching,
  permission: _view,
  listProp: 'assets',
  subtitlePaths: ['manual_asset_code|asset_tag', 'category.name', 'branch.name'],
  statusPath: 'status',
  facts: [
    ValueSpec('asset_custodian.name', 'জিম্মাদার'),
    ValueSpec('project.name', 'প্রকল্প'),
    ValueSpec('floor_no', 'তলা', format: ValueFormat.text),
    ValueSpec('room_no', 'কক্ষ', format: ValueFormat.text),
  ],
  sections: [
    SectionSpec('অবস্থান', values: [
      ValueSpec('branch.name', 'শাখা'),
      ValueSpec('project.name', 'প্রকল্প'),
      ValueSpec('asset_custodian.name', 'জিম্মাদার'),
      ValueSpec('floor_no', 'তলা', format: ValueFormat.text),
      ValueSpec('room_no', 'কক্ষ', format: ValueFormat.text),
    ]),
    SectionSpec('পরিচিতি', values: [
      ValueSpec('asset_tag', 'সম্পদ নম্বর', format: ValueFormat.text),
      ValueSpec('manual_asset_code', 'সম্পদ কোড', format: ValueFormat.text),
      ValueSpec('category.name', 'শ্রেণি'),
      ValueSpec('sub_category.name', 'উপশ্রেণি'),
      ValueSpec('asset_vendor.name', 'সরবরাহকারী'),
      ValueSpec('purchase_cost', 'ক্রয়মূল্য', format: ValueFormat.money),
      ValueSpec('book_value', 'বর্তমান মূল্য', format: ValueFormat.money),
    ]),
  ],
  filters: [
    _branchFilter,
    FieldSpec('project_id', 'প্রকল্প', kind: FieldKind.select, optionsFrom: 'projects'),
    FieldSpec('asset_category_id', 'শ্রেণি', kind: FieldKind.select, optionsFrom: 'categories'),
    FieldSpec('asset_sub_category_id', 'উপশ্রেণি', kind: FieldKind.select, optionsFrom: 'subCategories'),
    FieldSpec('asset_custodian_id', 'জিম্মাদার', kind: FieldKind.select, optionsFrom: 'custodians'),
    FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: _assetStatuses),
  ],
  keywords: 'asset tracking location where অবস্থান খোঁজ',
);

const _assignments = ResourceSpec(
  id: 'asset-assignments',
  title: 'কর্মীর কাছে থাকা সম্পদ',
  path: 'asset-assignments',
  icon: Icons.badge_outlined,
  permission: _view,
  listProp: 'assignments',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.asset_tag', 'employee.name_en'],
  facts: [
    ValueSpec('assigned_date', 'বুঝিয়ে দেওয়া', format: ValueFormat.date),
    ValueSpec('released_date', 'ফেরত', format: ValueFormat.date),
    ValueSpec('fixed_asset.branch.name', 'শাখা'),
    ValueSpec('assigned_by_user.name', 'দিয়েছেন'),
    ValueSpec('notes', 'মন্তব্য', format: ValueFormat.text),
  ],
  filters: [_branchFilter, FieldSpec('active_only', 'কোনগুলো', kind: FieldKind.select, options: [Option('1', 'শুধু এখন কর্মীর কাছে আছে')])],
  actions: [
    ActionSpec(
      id: 'release',
      label: 'ফেরত নিন',
      icon: Icons.assignment_return_outlined,
      path: 'asset-assignments/{id}/release',
      permission: _edit,
      primary: true,
      when: _unreleased,
      fields: [FieldSpec('released_date', 'ফেরতের তারিখ', kind: FieldKind.date, required: true, initial: 'today'), _notes],
    ),
  ],
  keywords: 'assign release employee custodian বরাদ্দ ফেরত',
);

const _maintenances = ResourceSpec(
  id: 'asset-maintenances',
  title: 'রক্ষণাবেক্ষণ',
  path: 'asset-maintenances',
  icon: Icons.build_outlined,
  permission: _view,
  listProp: 'maintenances',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.asset_tag', 'description'],
  statusPath: 'status',
  amountPath: 'cost',
  facts: [
    ValueSpec('maintenance_type', 'ধরন', format: ValueFormat.status),
    ValueSpec('maintenance_date', 'তারিখ', format: ValueFormat.date),
    ValueSpec('completed_date', 'শেষ', format: ValueFormat.date),
    ValueSpec('next_due_date', 'পরবর্তী', format: ValueFormat.date),
    ValueSpec('service_provider', 'সেবাদাতা', format: ValueFormat.text),
    ValueSpec('fixed_asset.branch.name', 'শাখা'),
    ValueSpec('recorded_by_user.name', 'লিখেছেন'),
  ],
  filters: [_branchFilter, FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: _maintenanceStatuses)],
  create: ActionSpec(
    id: 'create',
    label: 'নতুন রক্ষণাবেক্ষণ',
    path: 'asset-maintenances',
    permission: _edit,
    formPath: 'asset-maintenances/create',
    fields: [_assetSelect, ..._maintenanceFields],
  ),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'সম্পাদনা',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'asset-maintenances/{id}',
      permission: _edit,
      formPath: 'asset-maintenances/{id}/edit',
      fields: [
        FieldSpec('fixed_asset_id', 'সম্পদ', kind: FieldKind.select, required: true, optionsFrom: 'assets', initialFrom: 'maintenance.fixed_asset_id'),
        ..._maintenanceFields,
      ],
    ),
    ActionSpec(
      id: 'delete',
      label: 'মুছে ফেলুন',
      icon: Icons.delete_outline,
      method: 'DELETE',
      path: 'asset-maintenances/{id}',
      permission: _delete,
      destructive: true,
      confirm: 'রক্ষণাবেক্ষণের এই তথ্য স্থায়ীভাবে মুছে যাবে।',
    ),
  ],
  keywords: 'maintenance repair service মেরামত সার্ভিস',
);

// ---------------------------------------------------------------- cover records

const _recordAsset = FieldSpec('fixed_asset_id', 'সম্পদ', kind: FieldKind.select, required: true, optionsFrom: 'assets', initialFrom: 'record.fixed_asset_id');
const _recordStart = FieldSpec('start_date', 'শুরুর তারিখ', kind: FieldKind.date, initialFrom: 'record.start_date');
const _recordEnd = FieldSpec('end_date', 'শেষ তারিখ', kind: FieldKind.date, initialFrom: 'record.end_date');
const _recordTerms = FieldSpec('terms', 'শর্ত', kind: FieldKind.multiline, initialFrom: 'record.terms');
const _recordNotes = FieldSpec('notes', 'মন্তব্য', kind: FieldKind.multiline, initialFrom: 'record.notes');

const _insuranceFields = [
  _recordAsset,
  FieldSpec('provider', 'বিমা প্রতিষ্ঠান', required: true, initialFrom: 'record.provider'),
  FieldSpec('policy_no', 'পলিসি নম্বর', initialFrom: 'record.policy_no'),
  _recordStart,
  _recordEnd,
  FieldSpec('premium_amount', 'প্রিমিয়াম', kind: FieldKind.money, min: 0, initialFrom: 'record.premium_amount'),
  FieldSpec('coverage_amount', 'বিমার অঙ্ক', kind: FieldKind.money, min: 0, initialFrom: 'record.coverage_amount'),
  _recordNotes,
];
const _warrantyFields = [
  _recordAsset,
  FieldSpec('provider', 'ওয়ারেন্টিদাতা', required: true, initialFrom: 'record.provider'),
  FieldSpec('warranty_no', 'ওয়ারেন্টি নম্বর', initialFrom: 'record.warranty_no'),
  _recordStart,
  _recordEnd,
  _recordTerms,
  _recordNotes,
];
const _guaranteeFields = [
  _recordAsset,
  FieldSpec('guarantor', 'গ্যারান্টিদাতা', required: true, initialFrom: 'record.guarantor'),
  FieldSpec('guarantee_no', 'গ্যারান্টি নম্বর', initialFrom: 'record.guarantee_no'),
  _recordStart,
  _recordEnd,
  _recordTerms,
  _recordNotes,
];

const _insurance = ResourceSpec(
  id: 'asset-insurance',
  title: 'বিমা',
  path: 'fixed-asset/assets/insurance',
  icon: Icons.health_and_safety_outlined,
  permission: _view,
  listProp: 'records',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.asset_tag', 'provider'],
  amountPath: 'coverage_amount',
  facts: [
    ValueSpec('policy_no', 'পলিসি নম্বর', format: ValueFormat.text),
    ValueSpec('start_date', 'শুরু', format: ValueFormat.date),
    ValueSpec('end_date', 'শেষ', format: ValueFormat.date),
    ValueSpec('premium_amount', 'প্রিমিয়াম', format: ValueFormat.money),
    ValueSpec('fixed_asset.branch.name', 'শাখা'),
    ValueSpec('notes', 'মন্তব্য', format: ValueFormat.text),
  ],
  filters: [_branchFilter],
  create: ActionSpec(id: 'create', label: 'নতুন বিমা', path: 'fixed-asset/assets/insurance', permission: _create, formPath: 'fixed-asset/assets/insurance/create', fields: _insuranceFields),
  actions: [
    ActionSpec(id: 'edit', label: 'সম্পাদনা', icon: Icons.edit_outlined, method: 'PUT', path: 'fixed-asset/assets/insurance/{id}', permission: _edit, formPath: 'fixed-asset/assets/insurance/{id}/edit', fields: _insuranceFields),
    ActionSpec(id: 'delete', label: 'মুছে ফেলুন', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/assets/insurance/{id}', permission: _delete, destructive: true, confirm: 'বিমার এই তথ্য স্থায়ীভাবে মুছে যাবে।'),
  ],
  keywords: 'insurance policy premium বীমা পলিসি',
);

const _warranties = ResourceSpec(
  id: 'asset-warranties',
  title: 'ওয়ারেন্টি',
  path: 'fixed-asset/assets/warranties',
  icon: Icons.verified_user_outlined,
  permission: _view,
  listProp: 'records',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.asset_tag', 'provider'],
  facts: [
    ValueSpec('warranty_no', 'ওয়ারেন্টি নম্বর', format: ValueFormat.text),
    ValueSpec('start_date', 'শুরু', format: ValueFormat.date),
    ValueSpec('end_date', 'শেষ', format: ValueFormat.date),
    ValueSpec('fixed_asset.branch.name', 'শাখা'),
    ValueSpec('terms', 'শর্ত', format: ValueFormat.text),
    ValueSpec('notes', 'মন্তব্য', format: ValueFormat.text),
  ],
  filters: [_branchFilter],
  create: ActionSpec(id: 'create', label: 'নতুন ওয়ারেন্টি', path: 'fixed-asset/assets/warranties', permission: _create, formPath: 'fixed-asset/assets/warranties/create', fields: _warrantyFields),
  actions: [
    ActionSpec(id: 'edit', label: 'সম্পাদনা', icon: Icons.edit_outlined, method: 'PUT', path: 'fixed-asset/assets/warranties/{id}', permission: _edit, formPath: 'fixed-asset/assets/warranties/{id}/edit', fields: _warrantyFields),
    ActionSpec(id: 'delete', label: 'মুছে ফেলুন', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/assets/warranties/{id}', permission: _delete, destructive: true, confirm: 'ওয়ারেন্টির এই তথ্য স্থায়ীভাবে মুছে যাবে।'),
  ],
  keywords: 'warranty ওয়ারেন্টি মেয়াদ',
);

const _guarantees = ResourceSpec(
  id: 'asset-guarantees',
  title: 'গ্যারান্টি',
  path: 'fixed-asset/assets/guarantees',
  icon: Icons.workspace_premium_outlined,
  permission: _view,
  listProp: 'records',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.asset_tag', 'guarantor'],
  facts: [
    ValueSpec('guarantee_no', 'গ্যারান্টি নম্বর', format: ValueFormat.text),
    ValueSpec('start_date', 'শুরু', format: ValueFormat.date),
    ValueSpec('end_date', 'শেষ', format: ValueFormat.date),
    ValueSpec('fixed_asset.branch.name', 'শাখা'),
    ValueSpec('terms', 'শর্ত', format: ValueFormat.text),
    ValueSpec('notes', 'মন্তব্য', format: ValueFormat.text),
  ],
  filters: [_branchFilter],
  create: ActionSpec(id: 'create', label: 'নতুন গ্যারান্টি', path: 'fixed-asset/assets/guarantees', permission: _create, formPath: 'fixed-asset/assets/guarantees/create', fields: _guaranteeFields),
  actions: [
    ActionSpec(id: 'edit', label: 'সম্পাদনা', icon: Icons.edit_outlined, method: 'PUT', path: 'fixed-asset/assets/guarantees/{id}', permission: _edit, formPath: 'fixed-asset/assets/guarantees/{id}/edit', fields: _guaranteeFields),
    ActionSpec(id: 'delete', label: 'মুছে ফেলুন', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/assets/guarantees/{id}', permission: _delete, destructive: true, confirm: 'গ্যারান্টির এই তথ্য স্থায়ীভাবে মুছে যাবে।'),
  ],
  keywords: 'guarantee guaranty গ্যারান্টি মেয়াদ',
);

const _notInUse = ResourceSpec(
  id: 'asset-not-in-use',
  title: 'অব্যবহৃত সম্পদ',
  path: 'fixed-asset/assets/not-in-use',
  icon: Icons.pause_circle_outline,
  permission: _view,
  listProp: 'assets',
  subtitlePaths: ['asset_tag', 'category.name', 'branch.name'],
  statusPath: 'status',
  facts: [
    ValueSpec('status_logs.0.changed_at', 'কবে থেকে', format: ValueFormat.date),
    ValueSpec('status_logs.0.reason', 'কারণ', format: ValueFormat.text),
    ValueSpec('asset_custodian.name', 'জিম্মাদার'),
  ],
  filters: [_branchFilter],
  create: ActionSpec(
    id: 'mark',
    label: 'অব্যবহৃত করুন',
    icon: Icons.pause_circle_outline,
    path: 'fixed-asset/assets/not-in-use',
    permission: _edit,
    fields: [
      FieldSpec('fixed_asset_id', 'সম্পদ', kind: FieldKind.select, required: true, optionsFrom: 'assetsForMark'),
      FieldSpec('changed_at', 'তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
      _reasonText,
      _notes,
    ],
  ),
  actions: [
    ActionSpec(
      id: 'restore',
      label: 'আবার চালু করুন',
      icon: Icons.restart_alt,
      path: 'fixed-asset/assets/not-in-use/{id}/restore',
      permission: _edit,
      primary: true,
      fields: [FieldSpec('changed_at', 'তারিখ', kind: FieldKind.date, required: true, initial: 'today'), _reasonText, _notes],
    ),
  ],
  keywords: 'not in use idle restore অলস সম্পদ',
);

const _notInUseHistory = ResourceSpec(
  id: 'asset-not-in-use-history',
  title: 'অব্যবহৃত থাকার ইতিহাস',
  path: 'fixed-asset/assets/not-in-use/history',
  icon: Icons.history,
  permission: _view,
  listProp: 'logs',
  searchParam: null,
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.asset_tag', 'fixed_asset.branch.name'],
  statusPath: 'to_status',
  facts: [
    ValueSpec('changed_at', 'তারিখ', format: ValueFormat.date),
    ValueSpec('from_status', 'আগের অবস্থা', format: ValueFormat.status),
    ValueSpec('reason', 'কারণ', format: ValueFormat.text),
    ValueSpec('notes', 'মন্তব্য', format: ValueFormat.text),
    ValueSpec('changed_by_user.name', 'করেছেন'),
  ],
  filters: [_branchFilter],
  keywords: 'status history log ইতিহাস',
);

// ---------------------------------------------------------------- purchases

const _purchaseFields = [
  FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, required: true, optionsFrom: 'branches', initialFrom: 'purchase.branch_id|scopedBranchId'),
  FieldSpec('purchase_date', 'ক্রয়ের তারিখ', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'purchase.purchase_date'),
  FieldSpec('purchase_type', 'ক্রয়ের ধরন', kind: FieldKind.select, required: true, options: _purchaseTypes, initial: 'new', initialFrom: 'purchase.purchase_type'),
  FieldSpec('vendor_id', 'সরবরাহকারী', kind: FieldKind.select, optionsFrom: 'vendors', initialFrom: 'purchase.vendor_id'),
  FieldSpec('project_id', 'প্রকল্প', kind: FieldKind.select, optionsFrom: 'projects', initialFrom: 'purchase.project_id'),
  FieldSpec('voucher_no', 'ভাউচার নম্বর', initialFrom: 'purchase.voucher_no'),
  FieldSpec('ledger_no', 'লেজার নম্বর', initialFrom: 'purchase.ledger_no'),
  FieldSpec('account_head', 'হিসাবের খাত', initialFrom: 'purchase.account_head'),
  FieldSpec('description', 'বিবরণ', kind: FieldKind.multiline, initialFrom: 'purchase.description'),
  FieldSpec('items', 'কেনা সম্পদ', kind: FieldKind.rows, required: true, initialFrom: 'purchase.items', columns: [
    FieldSpec('id', '', kind: FieldKind.hidden, initialFrom: 'id'),
    FieldSpec('asset_category_id', 'শ্রেণি', kind: FieldKind.select, required: true, optionsFrom: 'categories', initialFrom: 'asset_category_id'),
    FieldSpec('asset_sub_category_id', 'উপশ্রেণি', kind: FieldKind.select, optionsFrom: 'subCategories', dependsOn: 'asset_category_id', optionParent: 'asset_category_id', initialFrom: 'asset_sub_category_id'),
    FieldSpec('quantity', 'পরিমাণ', kind: FieldKind.number, required: true, min: 1, max: 100, initial: 1, initialFrom: 'quantity'),
    FieldSpec('unit_purchase_amount', 'প্রতিটির দাম', kind: FieldKind.money, required: true, min: 0, initialFrom: 'unit_purchase_amount'),
    FieldSpec('model_no', 'মডেল নম্বর', initialFrom: 'model_no'),
    FieldSpec('asset_custodian_id', 'জিম্মাদার', kind: FieldKind.select, optionsFrom: 'custodians', initialFrom: 'asset_custodian_id'),
    FieldSpec('floor_no', 'তলা', initialFrom: 'floor_no'),
    FieldSpec('room_no', 'কক্ষ', initialFrom: 'room_no'),
    FieldSpec('is_insurance', 'বিমা আছে', kind: FieldKind.toggle, initialFrom: 'is_insurance'),
    FieldSpec('is_warranty', 'ওয়ারেন্টি আছে', kind: FieldKind.toggle, initialFrom: 'is_warranty'),
    FieldSpec('is_guarantee', 'গ্যারান্টি আছে', kind: FieldKind.toggle, initialFrom: 'is_guarantee'),
    FieldSpec('photo', 'ছবি', kind: FieldKind.file, help: 'শুধু ছবি, সর্বোচ্চ ৫ মেগাবাইট।'),
  ]),
];

const _purchases = ResourceSpec(
  id: 'asset-purchases',
  title: 'সম্পদ ক্রয়',
  path: 'fixed-asset/purchases',
  icon: Icons.shopping_cart_outlined,
  permission: _view,
  listProp: 'purchases',
  titlePath: 'purchase_no',
  subtitlePaths: ['branch.name', 'vendor.name'],
  statusPath: 'purchase_type',
  amountPath: 'total_amount',
  facts: [
    ValueSpec('purchase_date', 'তারিখ', format: ValueFormat.date),
    ValueSpec('items_count', 'আইটেম', format: ValueFormat.number),
    ValueSpec('voucher_no', 'ভাউচার', format: ValueFormat.text),
  ],
  filters: [
    _branchFilter,
    FieldSpec('vendor_id', 'সরবরাহকারী', kind: FieldKind.select, optionsFrom: 'vendors'),
    FieldSpec('purchase_type', 'ক্রয়ের ধরন', kind: FieldKind.select, options: _purchaseTypes),
  ],
  detailPath: 'fixed-asset/purchases/{id}',
  detailProp: 'purchase',
  sections: [
    SectionSpec('ক্রয়ের তথ্য', values: [
      ValueSpec('purchase_date', 'তারিখ', format: ValueFormat.date),
      ValueSpec('branch.name', 'শাখা'),
      ValueSpec('vendor.name', 'সরবরাহকারী'),
      ValueSpec('project.name', 'প্রকল্প'),
      ValueSpec('voucher_no', 'ভাউচার নম্বর', format: ValueFormat.text),
      ValueSpec('ledger_no', 'লেজার নম্বর', format: ValueFormat.text),
      ValueSpec('account_head', 'হিসাবের খাত', format: ValueFormat.text),
      ValueSpec('description', 'বিবরণ', format: ValueFormat.text),
      ValueSpec('creator.name', 'লিখেছেন'),
    ]),
    SectionSpec('কেনা সম্পদ', listPath: 'items', itemTitle: 'category.name', itemValues: [
      ValueSpec('sub_category.name', 'উপশ্রেণি'),
      ValueSpec('model_no', 'মডেল', format: ValueFormat.text),
      ValueSpec('quantity', 'পরিমাণ', format: ValueFormat.number),
      ValueSpec('unit_purchase_amount', 'প্রতিটির দাম', format: ValueFormat.money),
      ValueSpec('total_amount', 'মোট', format: ValueFormat.money),
      ValueSpec('depreciation_rate', 'অবচয় হার', format: ValueFormat.percent),
      ValueSpec('custodian.name', 'জিম্মাদার'),
      ValueSpec('floor_no', 'তলা', format: ValueFormat.text),
      ValueSpec('room_no', 'কক্ষ', format: ValueFormat.text),
      ValueSpec('assets', 'তৈরি হওয়া সম্পদ'),
    ]),
  ],
  create: ActionSpec(
    id: 'create',
    label: 'নতুন ক্রয়',
    path: 'fixed-asset/purchases',
    permission: _create,
    formPath: 'fixed-asset/purchases/create',
    confirm: 'জমা দিলে প্রতিটি আইটেমের জন্য সম্পদ রেজিস্টারে সম্পদ তৈরি হবে।',
    fields: _purchaseFields,
  ),
  actions: [
    ActionSpec(id: 'edit', label: 'সম্পাদনা', icon: Icons.edit_outlined, method: 'PUT', path: 'fixed-asset/purchases/{id}', permission: _edit, formPath: 'fixed-asset/purchases/{id}/edit', fields: _purchaseFields),
    ActionSpec(
      id: 'delete',
      label: 'মুছে ফেলুন',
      icon: Icons.delete_outline,
      method: 'DELETE',
      path: 'fixed-asset/purchases/{id}',
      permission: _delete,
      destructive: true,
      closes: true,
      confirm: 'এই ক্রয় এবং এর সঙ্গে তৈরি হওয়া সব সম্পদ মুছে যাবে। এটি আর ফেরানো যাবে না।',
    ),
  ],
  keywords: 'purchase buy vendor voucher কেনা ক্রয় ভাউচার',
);

// ---------------------------------------------------------------- stock

const _stockFilters = [
  FieldSpec('asset_category_id', 'শ্রেণি', kind: FieldKind.select, optionsFrom: 'categories'),
  FieldSpec('asset_sub_category_id', 'উপশ্রেণি', kind: FieldKind.select, optionsFrom: 'subCategories'),
  FieldSpec('project_id', 'প্রকল্প', kind: FieldKind.select, optionsFrom: 'projects'),
  FieldSpec('financial_year_id', 'ক্রয়ের অর্থবছর', kind: FieldKind.select, optionsFrom: 'financialYears'),
  FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: _assetStatuses),
  FieldSpec('include_disposed', 'নিষ্পত্তি হওয়া সম্পদসহ', kind: FieldKind.toggle),
];
const _stockFacts = [
  ValueSpec('asset_count', 'সংখ্যা', format: ValueFormat.number),
  ValueSpec('purchase_total', 'ক্রয়মূল্য', format: ValueFormat.money),
];
const _stockSummary = [
  ValueSpec('totals.asset_count', 'মোট সম্পদ', format: ValueFormat.number),
  ValueSpec('totals.purchase_total', 'মোট ক্রয়মূল্য', format: ValueFormat.money),
  ValueSpec('totals.book_total', 'বর্তমান মূল্য', format: ValueFormat.money),
];

const _stockByCategory = ResourceSpec(
  id: 'asset-stock-category',
  title: 'শ্রেণি অনুযায়ী মজুদ',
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
  title: 'শাখা অনুযায়ী মজুদ',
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
  FieldSpec('financial_year_id', 'অর্থবছর', kind: FieldKind.select, optionsFrom: 'financialYears'),
  FieldSpec('year', 'বছর', kind: FieldKind.number, min: 2000, max: 2100),
  FieldSpec('month', 'মাস', kind: FieldKind.select, options: _months),
  _branchFilter,
];

/// The period shown on the list is the period the button acts on, as on the website.
const _periodFields = [
  FieldSpec('financial_year_id', 'অর্থবছর', kind: FieldKind.select, optionsFrom: 'financialYears', initialFrom: 'filters.financial_year_id'),
  FieldSpec('year', 'বছর', kind: FieldKind.number, required: true, min: 2000, max: 2100, initialFrom: 'period.year'),
  FieldSpec('month', 'মাস', kind: FieldKind.select, required: true, options: _months, initialFrom: 'period.month'),
];
const _periodBranch = FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches', initialFrom: 'filters.branch_id|scopedBranchId', help: 'খালি রাখলে সব শাখা।');

const _periodSummary = [
  ValueSpec('financialYear.label', 'অর্থবছর', format: ValueFormat.number),
  ValueSpec('period.year', 'বছর', format: ValueFormat.number),
  ValueSpec('period.month', 'মাস', format: ValueFormat.number),
];
const _entryFacts = [
  ValueSpec('period_year', 'বছর', format: ValueFormat.number),
  ValueSpec('period_month', 'মাস', format: ValueFormat.number),
  ValueSpec('book_value_after', 'এরপর মূল্য', format: ValueFormat.money),
  ValueSpec('entry_type', 'ধরন', format: ValueFormat.status),
  ValueSpec('fixed_asset.branch.name', 'শাখা'),
  ValueSpec('posted_by_user.name', 'পোস্ট করেছেন'),
  ValueSpec('notes', 'মন্তব্য', format: ValueFormat.text),
];

const _depreciationPosting = ResourceSpec(
  id: 'asset-depreciation-posting',
  title: 'মাসিক অবচয় পোস্টিং',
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
    ValueSpec('summary.posted', 'পোস্ট হয়েছে', format: ValueFormat.number),
    ValueSpec('summary.pending', 'বাকি', format: ValueFormat.number),
    ValueSpec('summary.total_amount', 'বাকি অবচয়', format: ValueFormat.money),
  ],
  filters: _periodFilters,
  pageActions: [
    ActionSpec(
      id: 'post',
      label: 'অবচয় পোস্ট করুন',
      icon: Icons.playlist_add_check,
      path: 'fixed-asset/depreciation/posting',
      permission: _edit,
      primary: true,
      when: _canPost,
      confirm: 'বাছাই করা মাসের অবচয় হিসাব হয়ে সম্পদের বর্তমান মূল্য কমবে।',
      fields: [..._periodFields, _periodBranch],
    ),
  ],
  keywords: 'depreciation posting run monthly অবচয় মাসিক',
);

const _depreciationCalculation = ResourceSpec(
  id: 'asset-depreciation-calculation',
  title: 'অবচয়ের হিসাব দেখুন',
  path: 'fixed-asset/depreciation/calculation',
  icon: Icons.calculate_outlined,
  permission: _view,
  listProp: 'rows',
  searchParam: null,
  subtitlePaths: ['manual_asset_code|asset_tag', 'branch_name'],
  amountPath: 'amount',
  facts: [
    ValueSpec('will_post', 'পোস্ট হবে', format: ValueFormat.yesNo),
    ValueSpec('skip_reason', 'বাদ পড়ার কারণ', format: ValueFormat.text),
    ValueSpec('depreciation_method', 'পদ্ধতি', format: ValueFormat.status),
    ValueSpec('depreciation_rate', 'হার', format: ValueFormat.percent),
  ],
  summary: [
    ..._periodSummary,
    ValueSpec('summary.eligible', 'হিসাবে আছে', format: ValueFormat.number),
    ValueSpec('summary.will_post', 'পোস্ট হবে', format: ValueFormat.number),
    ValueSpec('summary.skipped', 'বাদ', format: ValueFormat.number),
    ValueSpec('summary.total_amount', 'মোট অবচয়', format: ValueFormat.money),
  ],
  filters: _periodFilters,
  keywords: 'depreciation calculation preview অবচয় হিসাব',
);

const _depreciationRollback = ResourceSpec(
  id: 'asset-depreciation-rollback',
  title: 'অবচয় রোলব্যাক',
  path: 'fixed-asset/depreciation/rollback',
  icon: Icons.undo,
  permission: _edit,
  listProp: 'entries',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.manual_asset_code|fixed_asset.asset_tag'],
  amountPath: 'depreciation_amount',
  facts: _entryFacts,
  summary: [..._periodSummary, ValueSpec('entryCount', 'এন্ট্রি', format: ValueFormat.number)],
  filters: _periodFilters,
  pageActions: [
    ActionSpec(
      id: 'rollback',
      label: 'রোলব্যাক করুন',
      icon: Icons.undo,
      path: 'fixed-asset/depreciation/rollback',
      permission: _edit,
      destructive: true,
      when: _canRollback,
      confirm: 'এই মাসের স্বয়ংক্রিয় অবচয় এন্ট্রি মুছে যাবে এবং সম্পদের বর্তমান মূল্য আবার হিসাব হবে।',
      fields: [..._periodFields, _periodBranch],
    ),
  ],
  keywords: 'depreciation rollback reverse অবচয় ফেরত',
);

const _depreciationManual = ResourceSpec(
  id: 'asset-depreciation-manual',
  title: 'হাতে লেখা অবচয়',
  path: 'fixed-asset/depreciation/manual',
  icon: Icons.edit_note,
  permission: _edit,
  listProp: 'entries',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.manual_asset_code|fixed_asset.asset_tag'],
  amountPath: 'depreciation_amount',
  facts: _entryFacts,
  filters: [FieldSpec('financial_year_id', 'অর্থবছর', kind: FieldKind.select, optionsFrom: 'financialYears'), _branchFilter],
  create: ActionSpec(
    id: 'create',
    label: 'অবচয় লিখুন',
    path: 'fixed-asset/depreciation/manual',
    permission: _edit,
    confirm: 'পোস্ট করলে সম্পদের বর্তমান মূল্য কমবে।',
    fields: [
      _assetSelect,
      ..._periodFields,
      FieldSpec('depreciation_amount', 'অবচয়ের পরিমাণ', kind: FieldKind.money, required: true, min: 0.01),
      _notes,
    ],
  ),
  keywords: 'manual depreciation entry অবচয় এন্ট্রি',
);

const _depreciationSchedule = ResourceSpec(
  id: 'asset-depreciation-schedule',
  title: 'সম্পদের অবচয় তালিকা',
  path: 'fixed-assets',
  icon: Icons.event_note_outlined,
  permission: _view,
  listProp: 'assets',
  subtitlePaths: ['asset_tag', 'category.name', 'branch.name'],
  amountPath: 'book_value',
  filters: [_branchFilter, FieldSpec('asset_category_id', 'শ্রেণি', kind: FieldKind.select, optionsFrom: 'categories')],
  detailPath: 'fixed-asset/depreciation/schedule/{id}',
  detailProp: 'asset',
  sections: [
    SectionSpec('সারাংশ', values: [
      ValueSpec('purchase_cost', 'ক্রয়মূল্য', format: ValueFormat.money),
      ValueSpec('accumulated_depreciation', 'মোট অবচয়', format: ValueFormat.money),
      ValueSpec('salvage_value', 'অবশিষ্ট মূল্য', format: ValueFormat.money),
      ValueSpec('monthly_amount', 'মাসিক অবচয়', format: ValueFormat.money),
      ValueSpec('useful_life_years', 'আয়ু (বছর)', format: ValueFormat.number),
      ValueSpec('depreciation_method', 'পদ্ধতি', format: ValueFormat.status),
      ValueSpec('depreciation_rate', 'হার', format: ValueFormat.percent),
    ]),
    SectionSpec('পোস্ট হওয়া অবচয়', listPath: 'posted', itemValues: [
      ValueSpec('period_year', 'বছর', format: ValueFormat.number),
      ValueSpec('period_month', 'মাস', format: ValueFormat.number),
      ValueSpec('depreciation_amount', 'অবচয়', format: ValueFormat.money),
      ValueSpec('book_value_after', 'এরপর মূল্য', format: ValueFormat.money),
      ValueSpec('entry_type', 'ধরন', format: ValueFormat.status),
    ]),
    SectionSpec('মাসভিত্তিক হিসাব', listPath: 'projected', itemValues: [
      ValueSpec('year', 'বছর', format: ValueFormat.number),
      ValueSpec('month', 'মাস', format: ValueFormat.number),
      ValueSpec('amount', 'অবচয়', format: ValueFormat.money),
      ValueSpec('book_value', 'এরপর মূল্য', format: ValueFormat.money),
    ]),
  ],
  keywords: 'depreciation schedule projection অবচয় সূচি',
);

// ---------------------------------------------------------------- transfers

const _transferFacts = [
  ValueSpec('transfer_date', 'তারিখ', format: ValueFormat.date),
  ValueSpec('from_branch.name|from_project.name|from_custodian.name', 'আগে'),
  ValueSpec('to_branch.name|to_project.name|to_custodian.name', 'এখন'),
  ValueSpec('reason', 'কারণ', format: ValueFormat.text),
  ValueSpec('notes', 'মন্তব্য', format: ValueFormat.text),
  ValueSpec('transferred_by_user.name', 'করেছেন'),
];
const _custodianMoveFields = [
  FieldSpec('release_only', 'শুধু জিম্মা থেকে ছাড়ুন', kind: FieldKind.toggle, help: 'চালু করলে সম্পদটি কারও জিম্মায় থাকবে না।'),
  FieldSpec('to_custodian_id', 'নতুন জিম্মাদার', kind: FieldKind.select, required: true, optionsFrom: 'custodians', visibleWhen: _choosesCustodian),
];

const _branchTransfers = ResourceSpec(
  id: 'asset-branch-transfers',
  title: 'শাখা স্থানান্তর',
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
    label: 'শাখা স্থানান্তর',
    path: 'fixed-asset/transfer/branch',
    permission: _edit,
    formPath: 'fixed-asset/transfer/branch/create',
    fields: [_assetSelect, ..._branchTransferFields],
  ),
  keywords: 'branch transfer move স্থানান্তর শাখা বদল',
);

const _transferHistory = ResourceSpec(
  id: 'asset-transfer-history',
  title: 'স্থানান্তরের ইতিহাস',
  path: 'fixed-asset/transfer/history',
  icon: Icons.history,
  permission: _view,
  listProp: 'transfers',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.manual_asset_code|fixed_asset.asset_tag'],
  statusPath: 'transfer_type',
  facts: _transferFacts,
  filters: [_branchFilter, FieldSpec('transfer_type', 'ধরন', kind: FieldKind.select, options: _transferTypes)],
  pageActions: [
    ActionSpec(
      id: 'project-transfer',
      label: 'প্রকল্প বদলান',
      icon: Icons.account_tree_outlined,
      path: 'fixed-asset/transfer/project',
      permission: _edit,
      formPath: 'fixed-asset/transfer/project/create',
      fields: [
        _assetSelect,
        FieldSpec('to_project_id', 'নতুন প্রকল্প', kind: FieldKind.select, optionsFrom: 'projects', help: 'খালি রাখলে সম্পদটি কোনো প্রকল্পে থাকবে না।'),
        FieldSpec('transfer_date', 'তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
        _reasonText,
        _notes,
      ],
    ),
    ActionSpec(
      id: 'custodian-transfer',
      label: 'জিম্মাদার বদলান',
      icon: Icons.switch_account_outlined,
      path: 'fixed-asset/transfer/custodian',
      permission: _edit,
      formPath: 'fixed-asset/transfer/custodian/create',
      fields: [_assetSelect, ..._custodianMoveFields, FieldSpec('transfer_date', 'তারিখ', kind: FieldKind.date, required: true, initial: 'today'), _reasonText, _notes],
    ),
  ],
  keywords: 'transfer history project custodian স্থানান্তর প্রকল্প',
);

// ---------------------------------------------------------------- disposal

const _disposalFacts = [
  ValueSpec('disposal_method', 'ধরন', format: ValueFormat.status),
  ValueSpec('disposal_date', 'নিষ্পত্তির তারিখ', format: ValueFormat.date),
  ValueSpec('disposal_amount', 'প্রাপ্ত মূল্য', format: ValueFormat.money),
];
const _disposalSections = [
  SectionSpec('নিষ্পত্তির তথ্য', values: [
    ..._disposalFacts,
    ValueSpec('request_date', 'আবেদনের তারিখ', format: ValueFormat.date),
    ValueSpec('disposal_reason.name', 'কারণ'),
    ValueSpec('notes', 'মন্তব্য', format: ValueFormat.text),
    ValueSpec('batch_reference', 'ব্যাচ', format: ValueFormat.text),
    ValueSpec('fixed_asset.branch.name', 'শাখা'),
    ValueSpec('fixed_asset.book_value', 'বর্তমান মূল্য', format: ValueFormat.money),
    ValueSpec('requested_by_user.name', 'আবেদনকারী'),
    ValueSpec('reviewed_by_user.name', 'সিদ্ধান্ত দিয়েছেন'),
    ValueSpec('review_notes', 'সিদ্ধান্তের মন্তব্য', format: ValueFormat.text),
  ]),
];
const _disposalStatusFilter = FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: [Option('pending', 'অপেক্ষমাণ'), Option('approved', 'অনুমোদিত'), Option('rejected', 'বাতিল')]);

const _disposalRequests = ResourceSpec(
  id: 'asset-disposal-requests',
  title: 'নিষ্পত্তির আবেদন',
  path: 'fixed-asset/disposal/requests',
  icon: Icons.recycling_outlined,
  permission: _view,
  listProp: 'disposals',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.manual_asset_code|fixed_asset.asset_tag', 'disposal_reason.name'],
  statusPath: 'status',
  facts: _disposalFacts,
  sections: _disposalSections,
  summary: [ValueSpec('pendingCount', 'অপেক্ষমাণ', format: ValueFormat.number)],
  filters: [_branchFilter, _disposalStatusFilter],
  create: ActionSpec(
    id: 'create',
    label: 'নতুন আবেদন',
    path: 'fixed-asset/disposal/requests',
    permission: _edit,
    formPath: 'fixed-asset/disposal/requests/create',
    fields: [_assetSelect, ..._disposalFields, _disposalAmount, _notes, _disposalPhoto],
  ),
  actions: [
    ActionSpec(
      id: 'approve',
      label: 'অনুমোদন',
      icon: Icons.check_circle_outline,
      path: 'fixed-asset/disposal/requests/{id}/approve',
      permission: _delete,
      primary: true,
      when: _pending,
      confirm: 'অনুমোদন করলে সম্পদটি নিষ্পত্তি হয়েছে বলে চিহ্নিত হবে এবং এর মূল্য শূন্য হবে। এটি আর ফেরানো যাবে না।',
    ),
    ActionSpec(
      id: 'reject',
      label: 'বাতিল',
      icon: Icons.cancel_outlined,
      path: 'fixed-asset/disposal/requests/{id}/reject',
      permission: _delete,
      primary: true,
      destructive: true,
      when: _pending,
      confirm: 'আবেদনটি বাতিল হবে। সম্পদটি আগের মতোই থাকবে।',
      fields: [FieldSpec('review_notes', 'বাতিলের কারণ', kind: FieldKind.multiline)],
    ),
  ],
  pageActions: [
    ActionSpec(
      id: 'dispose',
      label: 'সরাসরি নিষ্পত্তি',
      icon: Icons.delete_sweep_outlined,
      path: 'fixed-asset/disposal/dispose',
      permission: _delete,
      destructive: true,
      formPath: 'fixed-asset/disposal/dispose/create',
      confirm: 'অনুমোদন ছাড়াই সম্পদটি এখনই নিষ্পত্তি হবে। এটি আর ফেরানো যাবে না।',
      fields: [_assetSelect, ..._disposalFields, _disposalAmount, _notes, _disposalPhoto],
    ),
    ActionSpec(
      id: 'batch-dispose',
      label: 'একসঙ্গে অনেক সম্পদ নিষ্পত্তি',
      icon: Icons.layers_clear_outlined,
      path: 'fixed-asset/disposal/batch',
      permission: _delete,
      destructive: true,
      formPath: 'fixed-asset/disposal/batch/create',
      confirm: 'বাছাই করা সব সম্পদ এখনই নিষ্পত্তি হবে। এটি আর ফেরানো যাবে না।',
      fields: [
        FieldSpec('fixed_asset_ids', 'সম্পদগুলো', kind: FieldKind.multiSelect, required: true, optionsFrom: 'assets'),
        ..._disposalFields,
        _notes,
      ],
    ),
  ],
  keywords: 'disposal request approve reject dispose batch নিষ্পত্তি বাতিল মাল বিক্রি',
);

const _disposalRegister = ResourceSpec(
  id: 'asset-disposal-register',
  title: 'নিষ্পত্তি রেজিস্টার',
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
  FieldSpec('sl', 'ক্রমিক', kind: FieldKind.number, required: true, min: 1, initialFrom: 'reason.sl|nextSl'),
  FieldSpec('name', 'কারণ', required: true, initialFrom: 'reason.name'),
  _reasonSort,
  _reasonActive,
];
const _reasonSort = FieldSpec('sort_order', 'সাজানোর ক্রম', kind: FieldKind.number, min: 0, initial: 0, initialFrom: 'reason.sort_order');
const _reasonActive = FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initial: true, initialFrom: 'reason.is_active');

const _disposalReasons = ResourceSpec(
  id: 'asset-disposal-reasons',
  title: 'নিষ্পত্তির কারণ',
  path: 'fixed-asset/disposal/reasons',
  icon: Icons.label_outline,
  permission: _view,
  listProp: 'reasons',
  subtitlePaths: ['code'],
  statusPath: 'is_active',
  facts: [ValueSpec('sl', 'ক্রমিক', format: ValueFormat.number), ValueSpec('disposals_count', 'ব্যবহার', format: ValueFormat.number)],
  create: ActionSpec(id: 'create', label: 'নতুন কারণ', path: 'fixed-asset/disposal/reasons', permission: _create, formPath: 'fixed-asset/disposal/reasons/create', fields: [_newCode, ..._disposalReasonFields]),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'সম্পাদনা',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'fixed-asset/disposal/reasons/{id}',
      permission: _edit,
      formPath: 'fixed-asset/disposal/reasons/{id}/edit',
      fields: [FieldSpec('code', 'কোড', required: true, initialFrom: 'reason.code'), ..._disposalReasonFields],
    ),
    ActionSpec(id: 'delete', label: 'মুছে ফেলুন', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/disposal/reasons/{id}', permission: _delete, destructive: true, when: _unusedReason, confirm: 'কারণটি তালিকা থেকে মুছে যাবে।'),
  ],
  keywords: 'disposal reason কারণ',
);

// ---------------------------------------------------------------- custodians

const _newCode = FieldSpec('code', 'কোড', help: 'খালি রাখলে নাম থেকে কোড তৈরি হবে।');

const _custodianDepartmentFields = [
  FieldSpec('name', 'বিভাগের নাম', required: true, initialFrom: 'department.name'),
  FieldSpec('sl', 'ক্রমিক', kind: FieldKind.number, min: 1, initialFrom: 'department.sl|nextSl'),
  FieldSpec('sort_order', 'সাজানোর ক্রম', kind: FieldKind.number, min: 0, initial: 0, initialFrom: 'department.sort_order'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initial: true, initialFrom: 'department.is_active'),
];
const _custodianDesignationFields = [
  FieldSpec('name', 'পদবির নাম', required: true, initialFrom: 'designation.name'),
  FieldSpec('sl', 'ক্রমিক', kind: FieldKind.number, min: 1, initialFrom: 'designation.sl|nextSl'),
  FieldSpec('sort_order', 'সাজানোর ক্রম', kind: FieldKind.number, min: 0, initial: 0, initialFrom: 'designation.sort_order'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initial: true, initialFrom: 'designation.is_active'),
];
const _custodianBranch = FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches', initialFrom: 'custodian.branch_id|scopedBranchId');
const _custodianContact = [
  FieldSpec('phone', 'ফোন', initialFrom: 'custodian.phone'),
  FieldSpec('email', 'ইমেইল', initialFrom: 'custodian.email'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initial: true, initialFrom: 'custodian.is_active'),
];
const _custodianFields = [
  // Hidden so that saving keeps the link to the employee record.
  FieldSpec('employee_id', 'কর্মী', kind: FieldKind.hidden, initialFrom: 'custodian.employee_id'),
  FieldSpec('name', 'নাম', required: true, initialFrom: 'custodian.name'),
  _custodianBranch,
  FieldSpec('asset_custodian_department_id', 'বিভাগ', kind: FieldKind.select, optionsFrom: 'departments', initialFrom: 'custodian.asset_custodian_department_id'),
  FieldSpec('asset_custodian_designation_id', 'পদবি', kind: FieldKind.select, optionsFrom: 'designations', initialFrom: 'custodian.asset_custodian_designation_id'),
  ..._custodianContact,
];

const _custodianDepartments = ResourceSpec(
  id: 'asset-custodian-departments',
  title: 'জিম্মাদারের বিভাগ',
  path: 'fixed-asset/custodian/departments',
  icon: Icons.apartment_outlined,
  permission: _view,
  listProp: 'departments',
  subtitlePaths: ['code'],
  statusPath: 'is_active',
  facts: [ValueSpec('sl', 'ক্রমিক', format: ValueFormat.number), ValueSpec('custodians_count', 'জিম্মাদার', format: ValueFormat.number)],
  filters: [_activeFilter],
  create: ActionSpec(id: 'create', label: 'নতুন বিভাগ', path: 'fixed-asset/custodian/departments', permission: _create, formPath: 'fixed-asset/custodian/departments/create', fields: [_newCode, ..._custodianDepartmentFields]),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'সম্পাদনা',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'fixed-asset/custodian/departments/{id}',
      permission: _edit,
      formPath: 'fixed-asset/custodian/departments/{id}/edit',
      fields: [FieldSpec('code', 'কোড', required: true, initialFrom: 'department.code'), ..._custodianDepartmentFields],
    ),
    ActionSpec(id: 'delete', label: 'মুছে ফেলুন', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/custodian/departments/{id}', permission: _delete, destructive: true, confirm: 'বিভাগটি মুছে যাবে। এতে জিম্মাদার থাকলে মোছা যাবে না।'),
  ],
  keywords: 'custodian department বিভাগ',
);

const _custodianDesignations = ResourceSpec(
  id: 'asset-custodian-designations',
  title: 'জিম্মাদারের পদবি',
  path: 'fixed-asset/custodian/designations',
  icon: Icons.work_outline,
  permission: _view,
  listProp: 'designations',
  subtitlePaths: ['code'],
  statusPath: 'is_active',
  facts: [ValueSpec('sl', 'ক্রমিক', format: ValueFormat.number), ValueSpec('custodians_count', 'জিম্মাদার', format: ValueFormat.number)],
  filters: [_activeFilter],
  create: ActionSpec(id: 'create', label: 'নতুন পদবি', path: 'fixed-asset/custodian/designations', permission: _create, formPath: 'fixed-asset/custodian/designations/create', fields: [_newCode, ..._custodianDesignationFields]),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'সম্পাদনা',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'fixed-asset/custodian/designations/{id}',
      permission: _edit,
      formPath: 'fixed-asset/custodian/designations/{id}/edit',
      fields: [FieldSpec('code', 'কোড', required: true, initialFrom: 'designation.code'), ..._custodianDesignationFields],
    ),
    ActionSpec(id: 'delete', label: 'মুছে ফেলুন', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/custodian/designations/{id}', permission: _delete, destructive: true, confirm: 'পদবিটি মুছে যাবে। এতে জিম্মাদার থাকলে মোছা যাবে না।'),
  ],
  keywords: 'custodian designation পদবি',
);

const _custodians = ResourceSpec(
  id: 'asset-custodians',
  title: 'জিম্মাদার',
  path: 'fixed-asset/custodian/custodians',
  icon: Icons.assignment_ind_outlined,
  permission: _view,
  listProp: 'custodians',
  subtitlePaths: ['designation.name', 'department.name', 'branch.name'],
  statusPath: 'is_active',
  facts: [
    ValueSpec('fixed_assets_count', 'সম্পদ', format: ValueFormat.number),
    ValueSpec('employee.employee_id', 'কর্মী PIN', format: ValueFormat.text),
    ValueSpec('phone', 'ফোন', format: ValueFormat.text),
    ValueSpec('email', 'ইমেইল', format: ValueFormat.text),
  ],
  filters: [_branchFilter, _activeFilter],
  create: ActionSpec(id: 'create', label: 'নতুন জিম্মাদার', path: 'fixed-asset/custodian/custodians', permission: _create, formPath: 'fixed-asset/custodian/custodians/create', fields: _custodianFields),
  pageActions: [
    ActionSpec(
      id: 'create-from-employee',
      label: 'কর্মীকে জিম্মাদার করুন',
      icon: Icons.person_add_alt,
      path: 'fixed-asset/custodian/custodians',
      permission: _create,
      formPath: 'fixed-assets/create',
      fields: [
        FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'employees'),
        FieldSpec('name', 'জিম্মাদারের নাম', required: true, help: 'তালিকায় যে নামে দেখাবে। বিভাগ ও পদবি পরে সম্পাদনা থেকে দেওয়া যাবে।'),
        FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches', initialFrom: 'scopedBranchId'),
        ..._custodianContact,
      ],
    ),
  ],
  actions: [
    ActionSpec(id: 'edit', label: 'সম্পাদনা', icon: Icons.edit_outlined, method: 'PUT', path: 'fixed-asset/custodian/custodians/{id}', permission: _edit, formPath: 'fixed-asset/custodian/custodians/{id}/edit', fields: _custodianFields),
    ActionSpec(id: 'delete', label: 'মুছে ফেলুন', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/custodian/custodians/{id}', permission: _delete, destructive: true, confirm: 'জিম্মাদারের নাম মুছে যাবে। তাঁর জিম্মায় সম্পদ থাকলে মোছা যাবে না।'),
  ],
  keywords: 'custodian keeper জিম্মাদার দায়িত্বপ্রাপ্ত',
);

const _custodianChanges = ResourceSpec(
  id: 'asset-custodian-changes',
  title: 'জিম্মাদার পরিবর্তন',
  path: 'fixed-asset/custodian/changes',
  icon: Icons.switch_account_outlined,
  permission: _view,
  listProp: 'changes',
  titlePath: 'fixed_asset.name',
  subtitlePaths: ['fixed_asset.asset_tag', 'fixed_asset.branch.name'],
  facts: [
    ValueSpec('change_date', 'তারিখ', format: ValueFormat.date),
    ValueSpec('from_custodian.name', 'আগে'),
    ValueSpec('to_custodian.name', 'এখন'),
    ValueSpec('reason', 'কারণ', format: ValueFormat.text),
    ValueSpec('notes', 'মন্তব্য', format: ValueFormat.text),
    ValueSpec('changed_by_user.name', 'করেছেন'),
  ],
  filters: [_branchFilter],
  create: ActionSpec(
    id: 'create',
    label: 'জিম্মাদার বদলান',
    path: 'fixed-asset/custodian/changes',
    permission: _edit,
    formPath: 'fixed-asset/custodian/changes/create',
    fields: [_assetSelect, ..._custodianMoveFields, FieldSpec('change_date', 'তারিখ', kind: FieldKind.date, required: true, initial: 'today'), _reasonText, _notes],
  ),
  keywords: 'custodian change release জিম্মা বদল ছাড়',
);

// ---------------------------------------------------------------- settings

const _yearFields = [
  FieldSpec('label', 'অর্থবছর', required: true, initialFrom: 'financialYear.label|suggested.label', help: 'যেমন 2026-27'),
  FieldSpec('start_date', 'শুরু', kind: FieldKind.date, required: true, initialFrom: 'financialYear.start_date|suggested.start_date'),
  FieldSpec('end_date', 'শেষ', kind: FieldKind.date, required: true, initialFrom: 'financialYear.end_date|suggested.end_date'),
  FieldSpec('is_active', 'চলতি অর্থবছর', kind: FieldKind.toggle, initialFrom: 'financialYear.is_active'),
  FieldSpec('is_closed', 'হিসাব বন্ধ', kind: FieldKind.toggle, initialFrom: 'financialYear.is_closed', help: 'বন্ধ করলে আর সম্পাদনা করা যাবে না।'),
];

const _financialYears = ResourceSpec(
  id: 'asset-financial-years',
  title: 'অর্থবছর',
  path: 'fixed-asset/settings/financial-years',
  icon: Icons.calendar_month_outlined,
  permission: _view,
  listProp: 'financialYears',
  titlePath: 'label',
  statusPath: 'is_active',
  facts: [
    ValueSpec('start_date', 'শুরু', format: ValueFormat.date),
    ValueSpec('end_date', 'শেষ', format: ValueFormat.date),
    ValueSpec('is_closed', 'হিসাব বন্ধ', format: ValueFormat.yesNo),
  ],
  summary: [ValueSpec('currentYear.label', 'চলতি অর্থবছর', format: ValueFormat.number)],
  create: ActionSpec(id: 'create', label: 'নতুন অর্থবছর', path: 'fixed-asset/settings/financial-years', permission: _create, formPath: 'fixed-asset/settings/financial-years/create', fields: _yearFields),
  actions: [
    ActionSpec(
      id: 'activate',
      label: 'চলতি করুন',
      icon: Icons.play_circle_outline,
      path: 'fixed-asset/settings/financial-years/{id}/activate',
      permission: _edit,
      primary: true,
      when: _yearCanActivate,
      confirm: 'এটি চলতি অর্থবছর হবে। আগের অর্থবছর আর চলতি থাকবে না।',
    ),
    ActionSpec(id: 'edit', label: 'সম্পাদনা', icon: Icons.edit_outlined, method: 'PUT', path: 'fixed-asset/settings/financial-years/{id}', permission: _edit, when: _yearOpen, formPath: 'fixed-asset/settings/financial-years/{id}/edit', fields: _yearFields),
    ActionSpec(id: 'delete', label: 'মুছে ফেলুন', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/settings/financial-years/{id}', permission: _delete, destructive: true, when: _yearInactive, confirm: 'অর্থবছরটি মুছে যাবে।'),
  ],
  keywords: 'financial year fiscal অর্থবছর',
);

const _vendorFields = [
  FieldSpec('name', 'প্রতিষ্ঠানের নাম', required: true, initialFrom: 'vendor.name'),
  FieldSpec('sl', 'ক্রমিক', kind: FieldKind.number, min: 1, initialFrom: 'vendor.sl|nextSl'),
  FieldSpec('contact_person', 'যোগাযোগের ব্যক্তি', initialFrom: 'vendor.contact_person'),
  FieldSpec('phone', 'ফোন', initialFrom: 'vendor.phone'),
  FieldSpec('email', 'ইমেইল', initialFrom: 'vendor.email'),
  FieldSpec('address', 'ঠিকানা', kind: FieldKind.multiline, initialFrom: 'vendor.address'),
  FieldSpec('sort_order', 'সাজানোর ক্রম', kind: FieldKind.number, min: 0, initial: 0, initialFrom: 'vendor.sort_order'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initial: true, initialFrom: 'vendor.is_active'),
];

const _vendors = ResourceSpec(
  id: 'asset-vendors',
  title: 'সরবরাহকারী',
  path: 'fixed-asset/settings/vendors',
  icon: Icons.storefront_outlined,
  permission: _view,
  listProp: 'vendors',
  subtitlePaths: ['code', 'contact_person'],
  statusPath: 'is_active',
  facts: [
    ValueSpec('phone', 'ফোন', format: ValueFormat.text),
    ValueSpec('email', 'ইমেইল', format: ValueFormat.text),
    ValueSpec('address', 'ঠিকানা', format: ValueFormat.text),
  ],
  filters: [_activeFilter],
  create: ActionSpec(id: 'create', label: 'নতুন সরবরাহকারী', path: 'fixed-asset/settings/vendors', permission: _create, formPath: 'fixed-asset/settings/vendors/create', fields: [_newCode, ..._vendorFields]),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'সম্পাদনা',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'fixed-asset/settings/vendors/{id}',
      permission: _edit,
      formPath: 'fixed-asset/settings/vendors/{id}/edit',
      fields: [FieldSpec('code', 'কোড', required: true, initialFrom: 'vendor.code'), ..._vendorFields],
    ),
    ActionSpec(id: 'delete', label: 'মুছে ফেলুন', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/settings/vendors/{id}', permission: _delete, destructive: true, confirm: 'সরবরাহকারীর তথ্য মুছে যাবে।'),
  ],
  keywords: 'vendor supplier ভেন্ডর বিক্রেতা',
);

const _categoryFields = [
  FieldSpec('name', 'শ্রেণির নাম', required: true, initialFrom: 'category.name'),
  FieldSpec('name_bn', 'বাংলা নাম', initialFrom: 'category.name_bn'),
  FieldSpec('sl', 'ক্রমিক', kind: FieldKind.number, min: 1, initialFrom: 'category.sl|nextSl'),
  FieldSpec('depreciation_method', 'অবচয় পদ্ধতি', kind: FieldKind.select, options: _depreciationMethods, initialFrom: 'category.depreciation_method'),
  FieldSpec('depreciation_rate', 'অবচয় হার (%)', kind: FieldKind.number, min: 0, max: 100, initialFrom: 'category.depreciation_rate', help: 'পূর্ণ সংখ্যা দিন।'),
  FieldSpec('default_useful_life_years', 'সাধারণ আয়ু (বছর)', kind: FieldKind.number, min: 1, max: 100, initialFrom: 'category.default_useful_life_years'),
  FieldSpec('description', 'বিবরণ', kind: FieldKind.multiline, initialFrom: 'category.description'),
  FieldSpec('sort_order', 'সাজানোর ক্রম', kind: FieldKind.number, min: 0, initial: 0, initialFrom: 'category.sort_order'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initial: true, initialFrom: 'category.is_active'),
];

const _categories = ResourceSpec(
  id: 'asset-categories',
  title: 'সম্পদের শ্রেণি',
  path: 'fixed-asset/settings/categories',
  icon: Icons.category_outlined,
  permission: _view,
  listProp: 'categories',
  titlePath: 'name_bn|name',
  subtitlePaths: ['code', 'name'],
  statusPath: 'is_active',
  facts: [
    ValueSpec('depreciation_method', 'পদ্ধতি', format: ValueFormat.status),
    ValueSpec('depreciation_rate', 'হার', format: ValueFormat.percent),
    ValueSpec('default_useful_life_years', 'আয়ু (বছর)', format: ValueFormat.number),
    ValueSpec('fixed_assets_count', 'সম্পদ', format: ValueFormat.number),
  ],
  filters: [_activeFilter],
  create: ActionSpec(id: 'create', label: 'নতুন শ্রেণি', path: 'fixed-asset/settings/categories', permission: _create, formPath: 'fixed-asset/settings/categories/create', fields: [_newCode, ..._categoryFields]),
  actions: [
    ActionSpec(
      id: 'edit',
      label: 'সম্পাদনা',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'fixed-asset/settings/categories/{id}',
      permission: _edit,
      formPath: 'fixed-asset/settings/categories/{id}/edit',
      fields: [FieldSpec('code', 'কোড', required: true, initialFrom: 'category.code'), ..._categoryFields],
    ),
    ActionSpec(id: 'delete', label: 'মুছে ফেলুন', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/settings/categories/{id}', permission: _delete, destructive: true, confirm: 'শ্রেণিটি মুছে যাবে। এতে সম্পদ থাকলে মোছা যাবে না।'),
  ],
  keywords: 'category type depreciation rate ক্যাটাগরি শ্রেণি',
);

const _subCategoryFields = [
  FieldSpec('asset_category_id', 'মূল শ্রেণি', kind: FieldKind.select, required: true, optionsFrom: 'categories', initialFrom: 'subCategory.asset_category_id'),
  FieldSpec('name', 'উপশ্রেণির নাম', required: true, initialFrom: 'subCategory.name'),
  FieldSpec('code', 'কোড', required: true, initialFrom: 'subCategory.code'),
  FieldSpec('depreciation_rate', 'অবচয় হার (%)', kind: FieldKind.number, min: 0, max: 100, initialFrom: 'subCategory.depreciation_rate', help: 'খালি রাখলে মূল শ্রেণির হার ধরা হবে।'),
  FieldSpec('sort_order', 'সাজানোর ক্রম', kind: FieldKind.number, min: 0, initial: 0, initialFrom: 'subCategory.sort_order'),
  FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initial: true, initialFrom: 'subCategory.is_active'),
];

const _subCategories = ResourceSpec(
  id: 'asset-sub-categories',
  title: 'সম্পদের উপশ্রেণি',
  path: 'fixed-asset/settings/sub-categories',
  icon: Icons.account_tree_outlined,
  permission: _view,
  listProp: 'subCategories',
  subtitlePaths: ['code', 'category.name'],
  statusPath: 'is_active',
  facts: [ValueSpec('depreciation_rate', 'অবচয় হার', format: ValueFormat.percent)],
  filters: [FieldSpec('asset_category_id', 'মূল শ্রেণি', kind: FieldKind.select, optionsFrom: 'categories'), _activeFilter],
  create: ActionSpec(id: 'create', label: 'নতুন উপশ্রেণি', path: 'fixed-asset/settings/sub-categories', permission: _create, formPath: 'fixed-asset/settings/sub-categories/create', fields: _subCategoryFields),
  actions: [
    ActionSpec(id: 'edit', label: 'সম্পাদনা', icon: Icons.edit_outlined, method: 'PUT', path: 'fixed-asset/settings/sub-categories/{id}', permission: _edit, formPath: 'fixed-asset/settings/sub-categories/{id}/edit', fields: _subCategoryFields),
    ActionSpec(id: 'delete', label: 'মুছে ফেলুন', icon: Icons.delete_outline, method: 'DELETE', path: 'fixed-asset/settings/sub-categories/{id}', permission: _delete, destructive: true, confirm: 'উপশ্রেণিটি মুছে যাবে।'),
  ],
  keywords: 'sub category উপশ্রেণি',
);

const fixedAssetModule = ModuleSpec(
  id: 'fixed-asset',
  title: 'স্থায়ী সম্পদ',
  subtitle: 'সম্পদ, ক্রয়, স্থানান্তর, অবচয় ও নিষ্পত্তি',
  icon: Icons.inventory_2_outlined,
  color: Color(0xFF7A5C2E),
  groups: [
    ModuleGroup(title: 'সম্পদ', resources: [_myAssets, _assets, _tracking, _assignments, _maintenances, _notInUse, _notInUseHistory]),
    ModuleGroup(title: 'ক্রয় ও মজুদ', resources: [_purchases, _stockByCategory, _stockByBranch]),
    ModuleGroup(title: 'স্থানান্তর ও জিম্মাদার', resources: [_branchTransfers, _transferHistory, _custodianChanges, _custodians]),
    ModuleGroup(title: 'অবচয়', resources: [_depreciationPosting, _depreciationCalculation, _depreciationSchedule, _depreciationManual, _depreciationRollback]),
    ModuleGroup(title: 'নিষ্পত্তি', resources: [_disposalRequests, _disposalRegister, _disposalReasons]),
    ModuleGroup(title: 'বিমা ও ওয়ারেন্টি', resources: [_insurance, _warranties, _guarantees]),
    ModuleGroup(title: 'সেটিংস', resources: [_financialYears, _vendors, _categories, _subCategories, _custodianDepartments, _custodianDesignations]),
  ],
);
