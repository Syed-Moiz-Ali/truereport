import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';

/// Responsive width breakpoints for Workshop Admin.
abstract final class WsBreakpoints {
  static const double phone = 600;
  static const double tablet = 1024;
  static const double wide = 1440;
}

/// Maximum width of the primary content column.
const double wsMaxContent = 1280;

/// Horizontal page gutter by viewport width: 16 (<600), 28 (<1024), 40 (>=1024).
EdgeInsetsDirectional wsGutter(double width) {
  final horizontal = width < WsBreakpoints.phone
      ? 16.0
      : width < WsBreakpoints.tablet
      ? 28.0
      : 40.0;
  return EdgeInsetsDirectional.symmetric(horizontal: horizontal);
}

/// Unified corner-radius scale for "The Bench".
class WsShape {
  const WsShape._();

  static const double card = 24;
  static const double large = 28;
  static const double control = 16;
  static const double field = 16;
  static const double pill = 999;
  static const double sheet = 28;

  double get cardRadius => card;
  double get largeRadius => large;
  double get controlRadius => control;
  double get fieldRadius => field;
  double get pillRadius => pill;
  double get sheetRadius => sheet;
}

/// Unified row heights for Workshop Admin lists and tables.
abstract final class WsRow {
  static const double desktop = 56;
  static const double phone = 76;

  static double heightFor(double width) =>
      width < WsBreakpoints.phone ? phone : desktop;
}

/// App-side type scale derived from [WorkshopTokens].
@immutable
class WsType {
  const WsType(this._ws);

  final WorkshopTokens _ws;

  /// Display title: 34/40 bold.
  TextStyle get display => _ws.pageTitle.copyWith(
    fontSize: 34,
    height: 40 / 34,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
  );

  /// Page title: 32/38 bold (34/40 on desktop).
  TextStyle get page => _ws.pageTitle.copyWith(
    fontSize: 32,
    height: 38 / 32,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.4,
  );

  TextStyle pageFor(double width) =>
      width >= WsBreakpoints.tablet ? display : page;

  /// Section title: 20/26 semibold.
  TextStyle get section => _ws.sectionTitle.copyWith(
    fontSize: 20,
    height: 26 / 20,
    fontWeight: FontWeight.w600,
  );

  /// Record plate title: 22/28 semibold.
  TextStyle get recordTitle => _ws.sectionTitle.copyWith(
    fontSize: 22,
    height: 28 / 22,
    fontWeight: FontWeight.w600,
  );

  /// Card title: 16/22 semibold.
  TextStyle get cardTitle => _ws.cardTitle.copyWith(
    fontSize: 16,
    height: 22 / 16,
    fontWeight: FontWeight.w600,
  );

  /// Standard body: 16/24 regular.
  TextStyle get body =>
      _ws.body.copyWith(fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w400);

  /// Emphasized body: 16/24 semibold.
  TextStyle get bodyStrong => _ws.bodyStrong.copyWith(
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w600,
  );

  /// Metadata / labels: 13/18 medium.
  TextStyle get meta =>
      _ws.meta.copyWith(fontSize: 13, height: 18 / 13, fontWeight: FontWeight.w500);

  /// Compact micro labels: 11.5/16 medium.
  TextStyle get micro => _ws.meta.copyWith(
    fontSize: 11.5,
    height: 16 / 11.5,
    fontWeight: FontWeight.w500,
  );

  /// Tabular figure style: 16/22 semibold.
  TextStyle get number => _ws.bodyStrong.copyWith(
    fontSize: 16,
    height: 22 / 16,
    fontWeight: FontWeight.w600,
    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
  );

  /// Hero figure style: 40/46 bold tabular.
  TextStyle get heroNumber => _ws.heroNumber.copyWith(
    fontSize: 40,
    height: 46 / 40,
    fontWeight: FontWeight.w700,
    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
  );
}

/// Convenience accessors for Workshop Admin shape, type, and breakpoints.
extension WsContext on BuildContext {
  WsShape get shape => const WsShape._();

  WsType get wsType => WsType(ws);

  double get _width => MediaQuery.sizeOf(this).width;

  EdgeInsetsDirectional get gutter => wsGutter(_width);

  bool get isPhone => _width < WsBreakpoints.phone;

  bool get isTablet =>
      _width >= WsBreakpoints.phone && _width < WsBreakpoints.tablet;

  bool get isDesktop => _width >= WsBreakpoints.tablet;

  bool get isWide => _width >= WsBreakpoints.wide;
}
