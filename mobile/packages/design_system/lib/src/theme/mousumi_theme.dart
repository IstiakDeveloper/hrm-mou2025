import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'mousumi_colors.dart';
import 'mousumi_typography.dart';

abstract final class MousumiTheme {
  static OutlineInputBorder _field(Color color, [double width = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: color, width: width));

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
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleMedium,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MousumiColors.fill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        prefixIconColor: MousumiColors.textSecondary,
        suffixIconColor: MousumiColors.textSecondary,
        hintStyle: textTheme.bodyMedium,
        border: _field(Colors.transparent),
        enabledBorder: _field(Colors.transparent),
        focusedBorder: _field(MousumiColors.brandPrimary, 1.5),
        errorBorder: _field(MousumiColors.error),
        focusedErrorBorder: _field(MousumiColors.error, 1.5),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: textTheme.labelLarge?.copyWith(color: MousumiColors.onPrimary),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: MousumiColors.textPrimary, side: const BorderSide(color: Color(0xFFD9DDE0)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      ),
      textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(minimumSize: const Size(48, 48))),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: MousumiColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      ),
      chipTheme: ChipThemeData(
        showCheckmark: false,
        backgroundColor: MousumiColors.fill,
        selectedColor: MousumiColors.brandPrimary,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        labelStyle: textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w500,
          color: WidgetStateColor.resolveWith((states) => states.contains(WidgetState.selected) ? MousumiColors.onPrimary : MousumiColors.textPrimary),
        ),
      ),
      dividerTheme: const DividerThemeData(color: MousumiColors.border, space: 1),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(backgroundColor: MousumiColors.brandPrimary, foregroundColor: MousumiColors.onPrimary, elevation: 1, focusElevation: 1, highlightElevation: 2, shape: CircleBorder()),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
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
