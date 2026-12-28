import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'hr_changes.dart';
import 'hr_shared.dart';

const _genders = [Option('male', 'পুরুষ'), Option('female', 'নারী'), Option('other', 'অন্যান্য')];
const _religions = [Option('Islam', 'ইসলাম'), Option('Hindu', 'হিন্দু'), Option('Christian', 'খ্রিস্টান'), Option('Buddhist', 'বৌদ্ধ'), Option('Sikh', 'শিখ'), Option('Other', 'অন্যান্য')];
const _maritalStatuses = [
  Option('Single', 'একক (Single)'),
  Option('Never Married', 'কখনো বিয়ে করেননি'),
  Option('Unmarried', 'অবিবাহিত'),
  Option('Married', 'বিবাহিত'),
  Option('Separated', 'আলাদা থাকেন'),
  Option('Divorced', 'তালাকপ্রাপ্ত'),
  Option('Widowed', 'বিধবা বা বিপত্নীক'),
];
const _bloodGroups = [Option('A+', 'A+'), Option('A-', 'A-'), Option('B+', 'B+'), Option('B-', 'B-'), Option('AB+', 'AB+'), Option('AB-', 'AB-'), Option('O+', 'O+'), Option('O-', 'O-')];
const _addressTypes = [Option('present', 'বর্তমান'), Option('permanent', 'স্থায়ী')];
const _resultTypes = [Option('gpa', 'GPA'), Option('cgpa', 'CGPA'), Option('other', 'অন্যান্য')];
const _documentTypes = [
  Option('national_id', 'জাতীয় পরিচয়পত্র'),
  Option('passport', 'পাসপোর্ট'),
  Option('driving_license', 'ড্রাইভিং লাইসেন্স'),
  Option('education', 'শিক্ষাগত সনদ'),
  Option('certificate', 'অন্য সনদ'),
  Option('contract', 'চুক্তিপত্র'),
  Option('other', 'অন্যান্য'),
];
const _jobEvents = [
  Option('joining', 'যোগদান'),
  Option('confirmation', 'স্থায়ীকরণ'),
  Option('transfer', 'বদলি'),
  Option('promotion', 'পদোন্নতি'),
  Option('demotion', 'পদাবনতি'),
  Option('redesignation', 'পদবি পরিবর্তন'),
  Option('left', 'চাকরি ছাড়া'),
  Option('final_payment', 'চূড়ান্ত পাওনা'),
];
const _disciplinaryTypes = [
  Option('Warning', 'সতর্কীকরণ'),
  Option('Show Cause Letter', 'কারণ দর্শানোর চিঠি'),
  Option('Explanation Requested', 'ব্যাখ্যা প্রদান'),
  Option('Salary Suspension', 'বেতন স্থগিত'),
  Option('Salary Deduction', 'বেতন কর্তন'),
  Option('Fine', 'জরিমানা'),
  Option('Embezzlement', 'অর্থ আত্মসাৎ'),
  Option('Financial Irregularity', 'আর্থিক অনিয়ম'),
];

bool _hasSpouse(Record v) => const {'Married', 'Widowed', 'Separated'}.contains(v['marital_status']);
bool _isActive(Record r) => r['status'] == 'active';
bool _isInactive(Record r) => r['status'] != 'active';
bool _hasDocuments(Record r) => r['documents'] is List && (r['documents'] as List).isNotEmpty;
String _documentLabel(Record o) => '${o['title']}';

const _personalFields = [
  FieldSpec('name_bn', 'নাম (বাংলা)', initialFrom: 'employee.name_bn'),
  FieldSpec('gender', 'লিঙ্গ', kind: FieldKind.select, options: _genders, initialFrom: 'employee.gender'),
  FieldSpec('religion', 'ধর্ম', kind: FieldKind.select, options: _religions, initialFrom: 'employee.religion'),
  FieldSpec('marital_status', 'বৈবাহিক অবস্থা', kind: FieldKind.select, options: _maritalStatuses, initialFrom: 'employee.marital_status'),
  FieldSpec('spouse_name', 'স্বামী বা স্ত্রীর নাম', required: true, visibleWhen: _hasSpouse, initialFrom: 'employee.spouse_name'),
  FieldSpec('spouse_mobile', 'স্বামী বা স্ত্রীর মোবাইল', required: true, visibleWhen: _hasSpouse, initialFrom: 'employee.spouse_mobile'),
  FieldSpec('date_of_birth', 'জন্ম তারিখ', kind: FieldKind.date, initialFrom: 'employee.date_of_birth'),
  FieldSpec('blood_group', 'রক্তের গ্রুপ', kind: FieldKind.select, options: _bloodGroups, initialFrom: 'employee.blood_group'),
  FieldSpec('nid_number', 'NID বা স্মার্ট কার্ড নম্বর', help: '১০, ১৩ বা ১৭ সংখ্যা।', initialFrom: 'employee.nid_number|employee.smart_card_number'),
  FieldSpec('tin_certificate_no', 'TIN নম্বর', initialFrom: 'employee.tin_certificate_no'),
  FieldSpec('driving_license_no', 'ড্রাইভিং লাইসেন্স', initialFrom: 'employee.driving_license_no'),
  FieldSpec('passport_no', 'পাসপোর্ট নম্বর', initialFrom: 'employee.passport_no'),
  FieldSpec('identification_mark', 'শনাক্তকরণ চিহ্ন', initialFrom: 'employee.identification_mark'),
  FieldSpec('mobile_personal', 'ব্যক্তিগত মোবাইল', required: true, initialFrom: 'employee.mobile_personal'),
  FieldSpec('mobile_official', 'অফিসের মোবাইল', initialFrom: 'employee.mobile_official'),
  FieldSpec('email', 'ইমেইল', initialFrom: 'employee.email'),
  FieldSpec('fathers_name', 'পিতার নাম', initialFrom: 'employee.fathers_name'),
  FieldSpec('fathers_mobile', 'পিতার মোবাইল', initialFrom: 'employee.fathers_mobile'),
  FieldSpec('mothers_name', 'মাতার নাম', initialFrom: 'employee.mothers_name'),
  FieldSpec('mothers_mobile', 'মাতার মোবাইল', initialFrom: 'employee.mothers_mobile'),
];

const _workFields = [
  FieldSpec('department_id', 'বিভাগ', kind: FieldKind.select, required: true, optionsFrom: 'departments', initialFrom: 'employee.department_id'),
  FieldSpec('program_id', 'কর্মসূচি', kind: FieldKind.select, optionsFrom: 'programs', initialFrom: 'employee.program_id'),
  FieldSpec('project_id', 'প্রকল্প', kind: FieldKind.select, optionsFrom: 'projects', initialFrom: 'employee.project_id'),
  FieldSpec('reporting_to', 'যাঁর অধীনে কাজ করেন', kind: FieldKind.employee, optionsFrom: 'managers', initialFrom: 'employee.reporting_to'),
  FieldSpec('is_project_employee', 'প্রকল্পের কর্মী', kind: FieldKind.toggle, initialFrom: 'employee.is_project_employee'),
  FieldSpec('is_custodian', 'সম্পদের দায়িত্বপ্রাপ্ত (Custodian)', kind: FieldKind.toggle, initialFrom: 'employee.is_custodian'),
];

const _salaryFields = [
  FieldSpec('payscale_id', 'বেতন কাঠামো', kind: FieldKind.select, optionsFrom: 'payscales', initialFrom: 'employee.payscale_id|activePayscaleId'),
  FieldSpec('salary_grade_id', 'গ্রেড', kind: FieldKind.select, optionsFrom: 'payrollGrades', optionLabel: gradeLabel, dependsOn: 'payscale_id', optionParent: 'payscale_id', initialFrom: 'employee.salary_grade_id'),
  FieldSpec('salary_step_id', 'ধাপ', kind: FieldKind.select, optionsFrom: 'payrollSteps', optionLabel: stepLabel, dependsOn: 'salary_grade_id', optionParent: 'salary_grade_id', help: 'ধাপ বদলালে বেতনের খাতগুলো নতুন করে হিসাব হবে।', initialFrom: 'employee.salary_step_id'),
];

const _mediaFields = [
  FieldSpec('photo', 'ছবি', kind: FieldKind.file, help: 'JPG, PNG, GIF বা WEBP। সর্বোচ্চ ৪ MB।'),
  FieldSpec('signature', 'স্বাক্ষর', kind: FieldKind.file, help: 'JPG, PNG, GIF বা WEBP। সর্বোচ্চ ৪ MB।'),
];

const _createLists = [
  FieldSpec('addresses', 'ঠিকানা', kind: FieldKind.rows, columns: [
    FieldSpec('type', 'ধরন', kind: FieldKind.select, required: true, options: _addressTypes, initialFrom: 'type'),
    FieldSpec('division', 'বিভাগ (Division)', kind: FieldKind.select, optionsFrom: 'locations.divisions', initialFrom: 'division'),
    FieldSpec('district', 'জেলা', initialFrom: 'district'),
    FieldSpec('upazila', 'উপজেলা বা থানা', initialFrom: 'upazila'),
    FieldSpec('union', 'ইউনিয়ন', initialFrom: 'union'),
    FieldSpec('village', 'গ্রাম', initialFrom: 'village'),
    FieldSpec('address_details', 'বিস্তারিত ঠিকানা', kind: FieldKind.multiline, initialFrom: 'address_details'),
  ]),
  FieldSpec('educations', 'শিক্ষাগত যোগ্যতা', kind: FieldKind.rows, columns: [
    FieldSpec('degree', 'ডিগ্রি', kind: FieldKind.select, required: true, optionsFrom: 'educationDegrees', initialFrom: 'degree'),
    FieldSpec('institute', 'প্রতিষ্ঠান', initialFrom: 'institute'),
    FieldSpec('board', 'বোর্ড বা বিশ্ববিদ্যালয়', kind: FieldKind.select, optionsFrom: 'educationBoards', initialFrom: 'board'),
    FieldSpec('group_name', 'বিভাগ বা শাখা', kind: FieldKind.select, optionsFrom: 'educationGroups', initialFrom: 'group_name'),
    FieldSpec('subject', 'বিষয়', initialFrom: 'subject'),
    FieldSpec('result_type', 'ফলের ধরন', kind: FieldKind.select, options: _resultTypes, initialFrom: 'result_type'),
    FieldSpec('result_value', 'ফল', initialFrom: 'result_value'),
    FieldSpec('passing_year', 'পাসের বছর', kind: FieldKind.number, min: 1900, max: 2100, initialFrom: 'passing_year'),
  ]),
  FieldSpec('nominees', 'নমিনি', kind: FieldKind.rows, columns: [
    FieldSpec('name', 'নাম', required: true, initialFrom: 'name'),
    FieldSpec('relation', 'সম্পর্ক', kind: FieldKind.select, optionsFrom: 'relations', initialFrom: 'relation'),
    FieldSpec('contact', 'মোবাইল', initialFrom: 'contact'),
    FieldSpec('date_of_birth', 'জন্ম তারিখ', kind: FieldKind.date, initialFrom: 'date_of_birth'),
    FieldSpec('share', 'অংশ (%)', kind: FieldKind.number, min: 0, max: 100, initialFrom: 'share'),
  ]),
  FieldSpec('guarantors', 'জামিনদার', kind: FieldKind.rows, columns: [
    FieldSpec('name', 'নাম', required: true, initialFrom: 'name'),
    FieldSpec('father_name', 'পিতার নাম', initialFrom: 'father_name'),
    FieldSpec('phone', 'মোবাইল', initialFrom: 'phone'),
    FieldSpec('relation', 'সম্পর্ক', kind: FieldKind.select, optionsFrom: 'relations', initialFrom: 'relation'),
    FieldSpec('age', 'বয়স', kind: FieldKind.number, min: 0, max: 150, initialFrom: 'age'),
    FieldSpec('occupation', 'পেশা', initialFrom: 'occupation'),
    FieldSpec('organization', 'প্রতিষ্ঠান', initialFrom: 'organization'),
    FieldSpec('designation', 'পদবি', initialFrom: 'designation'),
    FieldSpec('nid', 'NID', initialFrom: 'nid'),
    FieldSpec('email', 'ইমেইল', initialFrom: 'email'),
    FieldSpec('address', 'ঠিকানা', kind: FieldKind.multiline, initialFrom: 'address'),
  ]),
  FieldSpec('guarantor_cheques', 'জামিনদারের চেক', kind: FieldKind.rows, columns: [
    FieldSpec('bank_name', 'ব্যাংক', kind: FieldKind.select, optionsFrom: 'banks', initialFrom: 'bank_name'),
    FieldSpec('branch_name', 'ব্যাংকের শাখা', initialFrom: 'branch_name'),
    FieldSpec('cheque_no', 'চেক নম্বর', initialFrom: 'cheque_no'),
    FieldSpec('qty', 'সংখ্যা', kind: FieldKind.number, min: 0, initialFrom: 'qty'),
  ]),
  FieldSpec('collateral_receive_cheques', 'জমা রাখা চেক', kind: FieldKind.rows, columns: [
    FieldSpec('bank_name', 'ব্যাংক', kind: FieldKind.select, optionsFrom: 'banks', initialFrom: 'bank_name'),
    FieldSpec('branch_name', 'ব্যাংকের শাখা', initialFrom: 'branch_name'),
    FieldSpec('cheque_no', 'চেক নম্বর', initialFrom: 'cheque_no'),
    FieldSpec('qty', 'সংখ্যা', kind: FieldKind.number, min: 0, initialFrom: 'qty'),
    FieldSpec('notes', 'মন্তব্য', initialFrom: 'notes'),
  ]),
  FieldSpec('assets', 'দেওয়া সামগ্রী', kind: FieldKind.rows, columns: [
    FieldSpec('serial', 'ক্রমিক', kind: FieldKind.number, min: 0, initialFrom: 'serial'),
    FieldSpec('asset_no', 'সামগ্রী নম্বর', initialFrom: 'asset_no'),
    FieldSpec('name', 'নাম', required: true, initialFrom: 'name'),
    FieldSpec('provided_quality', 'পরিমাণ বা মান', initialFrom: 'provided_quality'),
    FieldSpec('asset_price', 'দাম', kind: FieldKind.money, min: 0, initialFrom: 'asset_price'),
    FieldSpec('details', 'বিবরণ', kind: FieldKind.multiline, initialFrom: 'details'),
  ]),
  FieldSpec('experiences', 'আগের অভিজ্ঞতা', kind: FieldKind.rows, columns: [
    FieldSpec('organization', 'প্রতিষ্ঠান', required: true, initialFrom: 'organization'),
    FieldSpec('designation', 'পদবি', initialFrom: 'designation'),
    FieldSpec('department', 'বিভাগ', initialFrom: 'department'),
    FieldSpec('from_date', 'শুরু', kind: FieldKind.date, initialFrom: 'from_date'),
    FieldSpec('to_date', 'শেষ', kind: FieldKind.date, initialFrom: 'to_date'),
    FieldSpec('address', 'ঠিকানা বা দায়িত্ব', kind: FieldKind.multiline, initialFrom: 'address'),
  ]),
  FieldSpec('trainings', 'প্রশিক্ষণ', kind: FieldKind.rows, columns: [
    FieldSpec('training_title', 'প্রশিক্ষণের নাম', required: true, initialFrom: 'training_title'),
    FieldSpec('institute', 'প্রতিষ্ঠান', initialFrom: 'institute'),
    FieldSpec('duration', 'সময়কাল', initialFrom: 'duration'),
    FieldSpec('address', 'ঠিকানা', initialFrom: 'address'),
    FieldSpec('remarks', 'মন্তব্য', initialFrom: 'remarks'),
  ]),
  FieldSpec('documents', 'নথি', kind: FieldKind.rows, columns: [
    FieldSpec('document_type', 'ধরন', kind: FieldKind.select, required: true, options: _documentTypes, initialFrom: 'document_type'),
    FieldSpec('title', 'শিরোনাম', required: true, initialFrom: 'title'),
    FieldSpec('description', 'বিবরণ', initialFrom: 'description'),
    FieldSpec('expiry_date', 'মেয়াদ শেষ', kind: FieldKind.date, initialFrom: 'expiry_date'),
    FieldSpec('file', 'ফাইল', kind: FieldKind.file, required: true, help: 'JPG, PNG, PDF বা Word। সর্বোচ্চ ৫ MB।', initialFrom: 'file'),
  ]),
];

/// The website deletes every child row that is missing from an update, so the edit form
/// must carry them all, including the ones it only passes through unseen.
const _editLists = [
  FieldSpec('addresses', 'ঠিকানা', kind: FieldKind.rows, initialFrom: 'employee.addresses', columns: [
    FieldSpec('type', 'ধরন', kind: FieldKind.select, required: true, options: _addressTypes, initialFrom: 'type'),
    FieldSpec('division', 'বিভাগ (Division)', kind: FieldKind.select, optionsFrom: 'locations.divisions', initialFrom: 'division'),
    FieldSpec('district', 'জেলা', initialFrom: 'district'),
    FieldSpec('upazila', 'উপজেলা বা থানা', initialFrom: 'upazila'),
    FieldSpec('union', 'ইউনিয়ন', initialFrom: 'union'),
    FieldSpec('village', 'গ্রাম', initialFrom: 'village'),
    FieldSpec('address_details', 'বিস্তারিত ঠিকানা', kind: FieldKind.multiline, initialFrom: 'address_details'),
  ]),
  FieldSpec('educations', 'শিক্ষাগত যোগ্যতা', kind: FieldKind.rows, initialFrom: 'employee.educations', columns: [
    FieldSpec('degree', 'ডিগ্রি', kind: FieldKind.select, required: true, optionsFrom: 'educationDegrees', initialFrom: 'degree'),
    FieldSpec('institute', 'প্রতিষ্ঠান', initialFrom: 'institute'),
    FieldSpec('board', 'বোর্ড বা বিশ্ববিদ্যালয়', kind: FieldKind.select, optionsFrom: 'educationBoards', initialFrom: 'board'),
    FieldSpec('group_name', 'বিভাগ বা শাখা', kind: FieldKind.select, optionsFrom: 'educationGroups', initialFrom: 'group_name'),
    FieldSpec('subject', 'বিষয়', initialFrom: 'subject'),
    FieldSpec('result_type', 'ফলের ধরন', kind: FieldKind.select, options: _resultTypes, initialFrom: 'result_type'),
    FieldSpec('result_value', 'ফল', initialFrom: 'result_value'),
    FieldSpec('passing_year', 'পাসের বছর', kind: FieldKind.number, min: 1900, max: 2100, initialFrom: 'passing_year'),
  ]),
  FieldSpec('nominees', 'নমিনি', kind: FieldKind.rows, initialFrom: 'employee.nominees', columns: [
    FieldSpec('name', 'নাম', required: true, initialFrom: 'name'),
    FieldSpec('relation', 'সম্পর্ক', kind: FieldKind.select, optionsFrom: 'relations', initialFrom: 'relation'),
    FieldSpec('contact', 'মোবাইল', initialFrom: 'contact'),
    FieldSpec('date_of_birth', 'জন্ম তারিখ', kind: FieldKind.date, initialFrom: 'date_of_birth'),
    FieldSpec('share', 'অংশ (%)', kind: FieldKind.number, min: 0, max: 100, initialFrom: 'share'),
  ]),
  FieldSpec('guarantors', 'জামিনদার', kind: FieldKind.rows, initialFrom: 'employee.guarantors', columns: [
    FieldSpec('name', 'নাম', required: true, initialFrom: 'name'),
    FieldSpec('father_name', 'পিতার নাম', initialFrom: 'father_name'),
    FieldSpec('phone', 'মোবাইল', initialFrom: 'phone'),
    FieldSpec('relation', 'সম্পর্ক', kind: FieldKind.select, optionsFrom: 'relations', initialFrom: 'relation'),
    FieldSpec('age', 'বয়স', kind: FieldKind.number, min: 0, max: 150, initialFrom: 'age'),
    FieldSpec('occupation', 'পেশা', initialFrom: 'occupation'),
    FieldSpec('organization', 'প্রতিষ্ঠান', initialFrom: 'organization'),
    FieldSpec('designation', 'পদবি', initialFrom: 'designation'),
    FieldSpec('nid', 'NID', initialFrom: 'nid'),
    FieldSpec('email', 'ইমেইল', initialFrom: 'email'),
    FieldSpec('address', 'ঠিকানা', kind: FieldKind.multiline, initialFrom: 'address'),
  ]),
  FieldSpec('guarantor_cheques', 'জামিনদারের চেক', kind: FieldKind.rows, initialFrom: 'employee.guarantor_cheques', columns: [
    FieldSpec('bank_name', 'ব্যাংক', kind: FieldKind.select, optionsFrom: 'banks', initialFrom: 'bank_name'),
    FieldSpec('branch_name', 'ব্যাংকের শাখা', initialFrom: 'branch_name'),
    FieldSpec('cheque_no', 'চেক নম্বর', initialFrom: 'cheque_no'),
    FieldSpec('qty', 'সংখ্যা', kind: FieldKind.number, min: 0, initialFrom: 'qty'),
  ]),
  FieldSpec('collateral_receive_cheques', 'জমা রাখা চেক', kind: FieldKind.rows, initialFrom: 'employee.collateral_receive_cheques', columns: [
    FieldSpec('bank_name', 'ব্যাংক', kind: FieldKind.select, optionsFrom: 'banks', initialFrom: 'bank_name'),
    FieldSpec('branch_name', 'ব্যাংকের শাখা', initialFrom: 'branch_name'),
    FieldSpec('cheque_no', 'চেক নম্বর', initialFrom: 'cheque_no'),
    FieldSpec('qty', 'সংখ্যা', kind: FieldKind.number, min: 0, initialFrom: 'qty'),
    FieldSpec('notes', 'মন্তব্য', initialFrom: 'notes'),
  ]),
  FieldSpec('assets', 'দেওয়া সামগ্রী', kind: FieldKind.rows, initialFrom: 'employee.assets', columns: [
    FieldSpec('serial', 'ক্রমিক', kind: FieldKind.number, min: 0, initialFrom: 'serial'),
    FieldSpec('asset_no', 'সামগ্রী নম্বর', initialFrom: 'asset_no'),
    FieldSpec('name', 'নাম', required: true, initialFrom: 'name'),
    FieldSpec('provided_quality', 'পরিমাণ বা মান', initialFrom: 'provided_quality'),
    FieldSpec('asset_price', 'দাম', kind: FieldKind.money, min: 0, initialFrom: 'asset_price'),
    FieldSpec('details', 'বিবরণ', kind: FieldKind.multiline, initialFrom: 'details'),
  ]),
  FieldSpec('experiences', 'আগের অভিজ্ঞতা', kind: FieldKind.rows, initialFrom: 'employee.experiences', columns: [
    FieldSpec('organization', 'প্রতিষ্ঠান', required: true, initialFrom: 'organization'),
    FieldSpec('designation', 'পদবি', initialFrom: 'designation'),
    FieldSpec('department', 'বিভাগ', initialFrom: 'department'),
    FieldSpec('from_date', 'শুরু', kind: FieldKind.date, initialFrom: 'from_date'),
    FieldSpec('to_date', 'শেষ', kind: FieldKind.date, initialFrom: 'to_date'),
    FieldSpec('address', 'ঠিকানা বা দায়িত্ব', kind: FieldKind.multiline, initialFrom: 'address'),
  ]),
  FieldSpec('trainings', 'প্রশিক্ষণ', kind: FieldKind.rows, initialFrom: 'employee.trainings', columns: [
    FieldSpec('training_title', 'প্রশিক্ষণের নাম', required: true, initialFrom: 'training_title'),
    FieldSpec('institute', 'প্রতিষ্ঠান', initialFrom: 'institute'),
    FieldSpec('duration', 'সময়কাল', initialFrom: 'duration'),
    FieldSpec('address', 'ঠিকানা', initialFrom: 'address'),
    FieldSpec('remarks', 'মন্তব্য', initialFrom: 'remarks'),
  ]),
  FieldSpec('documents', 'নথি', kind: FieldKind.rows, initialFrom: 'employee.documents', columns: [
    FieldSpec('id', '', kind: FieldKind.hidden, initialFrom: 'id'),
    FieldSpec('document_type', 'ধরন', kind: FieldKind.select, required: true, options: _documentTypes, initialFrom: 'document_type'),
    FieldSpec('title', 'শিরোনাম', required: true, initialFrom: 'title'),
    FieldSpec('description', 'বিবরণ', initialFrom: 'description'),
    FieldSpec('expiry_date', 'মেয়াদ শেষ', kind: FieldKind.date, initialFrom: 'expiry_date'),
    FieldSpec('file', 'ফাইল', kind: FieldKind.file, help: 'JPG, PNG, PDF বা Word। সর্বোচ্চ ৫ MB।', initialFrom: 'file'),
  ]),
  FieldSpec('job_histories', 'চাকরির ইতিহাস', kind: FieldKind.rows, initialFrom: 'employee.job_histories', columns: [
    FieldSpec('event_type', 'ঘটনা', kind: FieldKind.select, required: true, options: _jobEvents, initialFrom: 'event_type'),
    FieldSpec('event_date', 'তারিখ', kind: FieldKind.date, initialFrom: 'event_date'),
    FieldSpec('from_branch_id', 'আগের শাখা', kind: FieldKind.select, optionsFrom: 'branches', initialFrom: 'from_branch_id'),
    FieldSpec('to_branch_id', 'নতুন শাখা', kind: FieldKind.select, optionsFrom: 'branches', initialFrom: 'to_branch_id'),
    FieldSpec('from_department_id', 'আগের বিভাগ', kind: FieldKind.select, optionsFrom: 'departments', initialFrom: 'from_department_id'),
    FieldSpec('to_department_id', 'নতুন বিভাগ', kind: FieldKind.select, optionsFrom: 'departments', initialFrom: 'to_department_id'),
    FieldSpec('from_designation_id', 'আগের পদবি', kind: FieldKind.select, optionsFrom: 'designations', initialFrom: 'from_designation_id'),
    FieldSpec('to_designation_id', 'নতুন পদবি', kind: FieldKind.select, optionsFrom: 'designations', initialFrom: 'to_designation_id'),
    FieldSpec('cause_of_separation', 'চাকরি ছাড়ার কারণ', kind: FieldKind.select, options: separationCauses, initialFrom: 'cause_of_separation'),
    FieldSpec('amount_received', 'চূড়ান্ত পাওনা', kind: FieldKind.money, min: 0, initialFrom: 'amount_received'),
    FieldSpec('remarks', 'মন্তব্য (চাকরি ছাড়লে ধরন)', initialFrom: 'remarks'),
  ]),
  FieldSpec('disciplinary_actions', 'শৃঙ্খলামূলক ব্যবস্থা', kind: FieldKind.rows, initialFrom: 'employee.disciplinary_actions', columns: [
    FieldSpec('action_type', 'ধরন', kind: FieldKind.select, required: true, options: _disciplinaryTypes, initialFrom: 'action_type'),
    FieldSpec('action_date', 'তারিখ', kind: FieldKind.date, required: true, initialFrom: 'action_date'),
    FieldSpec('details', 'বিবরণ', kind: FieldKind.multiline, initialFrom: 'details'),
  ]),
  FieldSpec('bank', 'ব্যাংক', kind: FieldKind.hidden, initialFrom: 'employee.bank'),
  FieldSpec('collateral', 'জামানত', kind: FieldKind.hidden, initialFrom: 'employee.collateral'),
];

/// Create, edit and delete carry employees.view because that is all the route checks today.
const _employees = ResourceSpec(
  id: 'employees',
  title: 'কর্মী',
  path: 'employees',
  icon: Icons.groups_outlined,
  permission: 'employees.view',
  listProp: 'employees',
  titlePath: 'name_bn|name_en',
  subtitlePaths: ['pin', 'designation.name', 'branch.name'],
  statusPath: 'status',
  facts: [ValueSpec('mobile_personal', 'মোবাইল', format: ValueFormat.text), ValueSpec('department.name', 'বিভাগ')],
  filters: [
    FieldSpec('status', 'অবস্থা', kind: FieldKind.select, options: [Option('active', 'সক্রিয়'), Option('inactive', 'নিষ্ক্রিয়'), Option('on_leave', 'ছুটিতে'), Option('terminated', 'অব্যাহতি')]),
    FieldSpec('branch_id', 'শাখা', kind: FieldKind.select, optionsFrom: 'branches'),
    FieldSpec('department_id', 'বিভাগ', kind: FieldKind.select, optionsFrom: 'departments'),
    FieldSpec('designation_id', 'পদবি', kind: FieldKind.select, optionsFrom: 'designations'),
    FieldSpec('employee_type_id', 'কর্মীর ধরন', kind: FieldKind.select, optionsFrom: 'employee_types'),
    FieldSpec('project_id', 'প্রকল্প', kind: FieldKind.select, optionsFrom: 'projects'),
    FieldSpec('gender', 'লিঙ্গ', kind: FieldKind.select, options: _genders),
  ],
  summary: [ValueSpec('stats.total', 'মোট'), ValueSpec('stats.active', 'সক্রিয়'), ValueSpec('stats.on_leave', 'ছুটিতে'), ValueSpec('stats.inactive', 'নিষ্ক্রিয়')],
  detailPath: 'employees/{id}',
  detailProp: 'employee',
  sections: [
    SectionSpec('চাকরি', values: [
      ValueSpec('pin', 'PIN', format: ValueFormat.text),
      ValueSpec('designation.name', 'পদবি'),
      ValueSpec('joining_designation.name', 'যোগদানের পদবি'),
      ValueSpec('department.name', 'বিভাগ'),
      ValueSpec('branch.name', 'শাখা'),
      ValueSpec('employee_type.name', 'কর্মীর ধরন'),
      ValueSpec('manager.name_bn|manager.name_en', 'যাঁর অধীনে কাজ করেন'),
      ValueSpec('joining_date', 'যোগদান', format: ValueFormat.date),
      ValueSpec('confirmation_date', 'স্থায়ীকরণ', format: ValueFormat.date),
      ValueSpec('last_promotion_date', 'শেষ পদোন্নতি', format: ValueFormat.date),
      ValueSpec('last_increment_date', 'শেষ বেতন বৃদ্ধি', format: ValueFormat.date),
      ValueSpec('dropout_date', 'চাকরি ছাড়ার তারিখ', format: ValueFormat.date),
      ValueSpec('basic_salary|salary_step.basic_salary', 'মূল বেতন', format: ValueFormat.money),
      ValueSpec('pf_balance', 'PF স্থিতি', format: ValueFormat.money),
    ]),
    SectionSpec('ব্যক্তিগত তথ্য', values: [
      ValueSpec('name_en', 'নাম (ইংরেজি)'),
      ValueSpec('mobile_personal', 'ব্যক্তিগত মোবাইল', format: ValueFormat.text),
      ValueSpec('mobile_official', 'অফিসের মোবাইল', format: ValueFormat.text),
      ValueSpec('email', 'ইমেইল'),
      ValueSpec('date_of_birth', 'জন্ম তারিখ', format: ValueFormat.date),
      ValueSpec('gender', 'লিঙ্গ', format: ValueFormat.status),
      ValueSpec('religion', 'ধর্ম'),
      ValueSpec('marital_status', 'বৈবাহিক অবস্থা'),
      ValueSpec('spouse_name', 'স্বামী বা স্ত্রী'),
      ValueSpec('blood_group', 'রক্তের গ্রুপ'),
      ValueSpec('nid_number|smart_card_number', 'NID', format: ValueFormat.text),
      ValueSpec('fathers_name', 'পিতার নাম'),
      ValueSpec('mothers_name', 'মাতার নাম'),
    ]),
    SectionSpec('ঠিকানা', listPath: 'addresses', itemTitle: 'village|upazila|district', itemValues: [
      ValueSpec('type', 'ধরন', format: ValueFormat.status),
      ValueSpec('union', 'ইউনিয়ন'),
      ValueSpec('upazila', 'উপজেলা'),
      ValueSpec('district', 'জেলা'),
      ValueSpec('address_details', 'বিস্তারিত'),
    ]),
    SectionSpec('ব্যাংক হিসাব', values: [ValueSpec('bank.bank_name', 'ব্যাংক'), ValueSpec('bank.branch_name', 'শাখা'), ValueSpec('bank.account_no', 'হিসাব নম্বর', format: ValueFormat.text)]),
    SectionSpec('শিক্ষাগত যোগ্যতা', listPath: 'educations', itemTitle: 'degree', itemValues: [ValueSpec('institute', 'প্রতিষ্ঠান'), ValueSpec('board', 'বোর্ড'), ValueSpec('result_value', 'ফল'), ValueSpec('passing_year', 'পাসের বছর')]),
    SectionSpec('নমিনি', listPath: 'nominees', itemTitle: 'name', itemValues: [ValueSpec('relation', 'সম্পর্ক'), ValueSpec('contact', 'মোবাইল', format: ValueFormat.text), ValueSpec('share', 'অংশ (%)')]),
    SectionSpec('জামিনদার', listPath: 'guarantors', itemTitle: 'name', itemValues: [ValueSpec('relation', 'সম্পর্ক'), ValueSpec('phone', 'মোবাইল', format: ValueFormat.text), ValueSpec('occupation', 'পেশা'), ValueSpec('address', 'ঠিকানা')]),
    SectionSpec('দেওয়া সামগ্রী', listPath: 'assets', itemTitle: 'name', itemValues: [ValueSpec('asset_no', 'সামগ্রী নম্বর'), ValueSpec('details', 'বিবরণ')]),
    SectionSpec('আগের অভিজ্ঞতা', listPath: 'experiences', itemTitle: 'organization', itemValues: [ValueSpec('designation', 'পদবি'), ValueSpec('from_date', 'শুরু', format: ValueFormat.date), ValueSpec('to_date', 'শেষ', format: ValueFormat.date)]),
    SectionSpec('প্রশিক্ষণ', listPath: 'trainings', itemTitle: 'training_title', itemValues: [ValueSpec('institute', 'প্রতিষ্ঠান'), ValueSpec('duration', 'সময়কাল')]),
    SectionSpec('নথি', listPath: 'documents', itemTitle: 'title', itemValues: [ValueSpec('document_type', 'ধরন', format: ValueFormat.status), ValueSpec('expiry_date', 'মেয়াদ শেষ', format: ValueFormat.date)]),
    SectionSpec('চাকরির ইতিহাস', listPath: 'jobHistoryTimeline', itemTitle: 'event_date', itemValues: [
      ValueSpec('event_type', 'ঘটনা', format: ValueFormat.status),
      ValueSpec('from_designation_name', 'আগের পদবি'),
      ValueSpec('to_designation_name', 'নতুন পদবি'),
      ValueSpec('from_branch_name', 'আগের শাখা'),
      ValueSpec('to_branch_name', 'নতুন শাখা'),
      ValueSpec('order_no', 'আদেশ নম্বর'),
      ValueSpec('remarks', 'মন্তব্য'),
    ]),
    SectionSpec('সামনের পরিবর্তন', listPath: 'upcomingEvents', itemTitle: 'event_date', itemValues: [ValueSpec('event_type', 'ঘটনা', format: ValueFormat.status), ValueSpec('to_branch_name', 'নতুন শাখা'), ValueSpec('to_designation_name', 'নতুন পদবি')]),
    SectionSpec('শৃঙ্খলামূলক ব্যবস্থা', listPath: 'disciplinaryActions', itemTitle: 'action_type', itemValues: [ValueSpec('action_date', 'তারিখ', format: ValueFormat.date), ValueSpec('details', 'বিবরণ')]),
    SectionSpec('এ বছরের ছুটি', listPath: 'currentYearLeaveBalances', itemTitle: 'leave_type.name', itemValues: [ValueSpec('allocated_days', 'বরাদ্দ'), ValueSpec('used_days', 'নেওয়া হয়েছে'), ValueSpec('remaining_days', 'বাকি')]),
  ],
  create: ActionSpec(id: 'create', label: 'নতুন কর্মী', path: 'employees', permission: 'employees.view', formPath: 'employees/create', fields: [
    FieldSpec('pin', 'PIN', required: true),
    FieldSpec('name_en', 'নাম (ইংরেজি)', required: true),
    FieldSpec('current_branch_id', 'শাখা', kind: FieldKind.select, required: true, optionsFrom: 'branches'),
    FieldSpec('employee_type_id', 'কর্মীর ধরন', kind: FieldKind.select, required: true, optionsFrom: 'employeeTypes'),
    FieldSpec('joining_designation_id', 'যোগদানের পদবি', kind: FieldKind.select, required: true, optionsFrom: 'designations'),
    FieldSpec('last_designation_id', 'বর্তমান পদবি', kind: FieldKind.select, optionsFrom: 'designations', help: 'খালি রাখলে যোগদানের পদবিই থাকবে।'),
    FieldSpec('joining_date', 'যোগদানের তারিখ', kind: FieldKind.date, required: true, initial: 'today'),
    FieldSpec('confirmation_date', 'স্থায়ীকরণের তারিখ', kind: FieldKind.date, help: 'এখনো স্থায়ী না হলে খালি রাখুন।'),
    ..._workFields,
    ..._personalFields,
    ..._salaryFields,
    ..._mediaFields,
    ..._createLists,
  ]),
  pageActions: [
    ActionSpec(id: 'export', label: 'কর্মীর তালিকা (Excel)', path: 'employees/export.xlsx', method: 'GET', icon: Icons.table_view_outlined, permission: 'employees.view', download: true),
    ActionSpec(id: 'blank-form', label: 'খালি তথ্য ফরম', path: 'employees-blank-form', method: 'GET', icon: printIcon, permission: 'employees.view', download: true),
  ],
  actions: [
    ActionSpec(id: 'edit', label: 'সম্পাদনা', path: 'employees/{id}', method: 'PUT', icon: editIcon, permission: 'employees.view', formPath: 'employees/{id}/edit', confirm: 'শাখা, পদবি, যোগদান ও স্থায়ীকরণ বদলাতে নিচের চাকরির ইতিহাস ঠিক করুন।', fields: [
      FieldSpec('pin', 'PIN', required: true, initialFrom: 'employee.pin'),
      FieldSpec('name_en', 'নাম (ইংরেজি)', required: true, initialFrom: 'employee.name_en'),
      FieldSpec('employee_type_id', 'কর্মীর ধরন', kind: FieldKind.select, optionsFrom: 'employeeTypes', initialFrom: 'employee.employee_type_id'),
      FieldSpec('current_branch_id', '', kind: FieldKind.hidden, initialFrom: 'employee.current_branch_id'),
      FieldSpec('joining_designation_id', '', kind: FieldKind.hidden, initialFrom: 'employee.joining_designation_id|employee.designation_id'),
      FieldSpec('last_designation_id', '', kind: FieldKind.hidden, initialFrom: 'employee.designation_id'),
      FieldSpec('joining_date', '', kind: FieldKind.hidden, initialFrom: 'employee.joining_date'),
      FieldSpec('confirmation_date', '', kind: FieldKind.hidden, initialFrom: 'employee.confirmation_date'),
      ..._workFields,
      ..._personalFields,
      ..._salaryFields,
      ..._mediaFields,
      ..._editLists,
    ]),
    ActionSpec(id: 'add-document', label: 'নথি যোগ করুন', path: 'employees/{id}/documents', icon: Icons.upload_file_outlined, permission: 'employees.edit', formPath: 'employees/{id}/documents/create', fields: [
      FieldSpec('document_type', 'ধরন', kind: FieldKind.select, required: true, options: _documentTypes),
      FieldSpec('title', 'শিরোনাম', required: true),
      FieldSpec('file', 'ফাইল', kind: FieldKind.file, required: true, help: 'JPG, PNG, PDF বা Word। সর্বোচ্চ ৫ MB।'),
      FieldSpec('expiry_date', 'মেয়াদ শেষ', kind: FieldKind.date),
      FieldSpec('description', 'বিবরণ', kind: FieldKind.multiline),
    ]),
    ActionSpec(id: 'open-document', label: 'নথি দেখুন', path: 'employees/{id}/documents/{document}/download', method: 'GET', icon: Icons.description_outlined, permission: 'employees.view', when: _hasDocuments, download: true, fields: [
      FieldSpec('document', 'নথি', kind: FieldKind.select, required: true, optionsFrom: 'documents', optionLabel: _documentLabel),
    ]),
    ActionSpec(id: 'delete-document', label: 'নথি মুছুন', path: 'employees/{id}/documents/{document}', method: 'DELETE', icon: Icons.delete_sweep_outlined, permission: 'employees.delete', when: _hasDocuments, destructive: true, fields: [
      FieldSpec('document', 'নথি', kind: FieldKind.select, required: true, optionsFrom: 'documents', optionLabel: _documentLabel),
    ]),
    ActionSpec(id: 'leave-pdf', label: 'ছুটির বিবরণী (PDF)', path: 'employees/{id}/leaves/download', method: 'GET', icon: Icons.picture_as_pdf_outlined, permission: 'employees.view', download: true),
    ActionSpec(id: 'movement-pdf', label: 'মুভমেন্টের বিবরণী (PDF)', path: 'employees/{id}/movements/download', method: 'GET', icon: Icons.picture_as_pdf_outlined, permission: 'employees.view', download: true),
    ActionSpec(id: 'deactivate', label: 'নিষ্ক্রিয় করুন', path: 'employees/{id}/status', method: 'PATCH', icon: Icons.person_off_outlined, permission: 'employees.edit', when: _isActive, destructive: true, fixed: {'active': false}, confirm: 'কর্মী আর অ্যাপ বা ওয়েবসাইটে ঢুকতে পারবেন না।'),
    ActionSpec(id: 'activate', label: 'সক্রিয় করুন', path: 'employees/{id}/status', method: 'PATCH', icon: Icons.person_outline, permission: 'employees.edit', when: _isInactive, fixed: {'active': true}, confirm: 'কর্মী আবার সক্রিয় হবেন।'),
    ActionSpec(id: 'delete', label: 'মুছুন', path: 'employees/{id}', method: 'DELETE', icon: deleteIcon, permission: 'employees.view', destructive: true, closes: true, confirm: 'কর্মীর সব তথ্য মুছে যাবে। লগইন অ্যাকাউন্ট থাকলে মোছা যাবে না।'),
  ],
  keywords: 'employee staff profile pin nominee guarantor document কর্মী কর্মচারী প্রোফাইল নমিনি জামিনদার নথি',
);

const employeeResources = [_employees];
