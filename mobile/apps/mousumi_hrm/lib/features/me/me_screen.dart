import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import '../inbox/inbox_screen.dart';
import 'profile_screen.dart';
import 'security_screen.dart';

class MeScreen extends StatelessWidget {
  const MeScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final agreed = await confirmAction(context, const ActionSpec(id: 'logout', label: 'লগ আউট', path: '', icon: Icons.logout, confirm: 'এই ফোন থেকে বের হয়ে যাবেন?'), const {});
    if (agreed) await ServiceLocator.session.logout();
  }

  @override
  Widget build(BuildContext context) {
    final data = ServiceLocator.session.bootstrap!;
    final theme = Theme.of(context).textTheme;
    void open(Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResourceScope.of(context).wrap(screen)));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
      children: [
        Text('আমি', style: theme.headlineMedium),
        const SizedBox(height: 14),
        SoftCard(
          child: Row(children: [
            CircleAvatar(radius: 32, backgroundColor: MousumiColors.primarySubtle, child: Text(data.user.name.characters.first, style: theme.headlineSmall?.copyWith(color: MousumiColors.brandPrimary))),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(data.user.name, style: theme.titleLarge),
                if (data.employee?.designation != null) Text(data.employee!.designation!, style: theme.bodyMedium),
                Text(data.user.roleNames.join(', '), style: theme.bodySmall),
                if (data.employee?.pin != null) Text('PIN ${bn(data.employee!.pin)}', style: theme.bodySmall),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        if (data.employee != null) _Item(icon: Icons.badge_outlined, title: 'আমার প্রোফাইল ও স্বাক্ষর', onTap: () => open(const ProfileScreen())),
        _Item(icon: Icons.notifications_outlined, title: 'নোটিশ ও বার্তা', onTap: () => open(const InboxScreen())),
        if (!data.isBranchAccount) _Item(icon: Icons.shield_outlined, title: 'পাসওয়ার্ড ও নিরাপত্তা', onTap: () => open(const SecurityScreen())),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: MousumiColors.error, side: const BorderSide(color: MousumiColors.error)),
          onPressed: () => _logout(context),
          icon: const Icon(Icons.logout),
          label: const Text('লগ আউট'),
        ),
        const SizedBox(height: 18),
        Text('সংস্করণ ${bn(ServiceLocator.env.appVersion)}', textAlign: TextAlign.center, style: theme.bodySmall),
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
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: SoftCard(
          onTap: onTap,
          child: Row(children: [
            Icon(icon, color: MousumiColors.brandPrimary),
            const SizedBox(width: 14),
            Expanded(child: Text(title, style: Theme.of(context).textTheme.titleSmall)),
            const Icon(Icons.chevron_right, color: MousumiColors.textSecondary),
          ]),
        ),
      );
}
