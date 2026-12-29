import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'app_release.dart';
import 'update_installer.dart';

enum UpdateStage { idle, downloading, checking, needsPermission, installing, failed }

/// Finds, downloads and installs new versions of this app.
class AppUpdater extends ChangeNotifier {
  AppUpdater({this.installer = const UpdateInstaller(), Dio? dio, Future<Directory> Function()? folder, this.publicKey})
      : _dio = dio ?? Dio(BaseOptions(connectTimeout: const Duration(seconds: 20), receiveTimeout: const Duration(seconds: 60))),
        _folder = folder ?? _defaultFolder;

  static AppUpdater instance = AppUpdater();

  static const checkEvery = Duration(hours: 6);
  static const _remindAfter = Duration(hours: 24);

  final UpdateInstaller installer;
  final Dio _dio;
  final Future<Directory> Function() _folder;

  @visibleForTesting
  final String? publicKey;

  /// Set when a newer version than this one is published.
  AppRelease? release;

  /// This version is too old to be used. Decided at launch only, so nobody loses a half-filled form.
  bool required = false;

  /// The user should be asked now: the update is new, or Later was a day ago.
  bool shouldAsk = false;

  UpdateStage stage = UpdateStage.idle;
  double progress = 0;
  String? error;

  DateTime? _checkedAt;
  CancelToken? _cancel;

  bool get busy => stage == UpdateStage.downloading || stage == UpdateStage.checking || stage == UpdateStage.installing;
  bool get checkDue => _checkedAt == null || DateTime.now().difference(_checkedAt!) >= checkEvery;

  /// Returns false when the server could not be asked. Being offline must never disturb work.
  Future<bool> check({bool atLaunch = false}) async {
    if (busy) return true;
    final platform = defaultTargetPlatform.name;
    if (platform != 'android' && platform != 'windows') return true;
    final current = ServiceLocator.env.appVersion;
    try {
      final data = await ServiceLocator.api.appRelease(platform);
      final found = data == null ? null : AppRelease.fromJson(platform, data);
      _checkedAt = DateTime.now();
      if (busy) return true;
      if (found == null || !isNewer(found.version, current)) {
        release = null;
        required = shouldAsk = false;
      } else {
        if (release?.version != found.version) stage = UpdateStage.idle;
        release = found;
        if (atLaunch) required = isNewer(found.minimum, current);
        shouldAsk = required || !await _askedRecently(found.version);
      }
      notifyListeners();
      return true;
    } catch (error) {
      debugPrint('Update check failed: $error');
      return false;
    }
  }

  Future<bool> _askedRecently(String version) async {
    final saved = (await ServiceLocator.sessionStore.readUpdateLater() ?? '').split('|');
    final at = saved.length == 2 && saved.first == version ? DateTime.tryParse(saved.last) : null;
    return at != null && DateTime.now().difference(at).abs() < _remindAfter;
  }

  Future<void> later() async {
    final version = release?.version;
    shouldAsk = false;
    cancel();
    if (stage != UpdateStage.idle) stage = UpdateStage.idle;
    notifyListeners();
    if (version != null) await ServiceLocator.sessionStore.writeUpdateLater('$version|${DateTime.now().toIso8601String()}');
  }

  void cancel() => _cancel?.cancel();

  Future<void> start() async {
    final target = release;
    if (busy || target == null) return;
    error = null;
    try {
      final file = await _fetch(target);
      if (file == null) return;
      if (!await installer.allowed()) return _show(UpdateStage.needsPermission);
      _show(UpdateStage.installing);
      await installer.install(file);
      // Android shows its own question now. If the user declines it, the button works again.
      _show(UpdateStage.idle);
    } on DioException catch (failure) {
      if (failure.type == DioExceptionType.cancel) return _show(UpdateStage.idle);
      _fail('The download stopped. Check the internet connection and try again.');
    } catch (failure) {
      debugPrint('Update failed: $failure');
      _fail('The update could not be installed. Please try again.');
    }
  }

  /// Continues by itself once the user has allowed installing.
  Future<void> resumed() async {
    if (stage == UpdateStage.needsPermission && await installer.allowed()) await start();
  }

  Future<File?> _fetch(AppRelease target) async {
    final folder = await _folder();
    final file = File('${folder.path}/Mousumi-HRM-${target.version}.${target.platform == 'android' ? 'apk' : 'exe'}');
    _show(UpdateStage.checking);
    if (await _matches(target, file)) return file;

    // Older downloads are of no use any more.
    if (folder.existsSync()) await folder.delete(recursive: true);
    await folder.create(recursive: true);
    progress = 0;
    _show(UpdateStage.downloading);
    final cancel = _cancel = CancelToken();
    final address = Uri.parse(ServiceLocator.env.apiBaseUrl).resolve(target.path).replace(queryParameters: {'v': target.version});
    await _dio.downloadUri(address, file.path, cancelToken: cancel, onReceiveProgress: (received, _) {
      final next = (received / target.size).clamp(0.0, 1.0);
      if (next - progress < 0.01 && next < 1) return;
      progress = next;
      notifyListeners();
    });
    _show(UpdateStage.checking);
    if (await _matches(target, file)) return cancel.isCancelled ? _stopped() : file;
    await file.delete();
    _fail('The downloaded file is damaged, so it was not installed. Please try again.');
    return null;
  }

  Future<bool> _matches(AppRelease target, File file) => publicKey == null ? target.matches(file) : target.matches(file, publicKey: publicKey!);

  File? _stopped() {
    _show(UpdateStage.idle);
    return null;
  }

  void _show(UpdateStage next) {
    stage = next;
    notifyListeners();
  }

  void _fail(String message) {
    error = message;
    _show(UpdateStage.failed);
  }

  static Future<Directory> _defaultFolder() async => Directory('${(await getTemporaryDirectory()).path}/${Platform.isWindows ? 'MousumiHRM/' : ''}updates');
}
