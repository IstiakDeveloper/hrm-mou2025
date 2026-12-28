import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import '../../app/inbox_counter.dart';
import '../approvals/approvals_screen.dart';
import '../home/home_screen.dart';
import '../me/me_screen.dart';
import '../modules/modules_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _inbox = InboxCounter.instance;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _inbox.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) => _inbox.refresh());
  }

  void _go(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    final data = ServiceLocator.session.bootstrap;
    if (data == null) return const SizedBox.shrink();
    if (data.forceUpdate || data.maintenanceEnabled) {
      return Scaffold(
        body: SafeArea(
          child: AppErrorPanel(message: data.maintenanceMessage ?? 'নতুন সংস্করণ এসেছে। অ্যাপটি আপডেট করুন।', onRetry: ServiceLocator.session.refresh),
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
          Widget badge(IconData icon) => Badge(isLabelVisible: count > 0, label: Text(bn(count > 99 ? '99+' : count)), child: Icon(icon));
          final items = [
            (Icons.home_outlined, Icons.home, 'হোম'),
            (Icons.task_alt_outlined, Icons.task_alt, 'অনুমোদন'),
            (Icons.grid_view_outlined, Icons.grid_view, 'মডিউল'),
            (Icons.person_outline, Icons.person, 'আমি'),
          ];
          final body = SafeArea(child: IndexedStack(index: _index, children: pages));
          if (MediaQuery.sizeOf(context).width >= 720) {
            return Scaffold(
              body: Row(children: [
                NavigationRail(
                  selectedIndex: _index,
                  onDestinationSelected: _go,
                  labelType: NavigationRailLabelType.all,
                  destinations: [for (final (i, item) in items.indexed) NavigationRailDestination(icon: i == 1 ? badge(item.$1) : Icon(item.$1), selectedIcon: Icon(item.$2), label: Text(item.$3))],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: body),
              ]),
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
