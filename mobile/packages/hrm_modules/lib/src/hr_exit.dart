import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'hr_shared.dart';

// Resignation applications ---------------------------------------------------

bool _reviews(Record r) => r['canReview'] == true;
bool _reviewsOnly(Record r) => _reviews(r) && r['canApprove'] != true;
bool _decides(Record r) => r['canApprove'] == true;

const _reasonCategories = [
  Option('family_reason', 'পারিবারিক কারণ'),
  Option('personal_reason', 'ব্যক্তিগত কারণ'),
  Option('better_job', 'অন্যত্র ভালো চাকরি'),
  Option('sickness', 'অসুস্থতা'),
  Option('retirement', 'অবসরের বয়স পূর্ণ'),
  Option('project_end', 'প্রকল্পের মেয়াদ শেষ'),
  Option('contract_end', 'চুক্তির মেয়াদ শেষ'),
  Option('other', 'অন্যান্য'),
];

const _reason = FieldSpec('reason_category', 'কারণ', kind: FieldKind.select, required: true, optionsFrom: 'reasonCategories', initialFrom: 'application.reason_category');
const _reasonDetail = FieldSpec('reason_detail', 'বিস্তারিত', kind: FieldKind.multiline, initialFrom: 'application.reason_detail');
const _noticeDate = FieldSpec('notice_date', 'নোটিশের তারিখ', kind: FieldKind.date, initialFrom: 'application.notice_date');

const _draftDates = [
  _noticeDate,
  FieldSpec('last_working_date', 'শেষ কর্মদিবস', kind: FieldKind.date, initialFrom: 'application.last_working_date'),
  FieldSpec('effective_date', 'কার্যকর তারিখ', kind: FieldKind.date, initialFrom: 'application.effective_date'),
  FieldSpec('applicant_mobile', 'যোগাযোগের মোবাইল', initialFrom: 'application.applicant_mobile|currentEmployee.mobile_personal'),
];

const _finalDates = [
  _noticeDate,
  FieldSpec('last_working_date', 'শেষ কর্মদিবস', kind: FieldKind.date, required: true, initialFrom: 'application.last_working_date'),
  FieldSpec('effective_date', 'কার্যকর তারিখ', kind: FieldKind.date, required: true, initialFrom: 'application.effective_date'),
  FieldSpec('applicant_mobile', 'যোগাযোগের মোবাইল', required: true, initialFrom: 'application.applicant_mobile'),
];

const _applicationDate = FieldSpec('application_date', 'আবেদনের তারিখ', kind: FieldKind.date, required: true, initial: 'today', initialFrom: 'application.application_date');

const _resignations = ResourceSpec(
  id: 'resignation-applications',
  title: 'অব্যাহতির আবেদন',
  path: 'resignation-applications',
  icon: Icons.exit_to_app,
  listProp: 'applications',
  titlePath: personTitle,
  subtitlePaths: ['application_no', 'employee.designation.name', 'employee.branch.name'],
  statusPath: 'status',
  facts: [ValueSpec('application_date', 'আবেদন', format: ValueFormat.date), ValueSpec('reason_category_label', 'কারণ')],
  filters: [
    FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: [
      Option('draft', 'খসড়া'),
      Option('sent_back', 'ফেরত'),
      Option('submitted_to_supervisor', 'সুপারভাইজারের কাছে'),
      Option('submitted_to_rm', 'আঞ্চলিক ব্যবস্থাপকের কাছে'),
      Option('submitted_to_zm', 'জোনাল ব্যবস্থাপকের কাছে'),
      Option('submitted_to_director', 'পরিচালকের কাছে'),
      Option('submitted_to_hr', 'এইচআরের কাছে'),
      Option('submitted_to_ed', 'নির্বাহী পরিচালকের কাছে'),
      Option('approved', 'অনুমোদিত'),
      Option('rejected', 'বাতিল'),
    ]),
  ],
  detailPath: 'resignation-applications/{id}',
  detailProp: 'application',
  sections: [
    SectionSpec('আবেদনের তথ্য', values: [
      ValueSpec('currentStageLabel', 'এখন যেখানে আছে'),
      ValueSpec('application_no', 'আবেদন নম্বর'),
      ValueSpec('employee.pin', 'PIN', format: ValueFormat.text),
      ValueSpec('employee.department.name', 'বিভাগ'),
      ValueSpec('application_date', 'আবেদনের তারিখ', format: ValueFormat.date),
      ValueSpec('joining_date', 'যোগদান', format: ValueFormat.date),
      ValueSpec('reason_category', 'কারণ', format: ValueFormat.status),
      ValueSpec('reason_detail', 'বিস্তারিত'),
      ValueSpec('notice_date', 'নোটিশের তারিখ', format: ValueFormat.date),
      ValueSpec('last_working_date', 'শেষ কর্মদিবস', format: ValueFormat.date),
      ValueSpec('effective_date', 'কার্যকর তারিখ', format: ValueFormat.date),
      ValueSpec('approved_effective_date', 'অনুমোদিত কার্যকর তারিখ', format: ValueFormat.date),
      ValueSpec('ed_decision_notes', 'নির্বাহী পরিচালকের সিদ্ধান্ত'),
      ValueSpec('applicant_mobile', 'মোবাইল', format: ValueFormat.text),
    ]),
    signatureSection,
  ],
  create: ActionSpec(id: 'create', label: 'নিজের আবেদন', path: 'resignation-applications', formPath: 'resignation-applications/create', confirm: 'আবেদনটি খসড়া হিসেবে থাকবে। খুলে দেখে তারপর দাখিল করুন।', fields: [
    FieldSpec('employee_id', 'কর্মী', kind: FieldKind.hidden, initialFrom: 'currentEmployee.id|application.employee_id'),
    _applicationDate,
    _reason,
    _reasonDetail,
    ..._draftDates,
  ]),
  pageActions: [
    // The website's own form crashes for HR, so the names come from the separation form (same permission).
    ActionSpec(id: 'create-for', label: 'অন্য কর্মীর হয়ে আবেদন (এইচআর)', path: 'resignation-applications', icon: Icons.person_add_alt, permission: 'separations.create', formPath: 'separations/create', fields: [
      FieldSpec('employee_id', 'কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'employees'),
      FieldSpec('application_date', 'আবেদনের তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
      FieldSpec('reason_category', 'কারণ', kind: FieldKind.select, required: true, options: _reasonCategories),
      FieldSpec('reason_detail', 'বিস্তারিত', kind: FieldKind.multiline),
      FieldSpec('notice_date', 'নোটিশের তারিখ', kind: FieldKind.date),
      FieldSpec('last_working_date', 'শেষ কর্মদিবস', kind: FieldKind.date),
      FieldSpec('effective_date', 'কার্যকর তারিখ', kind: FieldKind.date),
      FieldSpec('applicant_mobile', 'যোগাযোগের মোবাইল'),
    ]),
  ],
  actions: [
    ActionSpec(id: 'submit', label: 'দাখিল করুন', path: 'resignation-applications/{id}', method: 'PUT', icon: Icons.send_outlined, when: canEditFlag, primary: true, formPath: 'resignation-applications/{id}/edit', fixed: {'submit_now': true}, confirm: 'দাখিলের পর আবেদনটি পর্যালোচনায় যাবে।', fields: [_reason, _reasonDetail, ..._finalDates]),
    ActionSpec(id: 'forward', label: 'সুপারিশ করে পাঠান', path: 'resignation-applications/{id}/forward', icon: Icons.send_outlined, when: _reviewsOnly, primary: true, fields: [
      requiredComments,
      FieldSpec('recommended_date', 'প্রস্তাবিত কার্যকর তারিখ', kind: FieldKind.date, initialFrom: 'effective_date'),
    ]),
    ActionSpec(id: 'approve', label: 'অনুমোদন করুন', path: 'resignation-applications/{id}/ed-approve', when: _decides, primary: true, fixed: {'is_approved': true}, confirm: 'অনুমোদন দিলে কর্মীর চাকরি অবসানের রেকর্ড তৈরি হবে।', fields: [
      requiredComments,
      FieldSpec('effective_date', 'কার্যকর তারিখ', kind: FieldKind.date, initialFrom: 'effective_date'),
    ]),
    ActionSpec(id: 'reject', label: 'বাতিল করুন', path: 'resignation-applications/{id}/ed-approve', icon: Icons.cancel_outlined, when: _decides, primary: true, destructive: true, fixed: {'is_approved': false}, fields: [requiredComments]),
    ActionSpec(id: 'send-back', label: 'ফেরত পাঠান', path: 'resignation-applications/{id}/send-back', icon: Icons.undo, when: _reviews, destructive: true, fields: [requiredComments]),
    ActionSpec(id: 'edit', label: 'খসড়া সম্পাদনা', path: 'resignation-applications/{id}', method: 'PUT', icon: editIcon, when: canEditFlag, formPath: 'resignation-applications/{id}/edit', fields: [_reason, _reasonDetail, ..._draftDates]),
    ActionSpec(id: 'print', label: 'আবেদনপত্র দেখুন', path: 'resignation-applications/{id}/print', method: 'GET', icon: printIcon, download: true),
    ActionSpec(id: 'comment', label: 'মন্তব্য সংশোধন', path: 'resignation-applications/{id}/signatures/{signature}/comment', method: 'PUT', icon: Icons.edit_note, when: canCorrectComment, fields: commentFields),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'resignation-applications/{id}', method: 'DELETE', icon: deleteIcon, when: canDeleteFlag, destructive: true, closes: true, confirm: 'খসড়া আবেদনটি মুছে যাবে।'),
  ],
  keywords: 'resignation application পদত্যাগ অব্যাহতি আবেদন',
);

// Final clearances -----------------------------------------------------------

bool _acts(Record r) => r['canAct'] == true;
bool _atField(Record r) => _acts(r) && r['status'] == 'draft';
bool _atHr(Record r) => _acts(r) && r['status'] == 'submitted_to_hr';
bool _atAccounts(Record r) => _acts(r) && r['status'] == 'submitted_to_accounts';
bool _atDecision(Record r) => _acts(r) && const {'submitted_to_director_fa', 'submitted_to_ed'}.contains(r['status']);
bool _atPayment(Record r) => _acts(r) && r['status'] == 'pending_disbursement';
bool _returnable(Record r) => _atHr(r) || _atAccounts(r) || _atDecision(r);
bool _wasConfirmed(Record v) => v['not_confirmed'] != true;
bool _canCreate(Record r) => r['canCreate'] == true;

const _fieldDraft = [
  FieldSpec('id_card_returned', 'পরিচয়পত্র ফেরত দিয়েছেন', kind: FieldKind.select, options: yesNo, initialFrom: 'id_card_returned'),
  FieldSpec('sim_returned', 'সিম ফেরত দিয়েছেন', kind: FieldKind.select, options: yesNo, initialFrom: 'sim_returned'),
  FieldSpec('member_loan_outstanding', 'সদস্য ঋণ স্থিতি', kind: FieldKind.money, min: 0, initialFrom: 'member_loan_outstanding'),
  FieldSpec('savings_outstanding', 'সঞ্চয় স্থিতি', kind: FieldKind.money, min: 0, initialFrom: 'savings_outstanding'),
  FieldSpec('total_member', 'মোট সদস্য', kind: FieldKind.number, min: 0, initialFrom: 'total_member'),
  FieldSpec('total_borrower', 'মোট ঋণী', kind: FieldKind.number, min: 0, initialFrom: 'total_borrower'),
  FieldSpec('preparer_comments', 'প্রস্তুতকারীর মন্তব্য', kind: FieldKind.multiline, initialFrom: 'preparer_comments'),
];

const _fieldFinal = [
  FieldSpec('id_card_returned', 'পরিচয়পত্র ফেরত দিয়েছেন', kind: FieldKind.select, required: true, options: yesNo, initialFrom: 'id_card_returned'),
  FieldSpec('sim_returned', 'সিম ফেরত দিয়েছেন', kind: FieldKind.select, required: true, options: yesNo, initialFrom: 'sim_returned'),
  FieldSpec('member_loan_outstanding', 'সদস্য ঋণ স্থিতি', kind: FieldKind.money, required: true, min: 0, initialFrom: 'member_loan_outstanding'),
  FieldSpec('savings_outstanding', 'সঞ্চয় স্থিতি', kind: FieldKind.money, required: true, min: 0, initialFrom: 'savings_outstanding'),
  FieldSpec('total_member', 'মোট সদস্য', kind: FieldKind.number, required: true, min: 0, initialFrom: 'total_member'),
  FieldSpec('total_borrower', 'মোট ঋণী', kind: FieldKind.number, required: true, min: 0, initialFrom: 'total_borrower'),
  FieldSpec('preparer_comments', 'প্রস্তুতকারীর মন্তব্য', kind: FieldKind.multiline, required: true, initialFrom: 'preparer_comments'),
];

const _hrDraft = [
  FieldSpec('joining_date', 'যোগদানের তারিখ', kind: FieldKind.date, initialFrom: 'joining_date'),
  FieldSpec('not_confirmed', 'স্থায়ী হননি', kind: FieldKind.toggle, initialFrom: 'not_confirmed'),
  FieldSpec('confirmation_date', 'স্থায়ীকরণের তারিখ', kind: FieldKind.date, visibleWhen: _wasConfirmed, initialFrom: 'confirmation_date'),
  FieldSpec('dropout_date', 'চাকরি ছাড়ার তারিখ', kind: FieldKind.date, initialFrom: 'dropout_date'),
  FieldSpec('leave_balance', 'জমা ছুটি', kind: FieldKind.number, min: 0, initialFrom: 'leave_balance'),
  FieldSpec('hr_issue', 'এইচআর বিষয়ে কোনো সমস্যা আছে', kind: FieldKind.select, options: yesNo, initialFrom: 'hr_issue'),
  FieldSpec('hr_issue_note', 'এইচআরের মন্তব্য', kind: FieldKind.multiline, initialFrom: 'hr_issue_note'),
];

const _hrFinal = [
  FieldSpec('joining_date', 'যোগদানের তারিখ', kind: FieldKind.date, required: true, initialFrom: 'joining_date'),
  FieldSpec('not_confirmed', 'স্থায়ী হননি', kind: FieldKind.toggle, initialFrom: 'not_confirmed'),
  FieldSpec('confirmation_date', 'স্থায়ীকরণের তারিখ', kind: FieldKind.date, required: true, visibleWhen: _wasConfirmed, initialFrom: 'confirmation_date'),
  FieldSpec('dropout_date', 'চাকরি ছাড়ার তারিখ', kind: FieldKind.date, required: true, initialFrom: 'dropout_date'),
  FieldSpec('leave_balance', 'জমা ছুটি', kind: FieldKind.number, required: true, min: 0, initialFrom: 'leave_balance'),
  FieldSpec('hr_issue', 'এইচআর বিষয়ে কোনো সমস্যা আছে', kind: FieldKind.select, required: true, options: yesNo, initialFrom: 'hr_issue'),
  FieldSpec('hr_issue_note', 'এইচআরের মন্তব্য', kind: FieldKind.multiline, required: true, initialFrom: 'hr_issue_note'),
];

const _accountsDraft = [
  FieldSpec('unpaid_salary', 'বকেয়া বেতন', kind: FieldKind.money, min: 0, initialFrom: 'unpaid_salary'),
  FieldSpec('unpaid_salary_remarks', 'বকেয়া বেতন: মন্তব্য', initialFrom: 'unpaid_salary_remarks'),
  FieldSpec('pf_amount', 'PF', kind: FieldKind.money, min: 0, initialFrom: 'pf_amount'),
  FieldSpec('pf_remarks', 'PF: মন্তব্য', initialFrom: 'pf_remarks'),
  FieldSpec('gratuity_amount', 'গ্র্যাচুইটি', kind: FieldKind.money, min: 0, initialFrom: 'gratuity_amount'),
  FieldSpec('gratuity_remarks', 'গ্র্যাচুইটি: মন্তব্য', initialFrom: 'gratuity_remarks'),
  FieldSpec('staff_security', 'কর্মী জামানত', kind: FieldKind.money, min: 0, initialFrom: 'staff_security'),
  FieldSpec('staff_security_remarks', 'কর্মী জামানত: মন্তব্য', initialFrom: 'staff_security_remarks'),
  FieldSpec('other_payable', 'অন্যান্য পাওনা', kind: FieldKind.money, min: 0, initialFrom: 'other_payable'),
  FieldSpec('other_payable_remarks', 'অন্যান্য পাওনা: মন্তব্য', initialFrom: 'other_payable_remarks'),
  FieldSpec('pf_loan', 'PF ঋণ', kind: FieldKind.money, min: 0, initialFrom: 'pf_loan'),
  FieldSpec('pf_loan_remarks', 'PF ঋণ: মন্তব্য', initialFrom: 'pf_loan_remarks'),
  FieldSpec('motorcycle_loan', 'মোটরসাইকেল ঋণ', kind: FieldKind.money, min: 0, initialFrom: 'motorcycle_loan'),
  FieldSpec('motorcycle_loan_remarks', 'মোটরসাইকেল ঋণ: মন্তব্য', initialFrom: 'motorcycle_loan_remarks'),
  FieldSpec('laptop_loan', 'ল্যাপটপ ঋণ', kind: FieldKind.money, min: 0, initialFrom: 'laptop_loan'),
  FieldSpec('laptop_loan_remarks', 'ল্যাপটপ ঋণ: মন্তব্য', initialFrom: 'laptop_loan_remarks'),
  FieldSpec('other_loan', 'অন্যান্য ঋণ', kind: FieldKind.money, min: 0, initialFrom: 'other_loan'),
  FieldSpec('other_loan_remarks', 'অন্যান্য ঋণ: মন্তব্য', initialFrom: 'other_loan_remarks'),
  FieldSpec('advance_received', 'অগ্রিম গ্রহণ', kind: FieldKind.money, min: 0, initialFrom: 'advance_received'),
  FieldSpec('advance_remarks', 'অগ্রিম গ্রহণ: মন্তব্য', initialFrom: 'advance_remarks'),
  FieldSpec('accounts_comments', 'হিসাব বিভাগের মন্তব্য', kind: FieldKind.multiline, initialFrom: 'accounts_comments'),
];

const _accountsFinal = [
  FieldSpec('unpaid_salary', 'বকেয়া বেতন', kind: FieldKind.money, required: true, min: 0, initialFrom: 'unpaid_salary'),
  FieldSpec('unpaid_salary_remarks', 'বকেয়া বেতন: মন্তব্য', required: true, initialFrom: 'unpaid_salary_remarks'),
  FieldSpec('pf_amount', 'PF', kind: FieldKind.money, required: true, min: 0, initialFrom: 'pf_amount'),
  FieldSpec('pf_remarks', 'PF: মন্তব্য', required: true, initialFrom: 'pf_remarks'),
  FieldSpec('gratuity_amount', 'গ্র্যাচুইটি', kind: FieldKind.money, required: true, min: 0, initialFrom: 'gratuity_amount'),
  FieldSpec('gratuity_remarks', 'গ্র্যাচুইটি: মন্তব্য', required: true, initialFrom: 'gratuity_remarks'),
  FieldSpec('staff_security', 'কর্মী জামানত', kind: FieldKind.money, required: true, min: 0, initialFrom: 'staff_security'),
  FieldSpec('staff_security_remarks', 'কর্মী জামানত: মন্তব্য', required: true, initialFrom: 'staff_security_remarks'),
  FieldSpec('other_payable', 'অন্যান্য পাওনা', kind: FieldKind.money, required: true, min: 0, initialFrom: 'other_payable'),
  FieldSpec('other_payable_remarks', 'অন্যান্য পাওনা: মন্তব্য', required: true, initialFrom: 'other_payable_remarks'),
  FieldSpec('pf_loan', 'PF ঋণ', kind: FieldKind.money, required: true, min: 0, initialFrom: 'pf_loan'),
  FieldSpec('pf_loan_remarks', 'PF ঋণ: মন্তব্য', required: true, initialFrom: 'pf_loan_remarks'),
  FieldSpec('motorcycle_loan', 'মোটরসাইকেল ঋণ', kind: FieldKind.money, required: true, min: 0, initialFrom: 'motorcycle_loan'),
  FieldSpec('motorcycle_loan_remarks', 'মোটরসাইকেল ঋণ: মন্তব্য', required: true, initialFrom: 'motorcycle_loan_remarks'),
  FieldSpec('laptop_loan', 'ল্যাপটপ ঋণ', kind: FieldKind.money, required: true, min: 0, initialFrom: 'laptop_loan'),
  FieldSpec('laptop_loan_remarks', 'ল্যাপটপ ঋণ: মন্তব্য', required: true, initialFrom: 'laptop_loan_remarks'),
  FieldSpec('other_loan', 'অন্যান্য ঋণ', kind: FieldKind.money, required: true, min: 0, initialFrom: 'other_loan'),
  FieldSpec('other_loan_remarks', 'অন্যান্য ঋণ: মন্তব্য', required: true, initialFrom: 'other_loan_remarks'),
  FieldSpec('advance_received', 'অগ্রিম গ্রহণ', kind: FieldKind.money, required: true, min: 0, initialFrom: 'advance_received'),
  FieldSpec('advance_remarks', 'অগ্রিম গ্রহণ: মন্তব্য', required: true, initialFrom: 'advance_remarks'),
  FieldSpec('accounts_comments', 'হিসাব বিভাগের মন্তব্য', kind: FieldKind.multiline, required: true, initialFrom: 'accounts_comments'),
];

const _clearances = ResourceSpec(
  id: 'final-clearances',
  title: 'চূড়ান্ত ছাড়পত্র',
  path: 'final-clearances',
  icon: Icons.assignment_turned_in_outlined,
  listProp: 'clearances',
  titlePath: 'employee_name',
  subtitlePaths: ['staff_id', 'designation_name', 'workplace'],
  statusPath: 'status',
  amountPath: 'net_payable',
  facts: [ValueSpec('dropout_date', 'চাকরি ছাড়ার তারিখ', format: ValueFormat.date), ValueSpec('initiator_name', 'প্রস্তুতকারী')],
  filters: [
    FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: [
      Option('draft', 'খসড়া'),
      Option('submitted_to_hr', 'এইচআরের কাছে'),
      Option('submitted_to_accounts', 'হিসাব বিভাগের কাছে'),
      Option('submitted_to_director_fa', 'পরিচালকের (অর্থ) কাছে'),
      Option('submitted_to_ed', 'নির্বাহী পরিচালকের কাছে'),
      Option('pending_disbursement', 'বিতরণ বাকি'),
      Option('approved', 'সম্পন্ন'),
      Option('rejected', 'বাতিল'),
    ]),
    FieldSpec('month', 'মাস', kind: FieldKind.month),
  ],
  detailPath: 'final-clearances/{id}',
  detailProp: 'clearance',
  sections: [
    SectionSpec('কর্মীর তথ্য', values: [
      ValueSpec('staff_id', 'PIN', format: ValueFormat.text),
      ValueSpec('designation_name', 'পদবি'),
      ValueSpec('department_name', 'বিভাগ'),
      ValueSpec('workplace', 'কর্মস্থল'),
      ValueSpec('program_project', 'কর্মসূচি বা প্রকল্প'),
      ValueSpec('fathers_name', 'পিতার নাম'),
      ValueSpec('mothers_name', 'মাতার নাম'),
      ValueSpec('mobile', 'মোবাইল', format: ValueFormat.text),
      ValueSpec('village', 'গ্রাম'),
      ValueSpec('post_office', 'ডাকঘর'),
      ValueSpec('upazila', 'উপজেলা'),
      ValueSpec('district', 'জেলা'),
      ValueSpec('rejected_reason', 'বাতিলের কারণ'),
      ValueSpec('disbursement_date', 'পরিশোধের তারিখ', format: ValueFormat.date),
    ]),
    SectionSpec('কর্মস্থলের হিসাব', values: [
      ValueSpec('id_card_returned', 'পরিচয়পত্র ফেরত'),
      ValueSpec('sim_returned', 'সিম ফেরত'),
      ValueSpec('member_loan_outstanding', 'সদস্য ঋণ স্থিতি', format: ValueFormat.money),
      ValueSpec('savings_outstanding', 'সঞ্চয় স্থিতি', format: ValueFormat.money),
      ValueSpec('total_member', 'মোট সদস্য'),
      ValueSpec('total_borrower', 'মোট ঋণী'),
      ValueSpec('preparer_comments', 'প্রস্তুতকারীর মন্তব্য'),
    ]),
    SectionSpec('এইচআর যাচাই', values: [
      ValueSpec('joining_date', 'যোগদান', format: ValueFormat.date),
      ValueSpec('confirmation_date', 'স্থায়ীকরণ', format: ValueFormat.date),
      ValueSpec('dropout_date', 'চাকরি ছাড়ার তারিখ', format: ValueFormat.date),
      ValueSpec('service_length_label', 'চাকরিকাল'),
      ValueSpec('leave_balance', 'জমা ছুটি'),
      ValueSpec('hr_issue', 'এইচআর সমস্যা'),
      ValueSpec('hr_issue_note', 'এইচআরের মন্তব্য'),
    ]),
    SectionSpec('পাওনা ও দেনা', values: [
      ValueSpec('unpaid_salary', 'বকেয়া বেতন', format: ValueFormat.money),
      ValueSpec('unpaid_salary_remarks', 'বকেয়া বেতন: মন্তব্য'),
      ValueSpec('pf_amount', 'PF', format: ValueFormat.money),
      ValueSpec('pf_remarks', 'PF: মন্তব্য'),
      ValueSpec('gratuity_amount', 'গ্র্যাচুইটি', format: ValueFormat.money),
      ValueSpec('gratuity_remarks', 'গ্র্যাচুইটি: মন্তব্য'),
      ValueSpec('staff_security', 'কর্মী জামানত', format: ValueFormat.money),
      ValueSpec('staff_security_remarks', 'কর্মী জামানত: মন্তব্য'),
      ValueSpec('other_payable', 'অন্যান্য পাওনা', format: ValueFormat.money),
      ValueSpec('other_payable_remarks', 'অন্যান্য পাওনা: মন্তব্য'),
      ValueSpec('pf_loan', 'PF ঋণ', format: ValueFormat.money),
      ValueSpec('pf_loan_remarks', 'PF ঋণ: মন্তব্য'),
      ValueSpec('motorcycle_loan', 'মোটরসাইকেল ঋণ', format: ValueFormat.money),
      ValueSpec('motorcycle_loan_remarks', 'মোটরসাইকেল ঋণ: মন্তব্য'),
      ValueSpec('laptop_loan', 'ল্যাপটপ ঋণ', format: ValueFormat.money),
      ValueSpec('laptop_loan_remarks', 'ল্যাপটপ ঋণ: মন্তব্য'),
      ValueSpec('other_loan', 'অন্যান্য ঋণ', format: ValueFormat.money),
      ValueSpec('other_loan_remarks', 'অন্যান্য ঋণ: মন্তব্য'),
      ValueSpec('advance_received', 'অগ্রিম গ্রহণ', format: ValueFormat.money),
      ValueSpec('advance_remarks', 'অগ্রিম গ্রহণ: মন্তব্য'),
      ValueSpec('staff_security_interest', 'জামানতের মুনাফা', format: ValueFormat.money),
      ValueSpec('total_payable', 'মোট পাওনা', format: ValueFormat.money),
      ValueSpec('total_adjustable', 'মোট সমন্বয়', format: ValueFormat.money),
      ValueSpec('net_payable', 'নিট পাওনা', format: ValueFormat.money),
      ValueSpec('accounts_comments', 'হিসাব বিভাগের মন্তব্য'),
    ]),
    signatureSection,
  ],
  create: ActionSpec(id: 'create', label: 'নতুন ছাড়পত্র', path: 'final-clearances', when: _canCreate, formPath: 'final-clearances/employees/lookup?limit=25', fields: [
    FieldSpec('employee_id', 'চাকরি ছেড়েছেন এমন কর্মী', kind: FieldKind.employee, required: true, optionsFrom: 'items'),
  ]),
  actions: [
    ActionSpec(id: 'submit', label: 'এইচআরে দাখিল করুন', path: 'final-clearances/{id}/submit', icon: Icons.send_outlined, when: _atField, primary: true, fields: _fieldFinal),
    ActionSpec(id: 'save-field', label: 'খসড়া রাখুন', path: 'final-clearances/{id}', method: 'PUT', icon: Icons.save_outlined, when: _atField, fields: _fieldDraft),
    ActionSpec(id: 'forward-hr', label: 'হিসাব বিভাগে পাঠান', path: 'final-clearances/{id}/forward', icon: Icons.send_outlined, when: _atHr, primary: true, fields: [..._hrFinal, FieldSpec('comments', 'স্বাক্ষরের মন্তব্য', kind: FieldKind.multiline)]),
    ActionSpec(id: 'save-hr', label: 'খসড়া রাখুন', path: 'final-clearances/{id}', method: 'PUT', icon: Icons.save_outlined, when: _atHr, fields: _hrDraft),
    ActionSpec(id: 'forward-accounts', label: 'পরিচালকের (অর্থ) কাছে পাঠান', path: 'final-clearances/{id}/forward', icon: Icons.send_outlined, when: _atAccounts, primary: true, fields: [..._accountsFinal, FieldSpec('comments', 'স্বাক্ষরের মন্তব্য', kind: FieldKind.multiline)]),
    ActionSpec(id: 'save-accounts', label: 'খসড়া রাখুন', path: 'final-clearances/{id}', method: 'PUT', icon: Icons.save_outlined, when: _atAccounts, fields: _accountsDraft),
    ActionSpec(id: 'approve', label: 'অনুমোদন করুন', path: 'final-clearances/{id}/approve', when: _atDecision, primary: true, fields: [requiredComments]),
    ActionSpec(id: 'reject', label: 'বাতিল করুন', path: 'final-clearances/{id}/reject', icon: Icons.cancel_outlined, when: _atDecision, primary: true, destructive: true, fields: [requiredComments]),
    ActionSpec(id: 'disburse', label: 'টাকা পরিশোধ করুন', path: 'final-clearances/{id}/disburse', icon: Icons.payments_outlined, when: _atPayment, primary: true, confirm: 'নিট পাওনা পরিশোধ হয়েছে বলে রেকর্ড হবে।', fields: [
      FieldSpec('disbursement_date', 'পরিশোধের তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
      FieldSpec('comments', 'মন্তব্য', kind: FieldKind.multiline),
    ]),
    ActionSpec(id: 'send-back', label: 'ফেরত পাঠান', path: 'final-clearances/{id}/send-back', icon: Icons.undo, when: _returnable, destructive: true, fields: [requiredComments]),
    ActionSpec(id: 'print', label: 'ছাড়পত্র দেখুন', path: 'final-clearances/{id}/print', method: 'GET', icon: printIcon, download: true),
    ActionSpec(id: 'comment', label: 'মন্তব্য সংশোধন', path: 'final-clearances/{id}/signatures/{signature}/comment', method: 'PUT', icon: Icons.edit_note, when: canCorrectComment, fields: commentFields),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'final-clearances/{id}', method: 'DELETE', icon: deleteIcon, when: superAdminFlag, destructive: true, closes: true, confirm: 'ছাড়পত্রটি মুছে যাবে।', fields: [passwordField]),
  ],
  keywords: 'final clearance settlement ছাড়পত্র চূড়ান্ত পাওনা',
);

const exitResources = [_resignations, _clearances];
