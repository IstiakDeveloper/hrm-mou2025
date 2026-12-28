import 'package:design_system/design_system.dart';

enum ValueFormat { auto, text, money, number, date, dateTime, time, yesNo, status, percent }

dynamic readPath(dynamic source, String path) {
  dynamic value = source;
  for (final part in path.split('.')) {
    if (value is Map) {
      value = value[part];
    } else if (value is List && int.tryParse(part) != null && int.parse(part) < value.length) {
      value = value[int.parse(part)];
    } else {
      return null;
    }
  }
  return value;
}

/// First non-empty value among `a|b|c`.
dynamic readFirst(dynamic source, String paths) {
  for (final path in paths.split('|')) {
    final value = readPath(source, path);
    if (value != null && '$value'.trim().isNotEmpty) return value;
  }
  return null;
}

const _digits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
const _months = ['জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন', 'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর'];

String bn(Object? value) => '$value'.replaceAllMapped(RegExp('[0-9]'), (m) => _digits[int.parse(m.group(0)!)]);

/// Digits a user may have typed in Bangla, converted for the server.
String latinDigits(String value) => value.split('').map((c) => _digits.contains(c) ? '${_digits.indexOf(c)}' : c).join();

/// Formats a decimal string without converting it to double, so no taka is lost.
String money(Object? value) {
  final raw = '${value ?? ''}'.replaceAll(',', '').trim();
  final match = RegExp(r'^(-?)(\d+)(?:\.(\d+))?$').firstMatch(raw);
  if (match == null) return raw.isEmpty ? '—' : raw;
  final whole = match.group(2)!;
  final head = whole.length > 3 ? whole.substring(0, whole.length - 3) : '';
  final tail = whole.length > 3 ? whole.substring(whole.length - 3) : whole;
  final grouped = head.isEmpty ? tail : '${head.replaceAllMapped(RegExp(r'(\d)(?=(\d\d)+$)'), (m) => '${m.group(1)},')},$tail';
  final cents = (match.group(3) ?? '').padRight(2, '0').substring(0, 2);
  return '${match.group(1)}৳${bn(grouped)}${cents == '00' ? '' : '.${bn(cents)}'}';
}

DateTime? parseDate(Object? value) {
  final local = RegExp(r'^(\d{2})[-/](\d{2})[-/](\d{4})$').firstMatch('${value ?? ''}');
  if (local != null) return DateTime(int.parse(local.group(3)!), int.parse(local.group(2)!), int.parse(local.group(1)!));
  final parsed = DateTime.tryParse('${value ?? ''}');
  if (parsed == null) return null;
  // The server sends UTC instants for +06:00 dates; Bangladesh has no daylight saving.
  return parsed.isUtc ? parsed.add(const Duration(hours: 6)) : parsed;
}

String date(Object? value) {
  final d = parseDate(value);
  return d == null ? '${value ?? '—'}' : '${bn(d.day)} ${_months[d.month - 1]} ${bn(d.year)}';
}

/// Current Bangladesh time, whatever time zone the phone is set to.
DateTime dhakaNow() {
  final now = DateTime.now().toUtc().add(const Duration(hours: 6));
  return DateTime(now.year, now.month, now.day, now.hour, now.minute, now.second);
}

String monthName(int month) => _months[(month - 1) % 12];

String time(Object? value) {
  final raw = '${value ?? ''}';
  final short = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(raw);
  final d = short != null ? DateTime(2000, 1, 1, int.parse(short.group(1)!), int.parse(short.group(2)!)) : parseDate(value);
  if (d == null) return raw.isEmpty ? '—' : raw;
  final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return bn('$hour:${'${d.minute}'.padLeft(2, '0')} ${d.hour < 12 ? 'এএম' : 'পিএম'}');
}

String isoDate(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

String formatValue(Object? value, [ValueFormat format = ValueFormat.auto]) {
  if (value == null || '$value'.trim().isEmpty) return '—';
  return switch (format) {
    ValueFormat.money => money(value),
    ValueFormat.date => date(value),
    ValueFormat.dateTime => '${date(value)}, ${time(value)}',
    ValueFormat.time => time(value),
    ValueFormat.number => bn(value),
    ValueFormat.percent => '${bn(value)}%',
    ValueFormat.status => statusLabel(value),
    ValueFormat.yesNo => value == true || value == 1 || value == '1' ? 'হ্যাঁ' : 'না',
    ValueFormat.text => '$value',
    ValueFormat.auto => switch (value) {
        bool() => value ? 'হ্যাঁ' : 'না',
        num() => bn(value),
        Map() => '${value['name_bn'] ?? value['name_en'] ?? value['name'] ?? value['title'] ?? value['label'] ?? '—'}',
        List() => value.isEmpty ? '—' : value.map(formatValue).join(', '),
        _ => RegExp(r'^\d{4}-\d{2}-\d{2}(T[\d:.]+Z?)?$').hasMatch('$value') ? date(value) : '$value',
      },
  };
}

const _statuses = {
  'pending': 'অপেক্ষমাণ', 'in_review': 'পর্যালোচনায়', 'approved': 'অনুমোদিত', 'rejected': 'বাতিল', 'cancelled': 'প্রত্যাহার',
  'active': 'সক্রিয়', 'inactive': 'নিষ্ক্রিয়', 'completed': 'সম্পন্ন', 'draft': 'খসড়া', 'sent_back': 'ফেরত', 'paid': 'পরিশোধিত',
  'unpaid': 'অপরিশোধিত', 'posted': 'পোস্ট হয়েছে', 'processed': 'প্রস্তুত', 'rolled_back': 'রোলব্যাক', 'disbursed': 'বিতরণ হয়েছে',
  'pending_verification': 'যাচাই বাকি', 'pending_disbursement': 'বিতরণ বাকি', 'pending_recommendation': 'সুপারিশ বাকি', 'pending_approval': 'অনুমোদন বাকি',
  'submitted_to_department_head': 'বিভাগীয় প্রধানের কাছে', 'submitted_to_supervisor': 'সুপারভাইজারের কাছে', 'submitted_to_rm': 'আঞ্চলিক ব্যবস্থাপকের কাছে',
  'submitted_to_zm': 'জোনাল ব্যবস্থাপকের কাছে', 'submitted_to_director': 'পরিচালকের কাছে', 'submitted_to_director_fa': 'পরিচালকের (অর্থ) কাছে',
  'submitted_to_hr': 'এইচআরের কাছে', 'submitted_to_accounts': 'হিসাব বিভাগের কাছে', 'submitted_to_ed': 'নির্বাহী পরিচালকের কাছে',
  'present': 'উপস্থিত', 'absent': 'অনুপস্থিত', 'late': 'বিলম্ব', 'half_day': 'অর্ধদিবস', 'leave': 'ছুটি', 'on_leave': 'ছুটিতে', 'on_duty': 'দায়িত্বে',
  'holiday': 'ছুটির দিন', 'weekend': 'সাপ্তাহিক ছুটি', 'closed': 'বন্ধ', 'official': 'দাপ্তরিক', 'personal': 'ব্যক্তিগত', 'in': 'গ্রহণ', 'out': 'বিতরণ',
  'branch_manager': 'শাখা ব্যবস্থাপক', 'regional_manager': 'আঞ্চলিক ব্যবস্থাপক', 'zonal_manager': 'জোনাল ব্যবস্থাপক', 'department_head': 'বিভাগীয় প্রধান',
  'hr': 'এইচআর', 'accounts': 'হিসাব বিভাগ', 'ed': 'নির্বাহী পরিচালক', 'terminated': 'অব্যাহতি', 'resigned': 'পদত্যাগ', 'assigned': 'বরাদ্দ', 'available': 'মজুদ',
  'disposed': 'নিষ্পত্তি হয়েছে', 'under_maintenance': 'মেরামতে', 'in_transit': 'স্থানান্তর চলছে', 'not_in_use': 'অব্যবহৃত', 'scheduled': 'নির্ধারিত',
  'in_progress': 'চলমান', 'preventive': 'নিয়মিত রক্ষণাবেক্ষণ', 'corrective': 'মেরামত', 'inspection': 'পরিদর্শন', 'sale': 'বিক্রি', 'scrap': 'বাতিল মাল',
  'donate': 'দান', 'write_off': 'হিসাব থেকে বাদ', 'other': 'অন্যান্য', 'straight_line': 'সরলরৈখিক', 'declining_balance': 'ক্রমহ্রাসমান', 'none': 'নেই',
  'auto': 'স্বয়ংক্রিয়', 'manual': 'হাতে লেখা', 'new': 'নতুন', 'old': 'পুরোনো', 'branch': 'শাখা', 'project': 'প্রকল্প', 'custodian': 'জিম্মাদার',
  'created': 'তৈরি', 'updated': 'হালনাগাদ', 'deleted': 'মোছা', 'earning': 'আয়', 'deduction': 'কর্তন', 'fixed': 'নির্দিষ্ট', 'percentage': 'শতকরা',
  'recommended': 'সুপারিশ হয়েছে', 'maintenance': 'মেরামতে', 'head_office': 'প্রধান কার্যালয়', 'designation': 'পদবি', 'branch_head': 'শাখা প্রধান',
  'executive_director': 'নির্বাহী পরিচালক', 'movement_overdue': 'মুভমেন্ট সময়মতো শেষ হয়নি', 'attendance_absent': 'অনুপস্থিতি',
  'payroll': 'বেতন থেকে', 'opening_balance': 'প্রারম্ভিক জমা', 'adjustment': 'সমন্বয়', 'withdrawal': 'উত্তোলন', 'interest': 'সুদ', 'deposit': 'জমা', 'refund': 'ফেরত প্রদান',
};

String statusLabel(Object? status) {
  if (status is bool) return status ? 'সক্রিয়' : 'নিষ্ক্রিয়';
  final key = '${status ?? ''}'.toLowerCase();
  return _statuses[key] ?? (key.isEmpty ? '—' : key.replaceAll('_', ' '));
}

StatusTone statusTone(Object? status) {
  if (status is bool) return status ? StatusTone.success : StatusTone.neutral;
  return switch ('${status ?? ''}'.toLowerCase()) {
    'approved' || 'active' || 'completed' || 'paid' || 'posted' || 'disbursed' || 'present' || 'available' => StatusTone.success,
    'rejected' || 'cancelled' || 'absent' || 'unpaid' || 'terminated' || 'rolled_back' => StatusTone.error,
    'draft' || 'inactive' || 'closed' || 'weekend' || 'holiday' => StatusTone.neutral,
    'official' || 'personal' || 'in' || 'out' || 'leave' || 'on_leave' || 'on_duty' || 'assigned' || 'processed' => StatusTone.info,
    _ => StatusTone.warning,
  };
}
