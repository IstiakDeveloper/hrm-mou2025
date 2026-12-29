import 'package:api_client/api_client.dart';
import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:hrm_modules/hrm_modules.dart';
import 'package:resource_kit/resource_kit.dart';

import '../../app/inbox_counter.dart';
import '../attendance/attendance_screen.dart';
import '../office_map/office_map_screen.dart';

/// Modules this user may open: the section is allowed and at least one screen inside it is.
List<ModuleSpec> visibleModules(Access access, BootstrapData data) {
  final open = {for (final section in data.sections) if (section.accessible) section.id};
  return [for (final module in allModules) if (open.contains(module.id) && module.resources.any((r) => r.visibleFor(access))) module];
}

Future<void> openResource(BuildContext context, ResourceSpec spec) async {
  final scope = ResourceScope.of(context);
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => scope.wrap(ResourceListScreen(spec: spec))));
  InboxCounter.instance.refresh();
}

class ModulesScreen extends StatefulWidget {
  const ModulesScreen({super.key});

  @override
  State<ModulesScreen> createState() => _ModulesScreenState();
}

class _ModulesScreenState extends State<ModulesScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final access = ResourceScope.of(context).access;
    final modules = visibleModules(access, ServiceLocator.session.bootstrap!);
    final query = _query.trim().toLowerCase();
    final found = query.isEmpty
        ? const <(ModuleSpec, ResourceSpec)>[]
        : [
            for (final module in modules)
              for (final spec in module.resources)
                if (spec.visibleFor(access) && '${spec.title} ${spec.keywords} ${spec.id} ${module.title}'.toLowerCase().contains(query)) (module, spec),
          ];
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
          sliver: SliverList.list(children: [
            Text('Modules', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 12),
            TextField(decoration: const InputDecoration(hintText: 'Search, e.g. Leave, Transfer', prefixIcon: Icon(Icons.search)), onChanged: (value) => setState(() => _query = value)),
          ]),
        ),
        if (query.isNotEmpty)
          found.isEmpty
              ? const SliverToBoxAdapter(child: AppEmptyState(title: 'Nothing found', message: 'Try a different search.'))
              : SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList.separated(
                    itemCount: found.length,
                    separatorBuilder: (_, _) => const SizedBox.shrink(),
                    itemBuilder: (_, index) => _ResourceTile(module: found[index].$1, spec: found[index].$2, showModule: true),
                  ),
                )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            sliver: SliverToBoxAdapter(
              child: ModuleGrid(
                modules: modules,
                extra: [AppIcon(icon: Icons.map_outlined, color: const Color(0xFF155E75), title: 'Office Map', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OfficeMapScreen())))],
              ),
            ),
          ),
      ],
    );
  }
}

/// Module icons laid out like a phone's home screen.
class ModuleGrid extends StatelessWidget {
  const ModuleGrid({super.key, required this.modules, this.extra = const []});

  final List<ModuleSpec> modules;
  final List<Widget> extra;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          // Large text needs wider cells so names stay readable.
          final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
          final columns = (box.maxWidth / (84 * scale)).floor().clamp(2, 8);
          final width = box.maxWidth / columns;
          return Wrap(
            runSpacing: 20,
            children: [
              for (final child in [for (final module in modules) ModuleTile(module: module), ...extra]) SizedBox(width: width, child: child),
            ],
          );
        },
      );
}

class ModuleTile extends StatelessWidget {
  const ModuleTile({super.key, required this.module});

  final ModuleSpec module;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: InboxCounter.instance,
        builder: (context, _) => AppIcon(
          icon: module.icon,
          color: module.color,
          title: module.title,
          pending: InboxCounter.instance.pendingIn(module),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResourceScope.of(context).wrap(ModuleScreen(module: module)))),
        ),
      );
}

class AppIcon extends StatelessWidget {
  const AppIcon({super.key, required this.icon, required this.color, required this.title, required this.onTap, this.pending = 0});

  final IconData icon;
  final Color color;
  final String title;
  final int pending;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(color: color.withValues(alpha: .09), borderRadius: BorderRadius.circular(16)),
                    child: Icon(icon, color: color, size: 25),
                  ),
                  if (pending > 0) Positioned(top: -7, right: -9, child: PendingBadge(count: pending)),
                ],
              ),
              const SizedBox(height: 8),
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: MousumiColors.textPrimary, height: 1.25)),
            ],
          ),
        ),
      );
}

class ModuleScreen extends StatelessWidget {
  const ModuleScreen({super.key, required this.module});

  final ModuleSpec module;

  @override
  Widget build(BuildContext context) {
    final access = ResourceScope.of(context).access;
    final employee = ServiceLocator.session.bootstrap?.employee != null;
    return Scaffold(
      appBar: AppBar(title: Text(module.title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          if (module.id == 'attendance-movement' && employee) ...[
            _LinkTile(icon: Icons.fingerprint, color: module.color, title: 'My Attendance', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AttendanceScreen()))),
            const SizedBox(height: 14),
          ],
          for (final group in module.groups)
            if (group.resources.any((spec) => spec.visibleFor(access))) ...[
              Padding(padding: const EdgeInsets.only(top: 20), child: Text(group.title, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: MousumiColors.textSecondary))),
              for (final spec in group.resources)
                if (spec.visibleFor(access)) _ResourceTile(module: module, spec: spec),
            ],
        ],
      ),
    );
  }
}

class _ResourceTile extends StatelessWidget {
  const _ResourceTile({required this.module, required this.spec, this.showModule = false});

  final ModuleSpec module;
  final ResourceSpec spec;
  final bool showModule;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: InboxCounter.instance,
        builder: (context, _) => _LinkTile(
          icon: spec.icon,
          color: module.color,
          title: spec.title,
          subtitle: showModule ? module.title : null,
          pending: InboxCounter.instance.pendingFor(spec),
          onTap: () => openResource(context, spec),
        ),
      );
}

class PendingBadge extends StatelessWidget {
  const PendingBadge({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$count pending',
        excludeSemantics: true,
        child: Badge(backgroundColor: MousumiColors.error, textColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 8), largeSize: 22, label: Text(count > 99 ? '99+' : '$count')),
      );
}

class _LinkTile extends StatelessWidget {
  const _LinkTile({required this.icon, required this.color, required this.title, required this.onTap, this.subtitle, this.pending = 0});

  final int pending;

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PlainRow(
        leading: Icon(icon, color: MousumiColors.textSecondary, size: 22),
        title: title,
        subtitle: subtitle,
        trailing: pending > 0 ? PendingBadge(count: pending) : const Icon(Icons.chevron_right, size: 20, color: Color(0xFFB4BABF)),
        onTap: onTap,
      );
}
