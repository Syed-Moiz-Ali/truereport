import 'package:api_client/api_client.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/branding/technician_brand_source.dart';

Session _session({String? slug, String organisationId = 'org-1'}) {
  return Session(
    accessToken: 'token',
    refreshToken: 'refresh',
    user: const User(
      id: 'user-1',
      email: 'tech@example.test',
      displayName: 'Tech',
      platformAdmin: false,
      totpEnabled: false,
    ),
    memberships: const <Membership>[],
    organisations: <OrganisationMembership>[
      OrganisationMembership(
        id: organisationId,
        name: 'TrueReport Group',
        slug: slug,
        role: Role.technician,
      ),
    ],
    activeOrganisationId: organisationId,
  );
}

/// The technician brand source resolves the public endpoint by the session's
/// organisation slug (§F/§L: technicians get 403 on /org/branding).
void main() {
  test('resolves the slug of the active organisation', () {
    expect(
      activeOrganisationSlug(_session(slug: 'gulf-fleet'), 'org-1'),
      'gulf-fleet',
    );
    expect(
      activeOrganisationSlug(_session(slug: '  gulf-fleet  '), 'org-1'),
      'gulf-fleet',
    );
  });

  test('missing slug or organisation yields null (falls back to default)', () {
    expect(activeOrganisationSlug(_session(), 'org-1'), isNull);
    expect(activeOrganisationSlug(_session(slug: '   '), 'org-1'), isNull);
    expect(
      activeOrganisationSlug(_session(slug: 'gulf-fleet'), 'org-2'),
      isNull,
    );
    expect(activeOrganisationSlug(null, 'org-1'), isNull);
  });

  test('the public branding endpoint encodes the slug', () {
    const endpoints = ApiEndpoints(baseUrl: 'http://localhost');
    expect(
      endpoints.publicBranding('gulf fleet'),
      '/api/v1/public/branding?slug=gulf+fleet',
    );
  });

  test(
    'a signed-in session with an active organisation reads the public brand',
    () {
      expect(canReadPublicBranding(_session()), isTrue);
      expect(
        canReadPublicBranding(
          const Session(
            accessToken: 'token',
            refreshToken: 'refresh',
            user: User(
              id: 'user-1',
              email: 'tech@example.test',
              displayName: 'Tech',
              platformAdmin: false,
              totpEnabled: false,
            ),
            memberships: <Membership>[],
          ),
        ),
        isFalse,
      );
    },
  );
}
