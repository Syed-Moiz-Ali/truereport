/// M1-01 / P-G1: pure platform route guard. A non-platform session must
/// never reach the console; loading and signed-out states follow the
/// technicianRedirect contract.
library;

import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/src/components/platform_nav.dart';
import 'package:platform_admin_app/src/components/platform_shell_sheets.dart';
import 'package:platform_admin_app/src/platform_guard.dart';

Session _platformSessionWithToken(String accessToken) {
  return Session(
    accessToken: accessToken,
    refreshToken: 'r',
    user: const User(
      id: 'u-1',
      email: 'guard@truereport.test',
      displayName: 'Guard',
      platformAdmin: true,
      totpEnabled: false,
    ),
    memberships: const <Membership>[],
  );
}

Session _session({required bool platformAdmin, Role? membershipRole}) {
  return Session(
    accessToken: 't',
    refreshToken: 'r',
    user: User(
      id: 'u-1',
      email: 'guard@truereport.test',
      displayName: 'Guard',
      platformAdmin: platformAdmin,
      totpEnabled: false,
    ),
    memberships: membershipRole == null
        ? const <Membership>[]
        : <Membership>[
            Membership(
              workshopId: 'ws-1',
              workshopName: 'Workshop',
              role: membershipRole,
            ),
          ],
  );
}

void main() {
  group('platformRedirect', () {
    test('loading never redirects', () {
      expect(
        platformRedirect(loading: true, session: null, location: '/dashboard'),
        isNull,
      );
      expect(
        platformRedirect(
          loading: true,
          session: _session(platformAdmin: true),
          location: '/signin',
        ),
        isNull,
      );
    });

    test('signed out goes to /signin and stays there', () {
      expect(
        platformRedirect(loading: false, session: null, location: '/dashboard'),
        '/signin',
      );
      expect(
        platformRedirect(loading: false, session: null, location: '/signin'),
        isNull,
      );
    });

    test('platform admin: /signin lands on /dashboard, deep links stay', () {
      final admin = _session(platformAdmin: true);
      expect(
        platformRedirect(loading: false, session: admin, location: '/signin'),
        '/dashboard',
      );
      expect(
        platformRedirect(
          loading: false,
          session: admin,
          location: '/workshops/123',
        ),
        isNull,
      );
    });

    test('workshop and technician sessions are rejected to /unauthorized', () {
      final workshop = _session(
        platformAdmin: false,
        membershipRole: Role.workshopAdmin,
      );
      final technician = _session(
        platformAdmin: false,
        membershipRole: Role.technician,
      );
      for (final session in [workshop, technician]) {
        expect(
          platformRedirect(
            loading: false,
            session: session,
            location: '/dashboard',
          ),
          '/unauthorized',
        );
        expect(
          platformRedirect(
            loading: false,
            session: session,
            location: '/signin',
          ),
          '/unauthorized',
        );
        expect(
          platformRedirect(
            loading: false,
            session: session,
            location: '/unauthorized',
          ),
          isNull,
        );
      }
    });
  });

  group('sub-role route gate (M2-04)', () {
    test('OWNER reaches every route', () {
      for (final location in <String>[
        '/dashboard',
        '/workshops',
        '/workshops/new',
        '/workshops/ws-1/edit',
        '/checklist/items',
        '/reports/document-types',
        '/profile/admins',
        '/profile/languages',
        '/audit-log',
        '/billing',
      ]) {
        expect(
          platformLocationAllowed(location, PlatformSubRole.owner),
          isTrue,
          reason: location,
        );
      }
    });

    test('BILLING and SUPPORT_RO keep read routes only', () {
      for (final role in <PlatformSubRole>[
        PlatformSubRole.billing,
        PlatformSubRole.supportRo,
      ]) {
        expect(platformLocationAllowed('/workshops', role), isTrue);
        expect(platformLocationAllowed('/workshops/ws-1', role), isTrue);
        expect(platformLocationAllowed('/audit-log', role), isTrue);
        expect(platformLocationAllowed('/workshops/new', role), isFalse);
        expect(platformLocationAllowed('/workshops/ws-1/edit', role), isFalse);
        expect(platformLocationAllowed('/checklist/items', role), isFalse);
        expect(
          platformLocationAllowed('/reports/document-types', role),
          isFalse,
        );
        expect(platformLocationAllowed('/profile/admins', role), isFalse);
        expect(platformLocationAllowed('/profile/languages', role), isFalse);
      }
    });

    test('unknown sub-role is least privilege, never OWNER', () {
      expect(platformLocationAllowed('/workshops', null), isTrue);
      expect(platformLocationAllowed('/checklist/items', null), isFalse);
      expect(platformLocationAllowed('/workshops/new', null), isFalse);
    });

    test('billing console is OWNER+BILLING only (M3-07)', () {
      expect(
        platformLocationAllowed('/billing', PlatformSubRole.owner),
        isTrue,
      );
      expect(
        platformLocationAllowed('/billing', PlatformSubRole.billing),
        isTrue,
      );
      expect(
        platformLocationAllowed('/billing/org-1', PlatformSubRole.billing),
        isTrue,
      );
      expect(
        platformLocationAllowed('/billing', PlatformSubRole.supportRo),
        isFalse,
      );
      expect(platformLocationAllowed('/billing', null), isFalse);
      expect(platformBillingVisible(PlatformSubRole.billing), isTrue);
      expect(platformBillingVisible(PlatformSubRole.supportRo), isFalse);
    });

    test('redirect sends a non-owner deep link to the dashboard', () {
      final session = _platformSessionWithToken('unreadable');
      expect(
        platformRedirect(
          loading: false,
          session: session,
          location: '/checklist/items',
          subRole: PlatformSubRole.supportRo,
        ),
        '/dashboard',
      );
      expect(
        platformRedirect(
          loading: false,
          session: session,
          location: '/checklist/items',
          subRole: PlatformSubRole.owner,
        ),
        isNull,
      );
    });

    test('nav entries hide master-data tabs for non-owners', () {
      final ownerIds = PlatformNavData.visibleItems(PlatformSubRole.owner)
          .map((e) => e.id)
          .toList();
      expect(ownerIds, containsAll(<String>['checklist', 'reports']));

      for (final role in <PlatformSubRole?>[
        PlatformSubRole.billing,
        PlatformSubRole.supportRo,
        null,
      ]) {
        final ids = PlatformNavData.visibleItems(role)
            .map((e) => e.id)
            .toList();
        expect(ids, <String>['dashboard', 'workshops', 'settings']);
      }
    });

    test('nav predicates and the route guard are one matrix (P-G4)', () {
      List<String> ids(PlatformSubRole? role) =>
          PlatformNavData.visibleItems(role).map((e) => e.id).toList();

      expect(ids(PlatformSubRole.owner), <String>[
        'dashboard',
        'workshops',
        'checklist',
        'reports',
        'settings',
      ]);
      expect(ids(PlatformSubRole.billing), <String>[
        'dashboard',
        'workshops',
        'settings',
      ]);
      expect(ids(PlatformSubRole.supportRo), <String>[
        'dashboard',
        'workshops',
        'settings',
      ]);
      expect(ids(null), <String>['dashboard', 'workshops', 'settings']);

      // Every destination's visibility agrees with reachability for every
      // sub-role: no entry shown that the guard blocks, none hidden that
      // the guard admits.
      for (final role in <PlatformSubRole?>[
        PlatformSubRole.owner,
        PlatformSubRole.billing,
        PlatformSubRole.supportRo,
        null,
      ]) {
        for (final entry in PlatformNavData.primaryItems) {
          expect(
            platformLocationAllowed(entry.route, role),
            entry.isVisibleFor(role),
            reason: '${entry.id} for $role',
          );
        }
      }
    });

    test('role label names the platform sub-role', () {
      final strings = UiStrings.fromRemoteEnglish(const <String, String>{
        'role.platformAdmin': 'Platform Admin',
      });
      final owner = _platformSessionWithToken(
        'eyJhbGciOiJub25lIn0.eyJyb2xlIjoiUExBVEZPUk1fT1dORVIifQ.sig',
      );
      expect(platformRoleLabel(strings, owner), 'Platform Admin · Owner');
      expect(platformRoleLabel(strings, owner, compact: true), 'Owner');
      expect(
        platformRoleLabel(strings, _platformSessionWithToken('unreadable')),
        'Platform Admin',
      );
      expect(platformRoleLabel(strings, null), '');
    });
  });
}
