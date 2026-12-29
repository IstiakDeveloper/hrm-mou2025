import 'package:api_client/api_client.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import 'action_runner.dart';
import 'format.dart';
import 'scope.dart';
import 'spec.dart';

/// Page props and full record. Lists carry only part of what the actions need.
Future<({Record props, Record record})> loadRecord(GatewayClient gateway, ResourceSpec spec, Record row) async {
  if (spec.detailPath == null) return (props: const <String, dynamic>{}, record: row);
  final page = await gateway.page(fillPath(spec.detailPath!, row));
  final prop = spec.detailProp;
  final found = prop == null ? page.props.values.whereType<Map>().where((value) => '${value['id']}' == '${row['id']}').firstOrNull : readPath(page.props, prop);
  final detail = found is Map && found['data'] is Map && found['id'] == null ? found['data'] : found;
  return (props: page.props, record: {...row, if (detail is Map) ...Record.from(detail)});
}

/// Rows name their flags `can_approve_action`; detail pages name them `canApprove`.
Record withRowFlags(Record row) => {
      for (final entry in row.entries)
        if (entry.value is bool && entry.key.startsWith('can_'))
          entry.key.replaceFirst(RegExp(r'_action$'), '').replaceAllMapped(RegExp('_([a-z])'), (m) => m.group(1)!.toUpperCase()): entry.value,
      ...row,
    };

/// Runs [action] on a list row, after checking it against the full record.
Future<bool> runRowAction(BuildContext context, ResourceSpec spec, ActionSpec action, Record row) async {
  final scope = ResourceScope.of(context);
  final loaded = await withProgress(context, () => loadRecord(scope.gateway, spec, row));
  if (loaded == null || !context.mounted) return false;
  final view = {...loaded.props, ...loaded.record};
  if (!action.visibleFor(scope.access, view)) {
    showMessage(context, '${action.label} is not available for this record.', error: true);
    return false;
  }
  return runAction(context, action, view);
}

/// Every action this user may take on a row. True when something changed.
Future<bool> showRowActions(BuildContext context, ResourceSpec spec, Record row, {VoidCallback? onDetails}) async {
  final scope = ResourceScope.of(context);
  final loaded = await withProgress(context, () => loadRecord(scope.gateway, spec, row));
  if (loaded == null || !context.mounted) return false;
  final view = {...loaded.props, ...loaded.record};
  final actions = spec.actions.where((action) => action.visibleFor(scope.access, view)).toList();
  final chosen = await showModalBottomSheet<Object>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * .8),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 12),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(formatValue(readFirst(view, spec.titlePath)), style: Theme.of(sheet).textTheme.titleMedium),
            ),
            if (actions.isEmpty) const Padding(padding: EdgeInsets.fromLTRB(20, 4, 20, 12), child: Text('Nothing to do on this record right now.')),
            for (final action in actions)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                leading: Icon(action.icon, color: action.destructive ? MousumiColors.error : (action.primary ? MousumiColors.brandPrimary : MousumiColors.textSecondary)),
                title: Text(action.label, style: action.destructive ? const TextStyle(color: MousumiColors.error) : null),
                onTap: () => Navigator.pop(sheet, action),
              ),
            if (onDetails != null)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                leading: const Icon(Icons.article_outlined, color: MousumiColors.textSecondary),
                title: const Text('View Details'),
                onTap: () => Navigator.pop(sheet, 'details'),
              ),
          ],
        ),
      ),
    ),
  );
  if (!context.mounted || chosen == null) return false;
  if (chosen is ActionSpec) return runAction(context, chosen, view);
  onDetails?.call();
  return false;
}

/// Buttons under a list row: the main decisions, print, edit, and the rest behind More.
class RowActions extends StatelessWidget {
  const RowActions({super.key, required this.spec, required this.record, required this.onChanged, required this.onDetails});

  final ResourceSpec spec;
  final Record record;
  final VoidCallback onChanged;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final access = ResourceScope.of(context).access;
    final view = withRowFlags(record);
    final known = spec.actions.where((action) => action.visibleFor(access, view)).toList();
    final main = known.where((action) => (action.primary || action.id == 'reject') && action.print == null).take(2).toList();
    final small = [
      ...known.where((action) => action.print != null).take(1),
      ...known.where((action) => !action.primary && action.id == 'edit').take(1),
    ];
    final allowed = spec.actions.where((action) => action.method == 'GET' ? access.can(action.permission) : access.canWrite(action.permission)).length;
    if (allowed == 0) return const SizedBox.shrink();

    Future<void> run(ActionSpec action) async {
      if (await runRowAction(context, spec, action, record)) onChanged();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final action in main) CompactButton(label: action.label, icon: action.icon, tone: action.destructive ? ButtonTone.danger : ButtonTone.primary, onPressed: () => run(action)),
          for (final action in small) CompactButton(label: action.print != null ? 'Print' : 'Edit', icon: action.icon, onPressed: () => run(action)),
          if (allowed > main.length + small.length)
            CompactButton(
              label: 'More',
              icon: Icons.more_horiz,
              onPressed: () async {
                if (await showRowActions(context, spec, record, onDetails: onDetails)) onChanged();
              },
            ),
        ],
      ),
    );
  }
}
