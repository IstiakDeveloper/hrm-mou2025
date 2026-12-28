import 'package:app_core/app_core.dart';
import 'package:auth_session/auth_session.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:hrm_modules/hrm_modules.dart';
import 'package:resource_kit/resource_kit.dart';

/// After an absent fine is paid, the employee explains each absent day.
class AbsentResolutionScreen extends StatefulWidget {
  const AbsentResolutionScreen({super.key});

  @override
  State<AbsentResolutionScreen> createState() => _AbsentResolutionScreenState();
}

class _AbsentResolutionScreenState extends State<AbsentResolutionScreen> {
  static const _fields = [
    FieldSpec('check_in', 'Time In', kind: FieldKind.time, required: true, visibleWhen: _present),
    FieldSpec('check_out', 'Time Out', kind: FieldKind.time, required: true, visibleWhen: _present),
    FieldSpec('notes', 'Remarks', kind: FieldKind.multiline),
  ];

  static bool _present(Record values) => values['resolution_type'] == 'present';

  final _form = GlobalKey<FormState>();
  Record _values = {'resolution_type': 'present'};
  List<Record>? _days;
  Object? _error;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final page = await ServiceLocator.api.gateway.page('movement/absent-resolution');
      if (mounted) setState(() => _days = readRows(page.props, 'penalties').rows);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  /// Unlocks when nothing is left, otherwise moves to the next day.
  Future<void> _next() async {
    await ServiceLocator.session.refresh();
    if (!mounted || ServiceLocator.session.status != SessionStatus.lockedAbsent) return;
    setState(() {
      _values = {'resolution_type': 'present'};
      _days = null;
    });
    await _load();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _sending = true);
    try {
      await ServiceLocator.api.gateway.send('POST', 'movement/absent-resolution', body: {
        'penalty_id': _days!.first['id'],
        'resolution_type': _values['resolution_type'],
        for (final field in _fields)
          if (field.visibleWhen?.call(_values) ?? true) field.name: _values[field.name],
      });
      await _next();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _apply(String resource) async {
    final create = allModules.expand((module) => module.resources).firstWhere((spec) => spec.id == resource).create!;
    if (await runAction(context, create, const {}) && mounted) await _next();
  }

  @override
  Widget build(BuildContext context) {
    final days = _days;
    return Scaffold(
      appBar: AppBar(title: const Text('Absence Explanation'), actions: [TextButton(onPressed: ServiceLocator.session.logout, child: const Text('Log Out'))]),
      body: _error != null
          ? AppErrorPanel(message: errorText(_error!), onRetry: _load)
          : days == null || days.isEmpty
              ? const SkeletonList(count: 2)
              : Form(
                  key: _form,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      SoftCard(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(date(days.first['absent_date']), style: Theme.of(context).textTheme.titleLarge),
                          const Text('No attendance on this day. Tell us the reason to unlock the app.'),
                          if (days.length > 1) Text('${days.length - 1} more days left', style: Theme.of(context).textTheme.bodySmall),
                        ]),
                      ),
                      const SizedBox(height: 16),
                      SegmentedButton<String>(
                        segments: const [ButtonSegment(value: 'present', label: Text('I was present')), ButtonSegment(value: 'absent_confirmed', label: Text('I was absent'))],
                        selected: {'${_values['resolution_type']}'},
                        onSelectionChanged: (value) => setState(() => _values['resolution_type'] = value.first),
                      ),
                      const SizedBox(height: 16),
                      for (final field in _fields)
                        if (field.visibleWhen?.call(_values) ?? true)
                          Padding(padding: const EdgeInsets.only(bottom: 14), child: FieldInput(field: field, values: _values, props: const {}, onChanged: (value) => setState(() => _values[field.name] = value))),
                      PrimaryButton(label: 'Submit', loading: _sending, onPressed: _submit),
                      const SizedBox(height: 20),
                      const Text('Were you on leave or movement that day?'),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(onPressed: () => _apply('leave-applications'), icon: const Icon(Icons.event_available_outlined), label: const Text('Apply for Leave')),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(onPressed: () => _apply('movements'), icon: const Icon(Icons.directions_walk), label: const Text('Add Movement')),
                    ],
                  ),
                ),
    );
  }
}
