import 'package:flutter/material.dart';

import '../theme/mousumi_colors.dart';

/// Round initials for a person, or an [icon] for anything else.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({super.key, required this.name, this.icon, this.size = 40});

  final String name;
  final IconData? icon;
  final double size;

  static const _tones = [Color(0xFF087F3E), Color(0xFF155E75), Color(0xFF6B4E9B), Color(0xFF8A5A12), Color(0xFF9B3B5A)];

  @override
  Widget build(BuildContext context) {
    final words = name.split(RegExp(r'\s+')).where((word) => word.isNotEmpty && RegExp(r'^\p{L}', unicode: true).hasMatch(word)).toList();
    final letters = [if (words.isNotEmpty) words.first.characters.first, if (words.length > 1) words.last.characters.first].join().toUpperCase();
    // The same person keeps the same colour everywhere.
    final tone = icon != null || letters.isEmpty ? MousumiColors.textSecondary : _tones[name.codeUnits.fold(0, (sum, unit) => sum + unit) % _tones.length];
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: tone.withValues(alpha: .1), shape: BoxShape.circle),
        child: icon != null || letters.isEmpty
            ? Icon(icon ?? Icons.person_outline, size: size * .5, color: tone)
            : Text(letters, textScaler: TextScaler.noScaling, style: TextStyle(color: tone, fontSize: size * .36, fontWeight: FontWeight.w600)),
      ),
    );
  }
}
