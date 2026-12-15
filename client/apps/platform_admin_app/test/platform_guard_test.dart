/// M1-01 / P-G1: pure platform route guard. A non-platform session must
/// never reach the console; loading and signed-out states follow the
/// technicianRedirect contract.
library;

import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/platform_guard.dart';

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
}
