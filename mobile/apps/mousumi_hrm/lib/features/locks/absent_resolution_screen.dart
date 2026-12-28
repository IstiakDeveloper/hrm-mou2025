import 'package:app_core/app_core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:resource_kit/resource_kit.dart';

/// After an absent fine is paid, the employee says whether they were present.
class AbsentResolutionScreen extends StatefulWidget {
  const AbsentResolutionScreen({super.key});

  @override
  State<AbsentResolutionScreen> createState() => _AbsentResolutionScreenState();
}

class _AbsentResolutionScreenState extends State<AbsentResolutionScreen> {
  static const _fields = [
    FieldSpec('check_in', 'আসার সময়', kind: FieldKind.time, required: true, visibleWhen: _present),
    FieldSpec('check_out', 'যাওয়ার সময়', kind: FieldKind.time, required: true, visibleWhen: _present),
    FieldSpec('notes', 'মন্তব্য', kind: FieldKind.multiline),
  ];

  static bool _present(Record values) => values['resolution_type'] == 'present';

  final _form = GlobalKey<FormState>();
  final Record _values = {'resolution_type': 'present'};
  bool _sending = false;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _sending = true);
    try {
      await ServiceLocator.api.gateway.send('POST', 'movement/absent-resolution', body: {
        'penalty_id': ServiceLocator.session.bootstrap!.absentResolutionPenaltyId,
        'resolution_type': _values['resolution_type'],
        for (final field in _fields)
          if (field.visibleWhen?.call(_values) ?? true) field.name: _values[field.name],
      });
      await ServiceLocator.session.refresh();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('অনুপস্থিতির ব্যাখ্যা'), actions: [TextButton(onPressed: ServiceLocator.session.logout, child: const Text('লগ আউট'))]),
        body: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const NoticeBanner(message: 'জরিমানা পরিশোধ হয়েছে। ওই দিন আপনি অফিসে ছিলেন কি না জানালে অ্যাপ খুলে যাবে।'),
              SegmentedButton<String>(
                segments: const [ButtonSegment(value: 'present', label: Text('উপস্থিত ছিলাম')), ButtonSegment(value: 'absent_confirmed', label: Text('অনুপস্থিত ছিলাম'))],
                selected: {'${_values['resolution_type']}'},
                onSelectionChanged: (value) => setState(() => _values['resolution_type'] = value.first),
              ),
              const SizedBox(height: 16),
              for (final field in _fields)
                if (field.visibleWhen?.call(_values) ?? true)
                  Padding(padding: const EdgeInsets.only(bottom: 14), child: FieldInput(field: field, values: _values, props: const {}, onChanged: (value) => setState(() => _values[field.name] = value))),
              PrimaryButton(label: 'জমা দিন', loading: _sending, onPressed: _submit),
            ],
          ),
        ),
      );
}
