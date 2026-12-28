import 'dart:convert';

import 'package:api_client/api_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads field errors, also from a download that asked for bytes', () {
    final body = {'error': {'code': 'validation_error', 'message': 'Invalid', 'details': {'errors': {'name': ['Name is required']}}}};
    expect(ApiException.fromBody(422, body).message, 'Name is required');
    expect(ApiException.fromBody(422, utf8.encode(jsonEncode(body))).code, 'validation_error');
  });

  test('a server crash gives a readable message', () => expect(ApiException.fromBody(500, '<html>').message, contains('Server error')));
}
