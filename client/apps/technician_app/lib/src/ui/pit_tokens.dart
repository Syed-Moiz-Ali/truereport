import 'package:flutter/material.dart';

import 'torque/torque_palette.dart';
import 'torque/torque_tokens.dart';

/// Compatibility aliases over the Torque kit (T1).
///
/// The router (no-touch) reads [motionSlow]/[motionBase]/[easeEnter]/
/// [easeExit] from here, and not-yet-rebuilt pit screens read the colour
/// and size members. All values delegate to Torque tokens — this file
/// contains no raw hex. Members die with their last pit consumer (T2+).
final class PitTokens {
  const PitTokens._();

  // Colours → TorquePalette (legacy accent/focus kept for pit screens:
  // Torque primaries use signal amber, never legacyAccent).
  static const Color canvas = TorquePalette.canvas;
  static const Color surface = TorquePalette.surface;
  static const Color surfaceMuted = TorquePalette.surfaceMuted;
  static const Color surfaceSunken = TorquePalette.surfaceSunken;
  static const Color border = TorquePalette.border;
  static const Color borderStrong = TorquePalette.borderStrong;
  static const Color ink = TorquePalette.ink;
  static const Color ink2 = TorquePalette.ink2;
  static const Color ink3 = TorquePalette.ink3;
  static const Color inverse = TorquePalette.inverse;
  static const Color onInverse = TorquePalette.onInverse;
  static const Color accent = TorquePalette.legacyAccent;
  static const Color accentPressed = TorquePalette.legacyAccentPressed;
  static const Color accentSubtle = TorquePalette.legacyAccentSubtle;
  static const Color onAccent = TorquePalette.onSignal;
  static const Color focus = TorquePalette.legacyFocus;
  static const Color scrim = TorquePalette.scrim;
  static const Color neutralFg = TorquePalette.neutralFg;
  static const Color neutralBg = TorquePalette.neutralBg;
  static const Color infoFg = TorquePalette.infoFg;
  static const Color infoBg = TorquePalette.infoBg;
  static const Color successFg = TorquePalette.done;
  static const Color successBg = TorquePalette.doneSoft;
  static const Color warningFg = TorquePalette.warningFg;
  static const Color warningBg = TorquePalette.warningBg;
  static const Color dangerFg = TorquePalette.dangerFg;
  static const Color dangerBg = TorquePalette.dangerBg;
  static const Color criticalFg = TorquePalette.criticalFg;
  static const Color criticalBg = TorquePalette.criticalBg;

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
