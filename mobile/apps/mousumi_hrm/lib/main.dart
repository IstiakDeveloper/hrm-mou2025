import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import 'app/mousumi_app.dart';
import 'features/website/website_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ServiceLocator.init(
    AppEnvironment.fromDartDefine(),
    onSignedOut: () async {
      await clearGatewayFiles();
      await clearWebsiteData();
    },
  );
  runApp(const MousumiApp());
  await ServiceLocator.session.restore();
  if (ServiceLocator.session.bootstrap == null && (await ServiceLocator.sessionStore.readToken() ?? '').isEmpty) await clearWebsiteData();
}
