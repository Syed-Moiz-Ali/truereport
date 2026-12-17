import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tokens.dart';
import 'workshop_tokens.dart';

/// Platform default brand values (M4-white-label §C, mirrored by the
/// server's effective block in M4-02): TrueReport emerald.
const String platformBrandName = 'TrueReport';
const Color platformBrandPrimary = Color(0xFF006C49);
const Color platformBrandAccent = Color(0xFF006C49);

/// One organisation's effective brand profile.
///
/// Parsed from the M4-02 `GET /api/v1/org/branding` payload (the `effective`
/// block carries the renderable values with platform defaults filled in) and
/// cached locally by the apps for offline starts.
@immutable
class OrgBrand {
  const OrgBrand({
    required this.brandName,
    this.primary,
    this.accent,
    this.supportEmail,
    this.logoUrl,
  });

  final String brandName;
  final Color? primary;
  final Color? accent;
  final String? supportEmail;
  final String? logoUrl;

  /// True when nothing differs from the platform default look, so the kit
  /// theme must be returned untouched (unbranded = zero diff, §G.2).
  bool get isPlatformDefault =>
      brandName == platformBrandName &&
      (primary == null || primary == platformBrandPrimary) &&
      (accent == null || accent == platformBrandAccent);

  /// Parses the server payload (prefers the `effective` block) or a flat
  /// cached map. Returns null when no brand field is readable.
  static OrgBrand? fromJson(Map<String, dynamic> json) {
    final effective = json['effective'];
    final source = effective is Map ? effective.cast<String, dynamic>() : json;
    final name = _text(source['brandName']);
    final primary = parseHexColor(source['primaryColor']);
    final accent = parseHexColor(source['accentColor']);
    final supportEmail = _text(source['supportEmail']);
    final logoUrl = _text(json['logoUrl']);
    if (name == null &&
        primary == null &&
        accent == null &&
        supportEmail == null) {
      return null;
    }
    return OrgBrand(
      brandName: name ?? platformBrandName,
      primary: primary,
      accent: accent,
      supportEmail: supportEmail,
      logoUrl: logoUrl,
    );
  }

  /// Flat shape for the local cache; [fromJson] reads it back.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'brandName': brandName,
    if (primary != null) 'primaryColor': hexOf(primary!),
    if (accent != null) 'accentColor': hexOf(accent!),
    if (supportEmail != null) 'supportEmail': supportEmail,
    if (logoUrl != null) 'logoUrl': logoUrl,
  };

  @override
  bool operator ==(Object other) =>
      other is OrgBrand &&
      other.brandName == brandName &&
      other.primary == primary &&
      other.accent == accent &&
      other.supportEmail == supportEmail &&
      other.logoUrl == logoUrl;

  @override
  int get hashCode =>
      Object.hash(brandName, primary, accent, supportEmail, logoUrl);
}

String? _text(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

final RegExp _hexPattern = RegExp(r'^#?([0-9a-fA-F]{6})$');

/// `#RRGGBB` (or bare `RRGGBB`) to an opaque [Color]; null when unreadable.
Color? parseHexColor(Object? value) {
  if (value is! String) return null;
  final match = _hexPattern.firstMatch(value.trim());
  if (match == null) return null;
  return Color(0xFF000000 | int.parse(match.group(1)!, radix: 16));
}

/// `#RRGGBB` for the local cache (the server's wire format).
String hexOf(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// WCAG contrast math shared by the branding engine.
///
/// The server already validates brand colours (M4-02 §E), but the client
/// re-guards every value it renders: a stale cache, a hand-edited payload or
/// a future accent slot must never put unreadable text on a brand fill.
abstract final class BrandContrast {
  /// AA for normal text.
  static const double minText = 4.5;

  /// AA for large text / non-text UI.
  static const double minUi = 3.0;

  static double ratio(Color a, Color b) {
    final first = luminance(a);
    final second = luminance(b);
    final lighter = math.max(first, second);
    final darker = math.min(first, second);
    return (lighter + 0.05) / (darker + 0.05);
  }

  static double luminance(Color color) =>
      0.2126 * _linear(color.r) +
      0.7152 * _linear(color.g) +
      0.0722 * _linear(color.b);

  static double _linear(double channel) => channel <= 0.03928
      ? channel / 12.92
      : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();

  /// The safer of white/black for text on [background]. Best-of is always
  /// >= 4.58:1 for any colour, so AA is guaranteed either way.
  static Color onColor(Color background) =>
      ratio(background, Colors.white) >= ratio(background, Colors.black)
      ? Colors.white
      : Colors.black;

  /// Text on a primary fill is safe when white reaches AA (§E).
  static bool isTextSafe(Color color) => ratio(color, Colors.white) >= minText;

  /// Large/UI use is safe when the colour clears 3:1 against BOTH white and
  /// black (the server's only non-vacuous reading of §E, M4-02).
  static bool isUiSafe(Color color) =>
      ratio(color, Colors.white) >= minUi &&
      ratio(color, Colors.black) >= minUi;

  /// Quiet brand surface: a 12% tint over white.
  static Color containerOf(Color color) =>
      Color.alphaBlend(color.withValues(alpha: 0.12), Colors.white);

  /// Text variant of [color] that clears AA on [containerOf].
  static Color onContainerOf(Color color) {
    final container = containerOf(color);
    var candidate = color;
    for (
      var step = 0;
      step < 20 && ratio(candidate, container) < minText;
      step += 1
    ) {
      candidate = Color.lerp(candidate, Colors.black, 0.1)!;
    }
    return candidate;
  }

  /// Pressed/hover variant of an action colour.
  static Color hoverOf(Color color) => Color.lerp(color, Colors.black, 0.15)!;
}

/// Merges an organisation's brand into the kit tokens at runtime.
///
/// This is the M4-03 engine behind [AppBrandColors]: it only overrides the
/// existing token slots, never introduces a second design language, and
/// keeps the kit's structure (type, spacing, radii, states) untouched.
abstract final class BrandTheme {
  /// Returns [base] with [brand]'s colours applied.
  ///
  /// [base] is returned as the identical instance when there is nothing
  /// safe to apply: no brand, the platform default, or every colour failing
  /// the contrast guard. Unbranded organisations therefore render today's
  /// kit exactly (§G.2).
  static ThemeData apply(ThemeData base, OrgBrand? brand) {
    if (brand == null || brand.isPlatformDefault) return base;

    final primary = _safePrimary(brand.primary);
    final accent = _safeAccent(brand.accent);
    if (primary == null && accent == null) return base;

    final kitBrand = base.extension<AppBrandColors>();
    final kitWorkshop = base.extension<WorkshopTokens>();
    final scheme = base.colorScheme;

    final nextBrand = kitBrand == null
        ? null
        : _brandColors(kitBrand, primary: primary, accent: accent);
    final nextWorkshop = kitWorkshop == null || primary == null
        ? null
        : _workshopTokens(kitWorkshop, primary);

    final extensions = Map<Object, ThemeExtension<dynamic>>.of(base.extensions);
    if (nextBrand != null) extensions[AppBrandColors] = nextBrand;
    if (nextWorkshop != null) extensions[WorkshopTokens] = nextWorkshop;

    return base.copyWith(
      colorScheme: scheme.copyWith(
        primary: primary,
        onPrimary: primary == null ? null : BrandContrast.onColor(primary),
        primaryContainer: primary == null
            ? null
            : BrandContrast.containerOf(primary),
        onPrimaryContainer: primary == null
            ? null
            : BrandContrast.onContainerOf(primary),
        secondary: accent,
        onSecondary: accent == null ? null : BrandContrast.onColor(accent),
        secondaryContainer: accent == null
            ? null
            : BrandContrast.containerOf(accent),
        onSecondaryContainer: accent == null
            ? null
            : BrandContrast.onContainerOf(accent),
      ),
      extensions: extensions.values,
    );
  }

  /// The platform default is not an override: keeping the kit token is what
  /// makes the default org pixel-identical. Unreadable colours are dropped
  /// the same way, one token family at a time.
  static Color? _safePrimary(Color? color) {
    if (color == null || color == platformBrandPrimary) return null;
    return BrandContrast.isTextSafe(color) ? color : null;
  }

  static Color? _safeAccent(Color? color) {
    if (color == null || color == platformBrandAccent) return null;
    return BrandContrast.isUiSafe(color) ? color : null;
  }

  static AppBrandColors _brandColors(
    AppBrandColors kit, {
    Color? primary,
    Color? accent,
  }) {
    var next = kit;
    if (primary != null) {
      final onPrimary = BrandContrast.onColor(primary);
      next = next.copyWith(
        ink: primary,
        fill: primary,
        onFill: onPrimary,
        largeFill: primary,
        onLargeFill: onPrimary,
      );
    }
    if (accent != null) {
      next = next.copyWith(
        container: BrandContrast.containerOf(accent),
        onContainer: BrandContrast.onContainerOf(accent),
      );
    }
    return next;
  }

  static WorkshopTokens _workshopTokens(WorkshopTokens kit, Color primary) {
    return kit.copyWith(
      accent: primary,
      accentHover: BrandContrast.hoverOf(primary),
      accentSoft: BrandContrast.containerOf(primary),
      onAccent: BrandContrast.onColor(primary),
      focus: primary,
    );
  }
}
