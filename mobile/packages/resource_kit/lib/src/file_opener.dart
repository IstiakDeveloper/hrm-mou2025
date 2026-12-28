import 'dart:io';

import 'package:api_client/api_client.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

/// Saves to the private cache and opens the phone's viewer.
Future<String?> openGatewayFile(GatewayFile file) async {
  final directory = Directory('${(await getTemporaryDirectory()).path}/documents');
  await directory.create(recursive: true);
  final target = File('${directory.path}/${file.name}');
  await target.writeAsBytes(file.bytes, flush: true);
  final result = await OpenFilex.open(target.path);
  return result.type == ResultType.done ? null : 'No app on this phone can open this file.';
}

/// Private files must not stay on the phone after logout.
Future<void> clearGatewayFiles() async {
  final directory = Directory('${(await getTemporaryDirectory()).path}/documents');
  if (directory.existsSync()) await directory.delete(recursive: true);
}
