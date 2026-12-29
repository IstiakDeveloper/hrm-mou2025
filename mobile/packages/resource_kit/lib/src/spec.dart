import 'package:api_client/api_client.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import 'format.dart';

typedef Record = Map<String, dynamic>;
typedef RecordTest = bool Function(Record record);

/// What the signed-in user may do. Backed by /bootstrap; the server checks again on every call.
class Access {
  const Access({required this.permissions, this.isSuperAdmin = false, this.readOnly = false});

  final Set<String> permissions;
  final bool isSuperAdmin;
  final bool readOnly;

  bool can(String? permission) => permission == null || isSuperAdmin || permissions.contains(permission);

  bool canWrite(String? permission) => !readOnly && can(permission);
}

enum FieldKind { text, multiline, number, money, date, time, datetime, month, year, toggle, select, multiSelect, employee, file, files, password, hidden, rows }

class Option {
  const Option(this.value, this.label);

  final Object value;
  final String label;
}

/// One input. [name] is the exact key the web validation expects.
class FieldSpec {
  const FieldSpec(
    this.name,
    this.label, {
    this.kind = FieldKind.text,
    this.required = false,
    this.options = const [],
    this.optionsFrom,
    this.optionLabel,
    this.optionValue = 'id',
    this.dependsOn,
    this.optionParent,
    this.initial,
    this.initialFrom,
    this.help,
    this.visibleWhen,
    this.columns = const [],
    this.min,
    this.max,
  });

  final String name;
  final String label;
  final FieldKind kind;
  final bool required;
  final List<Option> options;

  /// Prop on the create/edit page holding the choices, e.g. `branches`.
  final String? optionsFrom;
  final String Function(Record option)? optionLabel;
  final String optionValue;

  /// Narrows [optionsFrom] to rows whose [optionParent] equals the value of the [dependsOn] field.
  final String? dependsOn;
  final String? optionParent;
  /// A fixed value, or `today`, `current-month` or `current-year`.
  final Object? initial;

  /// Dotted path in the page props or record used to prefill the field.
  final String? initialFrom;
  final String? help;
  final bool Function(Record values)? visibleWhen;

  /// Inputs of each line when [kind] is [FieldKind.rows].
  final List<FieldSpec> columns;
  final num? min;
  final num? max;
}

/// A label/value pair on a card or detail screen. [path] supports dots.
class ValueSpec {
  const ValueSpec(this.path, this.label, {this.format = ValueFormat.auto});

  final String path;
  final String label;
  final ValueFormat format;
}

/// How a website print page is shown.
class PrintOptions {
  const PrintOptions({this.landscape = false, this.languages = false, this.bodyClass});

  final bool landscape;

  /// The page has a Bangla and an English version.
  final bool languages;

  /// Class the website adds to choose one of several papers on a page.
  final String? bodyClass;
}

/// A button that calls a web action.
class ActionSpec {
  const ActionSpec({
    required this.id,
    required this.label,
    required this.path,
    this.method = 'POST',
    this.icon = Icons.check_circle_outline,
    this.permission,
    this.when,
    this.fields = const [],
    this.formPath,
    this.confirm,
    this.destructive = false,
    this.primary = false,
    this.fixed = const {},
    this.download = false,
    this.print,
    this.closes = false,
  });

  final String id;
  final String label;

  /// May contain `{id}` or any dotted record path in braces.
  final String path;
  final String method;
  final IconData icon;
  final String? permission;
  final RecordTest? when;
  final List<FieldSpec> fields;

  /// GET page whose props supply options and initial values.
  final String? formPath;
  final String? confirm;
  final bool destructive;
  final bool primary;
  final Record fixed;
  final bool download;

  /// Opens [path] as an official paper instead of running it.
  final PrintOptions? print;

  /// Leave the detail screen on success, e.g. after delete.
  final bool closes;

  bool visibleFor(Access access, Record record) =>
      (method == 'GET' ? access.can(permission) : access.canWrite(permission)) && (when?.call(record) ?? true);
}

/// Child table on a detail screen, such as payslip lines or a loan schedule.
class SectionSpec {
  const SectionSpec(this.title, {this.values = const [], this.listPath, this.itemTitle, this.itemValues = const []});

  final String title;
  final List<ValueSpec> values;
  final String? listPath;
  final String? itemTitle;
  final List<ValueSpec> itemValues;
}

/// One website screen group: its list, detail, form and actions.
class ResourceSpec {
  const ResourceSpec({
    required this.id,
    required this.title,
    required this.path,
    this.icon = Icons.folder_outlined,
    this.permission,
    this.listProp,
    this.titlePath = 'name',
    this.subtitlePaths = const [],
    this.statusPath,
    this.amountPath,
    this.facts = const [],
    this.filters = const [],
    this.searchParam = 'search',
    this.detailPath,
    this.detailProp,
    this.sections = const [],
    this.create,
    this.actions = const [],
    this.pageActions = const [],
    this.summary = const [],
    this.query = const {},
    this.keywords = '',
    this.visible,
  });

  final String id;
  final String title;
  final String path;
  final IconData icon;
  final String? permission;

  /// Prop holding the rows. Null lets the list screen find it.
  final String? listProp;
  final String titlePath;
  final List<String> subtitlePaths;
  final String? statusPath;
  final String? amountPath;
  final List<ValueSpec> facts;
  final List<FieldSpec> filters;
  final String? searchParam;

  /// Page for one record, e.g. `transfers/{id}`. Null shows the row itself.
  final String? detailPath;
  final String? detailProp;
  final List<SectionSpec> sections;
  final ActionSpec? create;
  final List<ActionSpec> actions;

  /// Actions on the whole screen, not on one row.
  final List<ActionSpec> pageActions;
  final List<ValueSpec> summary;
  final Record query;
  final String keywords;
  final bool Function(Access access)? visible;

  bool visibleFor(Access access) => access.can(permission) && (visible?.call(access) ?? true);

  bool get _aboutPerson => titlePath.contains('employee') || titlePath.contains('name_en') || titlePath.contains('user.');

  Widget avatar(Record record, {double size = 40}) => InitialsAvatar(name: '${readFirst(record, titlePath) ?? ''}', icon: _aboutPerson ? null : icon, size: size);
}

class ModuleGroup {
  const ModuleGroup({required this.title, required this.resources});

  final String title;
  final List<ResourceSpec> resources;
}

/// A top-level module; [id] matches the server section id.
class ModuleSpec {
  const ModuleSpec({required this.id, required this.title, required this.subtitle, required this.icon, required this.color, required this.groups});

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final List<ModuleGroup> groups;

  Iterable<ResourceSpec> get resources => groups.expand((group) => group.resources);
}

/// Fills `{id}` style placeholders from [record].
String fillPath(String template, Record record) => template.replaceAllMapped(RegExp(r'\{([^}]+)\}'), (match) => Uri.encodeComponent('${readPath(record, match.group(1)!) ?? ''}'));

/// Finds the rows of a page, whether paginated, wrapped in a resource, or a plain list.
({List<Record> rows, Record meta}) readRows(Record props, String? prop) {
  dynamic source = prop == null ? null : readPath(props, prop);
  if (prop == null) {
    for (final value in props.values) {
      if (value is Map && value['data'] is List) {
        source = value;
        break;
      }
    }
    source ??= props.values.whereType<List>().where((list) => list.isEmpty || list.first is Map).firstOrNull;
  }
  final list = source is Map ? source['data'] : source;
  final meta = source is Map ? (source['meta'] is Map ? source['meta'] as Map : source) : const {};
  return (
    rows: [if (list is List) for (final row in list) if (row is Map) Record.from(row)],
    meta: {for (final key in const ['current_page', 'last_page', 'total']) key: meta[key]},
  );
}

String errorText(Object error) => readableMessage(mapDioError(error).message);
