import 'package:flutter/material.dart';

/// All design tokens for the "Pit Lane" technician app redesign.
///
/// No raw hex colours or magic layout numbers may appear outside this file.
final class PitTokens {
  const PitTokens._();

  // Colours (light only)
  static const Color canvas = Color(0xFFF5F4EF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFFBFAF6);
  static const Color surfaceSunken = Color(0xFFEFEEE7);
  static const Color border = Color(0xFFE3E1D8);
  static const Color borderStrong = Color(0xFFCFCCC1);
  static const Color ink = Color(0xFF14160F);
  static const Color ink2 = Color(0xFF565B52);
  static const Color ink3 = Color(0xFF63685F);
  static const Color inverse = Color(0xFF1B1E18);
  static const Color onInverse = Color(0xFFF7F6F1);
  static const Color accent = Color(0xFF006C49);
  static const Color accentPressed = Color(0xFF00553A);
  static const Color accentSubtle = Color(0xFFE8F1EC);
  static const Color onAccent = Color(0xFFFFFFFF);
  static const Color focus = Color(0xFF0B63CE);
  static const Color scrim = Color(0x6614160F);

  // Status pairs (foreground / background)
  static const Color neutralFg = Color(0xFF3F4A54);
  static const Color neutralBg = Color(0xFFEDF1F3);
  static const Color infoFg = Color(0xFF1D5C8A);
  static const Color infoBg = Color(0xFFE5F0F8);
  static const Color successFg = Color(0xFF1F6B45);
  static const Color successBg = Color(0xFFE6F3EC);
  static const Color warningFg = Color(0xFF8A5A00);
  static const Color warningBg = Color(0xFFFFF4D6);
  static const Color dangerFg = Color(0xFFA3231F);
  static const Color dangerBg = Color(0xFFFBE9E7);
  static const Color criticalFg = Color(0xFF7F1D1D);
  static const Color criticalBg = Color(0xFFF7DADA);

  // Spacing
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s40 = 40;
  static const double s56 = 56;

  // Radii
  static const double radiusPlate = 8;
  static const double radiusControl = 14;
  static const double radiusCard = 16;
  static const double radiusSheet = 24;
  static const double radiusPill = 999;

  // Sizes
  static const double topBarHeight = 56;
  static const double primaryHeight = 56;
  static const double secondaryHeight = 48;
  static const double iconTarget = 48;
  static const double fieldHeight = 52;
  static const double listRowHeight = 56;
  static const double agendaRowHeight = 72;
  static const double dockHeight = 64;
  static const double bottomBarHeight = 72;
  static const double sheetGrabberWidth = 36;
  static const double sheetGrabberHeight = 4;
  static const double dividerThickness = 1;
  static const double plateHeight = 28;
  static const double pillHeight = 28;
  static const double pillDenseHeight = 24;
  static const double spineStationMinHeight = 56;
  static const double spineBadgeSize = 24;
  static const double progressDefaultHeight = 6;
  static const double focusRingWidth = 2;
  static const double focusRingOffset = 2;

  // Widths
  static const double widthContent = 720;
  static const double widthForm = 560;
  static const double widthBoard = 1120;
  static const double widthJobFocus = 760;
  static const double widthDetailAside = 340;
  static const double widthRail = 96;

  // Breakpoints (the ONLY source)
  static const double bpMedium = 600;
  static const double bpExpanded = 900;
  static const double bpLarge = 1200;

  // Motion
  static const Duration motionFast = Duration(milliseconds: 120);
  static const Duration motionBase = Duration(milliseconds: 180);
  static const Duration motionSlow = Duration(milliseconds: 240);
  static const Curve easeEnter = Curves.easeOutCubic;
  static const Curve easeExit = Curves.easeInCubic;
  static const double pressScale = 0.98;
}
