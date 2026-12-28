import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

/// Optional phone lock in front of an existing session. A failed check stays locked.
class DeviceUnlockGate extends StatefulWidget {
  const DeviceUnlockGate({super.key, required this.child});

  final Widget child;

  @override
  State<DeviceUnlockGate> createState() => _DeviceUnlockGateState();
}

class _DeviceUnlockGateState extends State<DeviceUnlockGate> {
  bool? _unlocked;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    var ok = !await ServiceLocator.sessionStore.biometricEnabled();
    if (!ok) {
      try {
        ok = await LocalAuthentication().authenticate(localizedReason: 'অ্যাপ খুলতে আপনার পরিচয় নিশ্চিত করুন');
      } on Exception {
        ok = false;
      }
    }
    if (mounted) setState(() => _unlocked = ok);
  }

  @override
  Widget build(BuildContext context) => switch (_unlocked) {
        true => widget.child,
        null => const Scaffold(body: Center(child: CircularProgressIndicator())),
        false => Scaffold(
            body: SafeArea(
              child: AppEmptyState(
                icon: Icons.lock_outline,
                title: 'অ্যাপ লক করা আছে',
                message: 'আঙুলের ছাপ বা ফোনের লক দিয়ে খুলুন।',
                action: Column(children: [
                  FilledButton(onPressed: _check, child: const Text('আনলক করুন')),
                  TextButton(onPressed: ServiceLocator.session.logout, child: const Text('লগ আউট')),
                ]),
              ),
            ),
          ),
      };
}
