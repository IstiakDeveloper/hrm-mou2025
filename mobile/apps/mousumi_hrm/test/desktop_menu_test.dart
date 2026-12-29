import 'package:api_client/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mousumi_hrm/features/website/desktop_menu.dart';

void main() {
  test('reads the pages of each module and ignores unknown shapes', () {
    final pages = DesktopPages.fromJson({
      'reports': [
        {'title': 'Salary Sheet', 'path': '/payroll/reports/salary-sheet-posted'},
        'broken',
      ],
    });
    expect(pages.reports.single.path, '/payroll/reports/salary-sheet-posted');
    expect(pages.tools, isEmpty);

    DesktopMenu.instance.show({'payroll': pages});
    expect(DesktopMenu.instance.of('payroll').isEmpty, isFalse);
    expect(DesktopMenu.instance.of('leave').isEmpty, isTrue);
    DesktopMenu.instance.clear();
    expect(DesktopMenu.instance.of('payroll').isEmpty, isTrue);
  });
}
