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
      message: status != null && status >= 500 ? 'Server error. Please try again shortly.' : 'Request failed${status != null ? ' ($status)' : ''}।',
      statusCode: status,
    );
  }

  @override
  String toString() => 'ApiException($code, $statusCode): $message';
}

/// Clearer wording for messages the website sends during attendance and login.
String readableMessage(String message) {
  const known = {
    'Outside allowed branch area.': 'You are outside the allowed branch area. Go to the branch and try again.',
    'Location signal is too unreliable. Please try again near a window or open area.': 'GPS signal is too weak. Try again near a window or in an open area.',
    'No geofence-enabled branch is assigned to your account.': 'The GPS area of your branch is not set. Please inform HR or IT.',
    'No geofence-enabled branch is available for your account.': 'The GPS area of your branch is not set. Please inform HR or IT.',
    'You need to check in first.': 'Please check in first.',
    'You do not have permission to perform this action.': 'You do not have permission for this action.',
    'These credentials do not match our records.': 'Incorrect username or password.',
    'Visitor accounts have read-only access and cannot create, edit, or delete data.': 'This account is read-only and cannot make changes.',
  };
  if (message.startsWith('You are outside the allowed area')) return known['Outside allowed branch area.']!;
  final device = RegExp(r'^This device is already used for attendance today by (.+?)\. Only').firstMatch(message);
  if (device != null) return 'This phone was already used for attendance today by ${device.group(1)}. Only one employee can use a phone per day.';
  return known[message] ?? message;
}
