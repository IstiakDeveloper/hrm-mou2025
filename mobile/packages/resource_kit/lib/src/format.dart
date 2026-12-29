import 'package:design_system/design_system.dart';

enum ValueFormat { auto, text, money, number, date, dateTime, time, month, yesNo, status, percent }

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
const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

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
  return '${match.group(1)}৳$grouped${cents == '00' ? '' : '.$cents'}';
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
  return d == null ? '${value ?? '—'}' : '${d.day} ${_months[d.month - 1]} ${d.year}';
}

/// `8 Jan 2027`, for lists where space is short.
String shortDates(String text) => text.replaceAllMapped(RegExp(_months.join('|')), (m) => m.group(0)!.substring(0, 3));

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
  return '$hour:${'${d.minute}'.padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

String isoDate(DateTime d) => '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';

String formatValue(Object? value, [ValueFormat format = ValueFormat.auto]) {
  if (value == null || '$value'.trim().isEmpty) return '—';
  return switch (format) {
    ValueFormat.money => money(value),
    ValueFormat.date => date(value),
    ValueFormat.dateTime => '${date(value)}, ${time(value)}',
    ValueFormat.time => time(value),
    ValueFormat.month => switch (int.tryParse('$value')) { final number? when number >= 1 && number <= 12 => monthName(number), _ => '$value' },
    ValueFormat.number => '$value',
    ValueFormat.percent => '$value%',
    ValueFormat.status => statusLabel(value),
    ValueFormat.yesNo => value == true || value == 1 || value == '1' ? 'Yes' : 'No',
    ValueFormat.text => '$value',
    ValueFormat.auto => switch (value) {
        bool() => value ? 'Yes' : 'No',
        num() => '$value',
        Map() => '${value['name_en'] ?? value['name_bn'] ?? value['name'] ?? value['title'] ?? value['label'] ?? '—'}',
        List() => value.isEmpty ? '—' : value.map(formatValue).join(', '),
        _ => RegExp(r'^\d{4}-\d{2}-\d{2}(T[\d:.]+Z?)?$').hasMatch('$value') ? date(value) : '$value',
      },
  };
}

const _statuses = {
  'pending': 'Pending', 'in_review': 'In Review', 'approved': 'Approved', 'rejected': 'Rejected', 'cancelled': 'Cancelled',
  'active': 'Active', 'inactive': 'Inactive', 'completed': 'Completed', 'draft': 'Draft', 'sent_back': 'Returned', 'paid': 'Paid',
  'unpaid': 'Unpaid', 'posted': 'Posted', 'processed': 'Processed', 'rolled_back': 'Rolled Back', 'disbursed': 'Disbursed',
  'pending_verification': 'Pending Verification', 'pending_disbursement': 'Pending Disbursement', 'pending_recommendation': 'Pending Recommendation', 'pending_approval': 'Pending Approval',
  'submitted_to_department_head': 'With Department Head', 'submitted_to_supervisor': 'With Supervisor', 'submitted_to_rm': 'With Regional Manager',
  'submitted_to_zm': 'With Zonal Manager', 'submitted_to_director': 'With Director', 'submitted_to_director_fa': 'With Director (Finance)',
  'submitted_to_hr': 'With HR', 'submitted_to_accounts': 'With Accounts', 'submitted_to_ed': 'With Executive Director',
  'present': 'Present', 'absent': 'Absent', 'late': 'Late', 'half_day': 'Half Day', 'leave': 'Leave', 'on_leave': 'On Leave', 'on_duty': 'On Duty',
  'holiday': 'Holiday', 'weekend': 'Weekend', 'closed': 'Closed', 'official': 'Official', 'personal': 'Personal', 'in': 'Received', 'out': 'Disbursed',
  'branch_manager': 'Branch Manager', 'regional_manager': 'Regional Manager', 'zonal_manager': 'Zonal Manager', 'department_head': 'Department Head',
  'hr': 'HR', 'accounts': 'Accounts', 'ed': 'Executive Director', 'terminated': 'Terminated', 'resigned': 'Resigned', 'assigned': 'Assigned', 'available': 'Available',
  'disposed': 'Disposed', 'under_maintenance': 'Under Maintenance', 'in_transit': 'In Transit', 'not_in_use': 'Not in Use', 'scheduled': 'Scheduled',
  'in_progress': 'In Progress', 'preventive': 'Preventive Maintenance', 'corrective': 'Corrective', 'inspection': 'Inspection', 'sale': 'Sale', 'scrap': 'Scrap',
  'donate': 'Donate', 'write_off': 'Write-off', 'other': 'Other', 'straight_line': 'Straight line', 'declining_balance': 'Declining balance', 'none': 'None',
  'auto': 'Automatic', 'manual': 'Manual', 'new': 'New', 'old': 'Old', 'branch': 'Branch', 'project': 'Project', 'custodian': 'Custodian',
  'created': 'Created', 'updated': 'Updated', 'deleted': 'Deleted', 'earning': 'Earning', 'deduction': 'Deduction', 'fixed': 'Fixed', 'percentage': 'Percentage',
  'recommended': 'Recommended', 'maintenance': 'Under Maintenance', 'head_office': 'Head Office', 'designation': 'Designation', 'branch_head': 'Branch Head',
  'executive_director': 'Executive Director', 'movement_overdue': 'Movement not closed on time', 'attendance_absent': 'Absence',
  'payroll': 'From payroll', 'opening_balance': 'Opening Balance', 'adjustment': 'Adjustment', 'withdrawal': 'Withdrawal', 'interest': 'Interest', 'deposit': 'Deposit', 'refund': 'Refund',
};

String statusLabel(Object? status) {
  if (status is bool) return status ? 'Active' : 'Inactive';
  final key = '${status ?? ''}'.toLowerCase();
  return _statuses[key] ?? (key.isEmpty ? '—' : '${key[0].toUpperCase()}${key.substring(1).replaceAll('_', ' ')}');
}

/// Records in these states still need someone's decision.
bool isWaiting(Object? status) {
  final key = '${status ?? ''}'.toLowerCase();
  return key.startsWith('pending') || key.startsWith('submitted_to_') || const {'recommended', 'in_review', 'approved'}.contains(key);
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
