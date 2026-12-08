import 'package:flutter/material.dart';

/// "The Bench" app-side palette: crisp white page canvas, neutral stone
/// secondary surfaces, soft depth, and single emerald accent.
abstract final class WsPalette {
  static const Color page = Color(0xFFFFFFFF);
  static const Color canvas = Color(0xFFF4F5F3);
  static const Color rail = Color(0xFFFBFCFB);
  static const Color card = Color(0xFFFFFFFF);
  static const Color sunken = Color(0xFFF6F7F5);
  static const Color track = Color(0xFFECEFEC);
  static const Color border = Color(0xFFE9ECE9);

  static const Color ink = Color(0xFF171A18);
  static const Color muted = Color(0xFF6C716D);

  static const Color accent = Color(0xFF006C49);
  static const Color accentHover = Color(0xFF00583C);
  static const Color accentSoft = Color(0xFFE3F1EA);
  static const Color onAccent = Color(0xFFFFFFFF);

  static const Color warning = Color(0xFFB45309);
  static const Color warningSoft = Color(0xFFFDF1E3);
  static const Color danger = Color(0xFFB42318);
  static const Color dangerSoft = Color(0xFFFDECEA);
  static const Color success = Color(0xFF15803D);
  static const Color successSoft = Color(0xFFE9F5EE);

  static const Color focus = accent;

  static const List<BoxShadow> lift1 = <BoxShadow>[
    BoxShadow(
      offset: Offset(0, 1),
      blurRadius: 2,
      color: Color(0x141C201C),
    ),
    BoxShadow(
      offset: Offset(0, 8),
      blurRadius: 20,
      color: Color(0x141C201C),
    ),
  ];

  static const List<BoxShadow> lift2 = <BoxShadow>[
    BoxShadow(
      offset: Offset(0, 16),
      blurRadius: 40,
      color: Color(0x1A1C201C),
    ),
  ];

  static const List<BoxShadow> liftPressed = <BoxShadow>[];

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[accent, accentHover],
  );
}
