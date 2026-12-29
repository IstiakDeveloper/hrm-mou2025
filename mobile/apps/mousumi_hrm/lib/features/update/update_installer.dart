import 'dart:io';

import 'package:flutter/services.dart';

/// Hands a checked file to the system installer.
class UpdateInstaller {
  const UpdateInstaller();

  static const _channel = MethodChannel('mousumi/update');

  /// Android asks once whether this app may install apps.
  Future<bool> allowed() async => !Platform.isAndroid || (await _channel.invokeMethod<bool>('allowed') ?? false);

  Future<void> openSettings() => _channel.invokeMethod<void>('settings');

  Future<void> install(File file) async {
    if (Platform.isAndroid) return _channel.invokeMethod<void>('install', {'path': file.path});
    // The setup replaces the program files, so this app has to close. It opens the new version itself.
    await Process.start(file.path, const ['/SILENT', '/NORESTART', '/UPDATE=1'], mode: ProcessStartMode.detached);
    exit(0);
  }
}
