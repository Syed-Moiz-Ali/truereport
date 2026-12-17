import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const OrgBrand _brand = OrgBrand(
  brandName: 'Gulf Fleet',
  primary: Color(0xFF1D4ED8),
  logoUrl: '/api/v1/public/branding/logo?slug=gulf',
);

class _FixedOrgBrand extends OrgBrandController {
  _FixedOrgBrand(this._brand);

  final OrgBrand? _brand;

  @override
  OrgBrand? build() => _brand;
}

ProviderContainer _container({
  String host = 'gulf.example.com',
  required OrgBrandCache cache,
  required Future<OrgBrand?> Function(String slug) fetch,
  OrgBrand? signedInBrand,
}) {
  final container = ProviderContainer(
    overrides: [
      appHostProvider.overrideWithValue(host),
      orgBrandCacheProvider.overrideWithValue(cache),
      tenantBrandFetcherProvider.overrideWithValue(fetch),
      if (signedInBrand != null)
        orgBrandProvider.overrideWith(() => _FixedOrgBrand(signedInBrand)),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('the platform host resolves no tenant and never fetches', () async {
    var fetches = 0;
    final container = _container(
      host: 'example.com',
      cache: OrgBrandCache.memory(),
      fetch: (String slug) async {
        fetches += 1;
        return _brand;
      },
    );
    expect(container.read(tenantBrandProvider), isNull);
    await container.read(tenantBrandSeedProvider.future);
    expect(fetches, 0);
    expect(container.read(tenantBrandProvider), isNull);
  });

  test('a subdomain host fetches, applies and caches its brand', () async {
    final slugs = <String>[];
    final cache = OrgBrandCache.memory();
    final container = _container(
      cache: cache,
      fetch: (String slug) async {
        slugs.add(slug);
        return _brand;
      },
    );
    expect(container.read(tenantBrandProvider), isNull);
    await container.read(tenantBrandSeedProvider.future);
    expect(slugs, <String>['gulf']);
    expect(container.read(tenantBrandProvider), _brand);
    expect(cache.read(tenantBrandCacheKey('gulf')), _brand);
  });

  test('an offline start keeps the cached brand', () async {
    final cache = OrgBrandCache.memory(<String, OrgBrand>{
      tenantBrandCacheKey('gulf'): _brand,
    });
    final container = _container(
      cache: cache,
      fetch: (String slug) async => throw StateError('offline'),
    );
    expect(container.read(tenantBrandProvider), _brand);
    await container.read(tenantBrandSeedProvider.future);
    expect(container.read(tenantBrandProvider), _brand);
  });

  test('an unknown slug keeps the platform default look', () async {
    final container = _container(
      cache: OrgBrandCache.memory(),
      fetch: (String slug) async => const OrgBrand(
        brandName: platformBrandName,
        primary: platformBrandPrimary,
        accent: platformBrandAccent,
      ),
    );
    await container.read(tenantBrandSeedProvider.future);
    expect(container.read(tenantBrandProvider)!.isPlatformDefault, isTrue);
  });

  test('a late response for another slug is ignored', () async {
    final cache = OrgBrandCache.memory();
    final container = _container(
      cache: cache,
      fetch: (String slug) async => _brand,
    );
    container.read(tenantBrandProvider.notifier).apply('other', _brand);
    expect(container.read(tenantBrandProvider), isNull);
    expect(cache.read(tenantBrandCacheKey('other')), isNull);
  });

  test('the signed-in organisation wins over the host tenant', () async {
    const orgBrand = OrgBrand(brandName: 'Signed In Org');
    final container = _container(
      cache: OrgBrandCache.memory(<String, OrgBrand>{
        tenantBrandCacheKey('gulf'): _brand,
      }),
      fetch: (String slug) async => _brand,
      signedInBrand: orgBrand,
    );
    expect(container.read(surfaceBrandProvider), orgBrand);
  });
}
