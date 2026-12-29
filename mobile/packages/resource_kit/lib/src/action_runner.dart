import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

import 'form_screen.dart';
import 'format.dart';
import 'print_screen.dart';
import 'scope.dart';
import 'spec.dart';

void showMessage(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), backgroundColor: error ? MousumiColors.error : null, behavior: SnackBarBehavior.floating));
}

/// Runs [action] for [record]. True when the server accepted a change.
/// [query] carries the filters of a list, so its paper shows the same rows.
Future<bool> runAction(BuildContext context, ActionSpec action, Record record, {Record query = const {}}) async {
  final scope = ResourceScope.of(context);
  final path = fillPath(action.path, record);

  if (action.print != null) {
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => scope.wrap(PrintScreen(scope: scope, title: action.label, path: path, query: query, options: action.print!))));
    return false;
  }

  if (action.download && action.fields.isEmpty) {
    await downloadFile(context, path, method: action.method, query: query);
    return false;
  }

  if (action.fields.isNotEmpty) {
    final done = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => scope.wrap(FormScreen(scope: scope, action: action, record: record))));
    return done ?? false;
  }

  final agreed = await confirmAction(context, action, record);
  if (!agreed || !context.mounted) return false;

  final result = await _withProgress(context, () => scope.gateway.send(action.method, path, body: action.fixed));
  if (result == null) return false;
  scope.onChanged?.call();
  if (context.mounted) showMessage(context, result.warning ?? result.message ?? 'Done successfully.', error: result.warning != null);
  return true;
}

Future<void> downloadFile(BuildContext context, String path, {String method = 'GET', Record query = const {}, Record? body}) async {
  final scope = ResourceScope.of(context);
  final file = await _withProgress(context, () => scope.gateway.download(path, method: method, query: query, body: body));
  if (file == null) return;
  if (context.mounted) await showDownloadedFile(context, file);
}

Future<T?> _withProgress<T>(BuildContext context, Future<T> Function() task) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(context: context, barrierDismissible: false, builder: (_) => const PopScope(canPop: false, child: Center(child: CircularProgressIndicator())));
  try {
    final value = await task();
    navigator.pop();
    return value;
  } catch (error) {
    navigator.pop();
    if (context.mounted) showMessage(context, errorText(error), error: true);
    return null;
  }
}

Future<bool> confirmAction(BuildContext context, ActionSpec action, Record record) async {
  final agreed = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(action.icon, size: 44, color: action.destructive ? MousumiColors.error : MousumiColors.brandPrimary),
            const SizedBox(height: 12),
            Text(action.label, textAlign: TextAlign.center, style: Theme.of(sheet).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(action.confirm ?? 'Are you sure?', textAlign: TextAlign.center, style: Theme.of(sheet).textTheme.bodyMedium),
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('confirm-action'),
              style: action.destructive ? FilledButton.styleFrom(backgroundColor: MousumiColors.error) : null,
              onPressed: () => Navigator.pop(sheet, true),
              child: const Text('Confirm'),
            ),
            const SizedBox(height: 8),
            TextButton(onPressed: () => Navigator.pop(sheet, false), child: const Text('Go Back')),
          ],
        ),
      ),
    ),
  );
  return agreed ?? false;
}

/// Label for an option row coming from the website.
String optionText(Record option) {
  final name = readFirst(option, 'name_en|name_bn|name|title|label|full_name_en') ?? option['id'];
  final code = readFirst(option, 'pin|branch_code|asset_tag|code');
  return code == null ? '$name' : '$name · $code';
}
