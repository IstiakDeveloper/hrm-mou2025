import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'mousumi_colors.dart';
import 'mousumi_typography.dart';

abstract final class MousumiTheme {
  static ThemeData light({bool banglaPreferred = true}) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: MousumiColors.brandPrimary,
      primary: MousumiColors.brandPrimary,
      onPrimary: MousumiColors.onPrimary,
      secondary: MousumiColors.secondary,
      surface: MousumiColors.surface,
      error: MousumiColors.error,
      brightness: Brightness.light,
    );

    final textTheme = MousumiTypography.textTheme(banglaPreferred: banglaPreferred);

    return ThemeData(
      useMaterial3: true,
      fontFamily: MousumiTypography.family,
      fontFamilyFallback: MousumiTypography.fallback,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: MousumiColors.canvas,
      textTheme: textTheme,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: MousumiColors.brandPrimary),
      appBarTheme: AppBarTheme(
        backgroundColor: MousumiColors.surface,
        foregroundColor: MousumiColors.textPrimary,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleMedium,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MousumiColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: MousumiColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: MousumiColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: MousumiColors.brandPrimary, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: textTheme.labelLarge?.copyWith(color: MousumiColors.onPrimary),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52), side: const BorderSide(color: MousumiColors.border), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(minimumSize: const Size(48, 48))),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: MousumiColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      dividerTheme: const DividerThemeData(color: MousumiColors.border, space: 1),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(backgroundColor: MousumiColors.brandPrimary, foregroundColor: MousumiColors.onPrimary),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: MousumiColors.surface,
        indicatorColor: MousumiColors.primarySubtle,
        labelTextStyle: WidgetStatePropertyAll(
          textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      cardTheme: CardThemeData(
        color: MousumiColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: MousumiColors.border),
        ),
      ),
    );
  }
}
