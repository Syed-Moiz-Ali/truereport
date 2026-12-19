/// M1-02: domain Role/Session/TemplateScope v2 contracts.
/// Lives in the auth package tests because packages/domain has no test
/// harness of its own (and this card adds no dependencies).
library;

import 'dart:convert';

import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

/// Builds an unsigned JWT-shaped token carrying [payload] (M2-04 tests).
String _jwt(Map<String, dynamic> payload) {
  String segment(Map<String, dynamic> value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${segment({'alg': 'none', 'typ': 'JWT'})}.${segment(payload)}.sig';
}

Session _sessionJson(Map<String, dynamic> json) => Session.fromJson({
  'accessToken': 'a',
  'refreshToken': 'r',
  'user': <String, dynamic>{
    'id': 'u-1',
    'email': 'u@truereport.test',
    'displayName': 'User',
    'platformAdmin': false,
    'totpEnabled': false,
  },
  ...json,
});

Map<String, dynamic> _membership(String workshopId, String role) => {
  'workshopId': workshopId,
  'workshopName': 'Workshop $workshopId',
  'role': role,
};

void main() {
  group('Role', () {
    test('fromApi maps all six api values', () {
      expect(Role.fromApi('TECHNICIAN'), Role.technician);
      expect(Role.fromApi('WORKSHOP_ADMIN'), Role.workshopAdmin);
      expect(Role.fromApi('AREA_MANAGER'), Role.areaManager);
      expect(Role.fromApi('ORG_ADMIN'), Role.orgAdmin);
      expect(Role.fromApi('ORG_OWNER'), Role.orgOwner);
      expect(Role.fromApi('PLATFORM_ADMIN'), Role.platformAdmin);
    });

    test('fromApi maps platform sub-roles to platformAdmin (M2-04)', () {
      expect(Role.fromApi('PLATFORM_OWNER'), Role.platformAdmin);
      expect(Role.fromApi('PLATFORM_BILLING'), Role.platformAdmin);
      expect(Role.fromApi('PLATFORM_SUPPORT_RO'), Role.platformAdmin);
      // Case/space tolerant like the server claim handling.
      expect(Role.fromApi(' platform_owner '), Role.platformAdmin);
      // Legacy claim stays accepted.
      expect(Role.fromApi('PLATFORM_ADMIN'), Role.platformAdmin);
    });

    test('fromApi unknown/null degrades to leastPrivilege', () {
      expect(Role.fromApi('SUPERUSER'), Role.leastPrivilege);
      expect(Role.fromApi(null), Role.leastPrivilege);
      expect(Role.fromApi(''), Role.leastPrivilege);
      expect(Role.leastPrivilege, Role.technician);
    });

    test('privilege ordering is explicit and total', () {
      const expected = <Role>[
        Role.technician,
        Role.workshopAdmin,
        Role.areaManager,
        Role.orgAdmin,
        Role.orgOwner,
        Role.platformAdmin,
      ];
      final sorted = [...Role.values]
        ..sort((a, b) => a.privilege.compareTo(b.privilege));
      expect(sorted, expected);
    });

    test('isAdmin is unchanged (workshopAdmin + platformAdmin only)', () {
      expect(Role.workshopAdmin.isAdmin, isTrue);
      expect(Role.platformAdmin.isAdmin, isTrue);
      expect(Role.technician.isAdmin, isFalse);
      expect(Role.areaManager.isAdmin, isFalse);
      expect(Role.orgAdmin.isAdmin, isFalse);
      expect(Role.orgOwner.isAdmin, isFalse);
    });
  });

  group('PlatformSubRole (M2-04)', () {
    test('role claim maps sub-roles; legacy PLATFORM_ADMIN is OWNER', () {
      expect(
        PlatformSubRole.fromRoleClaim('PLATFORM_OWNER'),
        PlatformSubRole.owner,
      );
      expect(
        PlatformSubRole.fromRoleClaim('PLATFORM_ADMIN'),
        PlatformSubRole.owner,
      );
      expect(
        PlatformSubRole.fromRoleClaim('PLATFORM_BILLING'),
        PlatformSubRole.billing,
      );
      expect(
        PlatformSubRole.fromRoleClaim('PLATFORM_SUPPORT_RO'),
        PlatformSubRole.supportRo,
      );
    });

    test('unknown/missing claim grants nothing (least privilege)', () {
      expect(PlatformSubRole.fromRoleClaim(null), isNull);
      expect(PlatformSubRole.fromRoleClaim(''), isNull);
      expect(PlatformSubRole.fromRoleClaim('SUPERUSER'), isNull);
      expect(PlatformSubRole.fromRoleClaim('PLATFORM_OWNER_EXTRA'), isNull);
    });

    test('permissions mirror the §J matrix', () {
      expect(PlatformSubRole.owner.canWritePlatform, isTrue);
      expect(PlatformSubRole.owner.canSuspendOrganisation, isTrue);
      expect(PlatformSubRole.billing.canWritePlatform, isFalse);
      expect(PlatformSubRole.billing.canSuspendOrganisation, isTrue);
      expect(PlatformSubRole.supportRo.canWritePlatform, isFalse);
      expect(PlatformSubRole.supportRo.canSuspendOrganisation, isFalse);
      expect(PlatformSubRole.supportRo.isReadOnly, isTrue);
    });

    test('access token role claim is decoded without verification', () {
      final token = _jwt({'role': 'PLATFORM_BILLING', 'uid': 'u-1'});
      expect(PlatformSubRole.fromAccessToken(token), PlatformSubRole.billing);
      expect(readJwtClaim(token, 'uid'), 'u-1');
    });

    test('malformed tokens degrade to null, never to a role', () {
      expect(PlatformSubRole.fromAccessToken(null), isNull);
      expect(PlatformSubRole.fromAccessToken('test-token'), isNull);
      expect(PlatformSubRole.fromAccessToken('a.!!!.c'), isNull);
      expect(
        PlatformSubRole.fromAccessToken(
          'a.${base64Url.encode(utf8.encode('[]'))}.c',
        ),
        isNull,
      );
      final noRole = _jwt({'uid': 'u-1'});
      expect(PlatformSubRole.fromAccessToken(noRole), isNull);
    });
  });

  group('Session old shape (pre-M1 payloads)', () {
    test(
      'parses with safe defaults; role = highest privilege, workshopId = first',
      () {
        final session = _sessionJson({
          'memberships': [
            _membership('ws-tech', 'TECHNICIAN'),
            _membership('ws-admin', 'WORKSHOP_ADMIN'),
          ],
        });
        expect(session.role, Role.workshopAdmin);
        expect(session.workshopId, 'ws-tech');
        expect(session.organisations, isEmpty);
        expect(session.activeOrganisationId, isNull);
        expect(session.activeWorkshopId, isNull);
        expect(session.effectiveScope, AuthScope.workshop);
      },
    );

    test('platform user derives PLATFORM scope and role', () {
      final session = Session.fromJson({
        'accessToken': 'a',
        'refreshToken': 'r',
        'user': <String, dynamic>{
          'id': 'u-9',
          'email': 'p@truereport.test',
          'displayName': 'Platform',
          'platformAdmin': true,
          'totpEnabled': false,
        },
        'memberships': <dynamic>[],
      });
      expect(session.role, Role.platformAdmin);
      expect(session.effectiveScope, AuthScope.platform);
      expect(session.workshopId, isNull);
    });

    test('platform sub-role comes from the token; non-platform is null', () {
      final platform = Session.fromJson({
        'accessToken': _jwt({'role': 'PLATFORM_SUPPORT_RO'}),
        'refreshToken': 'r',
        'user': <String, dynamic>{
          'id': 'u-9',
          'email': 'p@truereport.test',
          'displayName': 'Platform',
          'platformAdmin': true,
          'totpEnabled': false,
        },
        'memberships': <dynamic>[],
      });
      expect(platform.platformSubRole, PlatformSubRole.supportRo);

      final workshop = _sessionJson({
        'accessToken': _jwt({'role': 'WORKSHOP_ADMIN'}),
        'memberships': [_membership('ws-1', 'WORKSHOP_ADMIN')],
      });
      expect(workshop.platformSubRole, isNull);
    });
  });

  group('Session new shape (active selection)', () {
    test('role and workshopId follow the ACTIVE branch (W-G3)', () {
      final session = _sessionJson({
        'memberships': [
          _membership('ws-admin', 'WORKSHOP_ADMIN'),
          _membership('ws-tech', 'TECHNICIAN'),
        ],
        'activeWorkshopId': 'ws-tech',
        'activeOrganisationId': 'org-1',
        'scope': 'WORKSHOP',
      });
      expect(session.workshopId, 'ws-tech');
      expect(session.role, Role.technician);
      expect(session.effectiveScope, AuthScope.workshop);
    });

    test('ORG scope derives role from the active organisation membership', () {
      final session = _sessionJson({
        'memberships': [_membership('ws-1', 'TECHNICIAN')],
        'organisations': [
          {
            'id': 'org-1',
            'name': 'Al Rashid Group',
            'slug': 'al-rashid',
            'role': 'ORG_ADMIN',
          },
        ],
        'activeOrganisationId': 'org-1',
        'scope': 'ORG',
      });
      expect(session.role, Role.orgAdmin);
      expect(session.effectiveScope, AuthScope.org);
      // No active branch: workshopId falls back to first membership (compat).
      expect(session.workshopId, 'ws-1');
    });

    test('unknown scope string degrades to least-privilege WORKSHOP', () {
      final session = _sessionJson({
        'memberships': [_membership('ws-1', 'WORKSHOP_ADMIN')],
        'scope': 'GALAXY',
      });
      expect(session.effectiveScope, AuthScope.workshop);
      expect(session.role, Role.workshopAdmin);
    });

    test('organisation membership parses alternate key spellings', () {
      final org = OrganisationMembership.fromJson({
        'organisationId': 'org-9',
        'organisationName': 'Gulf Motors',
        'orgRole': 'AREA_MANAGER',
      });
      expect(org.id, 'org-9');
      expect(org.name, 'Gulf Motors');
      expect(org.role, Role.areaManager);
      expect(org.slug, isNull);
    });
  });

  group('Membership', () {
    test('old JSON without org fields parses with nulls', () {
      final membership = Membership.fromJson(_membership('ws-1', 'TECHNICIAN'));
      expect(membership.organisationId, isNull);
      expect(membership.organisationName, isNull);
      expect(membership.role, Role.technician);
    });

    test('new JSON carries organisation fields', () {
      final membership = Membership.fromJson({
        ..._membership('ws-1', 'WORKSHOP_ADMIN'),
        'organisationId': 'org-1',
        'organisationName': 'Al Rashid Group',
      });
      expect(membership.organisationId, 'org-1');
      expect(membership.organisationName, 'Al Rashid Group');
      expect(membership.role, Role.workshopAdmin);
    });

    test('unknown role string degrades to least privilege', () {
      final membership = Membership.fromJson(_membership('ws-1', 'SUPERUSER'));
      expect(membership.role, Role.leastPrivilege);
    });
  });

  group('TemplateScope', () {
    test('known values map directly', () {
      expect(TemplateScope.fromJson('PLATFORM'), TemplateScope.platform);
      expect(TemplateScope.fromJson('ORG'), TemplateScope.org);
      expect(TemplateScope.fromJson('WORKSHOP'), TemplateScope.workshop);
      expect(TemplateScope.fromJson('org'), TemplateScope.org);
      // TPL2-02: the template API serves the row scope as ORGANISATION.
      expect(TemplateScope.fromJson('ORGANISATION'), TemplateScope.org);
    });

    test(
      'unknown/missing values degrade to least-privilege workshop (E-02)',
      () {
        expect(TemplateScope.fromJson('GALAXY'), TemplateScope.workshop);
        expect(TemplateScope.fromJson(null), TemplateScope.workshop);
        expect(TemplateScope.fromJson(''), TemplateScope.workshop);
      },
    );
  });
}
