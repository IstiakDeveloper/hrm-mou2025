import 'dart:io';

import 'package:api_client/api_client.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

/// Saves to the private cache and returns the path.
Future<String> saveGatewayFile(GatewayFile file) async {
  final directory = Directory('${(await getTemporaryDirectory()).path}/documents');
  await directory.create(recursive: true);
  final target = File('${directory.path}/${file.name}');
  await target.writeAsBytes(file.bytes, flush: true);
  return target.path;
}

/// Opens the phone's viewer. Returns a message when no app can show the file.
Future<String?> openSavedFile(String path) async {
  final result = await OpenFilex.open(path);
  return result.type == ResultType.done ? null : 'No app on this phone can open this file.';
}

/// Private files must not stay on the phone after logout.
Future<void> clearGatewayFiles() async {
  final directory = Directory('${(await getTemporaryDirectory()).path}/documents');
  if (directory.existsSync()) await directory.delete(recursive: true);
}
