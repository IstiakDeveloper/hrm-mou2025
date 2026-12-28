library;

import 'package:resource_kit/resource_kit.dart';

import 'src/assets_modules.dart';
import 'src/hr_modules.dart';
import 'src/money_modules.dart';
import 'src/payroll_modules.dart';
import 'src/time_modules.dart';

/// Every module in the order the Modules tab shows them. Training and Store do not exist on the website.
const List<ModuleSpec> allModules = [
  humanResourcesModule,
  attendanceMovementModule,
  leaveModule,
  employeeLoanModule,
  staffFundModule,
  payrollModule,
  fixedAssetModule,
  inventoryModule,
  documentsModule,
  administrationModule,
];

/// Opens a website path such as `transfers/12` from an approval or notification.
({ResourceSpec spec, String id})? resourceForPath(String path) {
  final clean = path.split('?').first.replaceAll(RegExp(r'^/+|/+$'), '');
  final cut = clean.lastIndexOf('/');
  if (cut < 0) return null;
  final (parent, id) = (clean.substring(0, cut), clean.substring(cut + 1));
  if (int.tryParse(id) == null) return null;
  for (final module in allModules) {
    for (final spec in module.resources) {
      if (spec.detailPath?.split('/{').first == parent) return (spec: spec, id: id);
    }
  }
  return null;
}
