import 'package:api_client/api_client.dart';
import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hrm_modules/hrm_modules.dart';
import 'package:mousumi_hrm/features/auth/login_screen.dart';
import 'package:mousumi_hrm/features/modules/modules_screen.dart';
import 'package:resource_kit/resource_kit.dart';

BootstrapData data(List<String> open) => BootstrapData.fromJson({
      'user': {'id': 1, 'name': 'Demo', 'account_type': 'staff', 'role_names': ['Employee']},
      'sections': [for (final id in open) {'id': id, 'label': id, 'accessible': true}],
    });

void main() {
  setUpAll(() {
    FlutterSecureStorage.setMockInitialValues({});
    ServiceLocator.init(AppEnvironment.resolve(flavorName: 'development', apiUrl: 'http://test/', appVersion: '1'));
  });

  testWidgets('login asks for both fields and survives 200% text on a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: MousumiTheme.light(),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)), child: child!),
      home: const LoginScreen(),
    ));
    await tester.ensureVisible(find.text('লগইন করুন'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('লগইন করুন'));
    await tester.pumpAndSettle();
    expect(find.text('ইউজারনেম বা ইমেইল দিন', skipOffstage: false), findsOneWidget);
    expect(find.text('পাসওয়ার্ড দিন', skipOffstage: false), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('a blocked section stays hidden even with its permission', () {
    const access = Access(permissions: {}, isSuperAdmin: true);
    expect(visibleModules(access, data(['leave'])).map((m) => m.id), everyElement('leave'));
  });

  test('approval paths open the matching screen', () {
    for (final path in ['leave/applications/5', 'movement-log-book-payments/5', 'transfers/5', 'resignation-applications/5', 'final-clearances/5', 'promotion-evaluations/5', 'confirmation-evaluations/5', 'probation-increment-evaluations/5', 'trainee-evaluations/5', 'employee/loan/recommendations/5', 'loan-applications/5']) {
      expect(resourceForPath(path)?.id, '5', reason: path);
    }
  });
}
