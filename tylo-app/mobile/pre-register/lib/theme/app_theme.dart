import 'package:flutter/material.dart';

import 'tokens.dart';

/// Maps the generated tokens onto Flutter's ThemeData.
///
/// Nothing outside this file should name a colour or a font — widgets read
/// `Theme.of(context)` or the `Tylo*` token classes, so a design change lands
/// by re-running the extractor rather than by editing widgets.
abstract final class AppTheme {
  static ThemeData get light {
    final base = ThemeData.light(useMaterial3: true);

    return base.copyWith(
      scaffoldBackgroundColor: TyloSurface.background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: TyloBrand.defaultColor,
        primary: TyloBrand.defaultColor,
        surface: TyloSurface.card,
        error: TyloStatus.danger,
      ),
      textTheme: _textTheme(base.textTheme),
      appBarTheme: const AppBarTheme(
        backgroundColor: TyloSurface.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: TyloText.primary),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: TyloSurface.card,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: TyloSpacing.md,
          vertical: TyloSpacing.sm,
        ),
        border: _border(TyloBorder.defaultColor, TyloStroke.md),
        enabledBorder: _border(TyloBorder.defaultColor, TyloStroke.md),
        focusedBorder: _border(TyloBorder.focus, TyloStroke.lg),
        errorBorder: _border(TyloBorder.danger, TyloStroke.lg),
        focusedErrorBorder: _border(TyloBorder.danger, TyloStroke.lg),
        hintStyle: const TextStyle(color: TyloText.tertiary),
      ),
      dividerTheme: const DividerThemeData(
        color: TyloBorder.defaultColor,
        thickness: TyloStroke.md,
        space: TyloSpacing.md,
      ),
    );
  }

  static OutlineInputBorder _border(Color colour, double width) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(TyloRadius.md),
        borderSide: BorderSide(color: colour, width: width),
      );

  /// Baloo Bhai 2 carries display sizes, Montserrat body and UI — matching how
  /// the two families divide across the 168 named text styles in the design.
  static TextTheme _textTheme(TextTheme base) {
    const display = TyloFontFamily.primaryFont;
    const body = TyloFontFamily.secondaryFont;

    return base.copyWith(
      displayLarge: const TextStyle(
        fontFamily: display,
        fontSize: TyloFontSize.x4xl,
        fontWeight: FontWeight.w700,
        color: TyloText.primary,
      ),
      headlineMedium: const TextStyle(
        fontFamily: display,
        fontSize: TyloFontSize.x2xl,
        fontWeight: FontWeight.w700,
        color: TyloText.primary,
      ),
      titleMedium: const TextStyle(
        fontFamily: display,
        fontSize: TyloFontSize.lg,
        fontWeight: FontWeight.w600,
        color: TyloText.primary,
      ),
      bodyLarge: const TextStyle(
        fontFamily: body,
        fontSize: TyloFontSize.md,
        color: TyloText.primary,
      ),
      bodyMedium: const TextStyle(
        fontFamily: body,
        fontSize: TyloFontSize.sm,
        color: TyloText.secondary,
      ),
      labelLarge: const TextStyle(
        fontFamily: body,
        fontSize: TyloFontSize.sm,
        fontWeight: FontWeight.w600,
        color: TyloText.primary,
      ),
      bodySmall: const TextStyle(
        fontFamily: body,
        fontSize: TyloFontSize.xs,
        color: TyloText.tertiary,
      ),
    );
  }
}
