import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'hr_shared.dart';

// Shared by the four evaluations ---------------------------------------------

const _statuses = [
  Option('draft', 'খসড়া'),
  Option('submitted_to_rm', 'আঞ্চলিক ব্যবস্থাপকের কাছে'),
  Option('submitted_to_zm', 'জোনাল ব্যবস্থাপকের কাছে'),
  Option('submitted_to_director', 'পরিচালকের কাছে'),
  Option('submitted_to_director_fa', 'পরিচালকের (অর্থ) কাছে'),
  Option('submitted_to_hr', 'এইচআরের কাছে'),
  Option('submitted_to_ed', 'নির্বাহী পরিচালকের কাছে'),
  Option('approved', 'অনুমোদিত'),
  Option('rejected', 'বাতিল'),
];

const _forms = [
  Option('officer_abm', 'ফরম ক: অফিসার ও সহকারী ব্যবস্থাপক'),
  Option('accountant', 'ফরম খ: হিসাবরক্ষক'),
  Option('bm_and_above', 'ফরম গ: শাখা ব্যবস্থাপক ও তদূর্ধ্ব'),
];

const _grades = [
  Option('excellent', 'অসাধারণ (৮৫ বা বেশি)'),
  Option('very_good', 'খুব ভালো (৬৫ থেকে ৮৪)'),
  Option('good', 'ভালো (৫০ থেকে ৬৪)'),
  Option('not_satisfactory', 'সন্তোষজনক নয় (৫০-এর কম)'),
];

const _filters = [
  FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: _statuses),
  FieldSpec('form_type', 'ফরম', kind: FieldKind.select, options: _forms),
  FieldSpec('month', 'মাস', kind: FieldKind.month),
];

const _placeFilters = [
  ..._filters,
  FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches'),
  FieldSpec('zone_id', 'জোন', kind: FieldKind.select, optionsFrom: 'zones'),
];

bool _flag(Record r, String key) => r[key] == true;
bool _canSubmit(Record r) => _flag(r, 'canSubmit');
bool _canSendBack(Record r) => _flag(r, 'canSendBack');
bool _atHr(Record r) => _flag(r, 'canApprove') && r['status'] == 'submitted_to_hr';
bool _atEd(Record r) => _flag(r, 'canApprove') && r['status'] == 'submitted_to_ed';
bool _atReviewer(Record r) => _flag(r, 'canApprove') && !_atHr(r) && !_atEd(r);
bool _canReset(Record r) => superAdminFlag(r) && r['status'] != 'draft';

const _resetFields = [
  FieldSpec('reason', 'রিসেটের কারণ', kind: FieldKind.multiline, required: true),
  passwordField,
];

const _submitText = 'দাখিলের পর মূল্যায়নটি পরের পর্যালোচকের কাছে যাবে। কোনো ঘর খালি থাকলে দাখিল হবে না।';
const _resetText = 'সব স্বাক্ষর মুছে মূল্যায়নটি দাখিলকারীর খসড়ায় ফিরে যাবে।';
const _deleteText = 'মূল্যায়নটি স্থায়ীভাবে মুছে যাবে।';

const _totalField = FieldSpec('total_score', 'মোট নম্বর', kind: FieldKind.number, required: true, min: 0, max: 100, initialFrom: 'evaluation.total_score', help: 'নিচের সব নম্বরের যোগফল লিখুন। কোনো নম্বর বদলালে এটিও বদলান।');
const _gradeField = FieldSpec('calculated_grade', 'মান', kind: FieldKind.select, required: true, options: _grades, initialFrom: 'evaluation.calculated_grade');

String _criterion(Record o) => '${o['criteria_name'] ?? o['name_bn'] ?? o['name_en']} (পূর্ণ নম্বর ${bn(o['max_score'])})';

/// Saved score lines. Keys, names and full marks travel unseen so the paper keeps its wording.
const _scoreField = FieldSpec('scores', 'নম্বর', kind: FieldKind.rows, required: true, initialFrom: 'evaluation.scores', columns: [
  FieldSpec('section_key', '', kind: FieldKind.hidden, initialFrom: 'section_key'),
  FieldSpec('section_name', '', kind: FieldKind.hidden, initialFrom: 'section_name'),
  FieldSpec('criteria_name', '', kind: FieldKind.hidden, initialFrom: 'criteria_name'),
  FieldSpec('max_score', '', kind: FieldKind.hidden, initialFrom: 'max_score'),
  FieldSpec('entered', '', kind: FieldKind.hidden, initial: true),
  FieldSpec('criteria_key', 'বিষয়', kind: FieldKind.select, required: true, optionsFrom: 'evaluation.scores', optionValue: 'criteria_key', optionLabel: _criterion, initialFrom: 'criteria_key'),
  FieldSpec('obtained_score', 'প্রাপ্ত নম্বর', kind: FieldKind.number, required: true, min: 0, initialFrom: 'obtained_score'),
]);

const _writtenFields = [
  FieldSpec('strengths', 'শক্তি ও দক্ষতা', kind: FieldKind.multiline, required: true, initialFrom: 'evaluation.strengths'),
  FieldSpec('weaknesses', 'দুর্বলতা', kind: FieldKind.multiline, required: true, initialFrom: 'evaluation.weaknesses'),
  FieldSpec('training_need', 'প্রশিক্ষণের প্রয়োজন', kind: FieldKind.multiline, required: true, initialFrom: 'evaluation.training_need'),
];

const _educationFields = [
  FieldSpec('education_at_joining', 'যোগদানের সময় শিক্ষাগত যোগ্যতা', required: true, initialFrom: 'evaluation.education_at_joining'),
  FieldSpec('education_current', 'বর্তমান শিক্ষাগত যোগ্যতা', required: true, initialFrom: 'evaluation.education_current'),
];

const _closingMonth = FieldSpec('closing_month', 'ক্লোজিং মাস', required: true, initialFrom: 'evaluation.closing_month', help: 'যেমন: November 2026');
const _cashier = FieldSpec('has_cashier', 'শাখায় ক্যাশিয়ার আছে', kind: FieldKind.toggle, initialFrom: 'evaluation.has_cashier');

const _promotionOperations = [
  FieldSpec('members_count', 'সদস্য (জন)', kind: FieldKind.number, required: true, initialFrom: 'evaluation.members_count'),
  FieldSpec('borrowers_count', 'ঋণী (জন)', kind: FieldKind.number, required: true, initialFrom: 'evaluation.borrowers_count'),
  FieldSpec('loan_balance', 'ঋণ স্থিতি', kind: FieldKind.money, required: true, initialFrom: 'evaluation.loan_balance'),
  FieldSpec('savings_balance', 'সঞ্চয় স্থিতি', kind: FieldKind.money, required: true, initialFrom: 'evaluation.savings_balance'),
  FieldSpec('overdue_borrowers', 'বকেয়া সদস্য (জন)', kind: FieldKind.number, required: true, initialFrom: 'evaluation.overdue_borrowers'),
  FieldSpec('overdue_amount', 'বকেয়া টাকা', kind: FieldKind.money, required: true, initialFrom: 'evaluation.overdue_amount'),
  FieldSpec('otr_pct', 'OTR (%)', kind: FieldKind.number, required: true, initialFrom: 'evaluation.otr_pct'),
  FieldSpec('par_pct', 'PAR (%)', kind: FieldKind.number, required: true, initialFrom: 'evaluation.par_pct'),
];

const _operationFields = [
  FieldSpec('joining_members_count', 'যোগদানের সময় সদস্য (জন)', kind: FieldKind.number, initialFrom: 'evaluation.joining_members_count'),
  FieldSpec('joining_borrowers_count', 'যোগদানের সময় ঋণী (জন)', kind: FieldKind.number, initialFrom: 'evaluation.joining_borrowers_count'),
  FieldSpec('joining_loan_balance', 'যোগদানের সময় ঋণ স্থিতি', kind: FieldKind.money, initialFrom: 'evaluation.joining_loan_balance'),
  FieldSpec('joining_savings_balance', 'যোগদানের সময় সঞ্চয় স্থিতি', kind: FieldKind.money, initialFrom: 'evaluation.joining_savings_balance'),
  FieldSpec('joining_overdue_borrowers', 'যোগদানের সময় বকেয়া সদস্য (জন)', kind: FieldKind.number, initialFrom: 'evaluation.joining_overdue_borrowers'),
  FieldSpec('joining_overdue_amount', 'যোগদানের সময় বকেয়া টাকা', kind: FieldKind.money, initialFrom: 'evaluation.joining_overdue_amount'),
  FieldSpec('joining_otr_pct', 'যোগদানের সময় OTR (%)', kind: FieldKind.number, initialFrom: 'evaluation.joining_otr_pct'),
  FieldSpec('joining_par_pct', 'যোগদানের সময় PAR (%)', kind: FieldKind.number, initialFrom: 'evaluation.joining_par_pct'),
  FieldSpec('closing_members_count', 'ক্লোজিং সদস্য (জন)', kind: FieldKind.number, required: true, initialFrom: 'evaluation.closing_members_count'),
  FieldSpec('closing_borrowers_count', 'ক্লোজিং ঋণী (জন)', kind: FieldKind.number, required: true, initialFrom: 'evaluation.closing_borrowers_count'),
  FieldSpec('closing_loan_balance', 'ক্লোজিং ঋণ স্থিতি', kind: FieldKind.money, required: true, initialFrom: 'evaluation.closing_loan_balance'),
  FieldSpec('closing_savings_balance', 'ক্লোজিং সঞ্চয় স্থিতি', kind: FieldKind.money, required: true, initialFrom: 'evaluation.closing_savings_balance'),
  FieldSpec('closing_overdue_borrowers', 'ক্লোজিং বকেয়া সদস্য (জন)', kind: FieldKind.number, required: true, initialFrom: 'evaluation.closing_overdue_borrowers'),
  FieldSpec('closing_overdue_amount', 'ক্লোজিং বকেয়া টাকা', kind: FieldKind.money, required: true, initialFrom: 'evaluation.closing_overdue_amount'),
  FieldSpec('closing_otr_pct', 'ক্লোজিং OTR (%)', kind: FieldKind.number, required: true, initialFrom: 'evaluation.closing_otr_pct'),
  FieldSpec('closing_par_pct', 'ক্লোজিং PAR (%)', kind: FieldKind.number, required: true, initialFrom: 'evaluation.closing_par_pct'),
];

const _hrFields = [
  FieldSpec('hr_financial_irregularity', 'আর্থিক অনিয়ম আছে কি?', kind: FieldKind.select, required: true, options: yesNo, initialFrom: 'hr_financial_irregularity'),
  FieldSpec('hr_disciplinary_action', 'শৃঙ্খলামূলক ব্যবস্থা আছে কি?', kind: FieldKind.select, required: true, options: yesNo, initialFrom: 'hr_disciplinary_action'),
  FieldSpec('hr_audit_objection', 'নিরীক্ষা আপত্তি আছে কি?', kind: FieldKind.select, required: true, options: yesNo, initialFrom: 'hr_audit_objection'),
  FieldSpec('hr_leave_without_pay', 'বিনা বেতনে ছুটি আছে কি?', kind: FieldKind.select, required: true, options: yesNo, initialFrom: 'hr_leave_without_pay'),
];

const _hrValues = SectionSpec('এইচআর যাচাই', values: [
  ValueSpec('hr_financial_irregularity', 'আর্থিক অনিয়ম'),
  ValueSpec('hr_disciplinary_action', 'শৃঙ্খলামূলক ব্যবস্থা'),
  ValueSpec('hr_audit_objection', 'নিরীক্ষা আপত্তি'),
  ValueSpec('hr_leave_without_pay', 'বিনা বেতনে ছুটি'),
]);

const _scoreSection = SectionSpec('নম্বর', listPath: 'scores', itemTitle: 'criteria_name', itemValues: [
  ValueSpec('section_name', 'অংশ'),
  ValueSpec('max_score', 'পূর্ণ নম্বর'),
  ValueSpec('obtained_score', 'প্রাপ্ত নম্বর'),
]);

const _writtenSection = SectionSpec('লিখিত মূল্যায়ন', values: [
  ValueSpec('strengths', 'শক্তি ও দক্ষতা'),
  ValueSpec('weaknesses', 'দুর্বলতা'),
  ValueSpec('training_need', 'প্রশিক্ষণের প্রয়োজন'),
  ValueSpec('other_remarks', 'অন্যান্য মন্তব্য'),
]);

const _operationSection = SectionSpec('কাজের অবস্থা', values: [
  ValueSpec('closing_month', 'ক্লোজিং মাস'),
  ValueSpec('joining_members_count', 'যোগদানের সময় সদস্য (জন)'),
  ValueSpec('joining_borrowers_count', 'যোগদানের সময় ঋণী (জন)'),
  ValueSpec('joining_loan_balance', 'যোগদানের সময় ঋণ স্থিতি', format: ValueFormat.money),
  ValueSpec('joining_savings_balance', 'যোগদানের সময় সঞ্চয় স্থিতি', format: ValueFormat.money),
  ValueSpec('joining_overdue_borrowers', 'যোগদানের সময় বকেয়া সদস্য (জন)'),
  ValueSpec('joining_overdue_amount', 'যোগদানের সময় বকেয়া টাকা', format: ValueFormat.money),
  ValueSpec('joining_otr_pct', 'যোগদানের সময় OTR (%)'),
  ValueSpec('joining_par_pct', 'যোগদানের সময় PAR (%)'),
  ValueSpec('closing_members_count', 'ক্লোজিং সদস্য (জন)'),
  ValueSpec('closing_borrowers_count', 'ক্লোজিং ঋণী (জন)'),
  ValueSpec('closing_loan_balance', 'ক্লোজিং ঋণ স্থিতি', format: ValueFormat.money),
  ValueSpec('closing_savings_balance', 'ক্লোজিং সঞ্চয় স্থিতি', format: ValueFormat.money),
  ValueSpec('closing_overdue_borrowers', 'ক্লোজিং বকেয়া সদস্য (জন)'),
  ValueSpec('closing_overdue_amount', 'ক্লোজিং বকেয়া টাকা', format: ValueFormat.money),
  ValueSpec('closing_otr_pct', 'ক্লোজিং OTR (%)'),
  ValueSpec('closing_par_pct', 'ক্লোজিং PAR (%)'),
]);

// Promotion evaluation -------------------------------------------------------

const _promotionChoices = [
  Option('recommended', 'পদোন্নতির সুপারিশ'),
  Option('consider_later', 'পরে বিবেচনা করা যায়'),
  Option('not_suitable', 'উপযুক্ত নন'),
];

bool _considersLater(Record v) => v['recommendation_status'] == 'consider_later';

const _promotionDecision = [
  FieldSpec('recommendation_status', 'সুপারিশ', kind: FieldKind.select, required: true, options: _promotionChoices, initialFrom: 'recommendation_status|evaluation.recommendation_status'),
  FieldSpec('consider_after_months', 'কত মাস পর বিবেচনা', kind: FieldKind.number, required: true, min: 1, visibleWhen: _considersLater, initialFrom: 'consider_after_months|evaluation.consider_after_months'),
];

const promotionEvaluations = ResourceSpec(
  id: 'promotion-evaluations',
  title: 'পদোন্নতি মূল্যায়ন',
  path: 'promotion-evaluations',
  icon: Icons.stars_outlined,
  permission: 'promotion-evaluations.view',
  listProp: 'evaluations',
  titlePath: personTitle,
  subtitlePaths: ['employee.pin', 'employee.designation.name', 'employee.branch.name'],
  statusPath: 'status',
  facts: [ValueSpec('total_score', 'মোট নম্বর'), ValueSpec('calculated_grade', 'মান', format: ValueFormat.status)],
  filters: _filters,
  detailPath: 'promotion-evaluations/{id}',
  detailProp: 'evaluation',
  sections: [
    SectionSpec('মূল্যায়নের তথ্য', values: [
      ValueSpec('currentStageLabel', 'এখন যেখানে আছে'),
      ValueSpec('sentBackReason', 'ফেরতের কারণ'),
      ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
      ValueSpec('branch.name', 'শাখা'),
      ValueSpec('total_score', 'মোট নম্বর'),
      ValueSpec('calculated_grade', 'মান', format: ValueFormat.status),
      ValueSpec('recommendation_status', 'সুপারিশ', format: ValueFormat.status),
      ValueSpec('consider_after_months', 'কত মাস পর বিবেচনা'),
      ValueSpec('current_station_joining_date', 'বর্তমান কর্মস্থলে যোগদান', format: ValueFormat.date),
      ValueSpec('service_length_current_post', 'বর্তমান পদে চাকরিকাল'),
      ValueSpec('education_at_joining', 'যোগদানের সময় শিক্ষা'),
      ValueSpec('education_current', 'বর্তমান শিক্ষা'),
      ValueSpec('initiator.name', 'দাখিলকারী'),
    ]),
    SectionSpec('কাজের অবস্থা', values: [
      ValueSpec('closing_month', 'ক্লোজিং মাস'),
  ValueSpec('members_count', 'সদস্য (জন)'),
  ValueSpec('borrowers_count', 'ঋণী (জন)'),
  ValueSpec('loan_balance', 'ঋণ স্থিতি', format: ValueFormat.money),
  ValueSpec('savings_balance', 'সঞ্চয় স্থিতি', format: ValueFormat.money),
  ValueSpec('overdue_borrowers', 'বকেয়া সদস্য (জন)'),
  ValueSpec('overdue_amount', 'বকেয়া টাকা', format: ValueFormat.money),
  ValueSpec('otr_pct', 'OTR (%)'),
  ValueSpec('par_pct', 'PAR (%)'),
    ]),
    _scoreSection,
    _writtenSection,
    _hrValues,
    signatureSection,
  ],
  create: ActionSpec(id: 'create', label: 'নতুন খসড়া', path: 'promotion-evaluations', permission: 'promotion-evaluations.create', formPath: 'promotion-evaluations/employees/lookup?limit=25', confirm: 'এখানে শুধু খসড়া শুরু হবে। বিষয়ভিত্তিক নম্বর প্রথমবার ওয়েবসাইট থেকে বসাতে হবে।', fields: [
    FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'items'),
    FieldSpec('current_station_joining_date', 'বর্তমান কর্মস্থলে যোগদান', kind: FieldKind.date),
    FieldSpec('service_length_current_post', 'বর্তমান পদে চাকরিকাল'),
    FieldSpec('education_at_joining', 'যোগদানের সময় শিক্ষাগত যোগ্যতা'),
    FieldSpec('education_current', 'বর্তমান শিক্ষাগত যোগ্যতা'),
    FieldSpec('strengths', 'শক্তি ও দক্ষতা', kind: FieldKind.multiline),
    FieldSpec('weaknesses', 'দুর্বলতা', kind: FieldKind.multiline),
    FieldSpec('training_need', 'প্রশিক্ষণের প্রয়োজন', kind: FieldKind.multiline),
  ]),
  actions: [
    ActionSpec(id: 'submit', label: 'দাখিল করুন', path: 'promotion-evaluations/{id}/forward', icon: Icons.send_outlined, permission: 'promotion-evaluations.view', when: _canSubmit, primary: true, confirm: _submitText),
    ActionSpec(id: 'forward', label: 'সুপারিশ করে পাঠান', path: 'promotion-evaluations/{id}/forward', icon: Icons.send_outlined, permission: 'promotion-evaluations.view', when: _atReviewer, primary: true, fields: [..._promotionDecision, requiredComments]),
    ActionSpec(id: 'hr-verify', label: 'এইচআর যাচাই', path: 'promotion-evaluations/{id}/hr-verify', icon: Icons.fact_check_outlined, permission: 'promotion-evaluations.hr_verify', when: _atHr, primary: true, fields: [
      ..._hrFields,
      FieldSpec('hr_acr_satisfactory', 'ACR সন্তোষজনক কি?', kind: FieldKind.select, required: true, options: yesNo, initialFrom: 'hr_acr_satisfactory'),
      requiredComments,
    ]),
    ActionSpec(id: 'approve', label: 'অনুমোদন করুন', path: 'promotion-evaluations/{id}/ed-approve', permission: 'promotion-evaluations.approve', when: _atEd, primary: true, fixed: {'is_approved': true}, fields: [requiredComments]),
    ActionSpec(id: 'reject', label: 'বাতিল করুন', path: 'promotion-evaluations/{id}/ed-approve', icon: Icons.cancel_outlined, permission: 'promotion-evaluations.approve', when: _atEd, primary: true, destructive: true, fixed: {'is_approved': false}, fields: [requiredComments]),
    ActionSpec(id: 'send-back', label: 'ফেরত পাঠান', path: 'promotion-evaluations/{id}/send-back', icon: Icons.undo, permission: 'promotion-evaluations.view', when: _canSendBack, destructive: true, fields: [requiredComments]),
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'promotion-evaluations/{id}', method: 'PUT', icon: editIcon, permission: 'promotion-evaluations.view', when: _editable, formPath: 'promotion-evaluations/{id}/edit', fields: [
      FieldSpec('current_station_joining_date', 'বর্তমান কর্মস্থলে যোগদান', kind: FieldKind.date, required: true, initialFrom: 'evaluation.current_station_joining_date'),
      FieldSpec('service_length_current_post', 'বর্তমান পদে চাকরিকাল', required: true, initialFrom: 'evaluation.service_length_current_post'),
      ..._educationFields,
      _closingMonth,
      ..._promotionOperations,
      _cashier,
      _scoreField,
      _totalField,
      _gradeField,
      ..._writtenFields,
      ..._promotionDecision,
    ]),
    ActionSpec(id: 'print', label: 'মূল্যায়নপত্র দেখুন', path: 'promotion-evaluations/{id}/print', method: 'GET', icon: printIcon, permission: 'promotion-evaluations.view', download: true),
    ActionSpec(id: 'comment', label: 'মন্তব্য সংশোধন', path: 'promotion-evaluations/{id}/signatures/{signature}/comment', method: 'PUT', icon: Icons.edit_note, permission: 'promotion-evaluations.view', when: canCorrectComment, fields: commentFields),
    ActionSpec(id: 'reset', label: 'শুরু থেকে চালু করুন', path: 'promotion-evaluations/{id}/reset-workflow', icon: Icons.restart_alt, permission: 'promotion-evaluations.view', when: _canReset, destructive: true, confirm: _resetText, fields: _resetFields),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'promotion-evaluations/{id}', method: 'DELETE', icon: deleteIcon, permission: 'promotion-evaluations.view', when: canDeleteFlag, destructive: true, closes: true, confirm: _deleteText, fields: [passwordField]),
  ],
  keywords: 'promotion evaluation appraisal পদোন্নতি মূল্যায়ন নম্বর',
);

/// Score lines come from the first save on the website; without them there is nothing to edit here.
bool _editable(Record r) => canEditFlag(r) && r['scores'] is List && (r['scores'] as List).isNotEmpty;

// Confirmation evaluation ----------------------------------------------------

const _confirmationChoices = [
  Option('recommended', 'স্থায়ী করার সুপারিশ'),
  Option('extend_probation', 'শিক্ষানবিশকাল বাড়ানো'),
  Option('not_suitable', 'উপযুক্ত নন'),
];

bool _extends(Record v) => v['recommendation_status'] == 'extend_probation';

const _confirmationDecision = [
  FieldSpec('recommendation_status', 'সুপারিশ', kind: FieldKind.select, required: true, options: _confirmationChoices, initialFrom: 'recommendation_status|evaluation.recommendation_status'),
  FieldSpec('extend_months', 'কত মাস বাড়বে', kind: FieldKind.number, required: true, min: 1, visibleWhen: _extends, initialFrom: 'extend_months|evaluation.extend_months'),
];

const _serviceValues = [
  ValueSpec('currentStageLabel', 'এখন যেখানে আছে'),
  ValueSpec('sentBackReason', 'ফেরতের কারণ'),
  ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
  ValueSpec('branch.name', 'শাখা'),
  ValueSpec('total_score', 'মোট নম্বর'),
  ValueSpec('calculated_grade', 'মান', format: ValueFormat.status),
  ValueSpec('recommendation_status', 'সুপারিশ', format: ValueFormat.status),
  ValueSpec('joining_date', 'যোগদান', format: ValueFormat.date),
  ValueSpec('education_at_joining', 'যোগদানের সময় শিক্ষা'),
  ValueSpec('education_current', 'বর্তমান শিক্ষা'),
  ValueSpec('initiator.name', 'দাখিলকারী'),
];

const _joiningField = FieldSpec('joining_date', 'যোগদানের তারিখ', kind: FieldKind.date, required: true, initialFrom: 'evaluation.joining_date');
const _otherRemarks = FieldSpec('other_remarks', 'অন্যান্য মন্তব্য', kind: FieldKind.multiline, required: true, initialFrom: 'evaluation.other_remarks');

const confirmationEvaluations = ResourceSpec(
  id: 'confirmation-evaluations',
  title: 'স্থায়ীকরণ মূল্যায়ন',
  path: 'confirmation-evaluations',
  icon: Icons.workspace_premium_outlined,
  permission: 'confirmation-evaluations.view',
  listProp: 'evaluations',
  titlePath: personTitle,
  subtitlePaths: ['employee.pin', 'employee.designation.name', 'employee.branch.name'],
  statusPath: 'status',
  facts: [ValueSpec('total_score', 'মোট নম্বর'), ValueSpec('calculated_grade', 'মান', format: ValueFormat.status)],
  filters: _filters,
  detailPath: 'confirmation-evaluations/{id}',
  detailProp: 'evaluation',
  sections: [
    SectionSpec('মূল্যায়নের তথ্য', values: [
      ..._serviceValues,
      ValueSpec('probation_end_date', 'শিক্ষানবিশকাল শেষ', format: ValueFormat.date),
      ValueSpec('extend_months', 'বাড়তি মাস'),
    ]),
    _operationSection,
    _scoreSection,
    _writtenSection,
    _hrValues,
    signatureSection,
  ],
  actions: [
    ActionSpec(id: 'submit', label: 'দাখিল করুন', path: 'confirmation-evaluations/{id}/forward', icon: Icons.send_outlined, permission: 'confirmation-evaluations.view', when: _canSubmit, primary: true, confirm: _submitText),
    ActionSpec(id: 'forward', label: 'সুপারিশ করে পাঠান', path: 'confirmation-evaluations/{id}/forward', icon: Icons.send_outlined, permission: 'confirmation-evaluations.view', when: _atReviewer, primary: true, fields: [..._confirmationDecision, requiredComments]),
    ActionSpec(id: 'hr-verify', label: 'এইচআর যাচাই', path: 'confirmation-evaluations/{id}/hr-verify', icon: Icons.fact_check_outlined, permission: 'confirmation-evaluations.hr_verify', when: _atHr, primary: true, fields: [..._hrFields, requiredComments]),
    ActionSpec(id: 'approve', label: 'অনুমোদন করুন', path: 'confirmation-evaluations/{id}/ed-approve', permission: 'confirmation-evaluations.approve', when: _atEd, primary: true, fixed: {'is_approved': true}, fields: [requiredComments]),
    ActionSpec(id: 'reject', label: 'বাতিল করুন', path: 'confirmation-evaluations/{id}/ed-approve', icon: Icons.cancel_outlined, permission: 'confirmation-evaluations.approve', when: _atEd, primary: true, destructive: true, fixed: {'is_approved': false}, fields: [requiredComments]),
    ActionSpec(id: 'send-back', label: 'ফেরত পাঠান', path: 'confirmation-evaluations/{id}/send-back', icon: Icons.undo, permission: 'confirmation-evaluations.view', when: _canSendBack, destructive: true, fields: [requiredComments]),
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'confirmation-evaluations/{id}', method: 'PUT', icon: editIcon, permission: 'confirmation-evaluations.view', when: _editable, formPath: 'confirmation-evaluations/{id}/edit', fields: [
      FieldSpec('employee_id', 'কর্মী', kind: FieldKind.hidden, initialFrom: 'evaluation.employee_id'),
      _joiningField,
      FieldSpec('probation_end_date', 'শিক্ষানবিশকাল শেষের তারিখ', kind: FieldKind.date, required: true, initialFrom: 'evaluation.probation_end_date'),
      ..._educationFields,
      _closingMonth,
      ..._operationFields,
      _cashier,
      _scoreField,
      _totalField,
      _gradeField,
      ..._writtenFields,
      _otherRemarks,
      ..._confirmationDecision,
    ]),
    ActionSpec(id: 'print', label: 'মূল্যায়নপত্র দেখুন', path: 'confirmation-evaluations/{id}/print', method: 'GET', icon: printIcon, permission: 'confirmation-evaluations.view', download: true),
    ActionSpec(id: 'comment', label: 'মন্তব্য সংশোধন', path: 'confirmation-evaluations/{id}/signatures/{signature}/comment', method: 'PUT', icon: Icons.edit_note, permission: 'confirmation-evaluations.view', when: canCorrectComment, fields: commentFields),
    ActionSpec(id: 'reset', label: 'শুরু থেকে চালু করুন', path: 'confirmation-evaluations/{id}/reset-workflow', icon: Icons.restart_alt, permission: 'confirmation-evaluations.view', when: _canReset, destructive: true, confirm: _resetText, fields: _resetFields),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'confirmation-evaluations/{id}', method: 'DELETE', icon: deleteIcon, permission: 'confirmation-evaluations.view', when: canDeleteFlag, destructive: true, closes: true, confirm: _deleteText, fields: [passwordField]),
  ],
  keywords: 'confirmation evaluation appraisal স্থায়ীকরণ মূল্যায়ন',
);

// Probation increment evaluation ---------------------------------------------

const _incrementDecision = FieldSpec('recommendation_status', 'সুপারিশ', kind: FieldKind.select, required: true, initialFrom: 'recommendation_status|evaluation.recommendation_status', options: [
  Option('recommend_increment', 'বেতন বৃদ্ধির সুপারিশ'),
  Option('defer_increment', 'বৃদ্ধি পিছিয়ে দেওয়া'),
  Option('not_suitable', 'উপযুক্ত নন'),
]);

const probationEvaluations = ResourceSpec(
  id: 'probation-increment-evaluations',
  title: 'শিক্ষানবিশ বেতন বৃদ্ধি মূল্যায়ন',
  path: 'probation-increment-evaluations',
  icon: Icons.insights_outlined,
  permission: 'probation-increment-evaluations.view',
  listProp: 'evaluations',
  titlePath: personTitle,
  subtitlePaths: ['employee.pin', 'employee.designation.name', 'employee.branch.name'],
  statusPath: 'status',
  facts: [ValueSpec('total_score', 'মোট নম্বর'), ValueSpec('calculated_grade', 'মান', format: ValueFormat.status)],
  filters: _placeFilters,
  detailPath: 'probation-increment-evaluations/{id}',
  detailProp: 'evaluation',
  sections: [
    SectionSpec('মূল্যায়নের তথ্য', values: [..._serviceValues, ValueSpec('probation_3m_completion_date', '৩ মাস পূর্ণ', format: ValueFormat.date)]),
    _operationSection,
    _scoreSection,
    _writtenSection,
    _hrValues,
    signatureSection,
  ],
  actions: [
    ActionSpec(id: 'submit', label: 'দাখিল করুন', path: 'probation-increment-evaluations/{id}/forward', icon: Icons.send_outlined, permission: 'probation-increment-evaluations.view', when: _canSubmit, primary: true, confirm: _submitText),
    ActionSpec(id: 'forward', label: 'সুপারিশ করে পাঠান', path: 'probation-increment-evaluations/{id}/forward', icon: Icons.send_outlined, permission: 'probation-increment-evaluations.view', when: _atReviewer, primary: true, fields: [_incrementDecision, requiredComments]),
    ActionSpec(id: 'hr-verify', label: 'এইচআর যাচাই', path: 'probation-increment-evaluations/{id}/hr-verify', icon: Icons.fact_check_outlined, permission: 'probation-increment-evaluations.hr_verify', when: _atHr, primary: true, fields: [..._hrFields, requiredComments]),
    ActionSpec(id: 'approve', label: 'অনুমোদন করুন', path: 'probation-increment-evaluations/{id}/ed-approve', permission: 'probation-increment-evaluations.approve', when: _atEd, primary: true, fixed: {'is_approved': true}, fields: [requiredComments]),
    ActionSpec(id: 'reject', label: 'বাতিল করুন', path: 'probation-increment-evaluations/{id}/ed-approve', icon: Icons.cancel_outlined, permission: 'probation-increment-evaluations.approve', when: _atEd, primary: true, destructive: true, fixed: {'is_approved': false}, fields: [requiredComments]),
    ActionSpec(id: 'send-back', label: 'ফেরত পাঠান', path: 'probation-increment-evaluations/{id}/send-back', icon: Icons.undo, permission: 'probation-increment-evaluations.view', when: _canSendBack, destructive: true, fields: [requiredComments]),
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'probation-increment-evaluations/{id}', method: 'PUT', icon: editIcon, permission: 'probation-increment-evaluations.view', when: _editable, formPath: 'probation-increment-evaluations/{id}/edit', fields: [
      FieldSpec('employee_id', 'কর্মী', kind: FieldKind.hidden, initialFrom: 'evaluation.employee_id'),
      _joiningField,
      FieldSpec('probation_3m_completion_date', '৩ মাস পূর্ণ হওয়ার তারিখ', kind: FieldKind.date, required: true, initialFrom: 'evaluation.probation_3m_completion_date'),
      ..._educationFields,
      _closingMonth,
      ..._operationFields,
      _cashier,
      _scoreField,
      _totalField,
      _gradeField,
      ..._writtenFields,
      _otherRemarks,
      _incrementDecision,
    ]),
    ActionSpec(id: 'print', label: 'মূল্যায়নপত্র দেখুন', path: 'probation-increment-evaluations/{id}/print', method: 'GET', icon: printIcon, permission: 'probation-increment-evaluations.view', download: true),
    ActionSpec(id: 'comment', label: 'মন্তব্য সংশোধন', path: 'probation-increment-evaluations/{id}/signatures/{signature}/comment', method: 'PUT', icon: Icons.edit_note, permission: 'probation-increment-evaluations.view', when: canCorrectComment, fields: commentFields),
    ActionSpec(id: 'reset', label: 'শুরু থেকে চালু করুন', path: 'probation-increment-evaluations/{id}/reset-workflow', icon: Icons.restart_alt, permission: 'probation-increment-evaluations.view', when: _canReset, destructive: true, confirm: _resetText, fields: _resetFields),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'probation-increment-evaluations/{id}', method: 'DELETE', icon: deleteIcon, permission: 'probation-increment-evaluations.view', when: canDeleteFlag, destructive: true, closes: true, confirm: _deleteText, fields: [passwordField]),
  ],
  keywords: 'probation increment evaluation শিক্ষানবিশ বেতন বৃদ্ধি মূল্যায়ন',
);

// Trainee evaluation ---------------------------------------------------------

/// The website keeps these indicators in its form, not in the database.
const _officerRatings = [
  {'sl_no': 1, 'indicator_key': 'q_off_comm', 'indicator_name': 'সদস্যের সাথে যোগাযোগ'},
  {'sl_no': 2, 'indicator_key': 'q_off_survey', 'indicator_name': 'সদস্য জরিপ ও যাচাই'},
  {'sl_no': 3, 'indicator_key': 'q_off_field_visit', 'indicator_name': 'মাঠ পরিদর্শন'},
  {'sl_no': 4, 'indicator_key': 'q_off_loan_proposal', 'indicator_name': 'ঋণ প্রস্তাব প্রস্তুত'},
  {'sl_no': 5, 'indicator_key': 'q_off_regular_recovery', 'indicator_name': 'নিয়মিত কিস্তি আদায়'},
  {'sl_no': 6, 'indicator_key': 'q_off_savings_collection', 'indicator_name': 'সঞ্চয়/আমানত আদায় সক্ষমতা'},
  {'sl_no': 7, 'indicator_key': 'q_off_overdue_recovery', 'indicator_name': 'বকেয়া আদায় সক্ষমতা'},
  {'sl_no': 8, 'indicator_key': 'q_off_records', 'indicator_name': 'হিসাব ও নথিপত্র সংরক্ষণ'},
  {'sl_no': 9, 'indicator_key': 'q_off_reporting', 'indicator_name': 'রিপোর্টিং'},
  {'sl_no': 10, 'indicator_key': 'q_off_problem_solving', 'indicator_name': 'সমস্যা সমাধান'},
  {'sl_no': 11, 'indicator_key': 'q_off_teamwork', 'indicator_name': 'নেতৃত্ব/দলগত কাজ'},
  {'sl_no': 12, 'indicator_key': 'q_off_overtime', 'indicator_name': 'অতিরিক্ত সময় কাজ করার আগ্রহ'},
  {'sl_no': 13, 'indicator_key': 'q_off_stress_handling', 'indicator_name': 'চাপের মধ্যে কাজ করার সক্ষমতা'},
  {'sl_no': 14, 'indicator_key': 'q_off_it_skill', 'indicator_name': 'তথ্য ও যোগাযোগ প্রযুক্তি ব্যবহার দক্ষতা'},
];

const _accountantRatings = [
  {'sl_no': 1, 'indicator_key': 'q_acc_daily_accounts', 'indicator_name': 'দৈনিক হিসাব সংরক্ষণ'},
  {'sl_no': 2, 'indicator_key': 'q_acc_cash_handling', 'indicator_name': 'নগদ গ্রহণ ও প্রদানের ক্ষেত্রে সতর্কতা'},
  {'sl_no': 3, 'indicator_key': 'q_acc_voucher_prep', 'indicator_name': 'Voucher প্রস্তুত ও যাচাই'},
  {'sl_no': 4, 'indicator_key': 'q_acc_loan_savings_acc', 'indicator_name': 'ঋণ ও সঞ্চয় হিসাব ব্যবস্থাপনা'},
  {'sl_no': 5, 'indicator_key': 'q_acc_records_keeping', 'indicator_name': 'প্রয়োজনীয় কাগজপত্র/রেকর্ড সংরক্ষণ'},
  {'sl_no': 6, 'indicator_key': 'q_acc_bank_recon', 'indicator_name': 'ব্যাংক লেনদেন ও Bank Reconciliation'},
  {'sl_no': 7, 'indicator_key': 'q_acc_error_detection', 'indicator_name': 'হিসাবের ভুল/অমিল সনাক্তকরণ'},
  {'sl_no': 8, 'indicator_key': 'q_acc_software_knowledge', 'indicator_name': 'হিসাব/HR/অন্যান্য সফটওয়্যার সম্পর্কে জ্ঞান'},
  {'sl_no': 9, 'indicator_key': 'q_acc_timely_reporting', 'indicator_name': 'রিপোর্ট প্রস্তুত ও সময়মতো দাখিল'},
  {'sl_no': 10, 'indicator_key': 'q_acc_peer_behavior', 'indicator_name': 'সহকর্মী ও ঊর্ধ্বতনদের সাথে পেশাগত আচরণ'},
  {'sl_no': 11, 'indicator_key': 'q_acc_policy_following', 'indicator_name': 'সততা, দায়িত্বশীলতা ও নিয়ম-নীতি অনুসরণ'},
  {'sl_no': 12, 'indicator_key': 'q_acc_overtime', 'indicator_name': 'অতিরিক্ত সময় কাজ করার আগ্রহ'},
  {'sl_no': 13, 'indicator_key': 'q_acc_stress_handling', 'indicator_name': 'চাপের মধ্যে কাজ করার সক্ষমতা'},
  {'sl_no': 14, 'indicator_key': 'q_acc_computer_office', 'indicator_name': 'Computer, Office package, Internet ব্যবহার'},
];

const _managerRatings = [
  {'sl_no': 1, 'indicator_key': 'q_bm_integrity', 'indicator_name': 'সততা ও নৈতিকতা'},
  {'sl_no': 2, 'indicator_key': 'q_bm_cash_control', 'indicator_name': 'নগদ/আর্থিক নিয়ন্ত্রণ'},
  {'sl_no': 3, 'indicator_key': 'q_bm_loan_recovery', 'indicator_name': 'ঋণ আদায় সক্ষমতা'},
  {'sl_no': 4, 'indicator_key': 'q_bm_savings_collection', 'indicator_name': 'সঞ্চয়/আমানত আদায় সক্ষমতা'},
  {'sl_no': 5, 'indicator_key': 'q_bm_overdue_recovery', 'indicator_name': 'বকেয়া আদায় সক্ষমতা'},
  {'sl_no': 6, 'indicator_key': 'q_bm_risk_detection', 'indicator_name': 'ঋণ ঝুঁকি সনাক্তকরণ'},
  {'sl_no': 7, 'indicator_key': 'q_bm_staff_mgmt', 'indicator_name': 'কর্মী ব্যবস্থাপনা'},
  {'sl_no': 8, 'indicator_key': 'q_bm_policy_following', 'indicator_name': 'নীতিমালা অনুসরণ'},
  {'sl_no': 9, 'indicator_key': 'q_bm_decision', 'indicator_name': 'সিদ্ধান্ত গ্রহণ'},
  {'sl_no': 10, 'indicator_key': 'q_bm_software_knowledge', 'indicator_name': 'হিসাব/HR/অন্যান্য সফটওয়্যার সম্পর্কে জ্ঞান'},
  {'sl_no': 11, 'indicator_key': 'q_bm_reporting', 'indicator_name': 'রিপোর্ট প্রস্তুত ও সময়মতো দাখিল'},
  {'sl_no': 12, 'indicator_key': 'q_bm_overtime', 'indicator_name': 'অতিরিক্ত সময় কাজ করার আগ্রহ'},
  {'sl_no': 13, 'indicator_key': 'q_bm_stress_handling', 'indicator_name': 'চাপের মধ্যে কাজ করার সক্ষমতা'},
  {'sl_no': 14, 'indicator_key': 'q_bm_computer_office', 'indicator_name': 'Computer, Office package, Internet ব্যবহার'},
];

const _ratingOptions = [
  Option('excellent', 'অসাধারণ'),
  Option('good', 'ভালো'),
  Option('satisfactory', 'সন্তোষজনক'),
  Option('needs_improvement', 'উন্নয়ন প্রয়োজন'),
  Option('poor', 'দুর্বল'),
];

const _ratingColumns = [
  FieldSpec('sl_no', '', kind: FieldKind.hidden, initialFrom: 'sl_no'),
  FieldSpec('indicator_key', '', kind: FieldKind.hidden, initialFrom: 'indicator_key'),
  FieldSpec('indicator_name', 'সূচক', required: true, initialFrom: 'indicator_name'),
  FieldSpec('rating', 'মান', kind: FieldKind.select, required: true, options: _ratingOptions, initialFrom: 'rating'),
];

/// Columns for a new paper; rows are seeded from the rubric of the chosen form.
const _newScoreColumns = [
  FieldSpec('sl_no', '', kind: FieldKind.hidden, initialFrom: 'order'),
  FieldSpec('criteria_key', '', kind: FieldKind.hidden, initialFrom: 'criteria_key'),
  FieldSpec('max_score', 'পূর্ণ নম্বর', kind: FieldKind.number, required: true, min: 1, initialFrom: 'max_score'),
  FieldSpec('criteria_name', 'বিষয়', kind: FieldKind.multiline, required: true, initialFrom: 'name_bn|name_en'),
  FieldSpec('score', 'প্রাপ্ত নম্বর', kind: FieldKind.number, required: true, min: 0),
];

String _branchName(Record o) => '${o['name']}';

bool _extendsTraining(Record v) => v['recommendation_type'] == 'extend_probation';

const _traineeDecision = [
  FieldSpec('recommendation_type', 'সুপারিশ', kind: FieldKind.select, required: true, initialFrom: 'recommendation_type|evaluation.recommendation_type', options: [
    Option('recommend_appointment', 'নিয়োগের সুপারিশ'),
    Option('extend_probation', 'প্রশিক্ষণকাল বাড়ানো'),
    Option('not_satisfactory', 'সন্তোষজনক নয়'),
  ]),
  FieldSpec('extension_days', 'কত দিন বাড়বে', kind: FieldKind.number, required: true, min: 1, visibleWhen: _extendsTraining, initialFrom: 'extension_days|evaluation.extension_days'),
];

const _traineePerson = [
  FieldSpec('candidate_name', 'প্রশিক্ষণার্থীর নাম', required: true, initialFrom: 'evaluation.candidate_name'),
  FieldSpec('designation_name', 'পদবি', required: true, initialFrom: 'evaluation.designation_name'),
  FieldSpec('pin', 'PIN', required: true, initialFrom: 'evaluation.pin'),
  FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, required: true, optionsFrom: 'branches', optionLabel: _branchName, initialFrom: 'evaluation.branch_id|currentUserBranch.id'),
  FieldSpec('branch_name', 'ফরমে শাখার নাম', required: true, initialFrom: 'evaluation.branch_name|currentUserBranch.name', help: 'ওপরে বাছা শাখার নামই লিখুন।'),
  FieldSpec('regional_office_name', 'আঞ্চলিক কার্যালয়', required: true, initialFrom: 'evaluation.regional_office_name|currentUserBranch.regional_office.name'),
  FieldSpec('zone_name', 'জোন', required: true, initialFrom: 'evaluation.zone_name|currentUserBranch.regional_office.zone.name'),
  FieldSpec('evaluation_month', 'মূল্যায়নের মাস', required: true, initialFrom: 'evaluation.evaluation_month', help: 'যেমন: December 2026'),
  FieldSpec('training_joining_date', 'প্রশিক্ষণে যোগদান', kind: FieldKind.date, required: true, initialFrom: 'evaluation.training_joining_date'),
  FieldSpec('training_completion_date', 'প্রশিক্ষণ শেষ', kind: FieldKind.date, required: true, initialFrom: 'evaluation.training_completion_date'),
];

const _traineeResult = [
  _totalField,
  _gradeField,
  _otherRemarks,
  ..._traineeDecision,
  FieldSpec('supervisor_remarks', 'তত্ত্বাবধায়কের মন্তব্য', kind: FieldKind.multiline, required: true, initialFrom: 'evaluation.supervisor_remarks'),
];

const traineeEvaluations = ResourceSpec(
  id: 'trainee-evaluations',
  title: 'প্রশিক্ষণার্থী মূল্যায়ন',
  path: 'trainee-evaluations',
  icon: Icons.school_outlined,
  permission: 'trainee-evaluations.view',
  listProp: 'evaluations',
  titlePath: 'candidate_name',
  subtitlePaths: ['pin', 'designation_name', 'branch_name'],
  statusPath: 'status',
  facts: [ValueSpec('total_score', 'মোট নম্বর'), ValueSpec('evaluation_month', 'মাস')],
  filters: _placeFilters,
  detailPath: 'trainee-evaluations/{id}',
  detailProp: 'evaluation',
  sections: [
    SectionSpec('মূল্যায়নের তথ্য', values: [
      ValueSpec('currentStageLabel', 'পরের ধাপ'),
      ValueSpec('sentBackReason', 'ফেরতের কারণ'),
      ValueSpec('pin', 'PIN', format: ValueFormat.text),
      ValueSpec('designation_name', 'পদবি'),
      ValueSpec('branch_name', 'শাখা'),
      ValueSpec('regional_office_name', 'আঞ্চলিক কার্যালয়'),
      ValueSpec('zone_name', 'জোন'),
      ValueSpec('evaluation_month', 'মূল্যায়নের মাস'),
      ValueSpec('training_joining_date', 'প্রশিক্ষণে যোগদান', format: ValueFormat.date),
      ValueSpec('training_completion_date', 'প্রশিক্ষণ শেষ', format: ValueFormat.date),
      ValueSpec('total_score', 'মোট নম্বর'),
      ValueSpec('calculated_grade', 'মান', format: ValueFormat.status),
      ValueSpec('recommendation_type', 'সুপারিশ', format: ValueFormat.status),
      ValueSpec('extension_days', 'বাড়তি দিন'),
      ValueSpec('supervisor_remarks', 'তত্ত্বাবধায়কের মন্তব্য'),
      ValueSpec('other_remarks', 'অন্যান্য মন্তব্য'),
      ValueSpec('initiator.name', 'দাখিলকারী'),
    ]),
    SectionSpec('নম্বর', listPath: 'scores', itemTitle: 'criteria_name', itemValues: [ValueSpec('max_score', 'পূর্ণ নম্বর'), ValueSpec('score', 'প্রাপ্ত নম্বর')]),
    SectionSpec('গুণগত মান', listPath: 'ratings', itemTitle: 'indicator_name', itemValues: [ValueSpec('rating', 'মান', format: ValueFormat.status)]),
    signatureSection,
  ],
  pageActions: [
    ActionSpec(id: 'create-officer', label: 'নতুন মূল্যায়ন: অফিসার', path: 'trainee-evaluations', icon: Icons.note_add_outlined, permission: 'trainee-evaluations.create', formPath: 'trainee-evaluations/create', fixed: {'form_type': 'officer_abm'}, fields: [
      ..._traineePerson,
      FieldSpec('scores', 'নম্বর', kind: FieldKind.rows, required: true, initialFrom: 'templates.0.sections.0.criteria', columns: _newScoreColumns),
      FieldSpec('ratings', 'গুণগত মান', kind: FieldKind.rows, required: true, initial: _officerRatings, columns: _ratingColumns),
      ..._traineeResult,
    ]),
    ActionSpec(id: 'create-accountant', label: 'নতুন মূল্যায়ন: হিসাবরক্ষক', path: 'trainee-evaluations', icon: Icons.note_add_outlined, permission: 'trainee-evaluations.create', formPath: 'trainee-evaluations/create', fixed: {'form_type': 'accountant'}, fields: [
      ..._traineePerson,
      FieldSpec('scores', 'নম্বর', kind: FieldKind.rows, required: true, initialFrom: 'templates.1.sections.0.criteria', columns: _newScoreColumns),
      FieldSpec('ratings', 'গুণগত মান', kind: FieldKind.rows, required: true, initial: _accountantRatings, columns: _ratingColumns),
      ..._traineeResult,
    ]),
    ActionSpec(id: 'create-manager', label: 'নতুন মূল্যায়ন: ব্যবস্থাপক', path: 'trainee-evaluations', icon: Icons.note_add_outlined, permission: 'trainee-evaluations.create', formPath: 'trainee-evaluations/create', fixed: {'form_type': 'bm_and_above'}, fields: [
      ..._traineePerson,
      FieldSpec('scores', 'নম্বর', kind: FieldKind.rows, required: true, initialFrom: 'templates.2.sections.0.criteria', columns: _newScoreColumns),
      FieldSpec('ratings', 'গুণগত মান', kind: FieldKind.rows, required: true, initial: _managerRatings, columns: _ratingColumns),
      ..._traineeResult,
    ]),
  ],
  actions: [
    ActionSpec(id: 'submit', label: 'দাখিল করুন', path: 'trainee-evaluations/{id}/forward', icon: Icons.send_outlined, permission: 'trainee-evaluations.view', when: _canSubmit, primary: true, confirm: _submitText),
    ActionSpec(id: 'forward', label: 'সুপারিশ করে পাঠান', path: 'trainee-evaluations/{id}/forward', icon: Icons.send_outlined, permission: 'trainee-evaluations.view', when: _atReviewer, primary: true, fields: [..._traineeDecision, requiredComments]),
    ActionSpec(id: 'hr-verify', label: 'এইচআর যাচাই', path: 'trainee-evaluations/{id}/hr-verify', icon: Icons.fact_check_outlined, permission: 'trainee-evaluations.hr_verify', when: _atHr, primary: true, fields: [requiredComments]),
    ActionSpec(id: 'approve', label: 'অনুমোদন করুন', path: 'trainee-evaluations/{id}/ed-approve', permission: 'trainee-evaluations.approve', when: _atEd, primary: true, fixed: {'is_approved': true}, fields: [requiredComments]),
    ActionSpec(id: 'reject', label: 'বাতিল করুন', path: 'trainee-evaluations/{id}/ed-approve', icon: Icons.cancel_outlined, permission: 'trainee-evaluations.approve', when: _atEd, primary: true, destructive: true, fixed: {'is_approved': false}, fields: [requiredComments]),
    ActionSpec(id: 'send-back', label: 'ফেরত পাঠান', path: 'trainee-evaluations/{id}/send-back', icon: Icons.undo, permission: 'trainee-evaluations.view', when: _canSendBack, destructive: true, fields: [requiredComments]),
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'trainee-evaluations/{id}', method: 'PUT', icon: editIcon, permission: 'trainee-evaluations.view', when: canEditFlag, formPath: 'trainee-evaluations/{id}/edit', fields: [
      ..._traineePerson,
      FieldSpec('scores', 'নম্বর', kind: FieldKind.rows, required: true, initialFrom: 'evaluation.scores', columns: [
        FieldSpec('sl_no', '', kind: FieldKind.hidden, initialFrom: 'sl_no'),
        FieldSpec('criteria_name', '', kind: FieldKind.hidden, initialFrom: 'criteria_name'),
        FieldSpec('max_score', '', kind: FieldKind.hidden, initialFrom: 'max_score'),
        FieldSpec('criteria_key', 'বিষয়', kind: FieldKind.select, required: true, optionsFrom: 'evaluation.scores', optionValue: 'criteria_key', optionLabel: _criterion, initialFrom: 'criteria_key'),
        FieldSpec('score', 'প্রাপ্ত নম্বর', kind: FieldKind.number, required: true, min: 0, initialFrom: 'score'),
      ]),
      FieldSpec('ratings', 'গুণগত মান', kind: FieldKind.rows, required: true, initialFrom: 'evaluation.ratings', columns: _ratingColumns),
      ..._traineeResult,
    ]),
    ActionSpec(id: 'print', label: 'মূল্যায়নপত্র দেখুন', path: 'trainee-evaluations/{id}/print', method: 'GET', icon: printIcon, permission: 'trainee-evaluations.view', download: true),
    ActionSpec(id: 'comment', label: 'মন্তব্য সংশোধন', path: 'trainee-evaluations/{id}/signatures/{signature}/comment', method: 'PUT', icon: Icons.edit_note, permission: 'trainee-evaluations.view', when: canCorrectComment, fields: commentFields),
    ActionSpec(id: 'reset', label: 'শুরু থেকে চালু করুন', path: 'trainee-evaluations/{id}/reset-workflow', icon: Icons.restart_alt, permission: 'trainee-evaluations.view', when: _canReset, destructive: true, confirm: _resetText, fields: _resetFields),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'trainee-evaluations/{id}', method: 'DELETE', icon: deleteIcon, permission: 'trainee-evaluations.view', when: canDeleteFlag, destructive: true, closes: true, confirm: _deleteText, fields: [passwordField]),
  ],
  keywords: 'trainee evaluation training প্রশিক্ষণার্থী মূল্যায়ন',
);

const evaluationResources = [promotionEvaluations, confirmationEvaluations, probationEvaluations, traineeEvaluations];
