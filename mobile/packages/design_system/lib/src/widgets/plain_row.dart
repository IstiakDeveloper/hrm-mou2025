import 'package:flutter/material.dart';

import '../theme/mousumi_colors.dart';

/// One tappable line with a hairline below, the basic building block of every list.
class PlainRow extends StatelessWidget {
  const PlainRow({super.key, required this.title, this.subtitle, this.leading, this.trailing, this.onTap, this.divider = true});

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: divider ? const BoxDecoration(border: Border(bottom: BorderSide(color: MousumiColors.border))) : null,
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 16)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: theme.bodyLarge?.copyWith(fontSize: 15, fontWeight: FontWeight.w500)),
                  if (subtitle != null && subtitle!.isNotEmpty) Text(subtitle!, style: theme.bodySmall),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
          ],
        ),
      ),
    );
  }
}
