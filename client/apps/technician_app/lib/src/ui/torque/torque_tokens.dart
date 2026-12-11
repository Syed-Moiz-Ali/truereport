import 'package:design_system/design_system.dart';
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

  // Radii (family shape, DESIGN.md § Shape)
  static const double radiusPlate = 8;
  static const double radiusControl = 14;
  static const double radiusField = 14;
  static const double radiusCard = 20;
  static const double radiusLarge = 24;
  static const double radiusPill = 999;
  static const double radiusSheet = 24;

  // Heights / targets
  static const double rowHeight = 60;
  static const double controlHeight = 56;
  static const double minTapTarget = 48;
  static const double iconButtonSize = 48;
  static const double dockHeight = 64;
  static const double sheetGrabberWidth = 36;
  static const double sheetGrabberHeight = 4;

  // Breakpoints
  static const double bpMedium = 600;
  static const double bpTablet = 768;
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

/// Torque type scale — mirrors PtType exactly (DESIGN.md § Type scale),
/// built on the same design_system text function (`Fx.text`) as the other
/// apps. Numerals are tabular only where flagged: use [tabular] on counts,
/// progress and measurements, or the `number`/`stat` roles.
class TorqueType {
  const TorqueType._();

  TextStyle _base(
    double size,
    double lineHeight,
    FontWeight weight, {
    double tracking = 0,
    Color color = TorquePalette.ink,
    bool tabular = false,
  }) {
    final style = Fx.text(size, lineHeight, weight, tracking, color: color);
    return tabular
        ? style.copyWith(
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          )
        : style;
  }

  /// Display page title: 30/36 bold.
  TextStyle get display => _base(30, 36, FontWeight.w700, tracking: -0.5);

  /// Page title: 28/34 bold.
  TextStyle get page => _base(28, 34, FontWeight.w700, tracking: -0.4);

  /// Back-compat alias for [page] (T1 consumers).
  TextStyle get title => page;

  /// Section title: 18/24 semibold.
  TextStyle get section => _base(18, 24, FontWeight.w600, tracking: -0.2);

  /// Panel title: 16/22 semibold (section-header recipe, T3).
  TextStyle get panelTitle => _base(16, 22, FontWeight.w600);

  /// Card title: 15/21 semibold.
  TextStyle get cardTitle => _base(15, 21, FontWeight.w600);

  /// Standard body: 14/20 regular.
  TextStyle get body => _base(14, 20, FontWeight.w400);

  /// Back-compat alias for [meta] (T1 consumers).
  TextStyle get bodySm => meta;

  /// Metadata / helper: 13/18 medium, muted.
  TextStyle get meta =>
      _base(13, 18, FontWeight.w500, color: TorquePalette.muted);

  /// Eyebrow label: 11/15 semibold +0.6 tracking, muted.
  TextStyle get eyebrow =>
      _base(11, 15, FontWeight.w600, tracking: 0.6, color: TorquePalette.muted);

  /// Micro label: 11.5/16 medium, muted.
  TextStyle get micro =>
      _base(11.5, 16, FontWeight.w500, color: TorquePalette.muted);

  /// Tabular numeric readout: 14/20 semibold.
  TextStyle get number => _base(14, 20, FontWeight.w600, tabular: true);

  /// Section stat readout: 24/30 bold tabular.
  TextStyle get stat =>
      _base(24, 30, FontWeight.w700, tracking: -0.3, tabular: true);

  /// Button label: body + semibold (platform PtButton pattern).
  TextStyle get button => _base(14, 20, FontWeight.w600);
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
    return const TorqueTheme(type: TorqueType._());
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

/// Registers [TorqueTheme] on a copy of [base] and maps the Torque type
/// scale onto the Material text theme (family accent, canvas scaffold).
ThemeData buildTorqueTheme(ThemeData base) {
  const type = TorqueType._();
  return base.copyWith(
    scaffoldBackgroundColor: TorquePalette.canvas,
    focusColor: TorquePalette.accent,
    highlightColor: TorquePalette.accentSoft,
    hoverColor: TorquePalette.sunken,
    colorScheme: base.colorScheme.copyWith(
      primary: TorquePalette.accent,
      onPrimary: TorquePalette.onAccent,
      secondary: TorquePalette.accent,
      onSecondary: TorquePalette.onAccent,
      surface: TorquePalette.card,
      error: TorquePalette.danger,
      onError: TorquePalette.onAccent,
    ),
    textTheme: base.textTheme.copyWith(
      displayLarge: type.display,
      headlineLarge: type.page,
      titleLarge: type.section,
      titleMedium: type.cardTitle,
      bodyLarge: type.body,
      bodyMedium: type.body,
      bodySmall: type.meta,
      labelLarge: type.button,
      labelSmall: type.micro,
    ),
    extensions: [...base.extensions.values, TorqueTheme.from(base)],
  );
}
