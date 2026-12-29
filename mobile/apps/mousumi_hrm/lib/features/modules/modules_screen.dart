import 'package:api_client/api_client.dart';
import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:hrm_modules/hrm_modules.dart';
import 'package:resource_kit/resource_kit.dart';

import '../../app/inbox_counter.dart';
import '../attendance/attendance_screen.dart';
import '../office_map/office_map_screen.dart';
import '../website/desktop_menu.dart';
import '../website/website_screen.dart';

/// Modules this user may open: the section is allowed and at least one screen inside it is.
List<ModuleSpec> visibleModules(Access access, BootstrapData data) {
  final open = {for (final section in data.sections) if (section.accessible) section.id};
  return [
    for (final module in allModules)
      if (open.contains(module.id) && (module.resources.any((r) => r.visibleFor(access)) || !DesktopMenu.instance.of(module.id).isEmpty)) module,
  ];
}

Future<void> openResource(BuildContext context, ResourceSpec spec) async {
  final scope = ResourceScope.of(context);
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => scope.wrap(ResourceListScreen(spec: spec))));
  InboxCounter.instance.refresh();
}

void openWebsite(BuildContext context, DesktopPage page, {bool fullMenu = false}) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => WebsiteScreen(title: page.title, path: page.path, fullMenu: fullMenu)));

class ModulesScreen extends StatefulWidget {
  const ModulesScreen({super.key});

  @override
  State<ModulesScreen> createState() => _ModulesScreenState();
}

class _ModulesScreenState extends State<ModulesScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: DesktopMenu.instance, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final access = ResourceScope.of(context).access;
    final modules = visibleModules(access, ServiceLocator.session.bootstrap!);
    final query = _query.trim().toLowerCase();
    final found = query.isEmpty
        ? const <Widget>[]
        : [
            for (final module in modules)
              for (final spec in module.resources)
                if (spec.visibleFor(access) && '${spec.title} ${spec.keywords} ${spec.id} ${module.title}'.toLowerCase().contains(query)) _ResourceTile(module: module, spec: spec, showModule: true),
            for (final module in modules)
              for (final page in [...DesktopMenu.instance.of(module.id).reports, ...DesktopMenu.instance.of(module.id).tools])
                if ('${page.title} ${module.title} report'.toLowerCase().contains(query)) _PageTile(module: module, page: page, showModule: true),
          ];
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
          sliver: SliverList.list(children: [
            Text('Modules', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 12),
            TextField(decoration: InputDecoration(hintText: isDesktopApp ? 'Search screens and reports, e.g. Salary Sheet' : 'Search, e.g. Leave, Transfer', prefixIcon: const Icon(Icons.search)), onChanged: (value) => setState(() => _query = value)),
          ]),
        ),
        if (query.isNotEmpty)
          found.isEmpty
              ? const SliverToBoxAdapter(child: AppEmptyState(title: 'Nothing found', message: 'Try a different search.'))
              : SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 16), sliver: SliverList.list(children: found))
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
  Widget build(BuildContext context) => ListenableBuilder(listenable: DesktopMenu.instance, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final access = ResourceScope.of(context).access;
    final employee = ServiceLocator.session.bootstrap?.employee != null;
    final pages = DesktopMenu.instance.of(module.id);
    Widget heading(String title) => Padding(padding: const EdgeInsets.only(top: 20), child: Text(title, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: MousumiColors.textSecondary)));

    final screens = <Widget>[
      if (module.id == 'attendance-movement' && employee)
        _LinkTile(icon: Icons.fingerprint, color: module.color, title: 'My Attendance', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AttendanceScreen()))),
      for (final group in module.groups)
        if (group.resources.any((spec) => spec.visibleFor(access))) ...[
          heading(group.title),
          for (final spec in group.resources)
            if (spec.visibleFor(access)) _ResourceTile(module: module, spec: spec),
        ],
    ];
    final website = <Widget>[
      if (pages.reports.isNotEmpty) ...[heading('Reports'), for (final page in pages.reports) _PageTile(module: module, page: page)],
      if (pages.tools.isNotEmpty) ...[heading('More Tools'), for (final page in pages.tools) _PageTile(module: module, page: page, icon: Icons.build_outlined)],
      if (isDesktopApp) ...[
        heading('Website View'),
        _LinkTile(
          icon: Icons.open_in_full,
          color: module.color,
          title: 'All ${module.title} Options',
          subtitle: 'The whole module with its menu, as on the website',
          onTap: () => openWebsite(context, DesktopPage(title: module.title, path: '/sections/${module.id}'), fullMenu: true),
        ),
      ],
    ];

    return Scaffold(
      appBar: AppBar(title: Text(module.title)),
      body: LayoutBuilder(
        builder: (context, box) {
          const padding = EdgeInsets.fromLTRB(16, 0, 16, 28);
          // Long report lists sit beside the screens when there is room.
          if (box.maxWidth < 760 || website.isEmpty) return ListView(padding: padding, children: [...screens, ...website]);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: ListView(primary: false, padding: padding, children: screens)),
              const VerticalDivider(width: 1),
              Expanded(child: ListView(primary: false, padding: padding, children: website)),
            ],
          );
        },
      ),
    );
  }
}

class _PageTile extends StatelessWidget {
  const _PageTile({required this.module, required this.page, this.icon = Icons.description_outlined, this.showModule = false});

  final ModuleSpec module;
  final DesktopPage page;
  final IconData icon;
  final bool showModule;

  @override
  Widget build(BuildContext context) => _LinkTile(icon: icon, color: module.color, title: page.title, subtitle: showModule ? module.title : null, onTap: () => openWebsite(context, page));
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
