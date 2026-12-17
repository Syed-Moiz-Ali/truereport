import 'dart:async';

import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const OrgBrand _brandA = OrgBrand(
  brandName: 'Org A',
  primary: Color(0xFF1D4ED8),
  accent: Color(0xFFB45309),
);

const OrgBrand _brandB = OrgBrand(
  brandName: 'Org B',
  primary: Color(0xFF7C3AED),
  accent: Color(0xFFB42318),
);

class _SwitchableAuth extends AuthController {
  _SwitchableAuth(this._session);

  Session? _session;

  @override
  Future<Session?> build() async => _session;

  void switchTo(Session? session) {
    _session = session;
    state = AsyncData(session);
  }
}

Session _session({String organisationId = 'org-a', Role role = Role.orgAdmin}) {
  return Session(
    accessToken: 'token',
    refreshToken: 'refresh',
    user: const User(
      id: 'user-1',
      email: 'admin@example.test',
      displayName: 'Admin',
      platformAdmin: false,
      totpEnabled: false,
    ),
    memberships: const <Membership>[],
    organisations: <OrganisationMembership>[
      OrganisationMembership(
        id: organisationId,
        name: organisationId,
        role: role,
      ),
    ],
    activeOrganisationId: organisationId,
  );
}

ProviderContainer _container({
  required Session session,
  required OrgBrandCache cache,
  required Future<OrgBrand?> Function(String organisationId) fetch,
}) {
  final container = ProviderContainer(
    overrides: [
      authControllerProvider.overrideWith(() => _SwitchableAuth(session)),
      orgBrandCacheProvider.overrideWithValue(cache),
      orgBrandFetcherProvider.overrideWithValue(fetch),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('canReadOrgBranding mirrors the server BRANDING_VIEW matrix', () {
    expect(canReadOrgBranding(null), isFalse);
    for (final role in <Role>[Role.orgOwner, Role.orgAdmin, Role.areaManager]) {
      expect(canReadOrgBranding(_session(role: role)), isTrue, reason: '$role');
    }
    for (final role in <Role>[Role.workshopAdmin, Role.technician]) {
      expect(
        canReadOrgBranding(_session(role: role)),
        isFalse,
        reason: '$role',
      );
    }
    expect(
      canReadOrgBranding(
        const Session(
          accessToken: 'token',
          refreshToken: 'refresh',
          user: User(
            id: 'user-1',
            email: 'admin@example.test',
            displayName: 'Admin',
            platformAdmin: true,
            totpEnabled: false,
          ),
          memberships: <Membership>[],
        ),
      ),
      isFalse,
    );
  });

  test('offline start serves the cached brand without the network', () async {
    final cache = OrgBrandCache.memory(<String, OrgBrand>{'org-a': _brandA});
    var fetches = 0;
    final container = _container(
      session: _session(),
      cache: cache,
      fetch: (String organisationId) async {
        fetches += 1;
        throw StateError('offline');
      },
    );
    await container.read(authControllerProvider.future);
    expect(container.read(orgBrandProvider), _brandA);
    await container.read(orgBrandSeedProvider.future);
    expect(fetches, 1);
    expect(container.read(orgBrandProvider), _brandA);
  });

  test('a fetched brand is cached and applied', () async {
    final cache = OrgBrandCache.memory();
    final container = _container(
      session: _session(),
      cache: cache,
      fetch: (String organisationId) async =>
          organisationId == 'org-a' ? _brandA : _brandB,
    );
    await container.read(authControllerProvider.future);
    expect(container.read(orgBrandProvider), isNull);
    await container.read(orgBrandSeedProvider.future);
    expect(container.read(orgBrandProvider), _brandA);
    expect(cache.read('org-a'), _brandA);
  });

  test('tenant switch never serves the previous organisation brand', () async {
    final cache = OrgBrandCache.memory(<String, OrgBrand>{'org-a': _brandA});
    final container = _container(
      session: _session(),
      cache: cache,
      fetch: (String organisationId) async =>
          organisationId == 'org-b' ? _brandB : _brandA,
    );
    final auth =
        container.read(authControllerProvider.notifier) as _SwitchableAuth;
    await container.read(authControllerProvider.future);
    expect(container.read(orgBrandProvider), _brandA);

    auth.switchTo(_session(organisationId: 'org-b'));
    expect(container.read(orgBrandProvider), isNull);

    await container.read(orgBrandSeedProvider.future);
    expect(container.read(orgBrandProvider), _brandB);
    // The previous tenant's cache is kept for its own next visit.
    expect(cache.read('org-a'), _brandA);
  });

  test('a late response for the previous tenant is ignored', () async {
    final cache = OrgBrandCache.memory();
    final slow = Completer<OrgBrand?>();
    final container = _container(
      session: _session(),
      cache: cache,
      fetch: (String organisationId) =>
          organisationId == 'org-a' ? slow.future : Future<OrgBrand?>.value(),
    );
    final auth =
        container.read(authControllerProvider.notifier) as _SwitchableAuth;
    await container.read(authControllerProvider.future);
    unawaited(container.read(orgBrandSeedProvider.future));

    auth.switchTo(_session(organisationId: 'org-b'));
    await container.read(orgBrandSeedProvider.future);
    container.read(orgBrandProvider.notifier).apply('org-a', _brandA);
    slow.complete(_brandA);
    await pumpEventQueue();

    expect(container.read(orgBrandProvider), isNull);
  });

  test('branch roles never call the org branding endpoint', () async {
    final calls = <String>[];
    final container = _container(
      session: _session(role: Role.workshopAdmin),
      cache: OrgBrandCache.memory(),
      fetch: (String organisationId) async {
        calls.add(organisationId);
        return _brandA;
      },
    );
    await container.read(authControllerProvider.future);
    await container.read(orgBrandSeedProvider.future);
    expect(calls, isEmpty);
    expect(container.read(orgBrandProvider), isNull);
  });

  test('a rejected read keeps the cached brand', () async {
    final cache = OrgBrandCache.memory(<String, OrgBrand>{'org-a': _brandA});
    final container = _container(
      session: _session(),
      cache: cache,
      fetch: (String organisationId) async => throw StateError('403'),
    );
    await container.read(authControllerProvider.future);
    await container.read(orgBrandSeedProvider.future);
    expect(container.read(orgBrandProvider), _brandA);
  });
}
