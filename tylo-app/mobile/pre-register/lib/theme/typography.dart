import 'package:flutter/material.dart';

import 'tokens.dart';

/// The type scale, built on the two bundled variable fonts.
///
/// Both families ship as a single variable file each, so a weight is selected
/// on the `wght` axis rather than by loading a separate static cut. `fontWeight`
/// is set alongside `fontVariations` deliberately: the variation drives the real
/// axis, and the weight keeps fallback rendering sane if the asset ever fails to
/// load. Setting only `fontWeight` on a variable font gets you a synthetically
/// emboldened regular, which is what makes text look subtly wrong without
/// looking obviously broken.
///
/// Baloo Bhai 2 carries display sizes and Montserrat carries UI and body, which
/// is how the two families divide across the design file's text styles.
abstract final class TyloType {
  static const _display = TyloFontFamily.primaryFont;
  static const _ui = TyloFontFamily.secondaryFont;

  static TextStyle _style({
    required String family,
    required double size,
    required int weight,
    required double lineHeight,
    Color color = TyloText.primary,
    double? tracking,
  }) {
    return TextStyle(
      fontFamily: family,
      fontSize: size,
      height: lineHeight / size,
      color: color,
      letterSpacing: tracking,
      fontWeight: _nearest(weight),
      fontVariations: [FontVariation('wght', weight.toDouble())],
    );
  }

  static FontWeight _nearest(int weight) => switch (weight) {
        <= 450 => FontWeight.w400,
        <= 550 => FontWeight.w500,
        <= 650 => FontWeight.w600,
        _ => FontWeight.w700,
      };

  /// Splash and the one number a screen exists to communicate.
  static final hero = _style(
    family: _display,
    size: 40,
    weight: 700,
    lineHeight: 46,
    tracking: -0.6,
  );

  /// Screen titles.
  static final title = _style(
    family: _display,
    size: 28,
    weight: 700,
    lineHeight: 34,
    tracking: -0.3,
  );

  /// Card headings and prices.
  static final headline = _style(
    family: _display,
    size: 22,
    weight: 700,
    lineHeight: 28,
    tracking: -0.2,
  );

  /// The small caps-ish label that sits above a group of cards.
  static final sectionLabel = _style(
    family: _ui,
    size: 13,
    weight: 700,
    lineHeight: 18,
    color: TyloText.secondary,
    tracking: 0.2,
  );

  /// Primary label inside a row or card.
  static final cardTitle = _style(
    family: _ui,
    size: 16,
    weight: 600,
    lineHeight: 22,
  );

  /// Supporting copy — the default for prose.
  static final body = _style(
    family: _ui,
    size: 15,
    weight: 400,
    lineHeight: 23,
    color: TyloText.secondary,
  );

  static final bodyStrong = _style(
    family: _ui,
    size: 15,
    weight: 600,
    lineHeight: 22,
  );

  static final caption = _style(
    family: _ui,
    size: 12.5,
    weight: 500,
    lineHeight: 18,
    color: TyloText.tertiary,
  );

  static final button = _style(
    family: _ui,
    size: 16,
    weight: 600,
    lineHeight: 20,
    color: TyloText.inverse,
  );

  static final badge = _style(
    family: _ui,
    size: 11,
    weight: 700,
    lineHeight: 14,
    tracking: 0.4,
  );

  /// Digits in the OTP boxes — tabular so the boxes do not jitter as they fill.
  static final code = _style(
    family: _display,
    size: 26,
    weight: 600,
    lineHeight: 30,
  );
}
