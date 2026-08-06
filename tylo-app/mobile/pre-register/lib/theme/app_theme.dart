import 'package:flutter/material.dart';

import 'tokens.dart';
import 'typography.dart';

/// Surface values the generated tokens do not carry.
///
/// The extractor emits the design file's raw palette, which has one neutral
/// ramp shared by borders, dividers, fills and disabled states. Reading a page
/// background and a hairline rule off the same `neutral25` is what made the
/// first pass look like a wireframe: the page sat too dark against its cards
/// and every card was ringed in a line heavy enough to read as a box.
///
/// These are the three derived values the layout actually needs. They stay here
/// rather than in `tokens.dart` because that file is generated and would lose
/// them on the next extraction run.
abstract final class TyloElevation {
  /// Page background. Light enough that a white card reads as raised, dark
  /// enough that it does not disappear into one.
  static const page = Color(0xFFF7F7F9);

  /// Hairline between rows and around cards — a quarter of the weight of
  /// `TyloBorder.defaultColor`, which is a control border, not a rule.
  static const hairline = Color(0xFFECECF0);

  /// Card elevation. Offset downward and very low alpha: the design file's
  /// `Shadows/Full` is a centred 30%-alpha blue-grey that reads as a halo
  /// around the card rather than as height above the page.
  static const card = <BoxShadow>[
    BoxShadow(color: Color(0x0D1A1A2E), blurRadius: 18, offset: Offset(0, 6)),
  ];

  /// A pressed card sits back down on the page.
  static const cardPressed = <BoxShadow>[
    BoxShadow(color: Color(0x081A1A2E), blurRadius: 8, offset: Offset(0, 2)),
  ];
}

/// Maps the generated tokens onto Flutter's ThemeData.
///
/// Nothing outside this file and `typography.dart` should name a colour or a
/// font — widgets read `Theme.of(context)`, `TyloType`, or the `Tylo*` token
/// classes, so a design change lands by re-running the extractor rather than by
/// editing widgets.
abstract final class AppTheme {
  static ThemeData get light {
    final base = ThemeData.light(useMaterial3: true);

    return base.copyWith(
      scaffoldBackgroundColor: TyloElevation.page,
      colorScheme: ColorScheme.fromSeed(
        seedColor: TyloBrand.defaultColor,
        primary: TyloBrand.defaultColor,
        surface: TyloSurface.card,
        error: TyloStatus.danger,
      ),
      textTheme: _textTheme(base.textTheme),
      appBarTheme: const AppBarTheme(
        backgroundColor: TyloElevation.page,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: TyloText.primary),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: TyloSurface.card,
        // Taller than Material's default and generously inset, because the
        // field is a pill: at this radius the corners eat the horizontal
        // space text would otherwise sit in.
        contentPadding: const EdgeInsets.symmetric(
          horizontal: TyloSpacing.lg,
          vertical: 18,
        ),
        border: _border(TyloElevation.hairline, TyloStroke.md),
        enabledBorder: _border(TyloElevation.hairline, TyloStroke.md),
        focusedBorder: _border(TyloBorder.focus, TyloStroke.lg),
        errorBorder: _border(TyloBorder.danger, TyloStroke.md),
        focusedErrorBorder: _border(TyloBorder.danger, TyloStroke.lg),
        hintStyle: TyloType.body.copyWith(color: TyloText.tertiary),
        errorStyle: TyloType.caption.copyWith(color: TyloStatus.danger),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: const WidgetStatePropertyAll(TyloSurface.card),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(TyloRadius.lg),
            ),
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: TyloElevation.hairline,
        thickness: TyloStroke.md,
        space: TyloStroke.md,
      ),
      splashFactory: InkSparkle.splashFactory,
    );
  }

  /// Fields are pills, matching the design. `pilled` is a very large radius
  /// rather than a true capsule, which Flutter resolves to half the height on
  /// a rectangle — the effect is the same and it survives a field growing a
  /// second line.
  static OutlineInputBorder _border(Color colour, double width) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(TyloRadius.pilled),
        borderSide: BorderSide(color: colour, width: width),
      );

  /// Bridges the scale in [TyloType] onto the Material slots, so stock widgets
  /// (dropdowns, dialogs, snackbars) inherit the brand faces instead of
  /// falling back to the platform font mid-screen.
  static TextTheme _textTheme(TextTheme base) => base.copyWith(
        displayLarge: TyloType.title,
        displayMedium: TyloType.headline,
        headlineMedium: TyloType.headline,
        titleLarge: TyloType.headline,
        titleMedium: TyloType.cardTitle,
        bodyLarge: TyloType.body.copyWith(color: TyloText.primary),
        bodyMedium: TyloType.body,
        labelLarge: TyloType.bodyStrong,
        bodySmall: TyloType.caption,
      );
}
