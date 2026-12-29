import 'package:app_core/app_core.dart';
import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

import '../../app/inbox_counter.dart';
import '../approvals/approvals_screen.dart';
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
    final hour = dhakaNow().hour;
    return hour < 12 ? 'Good Morning' : (hour < 17 ? 'Good Afternoon' : 'Good Evening');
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
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(data.isBranchAccount ? 'Branch Account' : _greeting, style: theme.bodyMedium),
                        Text(data.user.name, style: theme.headlineSmall),
                        if (place.isNotEmpty) Text(place, style: theme.bodySmall),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Notices & Notifications',
                    onPressed: () async {
                      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResourceScope.of(context).wrap(const InboxScreen())));
                      inbox.refresh();
                    },
                    icon: Badge(isLabelVisible: inbox.unread > 0, label: Text('${inbox.unread}'), child: const Icon(Icons.notifications_none)),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (data.employee != null && !data.isBranchAccount) ...[AttendanceCard(key: ValueKey(_refresh)), const SizedBox(height: 28)],
              if (inbox.approvals.isNotEmpty) ...[
                Row(
                  children: [
                    Expanded(child: Text('Pending Approvals', style: theme.titleMedium)),
                    TextButton(onPressed: widget.onOpenApprovals, child: Text('See all ${inbox.approvals.length}')),
                  ],
                ),
                for (final row in inbox.approvals.take(3)) ApprovalRow(row, holder: inbox.holders['${row['path']}'], onTap: widget.onOpenApprovals),
                const SizedBox(height: 24),
              ],
              Row(
                children: [
                  Expanded(child: Text('Quick Access', style: theme.titleMedium)),
                  TextButton(onPressed: widget.onOpenModules, child: const Text('All modules')),
                ],
              ),
              const SizedBox(height: 8),
              _Shortcuts(branch: data.isBranchAccount),
              if (data.isBranchAccount) ...[
                const SizedBox(height: 20),
                OutlinedButton.icon(onPressed: ServiceLocator.session.logout, icon: const Icon(Icons.lock_outline), label: const Text('Lock Branch')),
              ],
            ],
          );
        },
      ),
    );
  }
}

String approvalModuleLabel(String module) => switch (module) {
      'leave' => 'Leave',
      'logbook' => 'Log Books',
      'appraisal' => 'Evaluations',
      'loan' => 'Loan',
      'resignation' => 'Resignation',
      'clearance' => 'Clearance',
      'hr' => 'HR',
      'penalty' => 'Penalty',
      'disposal' => 'Asset',
      _ => 'Other',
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
    return ModuleGrid(modules: shown);
  }
}
