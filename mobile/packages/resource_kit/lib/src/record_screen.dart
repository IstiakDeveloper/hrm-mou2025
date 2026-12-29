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
  String? _holder;
  Object? _error;
  late bool _loading = widget.spec.detailPath != null;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    if (_loading) _load();
    _loadHolder();
  }

  Future<void> _loadHolder() async {
    try {
      final id = widget.record['id'];
      final found = await widget.scope.gateway.holders(widget.spec.path, [?id]);
      if (mounted) setState(() => _holder = found['$id']);
    } catch (error) {
      debugPrint('Pending holder not loaded: $error');
    }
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
      _loadHolder();
    }
  }

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec;
    final view = {..._props, ..._record};
    final actions = _loading || _error != null ? const <ActionSpec>[] : spec.actions.where((action) => action.visibleFor(widget.scope.access, view)).toList();
    final primary = actions.where((action) => action.primary && action.print == null).toList();
    final papers = actions.where((action) => action.print != null).toList();
    final secondary = actions.where((action) => !action.primary && action.print == null).toList();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
            appBar: AppBar(
              title: Text(spec.title),
              actions: [
                if (papers.length == 1) IconButton(tooltip: papers.first.label, onPressed: () => _run(papers.first), icon: const Icon(Icons.print_outlined)),
                if (papers.length > 1)
                  PopupMenuButton<ActionSpec>(
                    tooltip: 'Print',
                    icon: const Icon(Icons.print_outlined),
                    onSelected: _run,
                    itemBuilder: (_) => [for (final action in papers) PopupMenuItem(value: action, child: Text(action.label))],
                  ),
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
                        RecordHeader(spec: spec, record: view, holder: _holder),
                        if (_loading) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
                        if (!_loading)
                          for (final section in _sections(view)) ...[const SizedBox(height: 28), section],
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
        // Fields without a value are left out.
        final rows = [
          for (final value in section.values)
            if (readFirst(view, value.path) case final found? when '$found'.trim().isNotEmpty) (value.label, formatValue(found, value.format)),
        ];
        if (rows.isNotEmpty) yield DetailCard(title: section.title, rows: rows);
        continue;
      }
      final source = readFirst(view, section.listPath!);
      final rows = source is Map ? source['data'] ?? source.values.toList() : source;
      if (rows is! List || rows.isEmpty) continue;
      yield Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(section.title, style: Theme.of(context).textTheme.titleMedium),
            for (final row in rows.take(200)) ...[
              const Divider(height: 24),
              if (section.itemTitle != null) Text(formatValue(readFirst(row, section.itemTitle!)), style: Theme.of(context).textTheme.titleSmall),
              for (final value in section.itemValues) DetailRow(label: value.label, value: formatValue(readFirst(row, value.path), value.format)),
            ],
          ],
        );
    }
  }
}

class RecordHeader extends StatelessWidget {
  const RecordHeader({super.key, required this.spec, required this.record, this.holder});

  final ResourceSpec spec;
  final Record record;
  final String? holder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final status = spec.statusPath == null ? null : readFirst(record, spec.statusPath!);
    final subtitle = spec.subtitlePaths.map((path) => readFirst(record, path)).where((value) => value != null).map(formatValue).join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(formatValue(readFirst(record, spec.titlePath)), style: theme.headlineSmall),
        if (subtitle.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(subtitle, style: theme.bodyMedium)),
        if (spec.amountPath != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(money(readFirst(record, spec.amountPath!)), style: theme.displaySmall)),
        if (status != null) Padding(padding: const EdgeInsets.only(top: 8), child: StatusChip(label: statusLabel(status), tone: statusTone(status))),
        if (holder != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Waiting for $holder', style: theme.bodyMedium)),
      ],
    );
  }
}
