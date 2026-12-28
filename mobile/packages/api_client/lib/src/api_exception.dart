import 'dart:convert';

class ApiException implements Exception {
  ApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.details,
    this.retryable = false,
  });

  final String code;
  final String message;
  final int? statusCode;
  final Map<String, dynamic>? details;
  final bool retryable;

  factory ApiException.fromBody(int? status, dynamic body) {
    // File downloads ask for bytes, so their JSON errors arrive undecoded.
    if (body is List<int>) {
      try {
        body = jsonDecode(utf8.decode(body));
      } on FormatException {
        body = null;
      }
    }
    if (body is Map && body['error'] is Map) {
      final error = Map<String, dynamic>.from(body['error'] as Map);
      final details = error['details'] is Map
          ? Map<String, dynamic>.from(error['details'] as Map)
          : null;
      var message = (error['message'] ?? 'Request failed').toString();
      final fieldErrors = details?['errors'];
      if (fieldErrors is Map && fieldErrors.isNotEmpty) {
        final first = fieldErrors.values.first;
        if (first is List && first.isNotEmpty) {
          message = first.first.toString();
        } else if (first != null) {
          message = first.toString();
        }
      }
      return ApiException(
        code: (error['code'] ?? 'http_error').toString(),
        message: message,
        statusCode: status,
        details: details,
        retryable: error['retryable'] == true,
      );
    }

    // Some middleware answers with Laravel's plain {"message": ...} body.
    if (body is Map && body['message'] is String && status != null && status < 500) {
      return ApiException(code: 'http_error', message: body['message'] as String, statusCode: status);
    }

    return ApiException(
      code: 'http_error',
      message: status != null && status >= 500 ? 'সার্ভারে সমস্যা হয়েছে। একটু পরে আবার চেষ্টা করুন।' : 'কাজটি সম্পন্ন হয়নি${status != null ? ' ($status)' : ''}।',
      statusCode: status,
    );
  }

  @override
  String toString() => 'ApiException($code, $statusCode): $message';
}

/// The website sends these in English; the app is in Bangla.
String banglaMessage(String message) {
  const known = {
    'Outside allowed branch area.': 'আপনি শাখার নির্ধারিত এলাকার বাইরে আছেন। শাখায় গিয়ে আবার চেষ্টা করুন।',
    'Location signal is too unreliable. Please try again near a window or open area.': 'GPS খুব দুর্বল। জানালার পাশে বা খোলা জায়গায় গিয়ে আবার চেষ্টা করুন।',
    'No geofence-enabled branch is assigned to your account.': 'আপনার শাখার GPS এলাকা সেট করা হয়নি। এইচআর বা আইটি বিভাগকে জানান।',
    'No geofence-enabled branch is available for your account.': 'আপনার শাখার GPS এলাকা সেট করা হয়নি। এইচআর বা আইটি বিভাগকে জানান।',
    'You need to check in first.': 'আগে চেক-ইন করুন।',
    'You do not have permission to perform this action.': 'এই কাজের অনুমতি আপনার নেই।',
    'These credentials do not match our records.': 'ইউজারনেম বা পাসওয়ার্ড ঠিক নয়।',
    'Visitor accounts have read-only access and cannot create, edit, or delete data.': 'এই অ্যাকাউন্ট দিয়ে শুধু দেখা যায়, পরিবর্তন করা যায় না।',
  };
  if (message.startsWith('You are outside the allowed area')) return known['Outside allowed branch area.']!;
  final device = RegExp(r'^This device is already used for attendance today by (.+?)\. Only').firstMatch(message);
  if (device != null) return 'এই ফোন দিয়ে আজ ${device.group(1)}-এর হাজিরা হয়েছে। এক ফোনে দিনে একজনই হাজিরা দিতে পারেন।';
  return known[message] ?? message;
}
