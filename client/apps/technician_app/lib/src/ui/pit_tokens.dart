import 'package:flutter/material.dart';

import 'torque/torque_palette.dart';
import 'torque/torque_tokens.dart';

/// Legacy pit token aliases (T1.1).
///
/// Family values delegate to Torque; the hex literals below are the
/// legacy holdout for not-yet-rebuilt pit screens (inverse/focus/scrim,
/// neutral/info/critical status pairs, and the photo-markup dark island).
/// This file counts as a designated legacy palette holder in the hygiene
/// guard (frozen at 19 hexes) and dies with the last pit screen.
final class PitTokens {
  const PitTokens._();

  // Colours → TorquePalette family values
  static const Color canvas = TorquePalette.canvas;
  static const Color surface = TorquePalette.card;
  static const Color surfaceMuted = TorquePalette.rail;
  static const Color surfaceSunken = TorquePalette.sunken;
  static const Color border = TorquePalette.border;
  static const Color borderStrong = TorquePalette.track;
  static const Color ink = TorquePalette.ink;
  static const Color ink2 = TorquePalette.muted;
  static const Color ink3 = TorquePalette.muted;
  static const Color inverse = Color(0xFF1B1E18);
  static const Color onInverse = Color(0xFFF7F6F1);
  static const Color accent = TorquePalette.accent;
  static const Color accentPressed = TorquePalette.accentHover;
  static const Color accentSubtle = TorquePalette.accentSoft;
  static const Color onAccent = TorquePalette.onAccent;
  static const Color focus = Color(0xFF0B63CE);
  static const Color scrim = Color(0x6614160F);
  static const Color transparent = TorquePalette.transparent;
  static const Color neutralFg = Color(0xFF3F4A54);
  static const Color neutralBg = Color(0xFFEDF1F3);
  static const Color infoFg = Color(0xFF1D5C8A);
  static const Color infoBg = Color(0xFFE5F0F8);
  static const Color successFg = TorquePalette.success;
  static const Color successBg = TorquePalette.successSoft;
  static const Color warningFg = TorquePalette.warning;
  static const Color warningBg = TorquePalette.warningSoft;
  static const Color dangerFg = TorquePalette.danger;
  static const Color dangerBg = TorquePalette.dangerSoft;
  static const Color criticalFg = Color(0xFF7F1D1D);
  static const Color criticalBg = Color(0xFFF7DADA);

  /// Legacy photo-lightbox dark island (dies with photo markup at T4).
  static const Color fieldworkDarkCanvas = Color(0xFF0B0F14);
  static const Color fieldworkDarkBar = Color(0xFF11161D);
  static const Color fieldworkDarkElevated = Color(0x1FFFFFFF);
  static const Color fieldworkDarkStroke = Color(0x29FFFFFF);
  static const Color fieldworkDarkText = Color(0xFFFFFFFF);
  static const Color fieldworkDarkTextMuted = Color(0xB3FFFFFF);
  static const Color fieldworkDarkTextDisabled = Color(0x40FFFFFF);
  static const Color fieldworkDarkFill = Color(0x29FFFFFF);
  static const Color fieldworkDarkFillStrong = Color(0x3DFFFFFF);

  // Spacing → TorqueTokens
  static const double s4 = TorqueTokens.s4;
  static const double s8 = TorqueTokens.s8;
  static const double s12 = TorqueTokens.s12;
  static const double s16 = TorqueTokens.s16;
  static const double s20 = TorqueTokens.s20;
  static const double s24 = TorqueTokens.s24;
  static const double s32 = TorqueTokens.s32;
  static const double s40 = TorqueTokens.s40;
  static const double s56 = 56;

  // Radii → TorqueTokens
  static const double radiusPlate = TorqueTokens.radiusPlate;
  static const double radiusControl = TorqueTokens.radiusControl;
  static const double radiusCard = TorqueTokens.radiusCard;
  static const double radiusSheet = TorqueTokens.radiusSheet;
  static const double radiusPill = TorqueTokens.radiusPill;

  // Sizes (pit values retained for unrebuilt pit screens)
  static const double topBarHeight = 56;
  static const double primaryHeight = TorqueTokens.controlHeight;
  static const double secondaryHeight = 48;
  static const double iconTarget = TorqueTokens.iconButtonSize;
  static const double fieldHeight = 52;
  static const double listRowHeight = 56;
  static const double agendaRowHeight = 72;
  static const double dockHeight = TorqueTokens.dockHeight;
  static const double bottomBarHeight = 72;
  static const double sheetGrabberWidth = TorqueTokens.sheetGrabberWidth;
  static const double sheetGrabberHeight = TorqueTokens.sheetGrabberHeight;
  static const double dividerThickness = 1;
  static const double plateHeight = 28;
  static const double pillHeight = 28;
  static const double pillDenseHeight = 24;
  static const double spineStationMinHeight = 56;
  static const double spineBadgeSize = 24;
  static const double progressDefaultHeight = 6;
  static const double focusRingWidth = 2;
  static const double focusRingOffset = 2;

  // Widths (pit values retained)
  static const double widthContent = 720;
  static const double widthForm = 560;
  static const double widthBoard = 1120;
  static const double widthJobFocus = 760;
  static const double widthDetailAside = 340;
  static const double widthRail = 96;

  // Breakpoints → TorqueTokens
  static const double bpMedium = TorqueTokens.bpMedium;
  static const double bpExpanded = TorqueTokens.bpExpanded;
  static const double bpLarge = TorqueTokens.bpLarge;

  // Motion → TorqueTokens (router-facing)
  static const Duration motionFast = TorqueTokens.motionFast;
  static const Duration motionBase = TorqueTokens.motionBase;
  static const Duration motionSlow = TorqueTokens.motionSlow;
  static const Curve easeEnter = TorqueTokens.easeEnter;
  static const Curve easeExit = TorqueTokens.easeExit;
  static const double pressScale = TorqueTokens.pressScale;
}
