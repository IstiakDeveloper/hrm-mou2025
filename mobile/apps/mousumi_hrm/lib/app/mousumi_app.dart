import 'dart:ui';

import 'package:app_core/app_core.dart';
import 'package:auth_session/auth_session.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:resource_kit/resource_kit.dart';

import '../features/auth/login_screen.dart';
import '../features/locks/absent_resolution_screen.dart';
import '../features/locks/penalty_lock_screen.dart';
import '../features/shell/app_shell.dart';
import '../features/shell/device_unlock_gate.dart';
import '../features/update/update_gate.dart';
import 'inbox_counter.dart';

class MousumiApp extends StatelessWidget {
  const MousumiApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Mousumi HRM',
        debugShowCheckedModeBanner: false,
        theme: MousumiTheme.light(),
        locale: const Locale('en', 'GB'),
        supportedLocales: const [Locale('en', 'GB')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        // Chips and lists scroll by dragging with a mouse too.
        scrollBehavior: const MaterialScrollBehavior().copyWith(dragDevices: PointerDeviceKind.values.toSet()),
        home: const UpdateGate(child: RootGate()),
      );
}

/// Shows the right screen for the session state and closes everything on logout.
class RootGate extends StatefulWidget {
  const RootGate({super.key});

  @override
  State<RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<RootGate> with WidgetsBindingObserver {
  SessionStatus _last = SessionStatus.unknown;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ServiceLocator.session.addListener(_changed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ServiceLocator.session.removeListener(_changed);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Pick up role changes, locks and new approvals after the phone was away.
    if (state == AppLifecycleState.resumed && ServiceLocator.session.bootstrap != null) ServiceLocator.session.refresh();
  }

  void _changed() {
    final next = ServiceLocator.session.status;
    final leaves = next != _last && next != SessionStatus.authenticated;
    _last = next;
    if (leaves) Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final session = ServiceLocator.session;
    return switch (session.status) {
      SessionStatus.unknown => const SplashScreen(),
      SessionStatus.offline => Scaffold(body: SafeArea(child: AppErrorPanel(message: session.lastError ?? 'No connection.', onRetry: session.refresh))),
      SessionStatus.guest || SessionStatus.authenticating => const LoginScreen(),
      SessionStatus.lockedFine => const PenaltyLockScreen(),
      SessionStatus.lockedAbsent => ResourceScope(gateway: ServiceLocator.api.gateway, access: currentAccess(), child: const AbsentResolutionScreen()),
      SessionStatus.authenticated => DeviceUnlockGate(
          key: ValueKey(session.bootstrap!.user.id),
          child: ResourceScope(
            gateway: ServiceLocator.api.gateway,
            access: currentAccess(),
            onChanged: InboxCounter.instance.refresh,
            child: const AppShell(),
          ),
        ),
    };
  }
}

Access currentAccess() {
  final data = ServiceLocator.session.bootstrap!;
  return Access(permissions: data.permissions.toSet(), isSuperAdmin: data.user.isSuperAdmin, readOnly: data.user.roleNames.contains('Visitor'));
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/branding/logo.png', width: 96, height: 96),
              const SizedBox(height: 24),
              const SizedBox(width: 120, child: LinearProgressIndicator(minHeight: 3)),
            ],
          ),
        ),
      );
}
