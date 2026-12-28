import 'package:app_core/app_core.dart';
import 'package:flutter/foundation.dart';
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
