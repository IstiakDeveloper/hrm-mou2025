import 'package:api_client/api_client.dart';
import 'package:design_system/design_system.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import 'action_runner.dart';
import 'format.dart';
import 'print_screen.dart';
import 'scope.dart';
import 'spec.dart';

/// Turns field specs into inputs, submits them and shows web validation errors beside each field.
class FormScreen extends StatefulWidget {
  const FormScreen({super.key, required this.scope, required this.action, this.record = const {}});

  final ResourceScope scope;
  final ActionSpec action;
  final Record record;

  @override
  State<FormScreen> createState() => _FormScreenState();
}

class _FormScreenState extends State<FormScreen> {
  final _form = GlobalKey<FormState>();
  Record _props = const {};
  Record _values = {};
  Map<String, String> _errors = const {};
  Object? _loadError;
  bool _loading = true;
  bool _saving = false;
  bool _dirty = false;

  /// Reused when the user retries the same input, so a lost response cannot create a second record.
  String? _attemptKey;
  String? _attemptBody;

  ActionSpec get action => widget.action;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final source = action.formPath;
      if (source != null) _props = (await widget.scope.gateway.page(fillPath(source, widget.record))).props;
      final base = {...widget.record, ..._props};
      _values = {for (final field in action.fields) field.name: initialValue(field, base)};
    } catch (error) {
      _loadError = error;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() => _errors = const {});
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    final body = {
      ...action.fixed,
      for (final field in action.fields)
        if (field.visibleWhen?.call(_values) ?? true) field.name: submitValue(field, _values[field.name]),
    };
    final signature = '$body';
    if (signature != _attemptBody) {
      _attemptBody = signature;
      _attemptKey = const Uuid().v4();
    }

    setState(() => _saving = true);
    final path = fillPath(action.path, {...widget.record, ..._values});
    try {
      if (action.download) {
        final get = action.method == 'GET';
        final file = await widget.scope.gateway.download(path, method: action.method, query: get ? body : const {}, body: get ? null : body);
        if (mounted) await showDownloadedFile(context, file);
        return;
      }
      final result = await widget.scope.gateway.send(action.method, path, body: body, idempotencyKey: _attemptKey);
      widget.scope.onChanged?.call();
      if (!mounted) return;
      showMessage(context, result.warning ?? result.message ?? 'Saved successfully.', error: result.warning != null);
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      final failure = mapDioError(error);
      final fields = failure.details?['errors'];
      setState(() => _errors = {
            if (fields is Map)
              for (final entry in fields.entries) '${entry.key}': entry.value is List ? '${(entry.value as List).first}' : '${entry.value}',
          });
      showMessage(context, readableMessage(failure.message), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<bool> _mayLeave() async {
    if (!_dirty) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Leave this form?'),
        content: const Text('Your changes are not saved.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Stay')),
          TextButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Leave')),
        ],
      ),
    );
    return leave ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final known = {for (final field in action.fields) field.name};
    final loose = _errors.entries.where((entry) => !known.contains(entry.key.split('.').first)).map((entry) => entry.value).toList();
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop && await _mayLeave() && context.mounted) Navigator.of(context).pop(false);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(action.label)),
        bottomNavigationBar: _loading || _loadError != null
            ? null
            : ActionBarSurface(children: [PrimaryButton(key: const Key('submit-form'), label: action.download ? 'View' : 'Submit', loading: _saving, onPressed: _submit)]),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
                ? AppErrorPanel(message: errorText(_loadError!), onRetry: _load)
                : Form(
                    key: _form,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (action.confirm != null) NoticeBanner(message: action.confirm!, tone: action.destructive ? StatusTone.error : StatusTone.info),
                          for (final message in loose) NoticeBanner(message: message, tone: StatusTone.error),
                          for (final field in action.fields)
                            if (field.kind != FieldKind.hidden && (field.visibleWhen?.call(_values) ?? true))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 16),
                                child: FieldInput(
                                  key: ValueKey(field.name),
                                  field: field,
                                  values: _values,
                                  props: {...widget.record, ..._props},
                                  errors: _errors,
                                  onChanged: (value) => setState(() {
                                    _dirty = true;
                                    _values[field.name] = value;
                                    for (final other in action.fields) {
                                      if (other.dependsOn == field.name && other.optionParent != null) _values[other.name] = null;
                                    }
                                  }),
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
      ),
    );
  }
}

Object? initialValue(FieldSpec field, Record base) {
  final value = field.initialFrom != null ? readFirst(base, field.initialFrom!) : null;
  final chosen = switch (value ?? field.initial) {
    'current-month' => dhakaNow().month,
    'current-year' => dhakaNow().year,
    final other => other,
  };
  return switch (field.kind) {
    FieldKind.toggle => chosen == true || chosen == 1 || chosen == '1',
    FieldKind.multiSelect => [if (chosen is List) for (final item in chosen) item is Map ? item[field.optionValue] : item],
    FieldKind.rows => [
        if (chosen is List)
          for (final item in chosen)
            if (item is Map) {for (final column in field.columns) column.name: initialValue(column, Record.from(item))},
      ],
    FieldKind.date => chosen == null ? null : (chosen == 'today' ? isoDate(dhakaNow()) : (parseDate(chosen) == null ? null : isoDate(parseDate(chosen)!))),
    FieldKind.time => chosen == null || '$chosen'.length < 5 ? chosen : '$chosen'.substring(0, 5),
    FieldKind.file || FieldKind.files => null,
    _ => chosen,
  };
}

Object? submitValue(FieldSpec field, Object? value) => switch (field.kind) {
      FieldKind.number || FieldKind.money => value == null || '$value'.trim().isEmpty ? null : latinDigits('$value').replaceAll(',', '').trim(),
      FieldKind.toggle => value == true,
      FieldKind.rows => [
          for (final row in (value as List? ?? const [])) {for (final column in field.columns) column.name: submitValue(column, (row as Map)[column.name])},
        ],
      _ => value is String && value.trim().isEmpty ? null : value,
    };

class FieldInput extends StatelessWidget {
  const FieldInput({super.key, required this.field, required this.values, required this.props, required this.onChanged, this.errors = const {}, this.errorKey});

  final FieldSpec field;
  final Record values;
  final Record props;
  final Map<String, String> errors;
  final String? errorKey;
  final ValueChanged<Object?> onChanged;

  Object? get _value => values[field.name];
  String? get _serverError => errors[errorKey ?? field.name];
  String get _label => field.required ? '${field.label} *' : field.label;

  InputDecoration _decoration({Widget? suffix}) => InputDecoration(labelText: _label, helperText: field.help, helperMaxLines: 3, errorText: _serverError, errorMaxLines: 3, suffixIcon: suffix);

  String? _requiredCheck(Object? value) => field.required && (value == null || '$value'.trim().isEmpty || (value is List && value.isEmpty)) ? '${field.label} is required' : null;

  @override
  Widget build(BuildContext context) => switch (field.kind) {
        FieldKind.toggle => SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(field.label), subtitle: _serverError == null ? (field.help == null ? null : Text(field.help!)) : Text(_serverError!, style: const TextStyle(color: MousumiColors.error)), value: _value == true, onChanged: onChanged),
        FieldKind.select || FieldKind.multiSelect || FieldKind.employee || FieldKind.year => _picker(context),
        FieldKind.date || FieldKind.time || FieldKind.datetime || FieldKind.month => _calendar(context),
        FieldKind.file || FieldKind.files => _file(context),
        FieldKind.rows => _rows(context),
        _ => _text(),
      };

  Widget _text() {
    final numeric = field.kind == FieldKind.number || field.kind == FieldKind.money;
    return TextFormField(
      key: ValueKey('${errorKey ?? field.name}-input'),
      initialValue: _value == null ? '' : '$_value',
      obscureText: field.kind == FieldKind.password,
      minLines: field.kind == FieldKind.multiline ? 3 : 1,
      maxLines: field.kind == FieldKind.multiline ? 6 : 1,
      keyboardType: numeric ? const TextInputType.numberWithOptions(decimal: true, signed: true) : (field.kind == FieldKind.multiline ? TextInputType.multiline : null),
      inputFormatters: [if (numeric) FilteringTextInputFormatter.allow(RegExp(r'[0-9০-৯.,-]'))],
      decoration: _decoration().copyWith(prefixText: field.kind == FieldKind.money ? '৳ ' : null),
      onChanged: onChanged,
      validator: (value) {
        final missing = _requiredCheck(value);
        if (missing != null || !numeric || value == null || value.trim().isEmpty) return missing;
        final number = num.tryParse(latinDigits(value).replaceAll(',', ''));
        if (number == null) return 'Enter a valid number';
        if (field.min != null && number < field.min!) return 'Enter at least ${field.min}';
        if (field.max != null && number > field.max!) return 'Maximum allowed is ${field.max}';
        return null;
      },
    );
  }

  List<Option> get _options {
    final source = field.optionsFrom == null ? null : readPath(props, field.optionsFrom!);
    final parent = field.dependsOn == null ? null : values[field.dependsOn];
    final rows = source is Map && source['data'] is List ? source['data'] : source;
    return [
      ...field.options,
      if (field.kind == FieldKind.year)
        for (var year = dhakaNow().year; year > dhakaNow().year - 5; year--) Option(year, '$year'),
      if (rows is List)
        for (final row in rows)
          if (row is Map) ...[
            if (field.optionParent == null || '${readPath(row, field.optionParent!)}' == '$parent') Option(row[field.optionValue] ?? row['value'] ?? row['id'] ?? '', (field.optionLabel ?? optionText)(Record.from(row))),
          ] else
            Option('$row', '$row'),
      if (rows is Map)
        for (final entry in rows.entries) Option('${entry.key}', entry.value is Map ? optionText(Record.from(entry.value as Map)) : '${entry.value}'),
    ];
  }

  Widget _picker(BuildContext context) {
    final options = _options;
    final many = field.kind == FieldKind.multiSelect;
    final chosen = many ? {for (final item in (_value as List? ?? const [])) '$item'} : {if (_value != null) '$_value'};
    final labels = [for (final option in options) if (chosen.contains('${option.value}')) option.label];
    return FormField<Object?>(
      key: ValueKey('${errorKey ?? field.name}-$_value'),
      initialValue: _value,
      validator: _requiredCheck,
      builder: (state) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final result = await showModalBottomSheet<Object>(
            context: context,
            isScrollControlled: true,
            showDragHandle: true,
            builder: (_) => OptionSheet(title: field.label, options: options, selected: chosen, multiple: many, clearable: !field.required),
          );
          if (result != null) onChanged(result is _Cleared ? null : result);
        },
        child: InputDecorator(
          isEmpty: labels.isEmpty,
          decoration: _decoration(suffix: const Icon(Icons.expand_more)).copyWith(errorText: _serverError ?? state.errorText),
          child: labels.isEmpty ? null : Text(labels.length > 3 ? '${labels.length} selected' : labels.join(', '), style: Theme.of(context).textTheme.bodyLarge),
        ),
      ),
    );
  }

  Widget _calendar(BuildContext context) {
    final text = _value == null
        ? null
        : switch (field.kind) {
            FieldKind.time => time(_value),
            FieldKind.datetime => '${date(_value)}, ${time(_value)}',
            FieldKind.month => '${monthName(int.parse('$_value'.split('-')[1]))} ${'$_value'.split('-').first}',
            _ => date(_value),
          };
    return FormField<Object?>(
      key: ValueKey('${errorKey ?? field.name}-$_value'),
      initialValue: _value,
      validator: _requiredCheck,
      builder: (state) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _pickMoment(context),
        child: InputDecorator(
          isEmpty: text == null,
          decoration: _decoration(
            suffix: text != null && !field.required
                ? IconButton(tooltip: 'Delete', icon: const Icon(Icons.close), onPressed: () => onChanged(null))
                : Icon(field.kind == FieldKind.time ? Icons.schedule : Icons.calendar_today_outlined),
          ).copyWith(errorText: _serverError ?? state.errorText),
          child: text == null ? null : Text(text, style: Theme.of(context).textTheme.bodyLarge),
        ),
      ),
    );
  }

  Future<void> _pickMoment(BuildContext context) async {
    final current = parseDate(_value) ?? dhakaNow();
    if (field.kind == FieldKind.time) {
      final parts = '${_value ?? ''}'.split(':');
      final picked = await showTimePicker(context: context, initialTime: parts.length > 1 ? TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])) : TimeOfDay.now());
      if (picked != null) onChanged(_clock(picked));
      return;
    }
    final day = await showDatePicker(context: context, initialDate: current, firstDate: DateTime(1940), lastDate: DateTime(DateTime.now().year + 15));
    if (day == null || !context.mounted) return;
    if (field.kind == FieldKind.month) return onChanged(isoDate(day).substring(0, 7));
    if (field.kind == FieldKind.date) return onChanged(isoDate(day));
    final clock = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(current));
    if (clock != null) onChanged('${isoDate(day)} ${_clock(clock)}:00');
  }

  static String _clock(TimeOfDay t) => '${'${t.hour}'.padLeft(2, '0')}:${'${t.minute}'.padLeft(2, '0')}';

  Widget _file(BuildContext context) {
    final files = switch (_value) { UploadFile() => [_value as UploadFile], List() => (_value as List).cast<UploadFile>(), _ => const <UploadFile>[] };
    return FormField<Object?>(
      key: ValueKey('${errorKey ?? field.name}-${files.map((f) => f.name).join()}'),
      initialValue: _value,
      validator: _requiredCheck,
      builder: (state) => InputDecorator(
        decoration: _decoration().copyWith(errorText: _serverError ?? state.errorText),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final file in files) Text(file.name),
            Wrap(children: [
              TextButton.icon(onPressed: _pickFile, icon: const Icon(Icons.attach_file), label: Text(files.isEmpty ? 'Choose File' : 'Change')),
              if (files.isNotEmpty) TextButton(onPressed: () => onChanged(null), child: const Text('Remove')),
            ]),
          ],
        ),
      ),
    );
  }

  Future<void> _pickFile() async {
    final many = field.kind == FieldKind.files;
    final chosen = many ? await FilePicker.pickFiles() : [?await FilePicker.pickFile()];
    final picked = [for (final file in chosen) UploadFile(name: file.name, bytes: await file.readAsBytes())];
    if (picked.isNotEmpty) onChanged(many ? picked : picked.first);
  }

  Widget _rows(BuildContext context) {
    final rows = [for (final row in (_value as List? ?? const [])) Record.from(row as Map)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_label, style: Theme.of(context).textTheme.titleMedium),
        if (_serverError != null) Text(_serverError!, style: const TextStyle(color: MousumiColors.error)),
        for (final (index, row) in rows.indexed)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: SoftCard(
              child: Column(
                children: [
                  Row(children: [
                    Expanded(child: Text('Item ${index + 1}')),
                    IconButton(tooltip: 'Remove', onPressed: () => onChanged([...rows]..removeAt(index)), icon: const Icon(Icons.delete_outline, color: MousumiColors.error)),
                  ]),
                  for (final column in field.columns)
                    if (column.kind != FieldKind.hidden)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: FieldInput(
                          // Row count in the key rebuilds text inputs after a line is removed.
                          key: ValueKey('${field.name}.${rows.length}.$index.${column.name}'),
                          field: column,
                          values: row,
                          props: props,
                          errors: errors,
                          errorKey: '${field.name}.$index.${column.name}',
                          onChanged: (value) => onChanged([...rows]..[index] = {
                            ...row,
                            column.name: value,
                            for (final other in field.columns)
                              if (other.dependsOn == column.name && other.optionParent != null) other.name: null,
                          }),
                        ),
                      ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: () => onChanged([...rows, {for (final column in field.columns) column.name: initialValue(column, const {})}]), icon: const Icon(Icons.add), label: const Text('Add Another')),
      ],
    );
  }
}

class _Cleared {
  const _Cleared();
}

class OptionSheet extends StatefulWidget {
  const OptionSheet({super.key, required this.title, required this.options, required this.selected, this.multiple = false, this.clearable = false});

  final String title;
  final List<Option> options;
  final Set<String> selected;
  final bool multiple;
  final bool clearable;

  @override
  State<OptionSheet> createState() => _OptionSheetState();
}

class _OptionSheetState extends State<OptionSheet> {
  late final Set<String> _selected = {...widget.selected};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final query = latinDigits(_query.toLowerCase());
    final visible = widget.options.where((option) => latinDigits(option.label.toLowerCase()).contains(query)).toList();
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .72,
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  Expanded(child: Text(widget.title, style: Theme.of(context).textTheme.titleLarge)),
                  if (widget.clearable && !widget.multiple && widget.selected.isNotEmpty) TextButton(onPressed: () => Navigator.pop(context, const _Cleared()), child: const Text('Delete')),
                  if (widget.multiple)
                    FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size(72, 44)),
                      onPressed: () => Navigator.pop(context, <Object>[for (final option in widget.options) if (_selected.contains('${option.value}')) option.value]),
                      child: const Text('OK'),
                    ),
                ]),
              ),
              if (widget.options.length > 7)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: TextField(decoration: const InputDecoration(hintText: 'Search', prefixIcon: Icon(Icons.search)), onChanged: (value) => setState(() => _query = value)),
                ),
              Expanded(
                child: visible.isEmpty
                    ? const AppEmptyState(title: 'Nothing found')
                    : ListView.builder(
                        itemCount: visible.length,
                        itemBuilder: (context, index) {
                          final option = visible[index];
                          final picked = _selected.contains('${option.value}');
                          return ListTile(
                            title: Text(option.label),
                            trailing: picked ? const Icon(Icons.check_circle, color: MousumiColors.brandPrimary) : null,
                            selected: picked,
                            onTap: () {
                              if (!widget.multiple) return Navigator.pop(context, option.value);
                              setState(() => picked ? _selected.remove('${option.value}') : _selected.add('${option.value}'));
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FilterSheet extends StatefulWidget {
  const FilterSheet({super.key, required this.fields, required this.props, required this.values});

  final List<FieldSpec> fields;
  final Record props;
  final Record values;

  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  late final Record _values = {...widget.values};

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Filter', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 14),
              for (final field in widget.fields) Padding(padding: const EdgeInsets.only(bottom: 12), child: FieldInput(field: field, values: _values, props: widget.props, onChanged: (value) => setState(() => _values[field.name] = value))),
              FilledButton(onPressed: () => Navigator.pop(context, _values), child: const Text('View')),
              TextButton(onPressed: () => Navigator.pop(context, <String, dynamic>{}), child: const Text('Clear All')),
            ],
          ),
        ),
      );
}
