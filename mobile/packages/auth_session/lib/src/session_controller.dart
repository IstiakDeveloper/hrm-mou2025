import 'package:api_client/api_client.dart';
import 'package:flutter/foundation.dart';

import 'session_store.dart';

enum SessionStatus { unknown, offline, guest, authenticating, authenticated, lockedFine, lockedAbsent }

/// Owns the signed-in state. The token is dropped only when the server rejects it,
/// so losing the network never logs anyone out.
class SessionController extends ChangeNotifier {
  SessionController({required MousumiApiClient api, required SessionStore store, this.onSignedOut}) : _api = api, _store = store {
    _api.onSessionChanged = () {
      // A fine can be created while the app is open; show its screen instead of failing every action.
      if (status == SessionStatus.authenticated && !_refreshing) refresh();
    };
  }

  final MousumiApiClient _api;
  final SessionStore _store;

  /// Clears private files and caches.
  final Future<void> Function()? onSignedOut;

  SessionStatus status = SessionStatus.unknown;
  BootstrapData? bootstrap;
  String? lastError;
  bool _refreshing = false;

  Future<void> restore() async {
    final token = await _store.readToken();
    if (token == null || token.isEmpty) return _set(SessionStatus.guest);
    await refresh();
  }

  /// Reloads permissions and locks.
  Future<void> refresh() async {
    _refreshing = true;
    try {
      _accept(await _api.bootstrap());
    } catch (error) {
      final failure = mapDioError(error);
      if (failure.statusCode == 401) {
        await _forget();
        return _set(SessionStatus.guest, error: 'Your session has expired. Please log in again.');
      }
      if (bootstrap == null) _set(SessionStatus.offline, error: failure.message);
    } finally {
      _refreshing = false;
    }
  }

  Future<bool> loginStaff(String login, String password) => _login(() => _api.loginStaff(login: login, password: password));

  Future<bool> loginBranch(int branchId, String pin) => _login(() => _api.loginBranch(branchId: branchId, pin: pin));

  Future<bool> _login(Future<LoginResult> Function() request) async {
    _set(SessionStatus.authenticating);
    try {
      final result = await request();
      await _store.writeToken(result.token);
      _accept(result.bootstrap);
      return true;
    } catch (error) {
      _set(SessionStatus.guest, error: readableMessage(mapDioError(error).message));
      return false;
    }
  }

  Future<void> logout({bool everywhere = false}) async {
    try {
      await (everywhere ? _api.logoutAll() : _api.logout()).timeout(const Duration(seconds: 8));
    } catch (error) {
      debugPrint('Server logout failed; clearing this phone anyway: $error');
    }
    await _forget();
    _set(SessionStatus.guest);
  }

  void _accept(BootstrapData data) {
    bootstrap = data;
    _set(
      data.movementFineLocked
          ? SessionStatus.lockedFine
          : data.absentResolutionPenaltyId != null
          ? SessionStatus.lockedAbsent
          : SessionStatus.authenticated,
    );
  }

  Future<void> _forget() async {
    bootstrap = null;
    await _store.clearToken();
    await onSignedOut?.call();
  }

  void _set(SessionStatus next, {String? error}) {
    status = next;
    lastError = error;
    notifyListeners();
  }
}
