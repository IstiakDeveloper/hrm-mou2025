import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:auth_session/auth_session.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import '../website/website_screen.dart';
import 'app_updater.dart';

/// Looks for updates while the app is open and asks the user about them.
class UpdateGate extends StatefulWidget {
  const UpdateGate({super.key, required this.child});

  final Widget child;

  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> with WidgetsBindingObserver {
  final _updater = AppUpdater.instance;
  Timer? _timer;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _updater.addListener(_changed);
    ServiceLocator.session.addListener(_changed);
    WebsiteScreen.open.addListener(_changed);
    // A PC may keep the app open for days.
    _timer = Timer.periodic(AppUpdater.checkEvery, (_) => _updater.check());
    _updater.check(atLaunch: true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _updater.removeListener(_changed);
    ServiceLocator.session.removeListener(_changed);
    WebsiteScreen.open.removeListener(_changed);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _updater.resumed();
    if (_updater.checkDue) _updater.check();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    final status = ServiceLocator.session.status;
    if (_updater.required) return;
    if (_asking || !_updater.shouldAsk || status == SessionStatus.unknown || status == SessionStatus.authenticating) return;
    // Nothing can be drawn over an open website page; ask once it is closed.
    if (WebsiteScreen.open.value > 0) return;
    _asking = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) await showUpdateDialog(context);
      _asking = false;
    });
  }

  @override
  Widget build(BuildContext context) => _updater.required
      ? PopScope(
          canPop: false,
          child: Scaffold(
            body: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: const UpdatePanel()),
                ),
              ),
            ),
          ),
        )
      : widget.child;
}

Future<void> showUpdateDialog(BuildContext context) => showDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: UpdatePanel(onClose: () => Navigator.of(context).pop())),
          ),
        ),
      ),
    );

/// What is new, and the button that installs it.
class UpdatePanel extends StatelessWidget {
  const UpdatePanel({super.key, this.onClose});

  /// Null when the update cannot be put off.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final updater = AppUpdater.instance;
    final theme = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: updater,
      builder: (context, _) {
        final release = updater.release;
        if (release == null) return const SizedBox.shrink();
        final megabytes = (release.size / 1048576).round();
        final hint = switch (updater.stage) {
          UpdateStage.downloading => 'Downloading ${(updater.progress * 100).round()}% of $megabytes MB',
          UpdateStage.checking => 'Checking the file...',
          UpdateStage.installing => 'Opening the installer...',
          UpdateStage.needsPermission => 'Android needs your permission once. Turn on "Allow from this source" for Mousumi HRM, then come back here.',
          UpdateStage.failed => updater.error!,
          UpdateStage.idle => isDesktopApp ? '$megabytes MB. The app closes, updates and opens again. Save your work first.' : '$megabytes MB. Your account stays signed in.',
        };
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(onClose == null ? 'Update required' : 'Update available', style: theme.titleLarge),
            const SizedBox(height: 4),
            Text('Version ${release.version}. You have ${ServiceLocator.env.appVersion}.', style: theme.bodyMedium),
            if (onClose == null) ...[const SizedBox(height: 8), Text('This version no longer works with the server.', style: theme.bodyMedium)],
            const SizedBox(height: 16),
            for (final note in release.notes)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('•  '), Expanded(child: Text(note))]),
              ),
            const SizedBox(height: 10),
            if (updater.busy) ...[LinearProgressIndicator(value: updater.stage == UpdateStage.downloading ? updater.progress : null, minHeight: 4), const SizedBox(height: 10)],
            Text(hint, style: updater.stage == UpdateStage.failed ? theme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.error) : theme.bodySmall),
            const SizedBox(height: 20),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              if (updater.stage == UpdateStage.downloading)
                TextButton(onPressed: updater.cancel, child: const Text('Cancel'))
              else if (onClose != null && !updater.busy)
                TextButton(
                  onPressed: () {
                    updater.later();
                    onClose!();
                  },
                  child: const Text('Later'),
                ),
              const SizedBox(width: 8),
              // The theme's buttons fill the width they are given.
              Flexible(
                child: FilledButton(
                  onPressed: updater.busy ? null : (updater.stage == UpdateStage.needsPermission ? updater.installer.openSettings : updater.start),
                  child: Text(switch (updater.stage) { UpdateStage.needsPermission => 'Open Settings', UpdateStage.failed => 'Try Again', _ => 'Update Now' }),
                ),
              ),
            ]),
          ],
        );
      },
    );
  }
}
