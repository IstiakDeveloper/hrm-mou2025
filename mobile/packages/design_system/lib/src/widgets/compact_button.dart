import 'package:flutter/material.dart';

import '../theme/mousumi_colors.dart';

enum ButtonTone { primary, neutral, danger }

/// Small button for list rows. The touch area stays 48 high.
class CompactButton extends StatelessWidget {
  const CompactButton({super.key, required this.label, required this.icon, required this.onPressed, this.tone = ButtonTone.neutral});

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final ButtonTone tone;

  @override
  Widget build(BuildContext context) {
    final (ink, fill) = switch (tone) {
      ButtonTone.primary => (MousumiColors.onPrimary, MousumiColors.brandPrimary),
      ButtonTone.neutral => (MousumiColors.textPrimary, MousumiColors.fill),
      ButtonTone.danger => (MousumiColors.error, const Color(0xFFFDF0EF)),
    };
    return TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: ink,
        backgroundColor: fill,
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        tapTargetSize: MaterialTapTargetSize.padded,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
      onPressed: onPressed,
      icon: Icon(icon, size: 17),
      label: Text(label),
    );
  }
}
