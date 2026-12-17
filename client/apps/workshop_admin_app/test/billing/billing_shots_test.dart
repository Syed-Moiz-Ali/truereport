import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/settings/billing/billing_page.dart';
import 'package:workshop_admin_app/src/features/settings/workshop_settings_page.dart';

import '../support/billing_fixtures.dart';
import '../support/overrides.dart';
import '../support/shot.dart';

/// Settings-chrome copy for the entry shot (same keys the settings shots use).
const Map<String, String> _settingsEn = <String, String>{
  'dashboardTab': 'Overview',
  'jobsTab': 'Jobs',
  'staffTab': 'Staff',
  'templatesTab': 'Templates',
  'settings': 'Settings',
  'signOut': 'Sign out',
  'navMain': 'Main navigation',
  'jobsNotificationsTab': 'Notifications',
  'settingsSubtitle': 'Account, language, and session',
  'settingsWorkshop': 'Workshop',
  'settingsAccount': 'Account',
  'settingsLanguage': 'Language',
  'settingsSession': 'Session',
  'wsBranch': 'Branch',
  'staffCredentials': 'Credentials',
  'settingsSignOutBody': 'Sign out of this device.',
  'changePassword': 'Change password',
  'changePasswordSubtitle': 'Other sessions are revoked after updating.',
  'currentPassword': 'Current password',
  'newPassword': 'New password',
  'confirmPasswordLabel': 'Confirm password',
  'confirmPasswordHint': 'Re-enter new password',
  'showPassword': 'Show password',
  'hidePassword': 'Hide password',
  'roleWorkshopAdmin': 'Workshop Admin',
  'roleOrgOwner': 'Organisation Owner',
  'workshopAdminTitle': 'Workshop Admin',
  'cancel': 'Cancel',
  'save': 'Save',
};

Session _orgOwnerSession() => const Session(
  accessToken: 'token',
  refreshToken: 'refresh',
  user: User(
    id: 'u-1',
    email: 'nora@example.ae',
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

List<Override> _billingOverrides({
  bool suspended = false,
  String activeLanguage = 'en',
}) => <Override>[
  ...workshopOverrides(activeLanguage: activeLanguage),
  billingSummaryProvider.overrideWith(
    (_) async => suspended
        ? billingSummaryFixture(
            status: 'SUSPENDED',
            blocked: true,
            seatsUsed: 27,
            jobsUsed: 1120,
            graceEndsAt: billingPeriodEnd,
          )
        : billingSummaryFixture(),
  ),
  billingInvoicesProvider.overrideWith((_) async => billingInvoicesFixture()),
];

Widget _shell(Widget child, {String location = '/workshop/settings/billing'}) =>
    WorkshopAdminShell(location: location, child: child);

void main() {
  testWidgets('billing_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _billingOverrides(),
      messages: billingMessagesEn,
      child: _shell(WorkshopBillingPage(onBack: () {})),
    );
    await expectShot(tester, 'goldens/billing_390.png');
  });

  testWidgets('billing_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: _billingOverrides(activeLanguage: 'ar'),
      messages: billingMessagesAr,
      child: _shell(WorkshopBillingPage(onBack: () {})),
    );
    await expectShot(tester, 'goldens/billing_390_rtl.png');
  });

  testWidgets('billing_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _billingOverrides(),
      messages: billingMessagesEn,
      child: _shell(WorkshopBillingPage(onBack: () {})),
    );
    await expectShot(tester, 'goldens/billing_1440.png');
  });

  testWidgets('billing_suspended_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _billingOverrides(suspended: true),
      messages: billingMessagesEn,
      child: _shell(WorkshopBillingPage(onBack: () {})),
    );
    await expectShot(tester, 'goldens/billing_suspended_390.png');
  });

  testWidgets('billing_entry_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: workshopOverrides(session: _orgOwnerSession()),
      messages: _settingsEn,
      child: _shell(
        const WorkshopSettingsPage(),
        location: '/workshop/settings',
      ),
    );
    await tester.drag(
      find.byKey(const Key('settings-screen')),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await expectShot(tester, 'goldens/billing_entry_390.png');
  });
}
