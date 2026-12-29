import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:hrm_modules/hrm_modules.dart';
import 'package:resource_kit/resource_kit.dart';

import '../../app/inbox_counter.dart';
import '../home/home_screen.dart' show approvalModuleLabel;

class ApprovalsScreen extends StatefulWidget {
  const ApprovalsScreen({super.key});

  @override
  State<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends State<ApprovalsScreen> {
  String? _module;
  String _query = '';

  /// Decide without leaving the list.
  Future<void> _act(Record row) async {
    final target = resourceForPath('${row['path']}');
    if (target == null) return _open(row);
    if (await showRowActions(context, target.spec, {'id': target.id}, onDetails: () => _open(row))) InboxCounter.instance.refresh();
  }

  Future<void> _open(Record row) async {
    final target = resourceForPath('${row['path']}');
    final scope = ResourceScope.of(context);
    final Widget screen;
    if (target != null) {
      screen = RecordScreen(spec: target.spec, record: {'id': target.id}, scope: scope);
    } else {
      // Workflows decided from a list, such as asset disposal and penalties.
      final list = specForApproval('${row['path']}');
      if (list == null) return showMessage(context, 'Please handle this approval from the website.', error: true);
      screen = ResourceListScreen(spec: list);
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => scope.wrap(screen)));
    InboxCounter.instance.refresh();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: InboxCounter.instance,
        builder: (context, _) {
          final inbox = InboxCounter.instance;
          final modules = {for (final row in inbox.approvals) '${row['module']}'};
          if (!modules.contains(_module)) _module = null;
          final query = latinDigits(_query.trim().toLowerCase());
          final rows = [
            for (final row in inbox.approvals)
              if ((_module == null || row['module'] == _module) && '${row['title']} ${row['subtitle']} ${row['position'] ?? ''}'.toLowerCase().contains(query)) row,
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(padding: const EdgeInsets.fromLTRB(16, 20, 16, 10), child: Text('Approvals', style: Theme.of(context).textTheme.headlineMedium)),
              if (inbox.approvals.isNotEmpty) ...[
                Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: TextField(decoration: const InputDecoration(hintText: 'Name or PIN', prefixIcon: Icon(Icons.search)), onChanged: (value) => setState(() => _query = value))),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Row(children: [
                    for (final module in [null, ...modules])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text('${module == null ? 'All' : approvalModuleLabel(module)} ${module == null ? inbox.approvals.length : inbox.approvals.where((r) => r['module'] == module).length}'),
                          selected: _module == module,
                          onSelected: (_) => setState(() => _module = module),
                        ),
                      ),
                  ]),
                ),
              ],
              Expanded(child: _list(inbox, rows)),
            ],
          );
        },
      );

  Widget _list(InboxCounter inbox, List<Record> rows) {
    if (!inbox.loaded && inbox.error != null) return AppErrorPanel(message: errorText(inbox.error!), onRetry: inbox.refresh);
    if (!inbox.loaded) return const SkeletonList();
    return RefreshIndicator(
      onRefresh: inbox.refresh,
      child: rows.isEmpty
          ? ListView(children: const [SizedBox(height: 60), AppEmptyState(icon: Icons.task_alt, title: 'No Pending Approvals', message: 'Items that need your decision will appear here.')])
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
              itemCount: rows.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (context, index) => ApprovalRow(rows[index], holder: inbox.holders['${rows[index]['path']}'], onTap: () => _open(rows[index]), onAction: () => _act(rows[index])),
            ),
    );
  }
}

/// Who asked, for what, and whose decision it waits for.
class ApprovalRow extends StatelessWidget {
  const ApprovalRow(this.row, {super.key, this.holder, this.onTap, this.onAction});

  final VoidCallback? onAction;

  final Record row;
  final String? holder;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final summary = '${row['summary'] ?? ''}'.replaceAllMapped(RegExp(r'\d{4}-\d{2}-\d{2}'), (m) => shortDates(date(m.group(0))));
    final position = '${row['position'] ?? ''}';
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InitialsAvatar(name: '${row['subtitle']}'.replaceAll(RegExp(r'[0-9·—()-]'), ' ').trim(), icon: row['module'] == 'disposal' ? Icons.inventory_2_outlined : null),
            const SizedBox(width: 12),
            Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text('${row['subtitle']}', style: theme.bodyLarge?.copyWith(fontWeight: FontWeight.w500))),
                if (row['amount'] != null) ...[const SizedBox(width: 12), Text(money(row['amount']), style: theme.titleSmall)],
              ],
            ),
            if (position.isNotEmpty) Text(position, style: theme.bodyMedium),
            const SizedBox(height: 4),
            Text(['${row['title']}', if (summary.isNotEmpty) summary].join('  ·  '), style: theme.bodyMedium?.copyWith(color: MousumiColors.textPrimary)),
            Text(
              [
                holder == null ? statusLabel(row['stage'] ?? row['status']) : 'Waiting for $holder',
                if (row['submitted_at'] != null) shortDates(date(row['submitted_at'])),
              ].join('  ·  '),
              style: theme.bodySmall,
            ),
            if (onAction != null)
              Padding(padding: const EdgeInsets.only(top: 8), child: Wrap(spacing: 8, children: [
                CompactButton(label: 'Take Action', icon: Icons.check, tone: ButtonTone.primary, onPressed: onAction),
                CompactButton(label: 'Details', icon: Icons.article_outlined, onPressed: onTap),
              ])),
          ],
        )),
          ],
        ),
      ),
    );
  }
}
