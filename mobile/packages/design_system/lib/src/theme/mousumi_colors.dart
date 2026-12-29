import 'package:flutter/material.dart';

/// Proposed brand tokens from docs/mobile-app/03-UI-UX-BLUEPRINT.md.
/// Contrast must still pass accessibility acceptance before freeze.
abstract final class MousumiColors {
  static const Color brandPrimary = Color(0xFF087F3E);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color primarySubtle = Color(0xFFEAF6EE);
  static const Color secondary = Color(0xFF155E75);
  static const Color canvas = Color(0xFFFFFFFF);
  /// Quiet fill for search boxes, inputs and grouped blocks.
  static const Color fill = Color(0xFFF4F5F6);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF16181A);
  static const Color textSecondary = Color(0xFF63696E);
  static const Color border = Color(0xFFECEEF0);
  static const Color success = Color(0xFF166534);
  static const Color warning = Color(0xFF92400E);
  static const Color error = Color(0xFFB42318);
  static const Color info = Color(0xFF075985);
}
