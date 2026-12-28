import 'dart:convert';
import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:app_core/app_core.dart';
import 'package:auth_session/auth_session.dart';
import 'package:design_system/design_system.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mousumi_hrm/features/attendance/attendance_screen.dart';
import 'package:mousumi_hrm/features/attendance/location_probe.dart';
import 'package:mousumi_hrm/features/locks/absent_resolution_screen.dart';
import 'package:mousumi_hrm/features/locks/penalty_lock_screen.dart';
import 'package:resource_kit/resource_kit.dart';

class _Server implements HttpClientAdapter {
  late (int, Object) Function(RequestOptions request) answer;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    requests.add(options);
    final (status, json) = answer(options);
    return ResponseBody.fromString(jsonEncode(json), status, headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});
  }

  @override
  void close({bool force = false}) {}
}

final server = _Server();

Map<String, Object?> status({bool open = true, String? checkIn, String? day, List<Object>? branches}) => {
      'date': day ?? isoDate(dhakaNow()),
      'server_time': '${dhakaNow().toIso8601String().substring(0, 19)}+06:00',
      'is_weekend': false,
      'check_in': checkIn,
      'can_check_in': open && checkIn == null,
      'can_check_out': open && checkIn != null,
      'already_checked_in': checkIn != null,
      'already_checked_out': false,
      'eligible_branches': branches ?? [{'id': 1, 'name': 'Demo Branch'}],
    };

Position fix(double accuracy) => Position(longitude: 88.9, latitude: 24.8, timestamp: DateTime.now(), accuracy: accuracy, altitude: 0, altitudeAccuracy: 0, heading: 0, headingAccuracy: 0, speed: 0, speedAccuracy: 0);

Future<void> open(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(MaterialApp(
    theme: MousumiTheme.light(),
    home: ResourceScope(gateway: ServiceLocator.api.gateway, access: const Access(permissions: {}), child: screen),
  ));
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() async {
    FlutterSecureStorage.setMockInitialValues({'mousumi.access_token': 'token'});
    ServiceLocator.init(AppEnvironment.resolve(flavorName: 'development', apiUrl: 'http://test/', appVersion: '1'));
    ServiceLocator.api.raw.httpClientAdapter = server;
    // Cached once per run; load it outside any test's fake clock.
    await ServiceLocator.sessionStore.deviceId();
  });

  setUp(() {
    server.requests.clear();
    // The token/device interceptor keeps a queue tied to one test's fake clock, so widget tests run without it.
    ServiceLocator.api.raw.interceptors.clear();
  });

  Iterable<RequestOptions> posts() => server.requests.where((r) => r.method == 'POST');

  testWidgets('an indoor GPS reading still checks in', (tester) async {
    String? saved;
    server.answer = (r) {
      if (r.path.contains('check-in')) {
        saved = '09:00:00';
        return (200, {'action': 'check_in', 'status': status(checkIn: saved)});
      }
      return (200, r.path.contains('status') ? status(checkIn: saved) : {'data': <Object>[]});
    };
    await open(tester, AttendanceScreen(locate: () async => LocationReading(position: fix(320))));
    await tester.tap(find.byKey(const Key('check-in')));
    await settle(tester);
    expect(posts().single.data['accuracy'], 320);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a location problem is said aloud when the button is tapped', (tester) async {
    server.answer = (r) => (200, r.path.contains('status') ? status() : {'data': <Object>[]});
    await open(tester, AttendanceScreen(locate: () async => const LocationReading(problem: LocationProblem.off)));
    await tester.tap(find.byKey(const Key('check-in')));
    await settle(tester);
    expect(posts(), isEmpty);
    expect(find.text(locationMessage(LocationProblem.off)), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a branch without a GPS area is not shown as completed', (tester) async {
    server.answer = (r) => (200, r.path.contains('status') ? status(open: false, branches: []) : {'data': <Object>[]});
    await open(tester, AttendanceScreen(locate: () async => LocationReading(position: fix(10))));
    expect(find.textContaining('GPS area of your branch is not set'), findsOneWidget);
    expect(find.textContaining('Completed'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('outside the branch is explained', (tester) async {
    server.answer = (r) => r.path.contains('check-in')
        ? (422, {'error': {'code': 'http_error', 'message': 'Outside allowed branch area.'}})
        : (200, r.path.contains('status') ? status() : {'data': <Object>[]});
    await open(tester, AttendanceScreen(locate: () async => LocationReading(position: fix(10))));
    await tester.tap(find.byKey(const Key('check-in')));
    await settle(tester);
    expect(find.textContaining('outside the allowed branch area'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a screen left open overnight loads the new day', (tester) async {
    final yesterday = isoDate(dhakaNow().subtract(const Duration(days: 1)));
    var calls = 0;
    server.answer = (r) => (200, r.path.contains('status') ? (calls++ == 0 ? status(day: yesterday, checkIn: '09:00:00') : status()) : {'data': <Object>[]});
    await open(tester, AttendanceScreen(locate: () async => LocationReading(position: fix(10))));
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(find.byKey(const Key('check-in')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('all fines show their dates and are paid together', (tester) async {
    tester.view.physicalSize = const Size(400, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fines = [
      {'id': 7, 'penalty_type': 'attendance_absent', 'absent_date': '2026-12-26T18:00:00.000000Z', 'overdue_days': 1, 'fine_per_day': '30.00', 'total_fine': '30.00', 'status': 'unpaid'},
      {'id': 8, 'penalty_type': 'movement_overdue', 'movement': {'from_datetime': '2026-12-24T04:00:00.000000Z', 'purpose': 'Visit'}, 'overdue_days': 2, 'fine_per_day': '20.00', 'total_fine': '40.00', 'status': 'unpaid'},
    ];
    var paid = false;
    server.answer = (r) {
      if (r.method == 'POST') {
        paid = true;
        return (200, {'ok': true});
      }
      if (r.path.contains('penalty-status')) return (200, {'type': 'data', 'data': {'status': 'unpaid', 'active': true}});
      return (200, {'type': 'page', 'props': {'activePenalties': [for (final f in fines) {...f, if (paid) 'status': 'pending_verification'}], 'totalPayableAmount': 70, 'merchantNumbers': {'bkash': '01700000000'}}});
    };
    await open(tester, const PenaltyLockScreen());
    expect(find.text('Date: 27 December 2026'), findsOneWidget);
    expect(find.text('Date: 24 December 2026'), findsOneWidget);
    expect(find.text('৳70'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('sender')), '০১৭১২৩৪৫৬৭৮');
    await tester.tap(find.byKey(const Key('submit-penalty')));
    await settle(tester);
    expect(posts().single.data['penalty_ids'], [7, 8]);
    expect(posts().single.data['sender_number'], '01712345678');
    expect(find.textContaining('under verification'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the absent day to explain is named', (tester) async {
    server.answer = (r) => (200, {'type': 'page', 'props': {'penalties': [{'id': 7, 'absent_date': '2026-12-27', 'total_fine': 30}]}});
    await open(tester, const AbsentResolutionScreen());
    expect(find.text('27 December 2026'), findsOneWidget);
  });

  test('a fine created while the app is open moves to the fine screen', () async {
    Map<String, Object?> boot(bool locked) => {'bootstrap': {'user': {'id': 1, 'name': 'Demo'}, 'locks': {'movement_fine': {'locked': locked}}}};
    var locked = false;
    server.answer = (r) => r.path.contains('bootstrap') ? (200, boot(locked)) : (423, {'error': {'code': 'movement_fine_locked', 'message': 'x'}});
    final store = SessionStore();
    final api = MousumiApiClient(
      config: const ApiConfig(baseUrl: 'http://test/'),
      tokenReader: store.readToken,
      deviceHeaders: () async => {},
      dio: Dio(BaseOptions(baseUrl: 'http://test/'))..httpClientAdapter = server,
    );
    final session = SessionController(api: api, store: store);
    await store.writeToken('token');
    await session.restore();
    expect(session.status, SessionStatus.authenticated);
    locked = true;
    await expectLater(api.attendanceStatus(), throwsA(anything));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(session.status, SessionStatus.lockedFine);
  });
}
