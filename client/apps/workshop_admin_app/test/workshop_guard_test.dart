/// M1-01: pure workshop route guard extracted from admin_router.
/// Behaviour must match the previous inline redirect exactly (the
/// stateful jobs-query restore stays in the router closure).
library;

import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/admin_router.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';

Session _session(
  Role role, {
  String? activeOrganisationId,
  String? activeWorkshopId,
  AuthScope? scope,
  List<OrganisationMembership> organisations = const <OrganisationMembership>[],
}) {
  return Session(
    accessToken: 't',
    refreshToken: 'r',
    user: User(
      id: 'u-1',
      email: 'guard@truereport.test',
      displayName: 'Guard',
      platformAdmin: role == Role.platformAdmin,
      totpEnabled: false,
    ),
    memberships: role == Role.platformAdmin
        ? const <Membership>[]
        : <Membership>[
            Membership(
              workshopId: 'ws-1',
              workshopName: 'Workshop',
              role: role,
              organisationId: activeOrganisationId,
            ),
          ],
    organisations: organisations,
    activeOrganisationId: activeOrganisationId,
    activeWorkshopId: activeWorkshopId,
    scope: scope,
  );
}

void main() {
  group('workshopRedirect', () {
    test('loading never redirects', () {
      expect(
        workshopRedirect(
          loading: true,
          session: null,
          location: '/workshop/jobs',
        ),
        isNull,
      );
    });

    test('signed out goes to /signin and stays there', () {
      expect(
        workshopRedirect(
          loading: false,
          session: null,
          location: '/workshop/jobs',
        ),
        '/signin',
      );
      expect(
        workshopRedirect(loading: false, session: null, location: '/signin'),
        isNull,
      );
    });

    test('workshop admin: landing paths go to overview, jobs stays', () {
      final admin = _session(Role.workshopAdmin);
      final overview = WorkshopSection.overview.location;
      expect(
        workshopRedirect(loading: false, session: admin, location: '/signin'),
        overview,
      );
      expect(
        workshopRedirect(loading: false, session: admin, location: '/'),
        overview,
      );
      expect(
        workshopRedirect(loading: false, session: admin, location: '/workshop'),
        overview,
      );
      expect(
        workshopRedirect(
          loading: false,
          session: admin,
          location: '/workshop/jobs',
        ),
        isNull,
      );
    });

    test('technician and platform sessions are rejected to /unauthorized', () {
      for (final role in [Role.technician, Role.platformAdmin]) {
        final session = _session(role);
        expect(
          workshopRedirect(
            loading: false,
            session: session,
            location: '/workshop/jobs',
          ),
          '/unauthorized',
        );
        expect(
          workshopRedirect(
            loading: false,
            session: session,
            location: '/unauthorized',
          ),
          isNull,
        );
      }
    });

    test('org management roles are admitted into the workshop shell', () {
      for (final role in [Role.orgOwner, Role.orgAdmin, Role.areaManager]) {
        final session = _session(
          role,
          activeOrganisationId: 'org-1',
          activeWorkshopId: 'ws-1',
          scope: AuthScope.workshop,
        );
        expect(
          workshopRedirect(
            loading: false,
            session: session,
            location: '/workshop/jobs',
          ),
          isNull,
          reason: role.name,
        );
        expect(
          workshopRedirect(
            loading: false,
            session: session,
            location: '/signin',
          ),
          WorkshopSection.overview.location,
          reason: role.name,
        );
      }
    });

    test('ORG scope without a branch goes to the branch chooser first', () {
      final session = _session(
        Role.orgOwner,
        activeOrganisationId: 'org-1',
        scope: AuthScope.org,
      );
      expect(
        workshopRedirect(
          loading: false,
          session: session,
          location: '/workshop/jobs',
        ),
        selectBranchLocation,
      );
      expect(
        workshopRedirect(
          loading: false,
          session: session,
          location: selectBranchLocation,
        ),
        isNull,
      );
      // Choosing a branch leaves the chooser for the shell landing.
      final branchSession = _session(
        Role.orgOwner,
        activeOrganisationId: 'org-1',
        activeWorkshopId: 'ws-1',
        scope: AuthScope.workshop,
      );
      expect(
        workshopRedirect(
          loading: false,
          session: branchSession,
          location: selectBranchLocation,
        ),
        WorkshopSection.overview.location,
      );
    });

    test('signed out keeps the signup wizard routes', () {
      for (final location in [signupLocation, signupVerifyLocation]) {
        expect(
          workshopRedirect(loading: false, session: null, location: location),
          isNull,
          reason: location,
        );
      }
    });

    test('signed in leaves the signup wizard routes', () {
      final admin = _session(Role.workshopAdmin);
      expect(
        workshopRedirect(
          loading: false,
          session: admin,
          location: signupLocation,
        ),
        WorkshopSection.overview.location,
      );
      // ORG scope still resolves the branch first.
      final orgOwner = _session(
        Role.orgOwner,
        activeOrganisationId: 'org-1',
        scope: AuthScope.org,
      );
      expect(
        workshopRedirect(
          loading: false,
          session: orgOwner,
          location: signupVerifyLocation,
        ),
        selectBranchLocation,
      );
    });

    test('legacy session without active ids keeps the old landing', () {
      final legacy = _session(Role.workshopAdmin);
      expect(
        workshopRedirect(loading: false, session: legacy, location: '/signin'),
        WorkshopSection.overview.location,
      );
      expect(
        workshopRedirect(
          loading: false,
          session: legacy,
          location: '/workshop/jobs',
        ),
        isNull,
      );
    });
  });
}
