import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _signature = ActionSpec(
    id: 'signature',
    label: 'Add Signature',
    path: 'profile/signature',
    permission: 'profile.edit',
    fields: [FieldSpec('signature', 'Signature Image', kind: FieldKind.file, required: true, help: 'Sign on white paper and upload a clear photo. It is used on approval papers.')],
  );

  late Future<Record> _employee = ServiceLocator.api.employeeMe();

  void _reload() => setState(() => _employee = ServiceLocator.api.employeeMe());

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My Profile')),
        body: FutureBuilder(
          future: _employee,
          builder: (context, snapshot) {
            if (snapshot.hasError) return AppErrorPanel(message: errorText(snapshot.error!), onRetry: _reload);
            if (!snapshot.hasData) return const SkeletonList(count: 3);
            final row = snapshot.data!;
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                DetailCard(title: '${row['name'] ?? ''}', rows: [
                  ('PIN', formatValue(row['pin'])),
                  ('Employee ID', formatValue(row['employee_code'])),
                  ('Designation', formatValue(row['designation_name'])),
                  ('Branch', formatValue(row['branch_name'])),
                  ('Department', formatValue(row['department_name'])),
                  ('Mobile', formatValue(row['mobile'])),
                  ('Email', formatValue(row['email'])),
                  ('Status', statusLabel(row['status'])),
                ]),
                const SizedBox(height: 14),
                if (_signature.visibleFor(ResourceScope.of(context).access, const {}))
                  OutlinedButton.icon(
                    onPressed: () async {
                      if (await runAction(context, _signature, const {}) && mounted) await ServiceLocator.session.refresh();
                    },
                    icon: const Icon(Icons.draw_outlined),
                    label: const Text('Add or Change Signature'),
                  ),
              ],
            );
          },
        ),
      );
}
