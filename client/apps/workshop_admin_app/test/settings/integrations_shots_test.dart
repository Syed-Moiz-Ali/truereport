import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/integration_models.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/integrations_page.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

/// M5-03: organisation owner with a selected branch (the org role gates the
/// Integrations entry and screen; the branch membership only names the branch).
Session _orgOwnerSession() => const Session(
  accessToken: 'test-token',
  refreshToken: 'test-refresh',
  user: User(
    id: 'u-1',
    email: 'nora@alrashidmotors.ae',
    displayName: 'Nora Al Mansoor',
    platformAdmin: false,
    totpEnabled: false,
  ),
  memberships: <Membership>[
    Membership(
      workshopId: 'ws-1',
      workshopName: 'Al Rashid Motors — Dubai',
      role: Role.workshopAdmin,
    ),
  ],
  organisations: <OrganisationMembership>[
    OrganisationMembership(
      id: 'org-1',
      name: 'Al Rashid Motors Group',
      role: Role.orgOwner,
    ),
  ],
  activeOrganisationId: 'org-1',
  activeWorkshopId: 'ws-1',
);

final List<OrgApiKey> _keys = <OrgApiKey>[
  OrgApiKey(
    id: 'key-1',
    name: 'Nightly report export',
    prefix: 'tr_9f2c41ab7d',
    scopes: const <String>['jobs:read', 'reports:read'],
    expiresAt: DateTime.utc(2027, 3, 1),
    createdAt: DateTime.utc(2026, 11, 2),
  ),
  OrgApiKey(
    id: 'key-2',
    name: 'Technician intake',
    prefix: 'tr_5c81de20aa',
    scopes: const <String>['jobs:read', 'jobs:create'],
    workshopId: 'ws-1',
    expiresAt: DateTime.utc(2027, 6, 30),
    createdAt: DateTime.utc(2026, 11, 20),
  ),
  OrgApiKey(
    id: 'key-3',
    name: 'Old CRM sync',
    prefix: 'tr_1b07fa9c22',
    scopes: const <String>['jobs:read'],
    revokedAt: DateTime.utc(2026, 12, 10),
    createdAt: DateTime.utc(2026, 10, 4),
  ),
];

Widget _shell() => WorkshopAdminShell(
  location: '/workshop/settings/integrations',
  child: IntegrationsPage(onBack: () {}),
);

void main() {
  for (final shot
      in <({String name, Locale locale, String language, Size size})>[
        (
          name: 'integrations_390',
          locale: const Locale('en'),
          language: 'en',
          size: const Size(390, 844),
        ),
        (
          name: 'integrations_390_rtl',
          locale: const Locale('ar'),
          language: 'ar',
          size: const Size(390, 844),
        ),
        (
          name: 'integrations_1440',
          locale: const Locale('en'),
          language: 'en',
          size: const Size(1440, 900),
        ),
      ]) {
    testWidgets(shot.name, (tester) async {
      await pumpShot(
        tester,
        bundled: true,
        size: shot.size,
        locale: shot.locale,
        overrides: <Override>[
          ...workshopOverrides(
            session: _orgOwnerSession(),
            activeLanguage: shot.language,
          ),
          apiKeysProvider.overrideWith((ref) async => _keys),
        ],
        child: _shell(),
      );
      expect(find.byKey(const Key('integrations-keys-card')), findsOneWidget);
      expect(find.byKey(const Key('integrations-keys-create')), findsOneWidget);
      await expectShot(tester, 'goldens/${shot.name}.png');
    });
  }
}
