import 'package:flutter/material.dart';

/// Torque palette (docs/redesign/technician/DESIGN.md § Palette, re-frozen
/// at T1.1) — the shared product-family values, identical to Platform
/// Admin's PtPalette. This file is the ONLY place in lib/ allowed to
/// contain raw hex besides the legacy holdout in ../pit_tokens.dart
/// (which dies with the last pit screen).
///
/// Accent rule: emerald is the primary action colour; amber (`warning`)
/// is state only ("needs you"); green (`success`) only for done/approved;
/// red (`danger`) only for destructive/blocked.
///
/// Compat aliases (surface/ink2/signal/done/…) keep T1 Torque consumers
/// compiling while screens migrate to family names.
abstract final class TorquePalette {
  static const Color canvas = Color(0xFFF6F7F8);
  static const Color card = Color(0xFFFFFFFF);
  static const Color rail = Color(0xFFFBFCFC);
  static const Color sunken = Color(0xFFF1F3F2);
  static const Color track = Color(0xFFECEFEE);
  static const Color border = Color(0xFFE7EAE9);

  static const Color ink = Color(0xFF171A18);
  static const Color muted = Color(0xFF69706C);

  static const Color accent = Color(0xFF006C49);
  static const Color accentHover = Color(0xFF00583C);
  static const Color accentSoft = Color(0xFFE7F2EC);
  static const Color onAccent = Color(0xFFFFFFFF);

  static const Color success = Color(0xFF15803D);
  static const Color successSoft = Color(0xFFE9F5EE);
  static const Color warning = Color(0xFFB45309);
  static const Color warningSoft = Color(0xFFFDF1E3);
  static const Color danger = Color(0xFFB42318);
  static const Color dangerSoft = Color(0xFFFDECEA);

  static const Color focus = accent;
  static const Color primaryHighlight = Color(0x2EFFFFFF);
  static const Color scrim = Color(0x5215181A);
  static const Color transparent = Color(0x00000000);

  static const List<BoxShadow> lift1 = <BoxShadow>[
    BoxShadow(offset: Offset(0, 1), blurRadius: 2, color: Color(0x14171A18)),
    BoxShadow(offset: Offset(0, 8), blurRadius: 20, color: Color(0x14171A18)),
  ];

  static const List<BoxShadow> lift2 = <BoxShadow>[
    BoxShadow(offset: Offset(0, 16), blurRadius: 40, color: Color(0x1A171A18)),
  ];

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[accent, accentHover],
  );

  // --- Compat aliases for T1 Torque consumers (family values) ---
  static const Color surface = card;
  static const Color surfaceMuted = rail;
  static const Color surfaceSunken = sunken;
  static const Color ink2 = muted;
  static const Color ink3 = muted;
  static const Color borderStrong = track;
  static const Color signal = warning;
  static const Color signalStrong = warning;
  static const Color signalSoft = warningSoft;
  static const Color onSignal = onAccent;
  static const Color done = success;
  static const Color doneSoft = successSoft;
  static const Color onDone = onAccent;
  static const Color onDanger = onAccent;
  static const Color dangerFg = danger;
  static const Color dangerBg = dangerSoft;
}
