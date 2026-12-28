import 'dart:convert';
import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:auth_session/auth_session.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _Server implements HttpClientAdapter {
  (int, Object)? reply;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    if (reply == null) throw DioException.connectionError(requestOptions: options, reason: 'offline');
    return ResponseBody.fromString(jsonEncode(reply!.$2), reply!.$1, headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> bootstrap({bool fine = false, int? absent}) => {
      'bootstrap': {
        'user': {'id': 1, 'name': 'Demo', 'account_type': 'staff', 'is_super_admin': false, 'role_names': ['Employee']},
        'permissions': ['attendance.self'],
        'sections': <Object>[],
        'locks': {
          'movement_fine': {'locked': fine},
          'absent_resolution': {'locked': absent != null, 'penalty_id': absent},
        },
      },
    };

void main() {
  late _Server server;
  late SessionStore store;
  late SessionController session;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({'mousumi.access_token': 'token'});
    server = _Server();
    store = SessionStore();
    final dio = Dio(BaseOptions(baseUrl: 'http://test/'))..httpClientAdapter = server;
    final api = MousumiApiClient(config: const ApiConfig(baseUrl: 'http://test/'), tokenReader: store.readToken, deviceHeaders: () async => {}, dio: dio);
    session = SessionController(api: api, store: store);
  });

  test('losing the network keeps the user signed in', () async {
    await session.restore();
    expect(session.status, SessionStatus.offline);
    expect(await store.readToken(), 'token');
    server.reply = (200, bootstrap());
    await session.refresh();
    expect(session.status, SessionStatus.authenticated);
  });

  test('a rejected token signs out', () async {
    server.reply = (401, {'error': {'code': 'unauthenticated', 'message': 'x'}});
    await session.restore();
    expect(session.status, SessionStatus.guest);
    expect(await store.readToken(), isNull);
  });

  test('locks are followed in order', () async {
    server.reply = (200, bootstrap(fine: true));
    await session.restore();
    expect(session.status, SessionStatus.lockedFine);
    server.reply = (200, bootstrap(absent: 9));
    await session.refresh();
    expect(session.status, SessionStatus.lockedAbsent);
  });
}
