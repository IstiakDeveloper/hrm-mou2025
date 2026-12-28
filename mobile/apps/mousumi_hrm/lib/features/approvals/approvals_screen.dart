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

  static const _titles = {
    'Log book payment': 'লগ বুক বিল', 'Resignation': 'পদত্যাগ', 'Final clearance': 'চূড়ান্ত ছাড়পত্র', 'Transfer': 'বদলি', 'Promotion': 'পদোন্নতি',
    'Demotion': 'পদাবনতি', 'Confirmation': 'স্থায়ীকরণ', 'Separation': 'অব্যাহতি', 'Penalty payment': 'জরিমানা পরিশোধ', 'Asset disposal': 'সম্পদ নিষ্পত্তি',
    'Casual Leave': 'নৈমিত্তিক ছুটি', 'Medical Leave': 'চিকিৎসা ছুটি',
  };

  Future<void> _open(Record row) async {
    final target = resourceForPath('${row['path']}');
    final scope = ResourceScope.of(context);
    final Widget screen;
    if (target != null) {
      screen = RecordScreen(spec: target.spec, record: {'id': target.id}, scope: scope);
    } else {
      // Workflows decided from a list, such as asset disposal and penalties.
      final path = '${row['path']}';
      final list = allModules.expand((m) => m.resources).where((spec) => spec.path == path || path.startsWith('${spec.path}/')).firstOrNull;
      if (list == null) return showMessage(context, 'এই অনুমোদনটি ওয়েবসাইট থেকে করুন।', error: true);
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
              if ((_module == null || row['module'] == _module) && '${row['title']} ${row['subtitle']}'.toLowerCase().contains(query)) row,
          ];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(padding: const EdgeInsets.fromLTRB(16, 20, 16, 10), child: Text('অনুমোদন', style: Theme.of(context).textTheme.headlineMedium)),
              if (inbox.approvals.isNotEmpty) ...[
                Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: TextField(decoration: const InputDecoration(hintText: 'নাম বা PIN', prefixIcon: Icon(Icons.search)), onChanged: (value) => setState(() => _query = value))),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Row(children: [
                    for (final module in [null, ...modules])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text('${module == null ? 'সব' : approvalModuleLabel(module)} ${bn(module == null ? inbox.approvals.length : inbox.approvals.where((r) => r['module'] == module).length)}'),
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
          ? ListView(children: const [SizedBox(height: 60), AppEmptyState(icon: Icons.task_alt, title: 'কোনো অনুমোদন বাকি নেই', message: 'আপনার সিদ্ধান্ত লাগলে এখানে দেখাবে।')])
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
              itemCount: rows.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final row = rows[index];
                final theme = Theme.of(context).textTheme;
                final summary = '${row['summary'] ?? ''}'.replaceAllMapped(RegExp(r'\d{4}-\d{2}-\d{2}'), (m) => date(m.group(0)));
                return SoftCard(
                  onTap: () => _open(row),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.spaceBetween,
                        children: [Text('${row['subtitle']}', style: theme.titleMedium), StatusChip(label: statusLabel(row['stage'] ?? row['status']), tone: StatusTone.warning)],
                      ),
                      const SizedBox(height: 4),
                      Text([_titles[row['title']] ?? '${row['title']}', if (summary.isNotEmpty) bn(summary)].join(' · '), style: theme.bodyMedium),
                      if (row['amount'] != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(money(row['amount']), style: theme.titleMedium?.copyWith(color: MousumiColors.brandPrimary))),
                      if (row['submitted_at'] != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('জমা: ${date(row['submitted_at'])}', style: theme.bodySmall)),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
