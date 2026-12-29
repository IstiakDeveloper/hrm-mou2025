import 'package:api_client/api_client.dart';
import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/foundation.dart';

/// Reports and extra website pages of each module. The phone app has none.
class DesktopMenu extends ChangeNotifier {
  DesktopMenu._();

  static final instance = DesktopMenu._();

  Map<String, DesktopPages> _pages = const {};
  bool failed = false;

  DesktopPages of(String module) => _pages[module] ?? const DesktopPages();

  Future<void> load() async {
    if (!isDesktopApp) return;
    try {
      _pages = await ServiceLocator.api.desktopMenu();
      failed = false;
    } catch (error) {
      debugPrint('Desktop menu not loaded: $error');
      failed = true;
    }
    notifyListeners();
  }

  @visibleForTesting
  void show(Map<String, DesktopPages> pages) {
    _pages = pages;
    notifyListeners();
  }

  void clear() {
    _pages = const {};
    failed = false;
  }
}
