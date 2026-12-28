import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hrm_modules/hrm_modules.dart';
import 'package:resource_kit/resource_kit.dart';

/// Checks every spec against the website's real route list (test/routes.json,
/// refreshed with `php artisan route:list --json`). Catches typos in paths,
/// methods and permissions that a compile cannot.
void main() {
  final routes = [
    for (final row in jsonDecode(File('test/routes.json').readAsStringSync()) as List)
      (
        methods: '${(row as Map)['method']}'.split('|').toSet(),
        pattern: RegExp('^${'${row['uri']}'.replaceAllMapped(RegExp(r'\{[^}]+\}'), (_) => '[^/]+')}\$'),
        permissions: [for (final m in row['middleware'] as List) if ('$m'.contains('CheckPermission:')) '$m'.split('CheckPermission:').last],
      ),
  ];

  Iterable<({Set<String> methods, RegExp pattern, List<String> permissions})> match(String method, String path) {
    final sample = path.replaceAll(RegExp(r'\{[^}]+\}'), '1').split('?').first;
    return routes.where((route) => route.methods.contains(method) && route.pattern.hasMatch(sample));
  }

  for (final module in allModules) {
    test('${module.id} matches the website', () {
      expect(module.resources, isNotEmpty);
      final problems = <String>[];
      final ids = <String>{};

      void check(String owner, String method, String path) {
        if (match(method, path).isEmpty) problems.add('$owner: no route $method $path');
        if (RegExp(r'(^|/)reports?(/|$)').hasMatch(path)) problems.add('$owner: reports are out of scope ($path)');
      }

      void checkAction(String owner, ActionSpec action) {
        check('$owner.${action.id}', action.method, action.path);
        if (action.formPath != null) check('$owner.${action.id} form', 'GET', action.formPath!);
        final names = [for (final field in action.fields) field.name];
        if (names.toSet().length != names.length) problems.add('$owner.${action.id}: duplicate field');
        final needed = match(action.method, action.path).expand((route) => route.permissions).expand((p) => p.split(',')).toSet();
        if (needed.isNotEmpty && action.permission != null && !needed.contains(action.permission)) problems.add('$owner.${action.id}: route needs $needed, spec says ${action.permission}');
      }

      for (final resource in module.resources) {
        if (!ids.add(resource.id)) problems.add('${resource.id}: duplicate id');
        check(resource.id, 'GET', resource.path);
        if (resource.detailPath != null) check('${resource.id} detail', 'GET', resource.detailPath!);
        for (final action in [?resource.create, ...resource.actions, ...resource.pageActions]) {
          checkAction(resource.id, action);
        }
      }
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  }
}
