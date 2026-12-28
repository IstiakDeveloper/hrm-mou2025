import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import 'action_runner.dart';
import 'format.dart';
import 'scope.dart';
import 'spec.dart';

/// Detail of one record with the actions this user may take.
class RecordScreen extends StatefulWidget {
  const RecordScreen({super.key, required this.spec, required this.record, required this.scope});

  final ResourceSpec spec;
  final Record record;
  final ResourceScope scope;

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen> {
  late Record _record = widget.record;
  Record _props = const {};
  Object? _error;
  late bool _loading = widget.spec.detailPath != null;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    if (_loading) _load();
  }

  Future<void> _load() async {
    final path = widget.spec.detailPath;
    if (path == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.scope.gateway.page(fillPath(path, widget.record));
      if (!mounted) return;
      final prop = widget.spec.detailProp;
      final found = prop == null ? page.props.values.whereType<Map>().where((value) => '${value['id']}' == '${widget.record['id']}').firstOrNull : readPath(page.props, prop);
      final detail = found is Map && found['data'] is Map && found['id'] == null ? found['data'] : found;
      setState(() {
        _props = page.props;
        _record = {...widget.record, if (detail is Map) ...Record.from(detail)};
      });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _run(ActionSpec action) async {
    final done = await runAction(context, action, {..._props, ..._record});
    if (!done || !mounted) return;
    _changed = true;
    // Without a detail page the row is stale after a change, so return to the refreshed list.
    if (action.closes || widget.spec.detailPath == null) {
      Navigator.of(context).pop(true);
    } else {
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    final view = {..._props, ..._record};
    final actions = _loading || _error != null ? const <ActionSpec>[] : spec.actions.where((action) => action.visibleFor(widget.scope.access, view)).toList();
    final primary = actions.where((action) => action.primary).toList();
    final secondary = actions.where((action) => !action.primary).toList();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
            appBar: AppBar(
              title: Text(spec.title),
              actions: [
                if (secondary.isNotEmpty)
                  PopupMenuButton<ActionSpec>(
                    tooltip: 'More Actions',
                    onSelected: _run,
                    itemBuilder: (_) => [
                      for (final action in secondary)
                        PopupMenuItem(
                          value: action,
                          child: Row(children: [
                            Icon(action.icon, color: action.destructive ? MousumiColors.error : null),
                            const SizedBox(width: 12),
                            Flexible(child: Text(action.label, style: action.destructive ? const TextStyle(color: MousumiColors.error) : null)),
                          ]),
                        ),
                    ],
                  ),
              ],
            ),
            bottomNavigationBar: primary.isEmpty ? null : ActionBarSurface(children: [for (final action in primary) _button(action)]),
            body: _error != null
                ? AppErrorPanel(message: errorText(_error!), onRetry: _load)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                      children: [
                        RecordHeader(spec: spec, record: view),
                        if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
                        if (!_loading)
                          for (final section in _sections(view)) ...[const SizedBox(height: 14), section],
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _button(ActionSpec action) => action.destructive
      ? OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: MousumiColors.error, side: const BorderSide(color: MousumiColors.error)),
          onPressed: () => _run(action),
          icon: Icon(action.icon),
          label: Text(action.label),
        )
      : FilledButton.icon(onPressed: () => _run(action), icon: Icon(action.icon), label: Text(action.label));

  Iterable<Widget> _sections(Record view) sync* {
    final sections = widget.spec.sections.isNotEmpty ? widget.spec.sections : [if (widget.spec.facts.isNotEmpty) SectionSpec('Details', values: widget.spec.facts)];
    for (final section in sections) {
      if (section.listPath == null) {
        yield DetailCard(title: section.title, rows: [for (final value in section.values) (value.label, formatValue(readFirst(view, value.path), value.format))]);
        continue;
      }
      final source = readFirst(view, section.listPath!);
      final rows = source is Map ? source['data'] ?? source.values.toList() : source;
      if (rows is! List || rows.isEmpty) continue;
      yield SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(section.title, style: Theme.of(context).textTheme.titleMedium),
            for (final row in rows.take(200)) ...[
              const Divider(height: 24),
              if (section.itemTitle != null) Text(formatValue(readFirst(row, section.itemTitle!)), style: Theme.of(context).textTheme.titleSmall),
              for (final value in section.itemValues) DetailRow(label: value.label, value: formatValue(readFirst(row, value.path), value.format)),
            ],
          ],
        ),
      );
    }
  }
}

class RecordHeader extends StatelessWidget {
  const RecordHeader({super.key, required this.spec, required this.record});

  final ResourceSpec spec;
  final Record record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final status = spec.statusPath == null ? null : readFirst(record, spec.statusPath!);
    final subtitle = spec.subtitlePaths.map((path) => readFirst(record, path)).where((value) => value != null).map(formatValue).join(' · ');
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (status != null) ...[StatusChip(label: statusLabel(status), tone: statusTone(status)), const SizedBox(height: 10)],
          Text(formatValue(readFirst(record, spec.titlePath)), style: theme.titleLarge),
          if (subtitle.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(subtitle, style: theme.bodyMedium)),
          if (spec.amountPath != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(money(readFirst(record, spec.amountPath!)), style: theme.headlineSmall?.copyWith(color: MousumiColors.brandPrimary, fontWeight: FontWeight.w700))),
        ],
      ),
    );
  }
}
