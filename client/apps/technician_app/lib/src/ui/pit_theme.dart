import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/pit_tokens.dart';

enum PitTone { neutral, info, success, warning, danger, critical }

class PitColors {
  const PitColors({
    required this.canvas,
    required this.surface,
    required this.surfaceMuted,
    required this.surfaceSunken,
    required this.border,
    required this.borderStrong,
    required this.ink,
    required this.ink2,
    required this.ink3,
    required this.inverse,
    required this.onInverse,
    required this.accent,
    required this.accentPressed,
    required this.accentSubtle,
    required this.onAccent,
    required this.focus,
    required this.scrim,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceMuted;
  final Color surfaceSunken;
  final Color border;
  final Color borderStrong;
  final Color ink;
  final Color ink2;
  final Color ink3;
  final Color inverse;
  final Color onInverse;
  final Color accent;
  final Color accentPressed;
  final Color accentSubtle;
  final Color onAccent;
  final Color focus;
  final Color scrim;

  static const PitColors light = PitColors(
    canvas: PitTokens.canvas,
    surface: PitTokens.surface,
    surfaceMuted: PitTokens.surfaceMuted,
    surfaceSunken: PitTokens.surfaceSunken,
    border: PitTokens.border,
    borderStrong: PitTokens.borderStrong,
    ink: PitTokens.ink,
    ink2: PitTokens.ink2,
    ink3: PitTokens.ink3,
    inverse: PitTokens.inverse,
    onInverse: PitTokens.onInverse,
    accent: PitTokens.accent,
    accentPressed: PitTokens.accentPressed,
    accentSubtle: PitTokens.accentSubtle,
    onAccent: PitTokens.onAccent,
    focus: PitTokens.focus,
    scrim: PitTokens.scrim,
  );
}

class PitToneColors {
  const PitToneColors();

  (Color fg, Color bg) pair(PitTone tone) => switch (tone) {
        PitTone.neutral => (PitTokens.neutralFg, PitTokens.neutralBg),
        PitTone.info => (PitTokens.infoFg, PitTokens.infoBg),
        PitTone.success => (PitTokens.successFg, PitTokens.successBg),
        PitTone.warning => (PitTokens.warningFg, PitTokens.warningBg),
        PitTone.danger => (PitTokens.dangerFg, PitTokens.dangerBg),
        PitTone.critical => (PitTokens.criticalFg, PitTokens.criticalBg),
      };
}

class PitTextStyles {
  const PitTextStyles({
    required this.heroNumeral,
    required this.display,
    required this.page,
    required this.section,
    required this.title,
    required this.body,
    required this.bodySm,
    required this.meta,
    required this.eyebrow,
    required this.button,
  });

  final TextStyle heroNumeral;
  final TextStyle display;
  final TextStyle page;
  final TextStyle section;
  final TextStyle title;
  final TextStyle body;
  final TextStyle bodySm;
  final TextStyle meta;
  final TextStyle eyebrow;
  final TextStyle button;

  factory PitTextStyles.fromBase(TextStyle base) {
    const tabular = <FontFeature>[FontFeature.tabularFigures()];
    TextStyle make(
      double size,
      double height,
      FontWeight weight,
      double tracking, {
      Color color = PitTokens.ink,
    }) =>
        base.copyWith(
          fontSize: size,
          height: height / size,
          fontWeight: weight,
          letterSpacing: tracking,
          color: color,
          fontFeatures: tabular,
        );

    return PitTextStyles(
      heroNumeral: make(44, 44, FontWeight.w800, -1.0),
      display: make(34, 40, FontWeight.w800, -0.8),
      page: make(26, 32, FontWeight.w800, -0.5),
      section: make(18, 24, FontWeight.w700, -0.2),
      title: make(16, 22, FontWeight.w700, -0.1),
      body: make(15, 22, FontWeight.w500, -0.1),
      bodySm: make(13, 19, FontWeight.w500, 0),
      meta: make(12.5, 17, FontWeight.w500, 0.1, color: PitTokens.ink3),
      eyebrow: make(11, 14, FontWeight.w700, 0.9, color: PitTokens.ink3),
      button: make(16, 20, FontWeight.w700, -0.1),
    );
  }
}

class PitSpace {
  const PitSpace();
  double get s4 => PitTokens.s4;
  double get s8 => PitTokens.s8;
  double get s12 => PitTokens.s12;
  double get s16 => PitTokens.s16;
  double get s20 => PitTokens.s20;
  double get s24 => PitTokens.s24;
  double get s32 => PitTokens.s32;
  double get s40 => PitTokens.s40;
  double get s56 => PitTokens.s56;
}

class PitRadius {
  const PitRadius();
  double get plate => PitTokens.radiusPlate;
  double get control => PitTokens.radiusControl;
  double get card => PitTokens.radiusCard;
  double get sheet => PitTokens.radiusSheet;
  double get pill => PitTokens.radiusPill;
}

class PitSizes {
  const PitSizes();
  double get topBar => PitTokens.topBarHeight;
  double get primary => PitTokens.primaryHeight;
  double get secondary => PitTokens.secondaryHeight;
  double get iconTarget => PitTokens.iconTarget;
  double get field => PitTokens.fieldHeight;
  double get listRow => PitTokens.listRowHeight;
  double get agendaRow => PitTokens.agendaRowHeight;
  double get dock => PitTokens.dockHeight;
  double get bottomBar => PitTokens.bottomBarHeight;
}

class PitMotion {
  const PitMotion();
  Duration fast(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : PitTokens.motionFast;
  Duration base(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : PitTokens.motionBase;
  Duration slow(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : PitTokens.motionSlow;
  Curve get enter => PitTokens.easeEnter;
  Curve get exit => PitTokens.easeExit;
  double get pressScale => PitTokens.pressScale;
}

class PitTheme extends ThemeExtension<PitTheme> {
  const PitTheme({
    required this.colors,
    required this.type,
    required this.space,
    required this.radius,
    required this.sizes,
    required this.motion,
    required this.tones,
  });

  final PitColors colors;
  @override
  final PitTextStyles type;
  final PitSpace space;
  final PitRadius radius;
  final PitSizes sizes;
  final PitMotion motion;
  final PitToneColors tones;

  factory PitTheme.from(ThemeData base) {
    final bodyBase = base.textTheme.bodyMedium ?? const TextStyle();
    return PitTheme(
      colors: PitColors.light,
      type: PitTextStyles.fromBase(bodyBase),
      space: const PitSpace(),
      radius: const PitRadius(),
      sizes: const PitSizes(),
      motion: const PitMotion(),
      tones: const PitToneColors(),
    );
  }

  @override
  PitTheme copyWith({
    PitColors? colors,
    PitTextStyles? type,
    PitSpace? space,
    PitRadius? radius,
    PitSizes? sizes,
    PitMotion? motion,
    PitToneColors? tones,
  }) {
    return PitTheme(
      colors: colors ?? this.colors,
      type: type ?? this.type,
      space: space ?? this.space,
      radius: radius ?? this.radius,
      sizes: sizes ?? this.sizes,
      motion: motion ?? this.motion,
      tones: tones ?? this.tones,
    );
  }

  @override
  PitTheme lerp(covariant ThemeExtension<PitTheme>? other, double t) =>
      t < 0.5 ? this : (other is PitTheme ? other : this);
}

extension PitThemeX on BuildContext {
  PitTheme get pit =>
      Theme.of(this).extension<PitTheme>() ?? PitTheme.from(Theme.of(this));
}

ThemeData buildPitTheme(ThemeData base) {
  return base.copyWith(
    scaffoldBackgroundColor: PitTokens.canvas,
    extensions: [
      ...base.extensions.values,
      PitTheme.from(base),
    ],
  );
}
