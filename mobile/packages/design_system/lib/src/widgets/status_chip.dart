import 'package:flutter/material.dart';

import '../theme/mousumi_colors.dart';

enum StatusTone { success, warning, error, info, neutral }

extension StatusToneStyle on StatusTone {
  Color get color => switch (this) {
        StatusTone.success => MousumiColors.success,
        StatusTone.warning => MousumiColors.warning,
        StatusTone.error => MousumiColors.error,
        StatusTone.info => MousumiColors.info,
        StatusTone.neutral => MousumiColors.textSecondary,
      };

  IconData get icon => switch (this) {
        StatusTone.success => Icons.check_circle_outline,
        StatusTone.warning => Icons.schedule,
        StatusTone.error => Icons.highlight_off,
        StatusTone.info => Icons.info_outline,
        StatusTone.neutral => Icons.circle_outlined,
      };
}

/// Status always carries an icon and text, never colour alone.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.label, this.tone = StatusTone.info});

  final String label;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) => Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .55),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: tone.color.withValues(alpha: .10), borderRadius: BorderRadius.circular(999)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(tone.icon, size: 14, color: tone.color),
            const SizedBox(width: 5),
            Flexible(child: Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: tone.color, fontWeight: FontWeight.w600))),
          ],
        ),
      );
}
