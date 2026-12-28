import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';
import 'package:url_launcher/url_launcher.dart';

/// Office directory. Directions open in the phone's map app, so no map key is needed.
class OfficeMapScreen extends StatefulWidget {
  const OfficeMapScreen({super.key});

  @override
  State<OfficeMapScreen> createState() => _OfficeMapScreenState();
}

class _OfficeMapScreenState extends State<OfficeMapScreen> {
  late Future<Record> _data = ServiceLocator.api.officeMap();
  String _query = '';

  Future<void> _launch(Uri uri) async {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) showMessage(context, 'No app on this phone can open this.', error: true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Office Map')),
        body: FutureBuilder(
          future: _data,
          builder: (context, snapshot) {
            if (snapshot.hasError) return AppErrorPanel(message: errorText(snapshot.error!), onRetry: () => setState(() => _data = ServiceLocator.api.officeMap()));
            if (!snapshot.hasData) return const SkeletonList();
            final query = latinDigits(_query.toLowerCase());
            final offices = [
              for (final row in readPath(snapshot.data, 'locations') as List? ?? const [])
                if ('${row['name']} ${row['code']} ${row['zone_name']} ${row['region_name']} ${row['address']}'.toLowerCase().contains(query)) Record.from(row as Map),
            ];
            return Column(children: [
              Padding(padding: const EdgeInsets.all(16), child: TextField(decoration: const InputDecoration(hintText: 'Branch name or code', prefixIcon: Icon(Icons.search)), onChanged: (value) => setState(() => _query = value))),
              Expanded(
                child: offices.isEmpty
                    ? const AppEmptyState(title: 'No Office Found', icon: Icons.location_off_outlined)
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                        itemCount: offices.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) => _office(offices[index]),
                      ),
              ),
            ]);
          },
        ),
      );

  Widget _office(Record office) {
    final area = [office['region_name'], office['zone_name'], office['address']].where((v) => v != null && '$v'.isNotEmpty).join(' · ');
    return SoftCard(
      child: Row(children: [
        Icon(office['is_head_office'] == true ? Icons.apartment : Icons.store_outlined, color: MousumiColors.brandPrimary),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${office['name']} · ${office['code'] ?? ''}', style: Theme.of(context).textTheme.titleSmall), if (area.isNotEmpty) Text(area, style: Theme.of(context).textTheme.bodySmall)])),
        if (office['phone'] != null) IconButton(tooltip: 'Call', onPressed: () => _launch(Uri(scheme: 'tel', path: '${office['phone']}')), icon: const Icon(Icons.call_outlined)),
        IconButton(tooltip: 'Directions', onPressed: () => _launch(Uri.https('www.google.com', '/maps/dir/', {'api': '1', 'destination': '${office['latitude']},${office['longitude']}'})), icon: const Icon(Icons.directions_outlined)),
      ]),
    );
  }
}
