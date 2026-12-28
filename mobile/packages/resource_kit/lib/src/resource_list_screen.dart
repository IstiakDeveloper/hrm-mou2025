import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import 'action_runner.dart';
import 'form_screen.dart';
import 'format.dart';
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
      });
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

  void _loadMore() {
    if (!_loading && !_loadingMore && _page < _lastPage) _load(page: _page + 1);
  }

  Future<void> _run(ActionSpec action) async {
    if (await runAction(context, action, _props) && mounted) _load();
  }

  Future<void> _open(Record row) async {
    final scope = ResourceScope.of(context);
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => scope.wrap(RecordScreen(spec: spec, record: row, scope: scope))));
    if ((changed ?? false) && mounted) _load();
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
          if (spec.filters.isNotEmpty)
            IconButton(
              tooltip: 'ফিল্টার',
              onPressed: _openFilters,
              icon: Badge(isLabelVisible: active > 0, label: Text(bn(active)), child: const Icon(Icons.tune)),
            ),
          if (pageActions.isNotEmpty)
            PopupMenuButton<ActionSpec>(
              tooltip: 'আরও কাজ',
              onSelected: _run,
              itemBuilder: (_) => [
                for (final action in pageActions) PopupMenuItem(value: action, child: ListTile(contentPadding: EdgeInsets.zero, leading: Icon(action.icon), title: Text(action.label))),
              ],
            ),
        ],
      ),
      floatingActionButton: create != null && create.visibleFor(access, _props)
          ? FloatingActionButton.extended(onPressed: () => _run(create), icon: const Icon(Icons.add), label: Text(create.label))
          : null,
      body: Column(
        children: [
          if (spec.searchParam != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(hintText: 'খুঁজুন', prefixIcon: Icon(Icons.search)),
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
                AppEmptyState(icon: spec.icon, title: 'কোনো তথ্য নেই', message: _search.text.isEmpty ? 'নতুন তথ্য যোগ হলে এখানে দেখা যাবে।' : 'অন্য শব্দ দিয়ে খুঁজে দেখুন।'),
              ],
            )
          : ListView.separated(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              itemCount: _rows.length + 2,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                if (index == 0) return _Header(spec: spec, props: _props, total: _total ?? _rows.length);
                if (index == _rows.length + 1) return SizedBox(height: 40, child: _loadingMore ? const Center(child: CircularProgressIndicator()) : null);
                return RecordCard(spec: spec, record: _rows[index - 1], onTap: () => _open(_rows[index - 1]));
              },
            ),
    );
  }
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
                spacing: 8,
                runSpacing: 8,
                children: [for (final item in spec.summary) MetricTile(label: item.label, value: formatValue(readFirst(props, item.path), item.format))],
              ),
            ),
          Text('মোট ${bn(total)}টি', style: Theme.of(context).textTheme.bodySmall),
        ],
      );
}

class RecordCard extends StatelessWidget {
  const RecordCard({super.key, required this.spec, required this.record, this.onTap});

  final ResourceSpec spec;
  final Record record;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final subtitle = spec.subtitlePaths.map((path) => readFirst(record, path)).where((value) => value != null).map(formatValue).join(' · ');
    final status = spec.statusPath == null ? null : readFirst(record, spec.statusPath!);
    return SoftCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(formatValue(readFirst(record, spec.titlePath)), style: theme.titleMedium)),
              if (status != null) ...[const SizedBox(width: 8), StatusChip(label: statusLabel(status), tone: statusTone(status))],
            ],
          ),
          if (subtitle.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(subtitle, style: theme.bodyMedium)),
          if (spec.amountPath != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(money(readFirst(record, spec.amountPath!)), style: theme.titleMedium?.copyWith(color: MousumiColors.brandPrimary))),
          if (spec.facts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Wrap(
                spacing: 18,
                runSpacing: 6,
                children: [for (final fact in spec.facts) Text('${fact.label}: ${formatValue(readFirst(record, fact.path), fact.format)}', style: theme.bodySmall)],
              ),
            ),
        ],
      ),
    );
  }
}
