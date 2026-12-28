import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

/// Pieces used by several Human Resources specs. Specs are const, so tests and labels are top-level functions.

const personTitle = 'employee.name_en|employee.name_bn';

const yesNo = [Option(true, 'Yes'), Option(false, 'No')];
const activeField = FieldSpec('is_active', 'Active', kind: FieldKind.toggle, initial: true);

const requestStatuses = [
  Option('pending', 'Pending'),
  Option('approved', 'Approved'),
  Option('completed', 'Completed'),
  Option('rejected', 'Rejected'),
  Option('cancelled', 'Cancelled'),
];

/// List filters shared by transfers, promotions, demotions, confirmations and separations.
const requestFilters = [
  FieldSpec('status', 'Status', kind: FieldKind.select, options: requestStatuses),
  FieldSpec('employee_id', 'Employee', kind: FieldKind.employee, optionsFrom: 'employees'),
  FieldSpec('from_date', 'Start Date', kind: FieldKind.date),
  FieldSpec('to_date', 'End Date', kind: FieldKind.date),
];

const optionalReason = FieldSpec('reason', 'Reason', kind: FieldKind.multiline);
const requiredComments = FieldSpec('comments', 'Remarks', kind: FieldKind.multiline, required: true);
const passwordField = FieldSpec('password', 'Your Password', kind: FieldKind.password, required: true);

bool isPending(Record r) => r['status'] == 'pending';
bool isApproved(Record r) => r['status'] == 'approved';
bool isOpen(Record r) => isPending(r) || isApproved(r);
bool canApprovePending(Record r) => r['canApprove'] == true && isPending(r);
bool canEditFlag(Record r) => r['canEdit'] == true;
bool canDeleteFlag(Record r) => r['canDelete'] == true;
bool superAdminFlag(Record r) => r['isSuperAdmin'] == true;
bool superAdminOnly(Access access) => access.isSuperAdmin;

String gradeLabel(Record o) => '${o['name'] ?? o['code']}';
String stepLabel(Record o) => 'Step ${o['step_number']} · ${money(o['basic_salary'])}';
String signatureLabel(Record o) => '${readFirst(o, 'user.name|user_name') ?? ''} · ${o['comments'] ?? 'No comment'}';

const signatureSection = SectionSpec('Signatures & Comments', listPath: 'signatures', itemTitle: 'user.name|user_name', itemValues: [
  ValueSpec('stage', 'Level', format: ValueFormat.status),
  ValueSpec('action', 'Action', format: ValueFormat.status),
  ValueSpec('comments', 'Remarks'),
  ValueSpec('signed_at', 'Date', format: ValueFormat.date),
]);

/// Super admin may fix the wording of a signed comment; the signature stays with its owner.
const commentFields = [
  FieldSpec('signature', 'Whose Comment', kind: FieldKind.select, required: true, optionsFrom: 'signatures', optionLabel: signatureLabel),
  FieldSpec('comments', 'Corrected Comment', kind: FieldKind.multiline, required: true),
];

bool canCorrectComment(Record r) => superAdminFlag(r) && r['signatures'] is List && (r['signatures'] as List).isNotEmpty;

const deleteIcon = Icons.delete_outline;
const editIcon = Icons.edit_outlined;
const printIcon = Icons.print_outlined;
