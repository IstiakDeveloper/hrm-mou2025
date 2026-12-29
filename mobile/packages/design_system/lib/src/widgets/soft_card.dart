import 'package:flutter/material.dart';

import '../theme/mousumi_colors.dart';

/// A quiet grouped block: no border and no shadow, only a soft fill.
class SoftCard extends StatelessWidget {
  const SoftCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.color});

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => Material(
        color: color ?? MousumiColors.fill,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(width: double.infinity, child: Padding(padding: padding, child: child)),
        ),
      );
}
