import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import '../../app/inbox_counter.dart';
import '../attendance/attendance_card.dart';
import '../inbox/inbox_screen.dart';
import '../modules/modules_screen.dart';

/// Today's work first: approvals for reviewers, attendance for staff, branch tools for a branch login.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onOpenApprovals, required this.onOpenModules});

  final VoidCallback onOpenApprovals;
  final VoidCallback onOpenModules;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _refresh = 0;

  String get _greeting {
    final hour = DateTime.now().hour;
    return hour < 12 ? 'শুভ সকাল' : (hour < 17 ? 'শুভ দুপুর' : 'শুভ সন্ধ্যা');
  }

  @override
  Widget build(BuildContext context) {
    final data = ServiceLocator.session.bootstrap!;
    final theme = Theme.of(context).textTheme;
    final place = [data.employee?.designation ?? data.user.roleNames.firstOrNull, data.employee?.branchName].whereType<String>().join(' · ');
    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([ServiceLocator.session.refresh(), InboxCounter.instance.refresh()]);
        if (mounted) setState(() => _refresh++);
      },
      child: ListenableBuilder(
        listenable: InboxCounter.instance,
        builder: (context, _) {
          final inbox = InboxCounter.instance;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            children: [
              Row(
                children: [
                  CircleAvatar(radius: 26, backgroundColor: MousumiColors.primarySubtle, child: Text(data.user.name.characters.first, style: theme.titleLarge?.copyWith(color: MousumiColors.brandPrimary))),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(data.isBranchAccount ? 'শাখা অ্যাকাউন্ট' : _greeting, style: theme.bodyMedium),
                        Text(data.user.name, style: theme.titleLarge),
                        if (place.isNotEmpty) Text(place, style: theme.bodySmall),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'নোটিশ ও বার্তা',
                    onPressed: () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResourceScope.of(context).wrap(const InboxScreen())));
                      inbox.refresh();
                    },
                    icon: Badge(isLabelVisible: inbox.unread > 0, label: Text(bn(inbox.unread)), child: const Icon(Icons.notifications_outlined)),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (inbox.approvals.isNotEmpty) ...[_ApprovalCard(rows: inbox.approvals, onTap: widget.onOpenApprovals), const SizedBox(height: 14)],
              if (data.employee != null && !data.isBranchAccount) ...[AttendanceCard(key: ValueKey(_refresh)), const SizedBox(height: 22)],
              Text('দ্রুত কাজ', style: theme.titleMedium),
              const SizedBox(height: 10),
              _Shortcuts(branch: data.isBranchAccount),
              const SizedBox(height: 14),
              OutlinedButton.icon(onPressed: widget.onOpenModules, icon: const Icon(Icons.grid_view_outlined), label: const Text('সব মডিউল দেখুন')),
              if (data.isBranchAccount) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(onPressed: ServiceLocator.session.logout, icon: const Icon(Icons.lock_outline), label: const Text('শাখা লক করুন')),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ApprovalCard extends StatelessWidget {
  const _ApprovalCard({required this.rows, required this.onTap});

  final List<Record> rows;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final counts = <String, int>{};
    for (final row in rows) {
      counts.update('${row['module']}', (n) => n + 1, ifAbsent: () => 1);
    }
    return SoftCard(
      onTap: onTap,
      color: MousumiColors.brandPrimary,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${bn(rows.length)}টি অনুমোদন বাকি', style: theme.titleLarge?.copyWith(color: Colors.white)),
                const SizedBox(height: 4),
                Text(counts.entries.map((e) => '${approvalModuleLabel(e.key)} ${bn(e.value)}').join(' · '), style: theme.bodyMedium?.copyWith(color: Colors.white)),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward, color: Colors.white),
        ],
      ),
    );
  }
}

String approvalModuleLabel(String module) => switch (module) {
      'leave' => 'ছুটি',
      'logbook' => 'লগ বুক',
      'appraisal' => 'মূল্যায়ন',
      'loan' => 'ঋণ',
      'resignation' => 'পদত্যাগ',
      'clearance' => 'ছাড়পত্র',
      'hr' => 'এইচআর',
      'penalty' => 'জরিমানা',
      'disposal' => 'সম্পদ',
      _ => 'অন্যান্য',
    };

class _Shortcuts extends StatelessWidget {
  const _Shortcuts({required this.branch});

  final bool branch;

  @override
  Widget build(BuildContext context) {
    final data = ServiceLocator.session.bootstrap!;
    final wanted = branch ? const ['attendance-movement', 'leave', 'inventory', 'fixed-asset'] : const ['leave', 'attendance-movement', 'payroll', 'staff-fund', 'employee-loan', 'documents'];
    final modules = visibleModules(ResourceScope.of(context).access, data);
    final shown = [for (final id in wanted) ...modules.where((module) => module.id == id)];
    return GridView(
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        mainAxisExtent: 100 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.8),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
      ),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [for (final module in shown) ModuleTile(module: module)],
    );
  }
}
