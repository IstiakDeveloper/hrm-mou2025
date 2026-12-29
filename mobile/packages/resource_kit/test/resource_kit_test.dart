import 'dart:convert';
import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:design_system/design_system.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resource_kit/resource_kit.dart';

class FakeServer implements HttpClientAdapter {
  FakeServer(this.answer);

  final (int, Object) Function(RequestOptions request) answer;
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

const spec = ResourceSpec(
  id: 'departments',
  title: 'Department',
  path: 'departments',
  listProp: 'departments',
  statusPath: 'status',
  create: ActionSpec(id: 'create', label: 'New Category', path: 'departments', permission: 'departments.create', fields: [FieldSpec('name', 'Name', required: true)]),
  actions: [
    ActionSpec(id: 'approve', label: 'Approve', path: 'departments/{id}/approve', permission: 'departments.approve', primary: true),
    ActionSpec(id: 'delete', label: 'Delete', path: 'departments/{id}', method: 'DELETE', permission: 'departments.delete', destructive: true, primary: true, closes: true),
  ],
);

Widget host(FakeServer server, Set<String> permissions, {bool readOnly = false, Widget child = const ResourceListScreen(spec: spec)}) {
  final dio = Dio(BaseOptions(baseUrl: 'http://test/api/v1/'))..httpClientAdapter = server;
  return MaterialApp(
    theme: MousumiTheme.light(),
    home: ResourceScope(gateway: GatewayClient(dio), access: Access(permissions: permissions, readOnly: readOnly), child: child),
  );
}

(int, Object) page(RequestOptions request) => (200, {
      'type': 'page',
      'component': 'department/index',
      'props': {
        'departments': {
          'data': [
            {'id': 7, 'name': 'Finance', 'status': 'pending'},
          ],
          'meta': {'current_page': 1, 'last_page': 1, 'total': 1},
        },
      },
    });

void main() {
  test('money keeps every taka and uses lakh grouping', () {
    expect(money('1234567.50'), '৳12,34,567.50');
    expect(money('99999999999999.99'), '৳9,99,99,99,99,99,999.99');
    expect(money('-500'), '-৳500');
    expect(money(null), '—');
  });

  test('server midnight in UTC stays on the Bangladesh day', () {
    expect(date('2026-12-27T18:00:00.000000Z'), '28 December 2026');
    expect(date('2026-12-28'), '28 December 2026');
  });

  test('reads the dd-mm-yyyy dates some payroll pages send', () => expect(date('28-12-2026'), '28 December 2026'));

  testWidgets('a skipped action shows the warning, not success', (tester) async {
    final server = FakeServer((r) => r.method == 'GET' ? page(r) : (200, {'ok': true, 'message': 'Done', 'warning': 'Already processed'}));
    await tester.pumpWidget(host(server, {'departments.approve'}));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-action')));
    await tester.pumpAndSettle();
    expect(find.text('Already processed'), findsOneWidget);
    expect(find.text('Done'), findsNothing);
  });

  test('times read correctly around noon and midnight', () {
    expect(time('00:05:00'), '12:05 AM');
    expect(time('12:30'), '12:30 PM');
    expect(time('2026-12-29T03:02:00.000000Z'), '9:02 AM');
  });

  test('path placeholders are encoded', () => expect(fillPath('a/{employee.id}/b', {'employee': {'id': '1/2'}}), 'a/1%2F2/b'));

  test('rows are found in every pagination style', () {
    expect(readRows({'x': {'data': [{'id': 1}], 'meta': {'last_page': 3}}}, null).meta['last_page'], 3);
    expect(readRows({'x': {'data': [{'id': 1}], 'last_page': 2}}, 'x').meta['last_page'], 2);
    expect(readRows({'x': [{'id': 1}]}, 'x').rows, hasLength(1));
  });

  testWidgets('shows only permitted actions', (tester) async {
    await tester.pumpWidget(host(FakeServer(page), {'departments.approve'}));
    await tester.pumpAndSettle();
    expect(find.text('Finance'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('New Category'), findsNothing);
    await tester.tap(find.text('Finance'));
    await tester.pumpAndSettle();
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
  });

  testWidgets('read-only visitors see no write actions', (tester) async {
    await tester.pumpWidget(host(FakeServer(page), {'departments.approve', 'departments.create'}, readOnly: true));
    await tester.pumpAndSettle();
    expect(find.text('New Category'), findsNothing);
  });

  testWidgets('an action needs confirmation and posts once', (tester) async {
    final server = FakeServer((r) => r.method == 'GET' ? page(r) : (200, {'ok': true, 'message': 'Approved'}));
    await tester.pumpWidget(host(server, {'departments.approve'}));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(server.requests.where((r) => r.method == 'POST'), isEmpty);
    await tester.tap(find.byKey(const Key('confirm-action')));
    await tester.pumpAndSettle();
    expect(server.requests.where((r) => r.method == 'POST').single.path, 'app/departments/7/approve');
  });

  testWidgets('form checks required input, shows server errors and reuses the retry key', (tester) async {
    final server = FakeServer((r) => r.method == 'GET'
        ? page(r)
        : (422, {'error': {'code': 'validation_error', 'message': 'Invalid', 'details': {'errors': {'name': ['This name already exists']}}}}));
    await tester.pumpWidget(host(server, {'departments.create'}));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New Category'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('submit-form')));
    await tester.pumpAndSettle();
    expect(find.text('Name is required'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'HR');
    await tester.tap(find.byKey(const Key('submit-form')));
    await tester.pumpAndSettle();
    expect(find.text('This name already exists'), findsWidgets);
    await tester.tap(find.byKey(const Key('submit-form')));
    await tester.pumpAndSettle();
    final posts = server.requests.where((r) => r.method == 'POST').toList();
    expect(posts, hasLength(2));
    expect(posts[0].headers['Idempotency-Key'], posts[1].headers['Idempotency-Key']);
  });

  testWidgets('list survives 200% text on a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MediaQuery(data: const MediaQueryData(size: Size(320, 568), textScaler: TextScaler.linear(2)), child: host(FakeServer(page), {'departments.create'})));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('a list row can be approved without opening it', (tester) async {
    final server = FakeServer((r) => r.method == 'GET' ? page(r) : (200, {'ok': true, 'message': 'Approved'}));
    await tester.pumpWidget(host(server, {'departments.approve'}));
    await tester.pumpAndSettle();
    expect(find.text('Delete'), findsNothing);
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-action')));
    await tester.pumpAndSettle();
    expect(server.requests.where((r) => r.method == 'POST').map((r) => r.path), ['app/departments/7/approve']);
    expect(find.byType(ResourceListScreen), findsOneWidget);
  });

  testWidgets('a row action is refused when the full record no longer allows it', (tester) async {
    bool open(Record r) => r['canApprove'] == true;
    final guarded = ResourceSpec(
      id: 'departments',
      title: 'Department',
      path: 'departments',
      listProp: 'departments',
      detailPath: 'departments/{id}',
      detailProp: 'department',
      actions: [ActionSpec(id: 'approve', label: 'Approve', path: 'departments/{id}/approve', primary: true, when: open)],
    );
    final server = FakeServer((r) => r.path.endsWith('/7')
        ? (200, {'type': 'page', 'component': 'x', 'props': {'department': {'id': 7, 'name': 'Finance'}, 'canApprove': false}})
        : (200, {'type': 'page', 'component': 'x', 'props': {'departments': {'data': [{'id': 7, 'name': 'Finance', 'can_approve_action': true}]}}}));
    await tester.pumpWidget(host(server, {}, child: ResourceListScreen(spec: guarded)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(find.text('Approve is not available for this record.'), findsOneWidget);
    expect(server.requests.where((r) => r.method == 'POST'), isEmpty);
  });

  test('a period form starts on the current month and year', () {
    final now = dhakaNow();
    expect(initialValue(const FieldSpec('m', 'Month', kind: FieldKind.select, initial: 'current-month'), const {}), now.month);
    expect(initialValue(const FieldSpec('y', 'Year', kind: FieldKind.year, initial: 'current-year'), const {}), now.year);
  });
}
