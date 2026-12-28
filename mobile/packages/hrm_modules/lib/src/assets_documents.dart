import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

const _view = 'documents.view';
const _manage = 'documents.manage';
const _delete = 'documents.delete';

/// The website previews only PDF files and pictures.
bool _previewable(Record r) => const {'pdf', 'jpg', 'jpeg', 'png', 'webp', 'gif', 'svg'}.contains('${r['file_type']}'.toLowerCase());
bool _pinned(Record r) => r['is_pinned'] == true;
bool _notPinned(Record r) => !_pinned(r);
bool _emptyCategory(Record r) => r['documents_count'] == 0;

const _title = FieldSpec('title', 'শিরোনাম', required: true, initialFrom: 'title');
const _category = FieldSpec('category_id', 'বিভাগ', kind: FieldKind.select, required: true, optionsFrom: 'categories', initialFrom: 'category_id');
const _description = FieldSpec('description', 'বিবরণ', kind: FieldKind.multiline, initialFrom: 'description');
const _pin = FieldSpec('is_pinned', 'সবার উপরে রাখুন', kind: FieldKind.toggle, initialFrom: 'is_pinned');

const _documents = ResourceSpec(
  id: 'documents',
  title: 'ডকুমেন্ট',
  path: 'sections/documents',
  icon: Icons.description_outlined,
  permission: _view,
  listProp: 'documents',
  titlePath: 'title',
  subtitlePaths: ['category.name', 'file_name'],
  facts: [
    ValueSpec('is_pinned', 'পিন করা', format: ValueFormat.yesNo),
    ValueSpec('formatted_file_size', 'আকার', format: ValueFormat.text),
    ValueSpec('created_at', 'আপলোড', format: ValueFormat.date),
    ValueSpec('download_count', 'ডাউনলোড', format: ValueFormat.number),
  ],
  sections: [
    SectionSpec('ফাইলের তথ্য', values: [
      ValueSpec('description', 'বিবরণ', format: ValueFormat.text),
      ValueSpec('file_name', 'ফাইল', format: ValueFormat.text),
      ValueSpec('formatted_file_size', 'আকার', format: ValueFormat.text),
      ValueSpec('category.name', 'বিভাগ'),
      ValueSpec('is_pinned', 'পিন করা', format: ValueFormat.yesNo),
      ValueSpec('uploader.name', 'আপলোড করেছেন'),
      ValueSpec('created_at', 'আপলোডের সময়', format: ValueFormat.dateTime),
      ValueSpec('download_count', 'ডাউনলোড', format: ValueFormat.number),
    ]),
  ],
  filters: [
    FieldSpec('category_id', 'বিভাগ', kind: FieldKind.select, optionsFrom: 'categories'),
    FieldSpec('file_type', 'ফাইলের ধরন', kind: FieldKind.select, options: [
      Option('pdf', 'PDF'),
      Option('docx', 'Word (docx)'),
      Option('xlsx', 'Excel (xlsx)'),
      Option('pptx', 'PowerPoint (pptx)'),
      Option('zip', 'ZIP'),
    ]),
    FieldSpec('pinned_only', 'শুধু পিন করা', kind: FieldKind.toggle),
  ],
  create: ActionSpec(
    id: 'upload',
    label: 'আপলোড',
    icon: Icons.upload_file,
    path: 'documents',
    permission: _manage,
    fields: [
      FieldSpec('title', 'শিরোনাম', required: true),
      FieldSpec('category_id', 'বিভাগ', kind: FieldKind.select, required: true, optionsFrom: 'categories'),
      FieldSpec('file', 'ফাইল', kind: FieldKind.file, required: true, help: 'সর্বোচ্চ ৫০ মেগাবাইট।'),
      FieldSpec('description', 'বিবরণ', kind: FieldKind.multiline),
      FieldSpec('is_pinned', 'সবার উপরে রাখুন', kind: FieldKind.toggle),
    ],
  ),
  actions: [
    ActionSpec(id: 'preview', label: 'দেখুন', icon: Icons.visibility_outlined, method: 'GET', path: 'documents/{id}/preview', permission: _view, primary: true, download: true, when: _previewable),
    ActionSpec(id: 'download', label: 'ডাউনলোড', icon: Icons.download_outlined, method: 'GET', path: 'documents/{id}/download', permission: _view, primary: true, download: true),
    ActionSpec(
      id: 'edit',
      label: 'সম্পাদনা',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'documents/{id}',
      permission: _delete,
      formPath: 'sections/documents',
      fields: [_title, _category, _description, FieldSpec('file', 'নতুন ফাইল', kind: FieldKind.file, help: 'না দিলে আগের ফাইলই থাকবে।'), _pin],
    ),
    ActionSpec(id: 'pin', label: 'পিন করুন', icon: Icons.push_pin_outlined, path: 'documents/{id}/toggle-pin', permission: _delete, when: _notPinned, confirm: 'ডকুমেন্টটি সবার তালিকার উপরে থাকবে।'),
    ActionSpec(id: 'unpin', label: 'পিন তুলে নিন', icon: Icons.push_pin, path: 'documents/{id}/toggle-pin', permission: _delete, when: _pinned, confirm: 'ডকুমেন্টটি আর তালিকার উপরে থাকবে না।'),
    ActionSpec(id: 'delete', label: 'মুছে ফেলুন', icon: Icons.delete_outline, method: 'DELETE', path: 'documents/{id}', permission: _delete, destructive: true, confirm: 'ডকুমেন্ট ও ফাইলটি স্থায়ীভাবে মুছে যাবে।'),
  ],
  summary: [
    ValueSpec('stats.total_documents', 'ডকুমেন্ট', format: ValueFormat.number),
    ValueSpec('stats.total_pinned', 'পিন করা', format: ValueFormat.number),
    ValueSpec('stats.total_downloads', 'ডাউনলোড', format: ValueFormat.number),
  ],
  keywords: 'document file policy form circular নথি ফাইল নীতিমালা ফরম',
);

const _categories = ResourceSpec(
  id: 'document-categories',
  title: 'ডকুমেন্টের বিভাগ',
  path: 'sections/documents',
  icon: Icons.folder_outlined,
  permission: _manage,
  listProp: 'categories',
  searchParam: null,
  subtitlePaths: ['description'],
  facts: [ValueSpec('documents_count', 'ডকুমেন্ট', format: ValueFormat.number)],
  create: ActionSpec(
    id: 'create',
    label: 'নতুন বিভাগ',
    path: 'document-categories',
    permission: _manage,
    fields: [FieldSpec('name', 'বিভাগের নাম', required: true), FieldSpec('description', 'বিবরণ', kind: FieldKind.multiline)],
  ),
  actions: [
    ActionSpec(id: 'delete', label: 'মুছে ফেলুন', icon: Icons.delete_outline, method: 'DELETE', path: 'document-categories/{id}', permission: _manage, destructive: true, when: _emptyCategory, confirm: 'বিভাগটি মুছে যাবে।'),
  ],
  keywords: 'category folder বিভাগ ফোল্ডার',
);

const documentsModule = ModuleSpec(
  id: 'documents',
  title: 'ডকুমেন্ট',
  subtitle: 'নীতিমালা, ফরম ও দাপ্তরিক ফাইল',
  icon: Icons.folder_copy_outlined,
  color: Color(0xFF7B4F79),
  groups: [
    ModuleGroup(title: 'ডকুমেন্ট', resources: [_documents, _categories]),
  ],
);
