import 'package:flutter/material.dart';

import 'torque_palette.dart';

/// Torque numeric tokens (DESIGN.md): spacing, radii, heights, motion.
/// Glove rules: rows 60, controls 56, minimum tap target 48.
abstract final class TorqueTokens {
  // Spacing (4-pt scale)
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s40 = 40;

  // Radii
  static const double radiusPlate = 8;
  static const double radiusControl = 14;
  static const double radiusCard = 16;
  static const double radiusSheet = 24;
  static const double radiusPill = 999;

  // Heights / targets
  static const double rowHeight = 60;
  static const double controlHeight = 56;
  static const double minTapTarget = 48;
  static const double iconButtonSize = 48;
  static const double dockHeight = 64;
  static const double sheetGrabberWidth = 36;
  static const double sheetGrabberHeight = 4;

  // Breakpoints: <600 sheet/dock layout, >=600 dialog, >=900 rail/split.
  static const double bpMedium = 600;
  static const double bpExpanded = 900;
  static const double bpLarge = 1200;

  // Motion (DESIGN.md)
  static const Duration motionFast = Duration(milliseconds: 120);
  static const Duration motionBase = Duration(milliseconds: 200);
  static const Duration motionSlow = Duration(milliseconds: 320);
  static const Curve easeEnter = Curves.easeOutCubic;
  static const Curve easeExit = Curves.easeInCubic;
  static const double pressScale = 0.98;

  static Duration motionOf(BuildContext context, Duration token) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : token;
}

/// Torque type scale (DESIGN.md § type scale), derived from the ambient
/// Material text style so the shipped faces apply. Numerals are tabular
/// only where flagged: use [tabular] on counts/progress/measurements.
class TorqueType {
  const TorqueType({
    required this.display,
    required this.title,
    required this.section,
    required this.body,
    required this.bodySm,
    required this.meta,
    required this.eyebrow,
    required this.button,
  });

  final TextStyle display;
  final TextStyle title;
  final TextStyle section;
  final TextStyle body;
  final TextStyle bodySm;
  final TextStyle meta;
  final TextStyle eyebrow;
  final TextStyle button;

  factory TorqueType.fromBase(TextStyle base) {
    TextStyle make(
      double size,
      double height,
      FontWeight weight,
      double tracking, {
      Color color = TorquePalette.ink,
    }) => base.copyWith(
      fontSize: size,
      height: height / size,
      fontWeight: weight,
      letterSpacing: tracking,
      color: color,
    );

    return TorqueType(
      display: make(28, 32, FontWeight.w800, -0.5),
      title: make(20, 24, FontWeight.w800, -0.3),
      section: make(16, 20, FontWeight.w700, -0.2),
      body: make(15, 21, FontWeight.w500, -0.1),
      bodySm: make(13, 18, FontWeight.w500, 0),
      meta: make(13, 17, FontWeight.w500, 0, color: TorquePalette.ink2),
      eyebrow: make(11, 14, FontWeight.w600, 0.4, color: TorquePalette.ink3),
      button: make(16, 20, FontWeight.w700, -0.1),
    );
  }
}

/// Tabular-numerals variant of a style (counts, progress, measurements).
extension TorqueTabular on TextStyle {
  TextStyle tabular() =>
      copyWith(fontFeatures: const <FontFeature>[FontFeature.tabularFigures()]);
}

/// Theme extension carrying Torque tokens on the ambient [ThemeData].
/// Screens read `context.torque`; unregistered themes fall back to a
/// derived instance (same pattern as PitTheme).
class TorqueTheme extends ThemeExtension<TorqueTheme> {
  const TorqueTheme({required this.type});

  @override
  final TorqueType type;

  factory TorqueTheme.from(ThemeData base) {
    final bodyBase = base.textTheme.bodyMedium ?? const TextStyle();
    return TorqueTheme(type: TorqueType.fromBase(bodyBase));
  }

  @override
  TorqueTheme copyWith({TorqueType? type}) =>
      TorqueTheme(type: type ?? this.type);

  @override
  TorqueTheme lerp(covariant ThemeExtension<TorqueTheme>? other, double t) =>
      t < 0.5 ? this : (other is TorqueTheme ? other : this);
}

extension TorqueThemeX on BuildContext {
  TorqueTheme get torque =>
      Theme.of(this).extension<TorqueTheme>() ??
      TorqueTheme.from(Theme.of(this));
}

/// Registers [TorqueTheme] on a copy of [base] (tests and app theme).
ThemeData buildTorqueTheme(ThemeData base) {
  return base.copyWith(
    scaffoldBackgroundColor: TorquePalette.canvas,
    extensions: [...base.extensions.values, TorqueTheme.from(base)],
  );
}
