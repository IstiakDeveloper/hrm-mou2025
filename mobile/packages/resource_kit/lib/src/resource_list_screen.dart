import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import 'action_runner.dart';
import 'form_screen.dart';
import 'format.dart';
import 'record_actions.dart';
import 'record_screen.dart';
import 'scope.dart';
import 'spec.dart';

class ResourceListScreen extends StatefulWidget {
  const ResourceListScreen({super.key, required this.spec, this.initialQuery = const {}});

  final ResourceSpec spec;
  final Record initialQuery;

  @override
  State<ResourceListScreen> createState() => _ResourceListScreenState();
}

class _ResourceListScreenState extends State<ResourceListScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;
  List<Record> _rows = const [];
  Record _props = const {};
  Map<String, String> _holders = {};
  late Record _filters = {...widget.initialQuery};
  Object? _error;
  bool _loading = true;
  bool _loadingMore = false;
  int _page = 1;
  int _lastPage = 1;
  int? _total;
  int _request = 0;
  bool _started = false;

  ResourceSpec get spec => widget.spec;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.extentAfter < 400) _loadMore();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _load();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({int page = 1}) async {
    final ticket = ++_request;
    setState(() {
      _error = null;
      page == 1 ? _loading = true : _loadingMore = true;
    });
    try {
      final result = await ResourceScope.of(context).gateway.page(spec.path, query: {
        ...spec.query,
        ..._filters,
        if (spec.searchParam != null) spec.searchParam!: _search.text.trim(),
        if (page > 1) 'page': page,
      });
      if (!mounted || ticket != _request) return;
      final list = readRows(result.props, spec.listProp);
      setState(() {
        _props = result.props;
        _rows = page == 1 ? list.rows : [..._rows, ...list.rows];
        _page = page;
        _lastPage = int.tryParse('${list.meta['last_page']}') ?? 1;
        _total = int.tryParse('${list.meta['total']}');
        if (page == 1) _holders = {};
      });
      _loadHolders(list.rows);
    } catch (error) {
      if (!mounted || ticket != _request) return;
      page == 1 ? setState(() => _error = error) : showMessage(context, errorText(error), error: true);
    } finally {
      if (mounted && ticket == _request) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  /// Extra detail only: the list stays usable when this call fails.
  Future<void> _loadHolders(List<Record> rows) async {
    final ids = [for (final row in rows) if (row['id'] != null && isWaiting(spec.statusPath == null ? null : readFirst(row, spec.statusPath!))) row['id']];
    try {
      final found = await ResourceScope.of(context).gateway.holders(spec.path, ids);
      if (mounted && found.isNotEmpty) setState(() => _holders = {..._holders, ...found});
    } catch (error) {
      debugPrint('Pending holders not loaded: $error');
    }
  }

  void _loadMore() {
    if (!_loading && !_loadingMore && _page < _lastPage) _load(page: _page + 1);
  }

  Future<void> _run(ActionSpec action) async {
    final filters = {...spec.query, ..._filters, if (spec.searchParam != null) spec.searchParam!: _search.text.trim()};
    if (await runAction(context, action, _props, query: filters) && mounted) _load();
  }

  Future<void> _open(Record row) async {
    final scope = ResourceScope.of(context);
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => scope.wrap(RecordScreen(spec: spec, record: row, scope: scope))));
    if ((changed ?? false) && mounted) _load();
  }

  FieldSpec? get _statusFilter => spec.filters.where((field) => field.name == 'status' && field.kind == FieldKind.select && field.options.isNotEmpty).firstOrNull;

  void _setStatus(Object? value) {
    _filters = {..._filters, 'status': value};
    _load();
  }

  Future<void> _openFilters() async {
    final values = await showModalBottomSheet<Record>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => FilterSheet(fields: spec.filters, props: _props, values: _filters),
    );
    if (values == null || !mounted) return;
    _filters = values;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final access = ResourceScope.of(context).access;
    final create = spec.create;
    final pageActions = spec.pageActions.where((action) => action.visibleFor(access, _props)).toList();
    final active = _filters.values.where((value) => value != null && '$value'.isNotEmpty).length;

    return Scaffold(
      appBar: AppBar(
        title: Text(spec.title),
        actions: [
          if (isDesktopApp) IconButton(tooltip: 'Refresh', onPressed: _load, icon: const Icon(Icons.refresh)),
          if (spec.filters.isNotEmpty)
            IconButton(
              tooltip: 'Filter',
              onPressed: _openFilters,
              icon: Badge(isLabelVisible: active > 0, label: Text('$active'), child: const Icon(Icons.tune)),
            ),
          if (pageActions.isNotEmpty)
            PopupMenuButton<ActionSpec>(
              tooltip: 'More Actions',
              onSelected: _run,
              itemBuilder: (_) => [
                for (final action in pageActions) PopupMenuItem(value: action, child: ListTile(contentPadding: EdgeInsets.zero, leading: Icon(action.icon), title: Text(action.label))),
              ],
            ),
        ],
      ),
      floatingActionButton: create != null && create.visibleFor(access, _props)
          ? create.id == 'create'
              ? FloatingActionButton(tooltip: create.label, onPressed: () => _run(create), child: const Icon(Icons.add))
              : FloatingActionButton.extended(onPressed: () => _run(create), shape: const StadiumBorder(), icon: const Icon(Icons.add), label: Text(create.label))
          : null,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (spec.searchParam != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(hintText: 'Search', prefixIcon: Icon(Icons.search)),
                onChanged: (_) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 450), _load);
                },
                onSubmitted: (_) {
                  _debounce?.cancel();
                  _load();
                },
              ),
            ),
          if (_statusFilter case final field?) _StatusBar(field: field, value: _filters[field.name], onChanged: _setStatus),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading && _rows.isEmpty) return const SkeletonList();
    if (_error != null) return AppErrorPanel(message: errorText(_error!), onRetry: _load);
    return RefreshIndicator(
      onRefresh: _load,
      child: _rows.isEmpty
          ? ListView(
              children: [
                const SizedBox(height: 48),
                AppEmptyState(icon: spec.icon, title: 'No Data Found', message: _search.text.isEmpty ? 'New records will appear here.' : 'Try a different search.'),
              ],
            )
          : ListView.separated(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              itemCount: _rows.length + 2,
              separatorBuilder: (_, index) => index == 0 ? const SizedBox.shrink() : const Divider(),
              itemBuilder: (context, index) {
                if (index == 0) return _Header(spec: spec, props: _props, total: _total ?? _rows.length);
                if (index == _rows.length + 1) return SizedBox(height: 40, child: _loadingMore ? const Center(child: CircularProgressIndicator()) : null);
                return RecordCard(spec: spec, record: _rows[index - 1], holder: _holders['${_rows[index - 1]['id']}'], onTap: () => _open(_rows[index - 1]), onChanged: _load);
              },
            ),
    );
  }
}

/// One tap to narrow a list by status.
class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.field, required this.value, required this.onChanged});

  final FieldSpec field;
  final Object? value;
  final ValueChanged<Object?> onChanged;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Row(
          children: [
            for (final option in [const Option('', 'All'), ...field.options.where((option) => '${option.value}'.isNotEmpty && option.value != 'all')])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(option.label),
                  selected: '${value ?? ''}' == '${option.value}',
                  onSelected: (_) => onChanged('${option.value}'.isEmpty ? null : option.value),
                ),
              ),
          ],
        ),
      );
}

class _Header extends StatelessWidget {
  const _Header({required this.spec, required this.props, required this.total});

  final ResourceSpec spec;
  final Record props;
  final int total;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (spec.summary.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Wrap(
                spacing: 28,
                runSpacing: 12,
                children: [for (final item in spec.summary) MetricTile(label: item.label, value: formatValue(readFirst(props, item.path), item.format))],
              ),
            ),
          Text('Total $total', style: Theme.of(context).textTheme.bodySmall),
        ],
      );
}

class RecordCard extends StatelessWidget {
  const RecordCard({super.key, required this.spec, required this.record, this.onTap, this.holder, this.onChanged});

  /// Shows the action buttons and reloads the list after one changes something.
  final VoidCallback? onChanged;

  /// Who the record is waiting for.
  final String? holder;

  final ResourceSpec spec;
  final Record record;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final subtitle = spec.subtitlePaths.map((path) => readFirst(record, path)).where((value) => value != null).map(formatValue).join(' · ');
    final status = spec.statusPath == null ? null : readFirst(record, spec.statusPath!);
    // Empty values add noise to a list; the detail screen shows them.
    final facts = [
      for (final fact in spec.facts)
        if (readFirst(record, fact.path) case final value?) '${fact.label} ${formatValue(value, fact.format)}',
    ].take(4).join('  ·  ');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            spec.avatar(record),
            const SizedBox(width: 12),
            Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(child: Text(formatValue(readFirst(record, spec.titlePath)), style: theme.bodyLarge?.copyWith(fontWeight: FontWeight.w500))),
                if (spec.amountPath != null) ...[const SizedBox(width: 12), Text(money(readFirst(record, spec.amountPath!)), style: theme.titleSmall)],
              ],
            ),
            if (subtitle.isNotEmpty) Text(subtitle, style: theme.bodyMedium),
            if (facts.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(shortDates(facts), maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.bodySmall)),
            if (status != null) Padding(padding: const EdgeInsets.only(top: 6), child: StatusChip(label: statusLabel(status), tone: statusTone(status))),
            if (holder != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Waiting for $holder', style: theme.bodySmall)),
            if (onChanged != null) RowActions(spec: spec, record: record, onChanged: onChanged!, onDetails: onTap ?? () {}),
          ],
        )),
          ],
        ),
      ),
    );
  }
}
