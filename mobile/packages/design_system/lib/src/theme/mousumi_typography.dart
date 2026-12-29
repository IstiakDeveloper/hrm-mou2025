import 'package:flutter/material.dart';

import '../platform.dart';
import 'mousumi_colors.dart';

abstract final class MousumiTypography {
  /// Windows has no Roboto; without a real family it would fall back to the Bangla font.
  static String get family => isDesktopApp ? 'Segoe UI' : 'Roboto';

  /// For Bangla names and notes typed by users.
  static const fallback = ['Noto Sans Bengali'];

  static TextTheme textTheme({required bool banglaPreferred}) {
    final base = TextStyle(
      fontFamily: family,
      fontFamilyFallback: fallback,
      height: 1.4,
      // Material adds wide tracking by default, which looks loose in lists.
      letterSpacing: 0,
    );

    return TextTheme(
      displaySmall: base.copyWith(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        color: MousumiColors.textPrimary,
      ),
      headlineMedium: base.copyWith(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: MousumiColors.textPrimary,
      ),
      titleLarge: base.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: MousumiColors.textPrimary,
      ),
      titleMedium: base.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: MousumiColors.textPrimary,
      ),
      headlineSmall: base.copyWith(fontSize: 20, fontWeight: FontWeight.w700, color: MousumiColors.textPrimary),
      titleSmall: base.copyWith(fontSize: 15, fontWeight: FontWeight.w600, color: MousumiColors.textPrimary),
      bodySmall: base.copyWith(fontSize: 13, color: MousumiColors.textSecondary),
      labelMedium: base.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600, color: MousumiColors.textPrimary),
      bodyLarge: base.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: MousumiColors.textPrimary,
      ),
      bodyMedium: base.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: MousumiColors.textSecondary,
      ),
      labelLarge: base.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: MousumiColors.textPrimary,
      ),
      labelSmall: base.copyWith(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: MousumiColors.textSecondary,
      ),
    );
  }
}
