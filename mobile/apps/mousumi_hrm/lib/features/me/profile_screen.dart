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
    label: 'স্বাক্ষর যোগ করুন',
    path: 'profile/signature',
    permission: 'profile.edit',
    fields: [FieldSpec('signature', 'স্বাক্ষরের ছবি', kind: FieldKind.file, required: true, help: 'সাদা কাগজে সই করে পরিষ্কার ছবি দিন। অনুমোদনের কাগজে এটি ব্যবহার হবে।')],
  );

  late Future<Record> _employee = ServiceLocator.api.employeeMe();

  void _reload() => setState(() => _employee = ServiceLocator.api.employeeMe());

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('আমার প্রোফাইল')),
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
                  ('কর্মী ID', formatValue(row['employee_code'])),
                  ('পদবি', formatValue(row['designation_name'])),
                  ('শাখা', formatValue(row['branch_name'])),
                  ('বিভাগ', formatValue(row['department_name'])),
                  ('মোবাইল', formatValue(row['mobile'])),
                  ('ইমেইল', formatValue(row['email'])),
                  ('অবস্থা', statusLabel(row['status'])),
                ]),
                const SizedBox(height: 14),
                if (_signature.visibleFor(ResourceScope.of(context).access, const {}))
                  OutlinedButton.icon(
                    onPressed: () async {
                      if (await runAction(context, _signature, const {}) && mounted) await ServiceLocator.session.refresh();
                    },
                    icon: const Icon(Icons.draw_outlined),
                    label: const Text('স্বাক্ষর যোগ বা বদল করুন'),
                  ),
              ],
            );
          },
        ),
      );
}
