import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
import 'package:hrm_modules/hrm_modules.dart';
import 'package:resource_kit/resource_kit.dart';

/// Approvals and unread counts shared by the tab badge, home and approvals screen.
class InboxCounter extends ChangeNotifier {
  InboxCounter._();

  static final instance = InboxCounter._();

  List<Record> approvals = const [];
  int unread = 0;
  Object? error;
  bool loading = false;
  bool loaded = false;

  /// Items on this screen that wait for the signed-in user.
  int pendingFor(ResourceSpec spec) => approvals.where((row) => _belongs(row, spec)).length;

  /// Counted per module, so one approval is never counted twice.
  int pendingIn(ModuleSpec module) => approvals.where((row) => module.resources.any((spec) => _belongs(row, spec))).length;

  /// Some screens have a separate version per role, so compare the page and not the id.
  bool _belongs(Record row, ResourceSpec spec) {
    final target = specForApproval('${row['path']}');
    return target != null && target.path == spec.path && target.detailPath == spec.detailPath;
  }

  Future<void> refresh() async {
    if (loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait([ServiceLocator.api.approvals(), ServiceLocator.api.notifications(), ServiceLocator.api.notices()]);
      approvals = results[0];
      unread = [...results[1], ...results[2]].where((row) => row['read'] != true).length;
      loaded = true;
    } catch (failure) {
      error = failure;
    }
    loading = false;
    notifyListeners();
  }

  void clear() {
    approvals = const [];
    unread = 0;
    loaded = false;
    error = null;
  }
}
