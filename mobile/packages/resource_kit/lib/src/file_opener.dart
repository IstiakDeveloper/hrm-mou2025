import 'dart:io';

import 'package:api_client/api_client.dart';
import 'package:design_system/design_system.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

Future<Directory> _documents() async => Directory('${(await getTemporaryDirectory()).path}/${isDesktopApp ? 'MousumiHRM/' : ''}documents');

/// Saves to the private cache and returns the path.
Future<String> saveGatewayFile(GatewayFile file) async {
  final directory = await _documents();
  await directory.create(recursive: true);
  final target = File('${directory.path}/${safeFileName(file.name)}');
  await target.writeAsBytes(file.bytes, flush: true);
  return target.path;
}

/// A name every file system accepts, without folders.
String safeFileName(String name) {
  final clean = name.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_').replaceAll(RegExp(r'[. ]+$'), '');
  return clean.isEmpty ? 'document' : clean;
}

const _documentTypes = {'pdf', 'xlsx', 'xls', 'csv', 'docx', 'doc', 'pptx', 'ppt', 'txt', 'jpg', 'jpeg', 'png', 'webp', 'gif', 'zip'};

/// An attachment someone uploaded must not start a program on a PC.
bool opensSafely(String path) => _documentTypes.contains(path.split('.').last.toLowerCase());

/// Opens the viewer. Returns a message when no app can show the file.
Future<String?> openSavedFile(String path) async {
  if (isDesktopApp) {
    if (!opensSafely(path)) return 'This file type cannot be opened from the app. Use Show in Folder.';
    await Process.start('rundll32.exe', ['url.dll,FileProtocolHandler', _windowsPath(path)]);
    return null;
  }
  final result = await OpenFilex.open(path);
  return result.type == ResultType.done ? null : 'No app on this phone can open this file.';
}

/// Lets a PC user copy the file to where they want it.
Future<void> showInFolder(String path) => Process.start('explorer.exe', ['/select,', _windowsPath(path)]);

String _windowsPath(String path) => path.replaceAll('/', r'\');

/// Private files must not stay on the device after logout.
Future<void> clearGatewayFiles() async {
  final directory = await _documents();
  if (!directory.existsSync()) return;
  try {
    await directory.delete(recursive: true);
  } on FileSystemException {
    // Windows keeps a file that is still open in another program; the next logout removes it.
  }
}
