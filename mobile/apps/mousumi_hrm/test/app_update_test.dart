import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:app_core/app_core.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/dart.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mousumi_hrm/features/update/app_release.dart';
import 'package:mousumi_hrm/features/update/app_updater.dart';
import 'package:mousumi_hrm/features/update/update_gate.dart';
import 'package:mousumi_hrm/features/update/update_installer.dart';

class _Installer extends UpdateInstaller {
  bool permission = true;
  final installed = <String>[];

  @override
  Future<bool> allowed() async => permission;

  @override
  Future<void> install(File file) async => installed.add(file.path);
}

class _Server implements HttpClientAdapter {
  _Server(this.body);

  Uint8List body;
  int calls = 0;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    calls++;
    expect(options.uri.toString(), 'https://hrm.example/downloads/app.apk?v=9.0.0');
    return ResponseBody.fromBytes(body, 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final content = Uint8List.fromList(utf8.encode('new app'));
  late Directory folder;
  late _Installer installer;
  late _Server server;
  late AppUpdater updater;

  Future<AppRelease> signed({String version = '9.0.0', String? signedVersion}) async {
    final keys = await DartEd25519().newKeyPairFromSeed(List.filled(32, 7));
    final hash = '${crypto.sha256.convert(content)}';
    final signature = await DartEd25519().sign(utf8.encode('mousumi-hrm-update\nandroid\n${signedVersion ?? version}\n${content.length}\n$hash'), keyPair: keys);
    return AppRelease(platform: 'android', version: version, minimum: '1.0.0', path: '/downloads/app.apk', size: content.length, sha256: hash, signature: base64Encode(signature.bytes), notes: const ['Faster lists']);
  }

  setUpAll(() {
    FlutterSecureStorage.setMockInitialValues({});
    ServiceLocator.init(AppEnvironment.resolve(flavorName: 'production', apiUrl: 'https://hrm.example/api/v1', appVersion: '3.1.0'));
  });

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('update_test');
    installer = _Installer();
    server = _Server(content);
    final keys = await DartEd25519().newKeyPairFromSeed(List.filled(32, 7));
    updater = AppUpdater(installer: installer, dio: Dio()..httpClientAdapter = server, folder: () async => Directory('${folder.path}/updates'), publicKey: base64Encode((await keys.extractPublicKey()).bytes));
  });

  tearDown(() => folder.deleteSync(recursive: true));

  test('compares versions as numbers', () {
    expect(isNewer('3.10.0', '3.9.9'), isTrue);
    expect(isNewer('3.1.0', '3.1.0'), isFalse);
    expect(isNewer('3.0.9', '3.1.0'), isFalse);
    expect(isNewer('9.0.0', 'dev'), isFalse);
  });

  test('downloads, checks and installs, and does not download twice', () async {
    updater.release = await signed();
    await updater.start();
    await updater.start();
    expect(installer.installed, hasLength(2));
    expect(server.calls, 1);
  });

  test('never installs a changed file', () async {
    updater.release = await signed();
    server.body = Uint8List.fromList(utf8.encode('bad app'));
    await updater.start();
    expect(updater.stage, UpdateStage.failed);
    expect(installer.installed, isEmpty);
    expect(Directory('${folder.path}/updates').listSync(), isEmpty);
  });

  test('never installs a file signed for another version or by another key', () async {
    updater.release = await signed(signedVersion: '2.0.0');
    await updater.start();
    expect(updater.stage, UpdateStage.failed);
    expect(await (await signed()).matches(File('${folder.path}/x')..writeAsBytesSync(content)), isFalse);
    expect(installer.installed, isEmpty);
  });

  test('waits for the Android permission and then continues', () async {
    installer.permission = false;
    updater.release = await signed();
    await updater.start();
    expect(updater.stage, UpdateStage.needsPermission);
    installer.permission = true;
    await updater.resumed();
    expect(installer.installed, hasLength(1));
  });

  testWidgets('Later closes the question; a required update has no Later', (tester) async {
    AppUpdater.instance = updater;
    updater.release = await tester.runAsync(signed);
    updater.shouldAsk = true;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) => TextButton(onPressed: () => showUpdateDialog(context), child: const Text('open')))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Faster lists'), findsOneWidget);
    expect(find.text('Update Now'), findsOneWidget);
    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();
    expect(find.text('Update available'), findsNothing);
    expect(updater.shouldAsk, isFalse);

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: UpdatePanel())));
    expect(find.text('Update required'), findsOneWidget);
    expect(find.text('Later'), findsNothing);
  });
}
