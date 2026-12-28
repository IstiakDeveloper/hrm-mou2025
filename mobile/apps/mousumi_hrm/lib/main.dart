import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'app/mousumi_app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  ServiceLocator.init(AppEnvironment.fromDartDefine(), onSignedOut: clearGatewayFiles);
  runApp(const MousumiApp());
  ServiceLocator.session.restore();
}
