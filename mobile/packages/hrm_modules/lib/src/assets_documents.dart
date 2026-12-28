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

const _title = FieldSpec('title', 'Title', required: true, initialFrom: 'title');
const _category = FieldSpec('category_id', 'Category', kind: FieldKind.select, required: true, optionsFrom: 'categories', initialFrom: 'category_id');
const _description = FieldSpec('description', 'Description', kind: FieldKind.multiline, initialFrom: 'description');
const _pin = FieldSpec('is_pinned', 'Pin to top', kind: FieldKind.toggle, initialFrom: 'is_pinned');

const _documents = ResourceSpec(
  id: 'documents',
  title: 'Documents',
  path: 'sections/documents',
  icon: Icons.description_outlined,
  permission: _view,
  listProp: 'documents',
  titlePath: 'title',
  subtitlePaths: ['category.name', 'file_name'],
  facts: [
    ValueSpec('is_pinned', 'Pinned', format: ValueFormat.yesNo),
    ValueSpec('formatted_file_size', 'Size', format: ValueFormat.text),
    ValueSpec('created_at', 'Upload', format: ValueFormat.date),
    ValueSpec('download_count', 'Downloads', format: ValueFormat.number),
  ],
  sections: [
    SectionSpec('File Details', values: [
      ValueSpec('description', 'Description', format: ValueFormat.text),
      ValueSpec('file_name', 'File', format: ValueFormat.text),
      ValueSpec('formatted_file_size', 'Size', format: ValueFormat.text),
      ValueSpec('category.name', 'Category'),
      ValueSpec('is_pinned', 'Pinned', format: ValueFormat.yesNo),
      ValueSpec('uploader.name', 'Uploaded By'),
      ValueSpec('created_at', 'Uploaded At', format: ValueFormat.dateTime),
      ValueSpec('download_count', 'Downloads', format: ValueFormat.number),
    ]),
  ],
  filters: [
    FieldSpec('category_id', 'Category', kind: FieldKind.select, optionsFrom: 'categories'),
    FieldSpec('file_type', 'File Type', kind: FieldKind.select, options: [
      Option('pdf', 'PDF'),
      Option('docx', 'Word (docx)'),
      Option('xlsx', 'Excel (xlsx)'),
      Option('pptx', 'PowerPoint (pptx)'),
      Option('zip', 'ZIP'),
    ]),
    FieldSpec('pinned_only', 'Pinned only', kind: FieldKind.toggle),
  ],
  create: ActionSpec(
    id: 'upload',
    label: 'Upload',
    icon: Icons.upload_file,
    path: 'documents',
    permission: _manage,
    fields: [
      FieldSpec('title', 'Title', required: true),
      FieldSpec('category_id', 'Category', kind: FieldKind.select, required: true, optionsFrom: 'categories'),
      FieldSpec('file', 'File', kind: FieldKind.file, required: true, help: 'Maximum 50 MB.'),
      FieldSpec('description', 'Description', kind: FieldKind.multiline),
      FieldSpec('is_pinned', 'Pin to top', kind: FieldKind.toggle),
    ],
  ),
  actions: [
    ActionSpec(id: 'preview', label: 'View', icon: Icons.visibility_outlined, method: 'GET', path: 'documents/{id}/preview', permission: _view, primary: true, download: true, when: _previewable),
    ActionSpec(id: 'download', label: 'Downloads', icon: Icons.download_outlined, method: 'GET', path: 'documents/{id}/download', permission: _view, primary: true, download: true),
    ActionSpec(
      id: 'edit',
      label: 'Edit',
      icon: Icons.edit_outlined,
      method: 'PUT',
      path: 'documents/{id}',
      permission: _delete,
      formPath: 'sections/documents',
      fields: [_title, _category, _description, FieldSpec('file', 'New File', kind: FieldKind.file, help: 'If not provided, the current file is kept.'), _pin],
    ),
    ActionSpec(id: 'pin', label: 'Pin', icon: Icons.push_pin_outlined, path: 'documents/{id}/toggle-pin', permission: _delete, when: _notPinned, confirm: 'The document will stay at the top of the list for everyone.'),
    ActionSpec(id: 'unpin', label: 'Unpin', icon: Icons.push_pin, path: 'documents/{id}/toggle-pin', permission: _delete, when: _pinned, confirm: 'The document will no longer stay at the top of the list.'),
    ActionSpec(id: 'delete', label: 'Delete', icon: Icons.delete_outline, method: 'DELETE', path: 'documents/{id}', permission: _delete, destructive: true, confirm: 'The document and its file will be permanently deleted.'),
  ],
  summary: [
    ValueSpec('stats.total_documents', 'Documents', format: ValueFormat.number),
    ValueSpec('stats.total_pinned', 'Pinned', format: ValueFormat.number),
    ValueSpec('stats.total_downloads', 'Downloads', format: ValueFormat.number),
  ],
  keywords: 'document file policy form circular নথি ফাইল নীতিমালা ফরম',
);

const _categories = ResourceSpec(
  id: 'document-categories',
  title: 'Document Categories',
  path: 'sections/documents',
  icon: Icons.folder_outlined,
  permission: _manage,
  listProp: 'categories',
  searchParam: null,
  subtitlePaths: ['description'],
  facts: [ValueSpec('documents_count', 'Documents', format: ValueFormat.number)],
  create: ActionSpec(
    id: 'create',
    label: 'New Category',
    path: 'document-categories',
    permission: _manage,
    fields: [FieldSpec('name', 'Category Name', required: true), FieldSpec('description', 'Description', kind: FieldKind.multiline)],
  ),
  actions: [
    ActionSpec(id: 'delete', label: 'Delete', icon: Icons.delete_outline, method: 'DELETE', path: 'document-categories/{id}', permission: _manage, destructive: true, when: _emptyCategory, confirm: 'The category will be deleted.'),
  ],
  keywords: 'category folder বিভাগ ফোল্ডার',
);

const documentsModule = ModuleSpec(
  id: 'documents',
  title: 'Documents',
  subtitle: 'Policies, forms and official files',
  icon: Icons.folder_copy_outlined,
  color: Color(0xFF7B4F79),
  groups: [
    ModuleGroup(title: 'Documents', resources: [_documents, _categories]),
  ],
);
