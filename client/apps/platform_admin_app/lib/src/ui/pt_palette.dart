import 'package:flutter/material.dart';

/// "Control Room" palette for Platform Admin: cool slate-white canvas,
/// crisp white surfaces, 1 px hairline borders, and a single emerald accent
/// (with blue reserved for charts).
abstract final class PtPalette {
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
  static const Color info = Color(0xFF1D4ED8);
  static const Color infoSoft = Color(0xFFE9EEFC);

  static const Color focus = accent;

  static const List<BoxShadow> lift1 = <BoxShadow>[
    BoxShadow(
      offset: Offset(0, 1),
      blurRadius: 2,
      color: Color(0x14171A18),
    ),
    BoxShadow(
      offset: Offset(0, 8),
      blurRadius: 20,
      color: Color(0x14171A18),
    ),
  ];

  static const List<BoxShadow> lift2 = <BoxShadow>[
    BoxShadow(
      offset: Offset(0, 16),
      blurRadius: 40,
      color: Color(0x1A171A18),
    ),
  ];

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[accent, accentHover],
  );
}
