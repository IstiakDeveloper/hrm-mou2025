import 'dart:io';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hrm_modules/hrm_modules.dart';
import 'package:mousumi_hrm/app/inbox_counter.dart';
import 'package:mousumi_hrm/features/modules/modules_screen.dart';

void main() {
  final inbox = InboxCounter.instance;
  tearDown(inbox.clear);

  test('the interface is in English', () {
    final bangla = RegExp(r'[\u0985-\u09B9]');
    final left = <String>[];
    for (final root in ['lib', '../../packages']) {
      for (final file in Directory(root).listSync(recursive: true).whereType<File>()) {
        final path = file.path.replaceAll(r'\', '/');
        if (!path.endsWith('.dart') || path.contains('/test/') || path.contains('/build/') || path.contains('/.dart_tool/')) continue;
        for (final (index, line) in file.readAsLinesSync().indexed) {
          // Search keywords stay in both languages, and the paper language switch names Bangla in Bangla.
          if (bangla.hasMatch(line.replaceAll("'বাংলা'", '')) && !line.toLowerCase().contains('keywords')) left.add('$path:${index + 1}');
        }
      }
    }
    expect(left, isEmpty);
  });

  test('approvals are counted on their own module and screen', () {
    inbox.approvals = [
      {'path': 'leave/applications/5'},
      {'path': 'leave/applications/6'},
      {'path': 'transfers/9'},
      {'path': 'loan-applications/3'},
      {'path': 'employee/loan/recommendations/4'},
      {'path': 'fixed-asset/disposal/requests'},
      {'path': 'movement-penalties/8'},
    ];
    final counts = {for (final module in allModules) module.id: inbox.pendingIn(module)};
    expect(counts, containsPair('leave', 2));
    expect(counts, containsPair('human-resources', 1));
    expect(counts, containsPair('employee-loan', 2));
    expect(counts, containsPair('fixed-asset', 1));
    expect(counts, containsPair('attendance-movement', 1));
    expect(counts, containsPair('payroll', 0));

    final leave = allModules.firstWhere((m) => m.id == 'leave');
    expect(inbox.pendingFor(leave.resources.firstWhere((r) => r.id == 'leave-applications')), 2);
    expect(inbox.pendingFor(leave.resources.firstWhere((r) => r.id == 'leave-types')), 0);
  });

  testWidgets('a module tile shows its count only when something waits', (tester) async {
    final leave = allModules.firstWhere((m) => m.id == 'leave');
    Future<void> show() => tester.pumpWidget(MaterialApp(theme: MousumiTheme.light(), home: Scaffold(body: SizedBox(width: 160, height: 120, child: ModuleTile(key: UniqueKey(), module: leave)))));
    await show();
    expect(find.byType(PendingBadge), findsNothing);
    inbox.approvals = [{'path': 'leave/applications/5'}];
    await show();
    expect(find.descendant(of: find.byType(PendingBadge), matching: find.text('1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
