import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

class InboxScreen extends StatelessWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(title: const Text('Notices & Notifications'), bottom: const TabBar(tabs: [Tab(text: 'Notice'), Tab(text: 'Message')])),
          body: TabBarView(children: [
            _Messages(load: ServiceLocator.api.notices, readAll: () => ServiceLocator.api.raw.post<void>('inbox/notices/read-all'), notice: true),
            _Messages(load: ServiceLocator.api.notifications, readAll: ServiceLocator.api.markAllNotificationsRead),
          ]),
        ),
      );
}

class _Messages extends StatefulWidget {
  const _Messages({required this.load, required this.readAll, this.notice = false});

  final Future<List<Record>> Function() load;
  final Future<void> Function() readAll;
  final bool notice;

  @override
  State<_Messages> createState() => _MessagesState();
}

class _MessagesState extends State<_Messages> with AutomaticKeepAliveClientMixin {
  late Future<List<Record>> _rows = widget.load();

  @override
  bool get wantKeepAlive => true;

  Future<void> _reload() async {
    final next = widget.load();
    setState(() => _rows = next);
    await next.then<void>((_) {}, onError: (_) {});
  }

  Future<void> _readAll() async {
    try {
      await widget.readAll();
      await _reload();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    }
  }

  void _open(Record row) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${row['title']}', style: Theme.of(context).textTheme.titleLarge),
              if (row['created_at'] != null) Text(date(row['created_at']), style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 12),
              SelectableText('${row['message'] ?? row['body'] ?? ''}', style: Theme.of(context).textTheme.bodyLarge),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FutureBuilder(
      future: _rows,
      builder: (context, snapshot) {
        if (snapshot.hasError) return AppErrorPanel(message: errorText(snapshot.error!), onRetry: _reload);
        if (!snapshot.hasData) return const SkeletonList();
        final rows = snapshot.data!;
        final unread = rows.any((row) => row['read'] != true);
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (rows.isEmpty) const AppEmptyState(title: 'Nothing here yet', icon: Icons.notifications_none),
              if (unread) Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _readAll, child: const Text('Mark All as Read'))),
              for (final row in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SoftCard(
                    onTap: () => _open(row),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(widget.notice ? Icons.campaign_outlined : Icons.notifications_none, color: row['read'] == true ? MousumiColors.textSecondary : MousumiColors.brandPrimary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${row['title']}', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: row['read'] == true ? FontWeight.w500 : FontWeight.w700)),
                          Text('${row['message'] ?? row['body'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium),
                          if (row['created_at'] != null) Text(date(row['created_at']), style: Theme.of(context).textTheme.bodySmall),
                        ]),
                      ),
                      if (row['read'] != true) const StatusChip(label: 'New', tone: StatusTone.info),
                    ]),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
