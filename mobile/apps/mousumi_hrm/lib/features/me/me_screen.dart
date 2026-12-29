import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import '../inbox/inbox_screen.dart';
import '../update/app_updater.dart';
import '../update/update_gate.dart';
import 'profile_screen.dart';
import 'security_screen.dart';

class MeScreen extends StatelessWidget {
  const MeScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final agreed = await confirmAction(context, const ActionSpec(id: 'logout', label: 'Log Out', path: '', icon: Icons.logout, confirm: 'Log out from this device?'), const {});
    if (agreed) await ServiceLocator.session.logout();
  }

  Future<void> _update(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final reached = await AppUpdater.instance.check();
    if (AppUpdater.instance.release != null) {
      if (context.mounted) await showUpdateDialog(context);
    } else {
      messenger.showSnackBar(SnackBar(content: Text(reached ? 'You have the latest version.' : 'Could not check for updates. Check the internet connection.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ServiceLocator.session.bootstrap!;
    final theme = Theme.of(context).textTheme;
    void open(Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResourceScope.of(context).wrap(screen)));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
      children: [
        Text('Me', style: theme.headlineMedium),
        const SizedBox(height: 14),
        Row(children: [
          InitialsAvatar(name: data.user.name, size: 56),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(data.user.name, style: theme.titleLarge),
              Text([?data.employee?.designation, if (data.employee?.pin != null) 'PIN ${data.employee!.pin}'].join(' · '), style: theme.bodyMedium),
              Text(data.user.roleNames.join(', '), style: theme.bodySmall),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        if (data.employee != null) _Item(icon: Icons.badge_outlined, title: 'My Profile & Signature', onTap: () => open(const ProfileScreen())),
        _Item(icon: Icons.notifications_outlined, title: 'Notices & Notifications', onTap: () => open(const InboxScreen())),
        if (!data.isBranchAccount) _Item(icon: Icons.shield_outlined, title: 'Password & Security', onTap: () => open(const SecurityScreen())),
        ListenableBuilder(
          listenable: AppUpdater.instance,
          builder: (context, _) {
            final version = AppUpdater.instance.release?.version;
            return _Item(icon: Icons.system_update_alt, title: version == null ? 'Check for Updates' : 'Update to Version $version', onTap: () => _update(context));
          },
        ),
        _Item(icon: Icons.logout, title: 'Log Out', onTap: () => _logout(context)),
        const SizedBox(height: 18),
        Text('Version ${ServiceLocator.env.appVersion}', textAlign: TextAlign.center, style: theme.bodySmall),
      ],
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.icon, required this.title, required this.onTap});

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PlainRow(
        leading: Icon(icon, size: 22, color: MousumiColors.textSecondary),
        title: title,
        trailing: const Icon(Icons.chevron_right, size: 20, color: Color(0xFFB4BABF)),
        onTap: onTap,
      );
}
