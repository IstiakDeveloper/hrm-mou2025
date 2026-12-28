import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

/// Pieces used by several Human Resources specs. Specs are const, so tests and labels are top-level functions.

const personTitle = 'employee.name_bn|employee.name_en';

const yesNo = [Option(true, 'হ্যাঁ'), Option(false, 'না')];
const activeField = FieldSpec('is_active', 'সক্রিয়', kind: FieldKind.toggle, initial: true);

const requestStatuses = [
  Option('pending', 'অপেক্ষমাণ'),
  Option('approved', 'অনুমোদিত'),
  Option('completed', 'সম্পন্ন'),
  Option('rejected', 'বাতিল'),
  Option('cancelled', 'প্রত্যাহার'),
];

/// List filters shared by transfers, promotions, demotions, confirmations and separations.
const requestFilters = [
  FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: requestStatuses),
  FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, optionsFrom: 'employees'),
  FieldSpec('from_date', 'শুরুর তারিখ', kind: FieldKind.date),
  FieldSpec('to_date', 'শেষ তারিখ', kind: FieldKind.date),
];

const optionalReason = FieldSpec('reason', 'কারণ', kind: FieldKind.multiline);
const requiredComments = FieldSpec('comments', 'মন্তব্য', kind: FieldKind.multiline, required: true);
const passwordField = FieldSpec('password', 'আপনার পাসওয়ার্ড', kind: FieldKind.password, required: true);

bool isPending(Record r) => r['status'] == 'pending';
bool isApproved(Record r) => r['status'] == 'approved';
bool isOpen(Record r) => isPending(r) || isApproved(r);
bool canApprovePending(Record r) => r['canApprove'] == true && isPending(r);
bool canEditFlag(Record r) => r['canEdit'] == true;
bool canDeleteFlag(Record r) => r['canDelete'] == true;
bool superAdminFlag(Record r) => r['isSuperAdmin'] == true;
bool superAdminOnly(Access access) => access.isSuperAdmin;

String gradeLabel(Record o) => '${o['name'] ?? o['code']}';
String stepLabel(Record o) => 'ধাপ ${bn(o['step_number'])} · ${money(o['basic_salary'])}';
String signatureLabel(Record o) => '${readFirst(o, 'user.name|user_name') ?? ''} · ${o['comments'] ?? 'মন্তব্য নেই'}';

const signatureSection = SectionSpec('স্বাক্ষর ও মন্তব্য', listPath: 'signatures', itemTitle: 'user.name|user_name', itemValues: [
  ValueSpec('stage', 'স্তর', format: ValueFormat.status),
  ValueSpec('action', 'কাজ', format: ValueFormat.status),
  ValueSpec('comments', 'মন্তব্য'),
  ValueSpec('signed_at', 'তারিখ', format: ValueFormat.date),
]);

/// Super admin may fix the wording of a signed comment; the signature stays with its owner.
const commentFields = [
  FieldSpec('signature', 'কার মন্তব্য', kind: FieldKind.select, required: true, optionsFrom: 'signatures', optionLabel: signatureLabel),
  FieldSpec('comments', 'সংশোধিত মন্তব্য', kind: FieldKind.multiline, required: true),
];

bool canCorrectComment(Record r) => superAdminFlag(r) && r['signatures'] is List && (r['signatures'] as List).isNotEmpty;

const deleteIcon = Icons.delete_outline;
const editIcon = Icons.edit_outlined;
const printIcon = Icons.print_outlined;
