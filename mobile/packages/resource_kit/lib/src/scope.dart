import 'package:api_client/api_client.dart';
import 'package:flutter/widgets.dart';

import 'spec.dart';

/// Gives every module screen the gateway and the user's access.
class ResourceScope extends InheritedWidget {
  const ResourceScope({super.key, required this.gateway, required this.access, this.onChanged, required super.child});

  final GatewayClient gateway;
  final Access access;

  /// Called after a successful write so badges and home cards refresh.
  final VoidCallback? onChanged;

  static ResourceScope of(BuildContext context) => context.getInheritedWidgetOfExactType<ResourceScope>()!;

  /// Carries the scope onto a pushed route.
  ResourceScope wrap(Widget child) => ResourceScope(gateway: gateway, access: access, onChanged: onChanged, child: child);

  @override
  bool updateShouldNotify(ResourceScope oldWidget) => gateway != oldWidget.gateway || access != oldWidget.access;
}
