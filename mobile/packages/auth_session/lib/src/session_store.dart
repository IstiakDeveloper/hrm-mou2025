import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

/// Keeps the token and device id in Android Keystore backed storage only.
class SessionStore {
  SessionStore({FlutterSecureStorage storage = const FlutterSecureStorage()}) : _storage = storage;

  static const _tokenKey = 'mousumi.access_token';
  static const _deviceIdKey = 'mousumi.device_id';
  static const _biometricKey = 'mousumi.biometric_unlock';

  static const _updateLaterKey = 'mousumi.update_later';

  final FlutterSecureStorage _storage;
  String? _token;
  Future<String>? _deviceId;

  Future<String?> readToken() async => _token ??= await _read(_tokenKey);

  Future<void> writeToken(String token) async {
    _token = token;
    await _storage.write(key: _tokenKey, value: token);
  }

  Future<void> clearToken() async {
    _token = null;
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _biometricKey);
  }

  /// Stable per install; attendance uses it to spot shared phones.
  Future<String> deviceId() => _deviceId ??= _loadDeviceId();

  Future<String> _loadDeviceId() async {
    final existing = await _read(_deviceIdKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final created = 'dev_${const Uuid().v4().replaceAll('-', '')}';
    await _storage.write(key: _deviceIdKey, value: created);
    return created;
  }

  /// When the user last chose Later for an update, as `version|time`.
  Future<String?> readUpdateLater() => _read(_updateLaterKey);

  Future<void> writeUpdateLater(String value) => _storage.write(key: _updateLaterKey, value: value);

  Future<bool> biometricEnabled() async => await _read(_biometricKey) == '1';

  Future<void> setBiometric(bool enabled) => _storage.write(key: _biometricKey, value: enabled ? '1' : '0');

  /// A restored backup can hold values this phone's Keystore cannot decrypt; start clean then.
  Future<String?> _read(String key) async {
    try {
      return await _storage.read(key: key);
    } on Exception {
      await _storage.delete(key: key);
      return null;
    }
  }
}
