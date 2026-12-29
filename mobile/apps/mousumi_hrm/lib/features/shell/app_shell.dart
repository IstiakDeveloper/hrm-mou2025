import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/inbox_counter.dart';
import '../approvals/approvals_screen.dart';
import '../home/home_screen.dart';
import '../me/me_screen.dart';
import '../modules/modules_screen.dart';
import '../website/desktop_menu.dart';
import '../website/website_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _inbox = InboxCounter.instance;
  final _tab = ValueNotifier(0);

  /// On a wide window screens open beside the menu instead of covering it.
  final _pane = GlobalKey<NavigatorState>();
  final _depth = _RouteDepth();

  int get _index => _tab.value;

  @override
  void initState() {
    super.initState();
    _inbox.clear();
    DesktopMenu.instance.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _inbox.refresh();
      DesktopMenu.instance.load();
    });
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  void _go(int index) => setState(() => _tab.value = index);

  /// Closes the open screens first. A form with unsaved input asks and may stay.
  Future<void> _goFromMenu(int index) async {
    final pane = _pane.currentState;
    while (pane != null && pane.mounted && pane.canPop()) {
      final before = _depth.value;
      await pane.maybePop();
      if (_depth.value >= before) return;
    }
    if (mounted) _go(index);
  }

  Future<void> _refresh() => Future.wait([ServiceLocator.session.refresh(), _inbox.refresh(), DesktopMenu.instance.load()]);

  @override
  Widget build(BuildContext context) {
    final data = ServiceLocator.session.bootstrap;
    if (data == null) return const SizedBox.shrink();
    if (data.forceUpdate || data.maintenanceEnabled) {
      return Scaffold(
        body: SafeArea(
          child: AppErrorPanel(message: data.maintenanceMessage ?? 'A new version is available. Please update the app.', onRetry: ServiceLocator.session.refresh),
        ),
      );
    }

    final pages = [HomeScreen(onOpenApprovals: () => _go(1), onOpenModules: () => _go(2)), const ApprovalsScreen(), const ModulesScreen(), const MeScreen()];
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(0);
      },
      child: ListenableBuilder(
        listenable: _inbox,
        builder: (context, _) {
          final count = _inbox.approvals.length;
          Widget badge(IconData icon) => Badge(isLabelVisible: count > 0, label: Text('${count > 99 ? '99+' : count}'), child: Icon(icon));
          final items = [
            (Icons.home_outlined, Icons.home, 'Home'),
            (Icons.task_alt_outlined, Icons.task_alt, 'Approvals'),
            (Icons.grid_view_outlined, Icons.grid_view, 'Modules'),
            (Icons.person_outline, Icons.person, 'Me'),
          ];
          final body = SafeArea(
            child: ValueListenableBuilder(valueListenable: _tab, builder: (_, index, _) => IndexedStack(index: index, children: pages)),
          );
          if (MediaQuery.sizeOf(context).width >= 720) {
            return CallbackShortcuts(
              bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => _pane.currentState?.maybePop()},
              child: Scaffold(
                body: Row(children: [
                  NavigationRail(
                    selectedIndex: _index,
                    onDestinationSelected: _goFromMenu,
                    labelType: NavigationRailLabelType.all,
                    minWidth: 92,
                    groupAlignment: -1,
                    leading: Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Image.asset('assets/branding/logo.png', width: 40, height: 40)),
                    trailing: Padding(padding: const EdgeInsets.only(top: 12), child: IconButton(tooltip: 'Refresh', onPressed: _refresh, icon: const Icon(Icons.refresh))),
                    destinations: [for (final (i, item) in items.indexed) NavigationRailDestination(padding: const EdgeInsets.symmetric(vertical: 4), icon: i == 1 ? badge(item.$1) : Icon(item.$1), selectedIcon: Icon(item.$2), label: Text(item.$3))],
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: Center(
                      child: ValueListenableBuilder(
                        valueListenable: WebsiteScreen.open,
                        builder: (_, open, child) => ConstrainedBox(constraints: BoxConstraints(maxWidth: open > 0 ? double.infinity : 1040), child: child),
                        child: Navigator(
                          key: _pane,
                          observers: [_depth],
                          onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => Scaffold(body: body)),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            );
          }
          return Scaffold(
            body: body,
            bottomNavigationBar: NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _go,
              destinations: [for (final (i, item) in items.indexed) NavigationDestination(icon: i == 1 ? badge(item.$1) : Icon(item.$1), selectedIcon: i == 1 ? badge(item.$2) : Icon(item.$2), label: item.$3)],
            ),
          );
        },
      ),
    );
  }
}

class _RouteDepth extends NavigatorObserver {
  int value = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => value++;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => value--;

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => value--;
}
