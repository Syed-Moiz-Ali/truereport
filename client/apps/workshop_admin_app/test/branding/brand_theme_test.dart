import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';

/// A contrast-safe sample brand: blue action, amber highlight.
const OrgBrand _brand = OrgBrand(
  brandName: 'Al Rashid Motors',
  primary: Color(0xFF1D4ED8),
  accent: Color(0xFFB45309),
);

/// Fails the 4.5:1 text-on-primary guard (yellow on white is ~1.2:1).
const Color _unsafePrimary = Color(0xFFFFD400);

/// Fails the 3:1 UI guard against white (passes against black).
const Color _unsafeAccent = Color(0xFFFFD400);

void main() {
  final ThemeData kit = wsTheme();

  test('unbranded returns the kit theme unchanged (identical)', () {
    expect(identical(BrandTheme.apply(kit, null), kit), isTrue);
  });

  test('platform-default payload is not a brand override', () {
    final brand = OrgBrand.fromJson(<String, dynamic>{
      'organisationId': 'org-1',
      'brandName': null,
      'primaryColor': null,
      'accentColor': null,
      'supportEmail': null,
      'hasLogo': false,
      'logoUrl': null,
      'effective': <String, dynamic>{
        'brandName': 'TrueReport',
        'primaryColor': '#006C49',
        'accentColor': '#006C49',
        'supportEmail': null,
      },
    });
    expect(brand, isNotNull);
    expect(brand!.isPlatformDefault, isTrue);
    expect(identical(BrandTheme.apply(kit, brand), kit), isTrue);
  });

  test('parses the effective block over nullable stored fields', () {
    final brand = OrgBrand.fromJson(<String, dynamic>{
      'organisationId': 'org-1',
      'brandName': null,
      'primaryColor': null,
      'accentColor': null,
      'supportEmail': null,
      'hasLogo': true,
      'logoUrl': '/api/v1/org/branding/logo',
      'effective': <String, dynamic>{
        'brandName': 'Gulf Fleet',
        'primaryColor': '#1d4ed8',
        'accentColor': '#B45309',
        'supportEmail': 'care@gulffleet.ae',
      },
    });
    expect(brand, isNotNull);
    expect(brand!.brandName, 'Gulf Fleet');
    expect(brand.primary, const Color(0xFF1D4ED8));
    expect(brand.accent, const Color(0xFFB45309));
    expect(brand.supportEmail, 'care@gulffleet.ae');
    expect(brand.logoUrl, '/api/v1/org/branding/logo');
  });

  test('cache round-trip keeps the brand', () {
    final decoded = OrgBrand.fromJson(_brand.toJson());
    expect(decoded, _brand);
  });

  test('primary maps the action family with AA text on fill', () {
    final themed = BrandTheme.apply(kit, _brand);
    final brand = themed.extension<AppBrandColors>()!;
    expect(brand.ink, _brand.primary);
    expect(brand.fill, _brand.primary);
    expect(brand.largeFill, _brand.primary);
    expect(
      BrandContrast.ratio(brand.onFill, _brand.primary!),
      greaterThanOrEqualTo(4.5),
    );
    expect(themed.colorScheme.primary, _brand.primary);
    expect(themed.colorScheme.onPrimary, brand.onFill);

    final ws = themed.extension<WorkshopTokens>()!;
    expect(ws.accent, _brand.primary);
    expect(ws.onAccent, brand.onFill);
    expect(
      BrandContrast.ratio(ws.onAccent, ws.accent),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      BrandContrast.ratio(ws.accentSoft, ws.accent),
      greaterThanOrEqualTo(1.0),
    );
  });

  test('accent maps the highlight family with UI contrast', () {
    final themed = BrandTheme.apply(kit, _brand);
    final brand = themed.extension<AppBrandColors>()!;
    expect(themed.colorScheme.secondary, _brand.accent);
    expect(brand.container, BrandContrast.containerOf(_brand.accent!));
    expect(
      BrandContrast.ratio(brand.onContainer, brand.container),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      BrandContrast.ratio(themed.colorScheme.secondary, Colors.white),
      greaterThanOrEqualTo(3.0),
    );
    expect(
      BrandContrast.ratio(themed.colorScheme.secondary, Colors.black),
      greaterThanOrEqualTo(3.0),
    );
  });

  test('unsafe primary falls back to the kit token', () {
    final themed = BrandTheme.apply(
      kit,
      const OrgBrand(brandName: 'Low Contrast', primary: _unsafePrimary),
    );
    final brand = themed.extension<AppBrandColors>()!;
    final kitBrand = kit.extension<AppBrandColors>()!;
    expect(brand.ink, kitBrand.ink);
    expect(brand.fill, kitBrand.fill);
    expect(themed.colorScheme.primary, kit.colorScheme.primary);
    expect(
      themed.extension<WorkshopTokens>()!.accent,
      kit.extension<WorkshopTokens>()!.accent,
    );
  });

  test('unsafe accent falls back while a safe primary still applies', () {
    final themed = BrandTheme.apply(
      kit,
      const OrgBrand(
        brandName: 'Mixed',
        primary: Color(0xFF1D4ED8),
        accent: _unsafeAccent,
      ),
    );
    final brand = themed.extension<AppBrandColors>()!;
    final kitBrand = kit.extension<AppBrandColors>()!;
    expect(brand.ink, const Color(0xFF1D4ED8));
    expect(brand.container, kitBrand.container);
    expect(themed.colorScheme.secondary, kit.colorScheme.secondary);
  });

  test('every unsafe colour returns the kit theme unchanged (identical)', () {
    const brand = OrgBrand(
      brandName: 'Unreadable',
      primary: _unsafePrimary,
      accent: _unsafeAccent,
    );
    expect(identical(BrandTheme.apply(kit, brand), kit), isTrue);
  });

  test('accepted brands always keep readable text on the action fill', () {
    const candidates = <Color>[
      Color(0xFF1D4ED8),
      Color(0xFF7C3AED),
      Color(0xFFB42318),
      Color(0xFF006C49),
      Color(0xFF475569),
    ];
    for (final color in candidates) {
      final themed = BrandTheme.apply(
        kit,
        OrgBrand(brandName: 'Brand', primary: color),
      );
      final brand = themed.extension<AppBrandColors>()!;
      expect(
        BrandContrast.ratio(brand.onFill, brand.fill),
        greaterThanOrEqualTo(4.5),
        reason: 'onFill must be AA on $color',
      );
      expect(
        BrandContrast.ratio(brand.onContainer, brand.container),
        greaterThanOrEqualTo(4.5),
        reason: 'onContainer must be AA on the $color container',
      );
    }
  });
}
