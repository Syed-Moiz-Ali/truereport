import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:platform_admin_app/src/ui/pt_palette.dart';

/// Responsive width breakpoints for Platform Admin.
abstract final class PtBreakpoints {
  static const double phone = 600;
  static const double tablet = 1024;
  static const double wide = 1440;
}

/// Layout constraints for Platform Admin pages.
class PtLayout {
  const PtLayout._();

  static const double maxContent = 1440;
  static const double maxReading = 1120;

  double get maxContentWidth => maxContent;
  double get maxReadingWidth => maxReading;
}

/// Horizontal page gutter by viewport width: 20 (<600), 28 (<1024), 40 (>=1024).
EdgeInsetsDirectional ptGutter(double width) {
  final horizontal = width < PtBreakpoints.phone
      ? 20.0
      : width < PtBreakpoints.tablet
      ? 28.0
      : 40.0;
  return EdgeInsetsDirectional.symmetric(horizontal: horizontal);
}

/// Unified corner-radius scale for "Control Room".
class PtShape {
  const PtShape._();

  static const double card = 20;
  static const double large = 24;
  static const double control = 14;
  static const double field = 14;
  static const double pill = 999;
  static const double sheet = 24;

  double get cardRadius => card;
  double get largeRadius => large;
  double get controlRadius => control;
  double get fieldRadius => field;
  double get pillRadius => pill;
  double get sheetRadius => sheet;
}

/// Unified row heights for Platform Admin lists and tables.
abstract final class PtRow {
  static const double desktop = 52;
  static const double phone = 64;

  static double heightFor(double width) =>
      width < PtBreakpoints.phone ? phone : desktop;
}

/// Control Room type scale built on top of `design_system` Plus Jakarta Sans.
@immutable
class PtType {
  const PtType._();

  static TextStyle _base(
    double size,
    double lineHeight,
    FontWeight weight, {
    double tracking = 0,
    Color color = PtPalette.ink,
    bool tabular = false,
  }) {
    final style = Fx.text(
      size,
      lineHeight,
      weight,
      tracking,
      color: color,
    );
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

  /// Section title: 18/24 semibold.
  TextStyle get section => _base(18, 24, FontWeight.w600, tracking: -0.2);

  /// Card title: 15/21 semibold.
  TextStyle get cardTitle => _base(15, 21, FontWeight.w600);

  /// Dashboard panel title: 16/22 semibold.
  TextStyle get panelTitle => _base(16, 22, FontWeight.w600);

  /// Standard body: 14/20 regular (15/22 on phone).
  TextStyle get body => _base(14, 20, FontWeight.w400);

  /// Phone body: 15/22 regular.
  TextStyle get bodyPhone => _base(15, 22, FontWeight.w400);

  TextStyle bodyFor(double width) =>
      width < PtBreakpoints.phone ? bodyPhone : body;

  /// Metadata / helper: 13/18 medium.
  TextStyle get meta =>
      _base(13, 18, FontWeight.w500, color: PtPalette.muted);

  /// Eyebrow label: 11/15 semibold +0.6 tracking.
  TextStyle get eyebrow => _base(
    11,
    15,
    FontWeight.w600,
    tracking: 0.6,
    color: PtPalette.muted,
  );

  /// Micro label: 11.5/16 medium.
  TextStyle get micro =>
      _base(11.5, 16, FontWeight.w500, color: PtPalette.muted);

  /// Tabular numeric readout: 14/20 semibold.
  TextStyle get number =>
      _base(14, 20, FontWeight.w600, tabular: true);

  /// Section stat readout: 24/30 bold tabular.
  TextStyle get stat =>
      _base(24, 30, FontWeight.w700, tracking: -0.3, tabular: true);

  /// Hero command readout: 32/36 bold tabular.
  TextStyle get heroStat =>
      _base(32, 36, FontWeight.w700, tracking: -0.5, tabular: true);

  /// Hero metric: 36/42 bold tabular.
  TextStyle get hero =>
      _base(36, 42, FontWeight.w700, tracking: -0.6, tabular: true);
}

/// Ergonomic accessors for Control Room tokens.
extension PtContext on BuildContext {
  Type get ptPalette => PtPalette;
  PtType get ptType => const PtType._();
  PtShape get ptShape => const PtShape._();
  PtLayout get ptLayout => const PtLayout._();
  EdgeInsetsDirectional get ptGutterInsets =>
      ptGutter(MediaQuery.sizeOf(this).width);
  bool get isPhone => MediaQuery.sizeOf(this).width < PtBreakpoints.phone;
  bool get isDesktop => MediaQuery.sizeOf(this).width >= PtBreakpoints.tablet;
}
