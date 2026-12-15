/// Batch 3: QD-4 server-conflict contract + QD-3 photo-presence flag +
/// technician route guard pins (QB-2/QB-6 adjacent).
library;

import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_router.dart';

Session techSession() => const Session(
  accessToken: 'test-token',
  refreshToken: 'test-refresh',
  user: User(
    id: 'tech-17',
    email: 'omar.haddad@truereport.test',
    displayName: 'Omar Haddad',
    platformAdmin: false,
    totpEnabled: false,
  ),
  memberships: <Membership>[],
);

void main() {
  group('ServerConflict.fromJson', () {
    test('parses full server row', () {
      final conflict = ServerConflict.fromJson(<String, dynamic>{
        'itemCode': 'BRAKES',
        'clientRevision': 3,
        'serverRevision': 5,
        'state': 'OPEN',
        'createdAt': '2026-11-30T10:00:00Z',
      });

      expect(conflict.itemCode, 'BRAKES');
      expect(conflict.clientRevision, 3);
      expect(conflict.serverRevision, 5);
      expect(conflict.state, 'OPEN');
      expect(conflict.createdAt, '2026-11-30T10:00:00Z');
    });

    test('tolerates missing revisions', () {
      final conflict = ServerConflict.fromJson(<String, dynamic>{
        'itemCode': 'LIGHTS',
        'state': 'OPEN',
      });

      expect(conflict.itemCode, 'LIGHTS');
      expect(conflict.clientRevision, isNull);
      expect(conflict.serverRevision, isNull);
    });
  });

  group('Summary.hasVehiclePhoto', () {
    Map<String, dynamic> base() => <String, dynamic>{
      'jobId': 'job-1',
      'status': 'ASSIGNED',
      'itemsAssessed': 0,
      'itemsTotal': 3,
      'safetyCapApplied': false,
      'blockers': <dynamic>[],
      'warnings': <dynamic>[],
    };

    test('true keeps photo fetches', () {
      final summary = Summary.fromJson({...base(), 'hasVehiclePhoto': true});
      expect(summary.hasVehiclePhoto, isTrue);
      expect(summary.toJson()['hasVehiclePhoto'], isTrue);
    });

    test('absent defaults to false so no request fires', () {
      final summary = Summary.fromJson(base());
      expect(summary.hasVehiclePhoto, isFalse);
    });
  });

  group('technicianRedirect', () {
    test('signed-in /signin lands on /jobs', () {
      expect(
        technicianRedirect(
          loading: false,
          session: techSession(),
          location: '/signin',
        ),
        '/jobs',
      );
    });

    test('loading never redirects', () {
      expect(
        technicianRedirect(loading: true, session: null, location: '/jobs'),
        isNull,
      );
    });

    test('signed-out routes to /signin', () {
      expect(
        technicianRedirect(loading: false, session: null, location: '/jobs'),
        '/signin',
      );
      expect(
        technicianRedirect(loading: false, session: null, location: '/signin'),
        isNull,
      );
    });

    test('workshop admin is rejected and /unauthorized stays', () {
      const workshopAdmin = Session(
        accessToken: 't',
        refreshToken: 'r',
        user: User(
          id: 'ws-admin-1',
          email: 'ws@truereport.test',
          displayName: 'Workshop Admin',
          platformAdmin: false,
          totpEnabled: false,
        ),
        memberships: <Membership>[
          Membership(
            workshopId: 'ws-1',
            workshopName: 'Workshop',
            role: Role.workshopAdmin,
          ),
        ],
      );
      expect(
        technicianRedirect(
          loading: false,
          session: workshopAdmin,
          location: '/jobs',
        ),
        '/unauthorized',
      );
      expect(
        technicianRedirect(
          loading: false,
          session: workshopAdmin,
          location: '/unauthorized',
        ),
        isNull,
      );
    });

    test('non-technician goes to /unauthorized', () {
      const admin = Session(
        accessToken: 't',
        refreshToken: 'r',
        user: User(
          id: 'admin-1',
          email: 'a@truereport.test',
          displayName: 'Admin',
          platformAdmin: true,
          totpEnabled: false,
        ),
        memberships: <Membership>[],
      );
      expect(
        technicianRedirect(loading: false, session: admin, location: '/jobs'),
        '/unauthorized',
      );
    });
  });
}
