import 'package:flutter/material.dart';

/// Torque palette (docs/redesign/technician/DESIGN.md) — the ONLY file in
/// lib/ allowed to contain raw hex. One signal colour (amber = needs you),
/// green = done/approved, red = destructive/blocked, everything else ink.
///
/// Neutral values carry the warm pit paper family forward so not-yet-
/// rebuilt pit screens stay pixel-stable while they migrate (T2+).
/// `legacy*` members exist only for the PitTokens compatibility aliases
/// in ../pit_tokens.dart and die with the pit kit.
abstract final class TorquePalette {
  // Surfaces
  static const Color canvas = Color(0xFFF5F4EF);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFFBFAF6);
  static const Color surfaceSunken = Color(0xFFEFEEE7);

  // Ink + borders
  static const Color ink = Color(0xFF14160F);
  static const Color ink2 = Color(0xFF565B52);
  static const Color ink3 = Color(0xFF63685F);
  static const Color border = Color(0xFFE3E1D8);
  static const Color borderStrong = Color(0xFFCFCCC1);
  static const Color inverse = Color(0xFF1B1E18);
  static const Color onInverse = Color(0xFFF7F6F1);

  // Signal (amber): needs you — pending, queued, conflict, required.
  static const Color signal = Color(0xFFB45309);
  static const Color signalStrong = Color(0xFF92400E);
  static const Color signalSoft = Color(0xFFFBF0DC);
  static const Color onSignal = Color(0xFFFFFFFF);

  // Done (green): completed, approved, synced.
  static const Color done = Color(0xFF1F6B45);
  static const Color doneSoft = Color(0xFFE6F3EC);
  static const Color onDone = Color(0xFFFFFFFF);

  // Danger (red): destructive or blocked only.
  static const Color danger = Color(0xFFA3231F);
  static const Color dangerSoft = Color(0xFFFBE9E7);
  static const Color onDanger = Color(0xFFFFFFFF);
  static const Color dangerFg = danger;
  static const Color dangerBg = dangerSoft;

  // Status pairs carried from pit (legacy screens until T2+).
  static const Color neutralFg = Color(0xFF3F4A54);
  static const Color neutralBg = Color(0xFFEDF1F3);
  static const Color infoFg = Color(0xFF1D5C8A);
  static const Color infoBg = Color(0xFFE5F0F8);
  static const Color warningFg = Color(0xFF8A5A00);
  static const Color warningBg = Color(0xFFFFF4D6);
  static const Color criticalFg = Color(0xFF7F1D1D);
  static const Color criticalBg = Color(0xFFF7DADA);

  // Chrome
  static const Color focus = signal;
  static const Color scrim = Color(0x6614160F);
  static const Color transparent = Color(0x00000000);

  // Legacy pit accent (emerald) — only for PitTokens aliases; Torque
  // primaries use `signal`, never these.
  static const Color legacyAccent = Color(0xFF006C49);
  static const Color legacyAccentPressed = Color(0xFF00553A);
  static const Color legacyAccentSubtle = Color(0xFFE8F1EC);
  static const Color legacyFocus = Color(0xFF0B63CE);

  /// Legacy dark island for photo markup (deleted pit_dark.dart, T1).
  /// Torque is light-only; this exists solely so the not-yet-rebuilt
  /// photo markup screen (T4) keeps compiling without raw hex.
  static const Color fieldworkDarkCanvas = Color(0xFF0B0F14);
  static const Color fieldworkDarkBar = Color(0xFF11161D);
  static const Color fieldworkDarkElevated = Color(0x1FFFFFFF);
  static const Color fieldworkDarkStroke = Color(0x29FFFFFF);
  static const Color fieldworkDarkText = Color(0xFFFFFFFF);
  static const Color fieldworkDarkTextMuted = Color(0xB3FFFFFF);
  static const Color fieldworkDarkTextDisabled = Color(0x40FFFFFF);
  static const Color fieldworkDarkFill = Color(0x29FFFFFF);
  static const Color fieldworkDarkFillStrong = Color(0x3DFFFFFF);
}
