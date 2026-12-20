import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/home/workshop_admin_home.dart';
import 'package:workshop_admin_app/src/features/staff/staff_create_form_page.dart';
import 'package:workshop_admin_app/src/features/staff/staff_dossier_page.dart';
import 'package:workshop_admin_app/src/features/staff/staff_tab.dart';
import 'package:workshop_admin_app/src/models.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

const Map<String, String> _enMessages = <String, String>{
  'dashboardTab': 'Overview',
  'jobsTab': 'Jobs',
  'staffTab': 'Staff',
  'templatesTab': 'Templates',
  'settings': 'Settings',
  'signOut': 'Sign out',
  'navMain': 'Main navigation',
  'jobsNotificationsTab': 'Notifications',
  'commonBack': 'Back',
  'cancel': 'Cancel',
  'save': 'Save',
  'create': 'Create',
  'retryAction': 'Retry',
  'search': 'Search',
  'filterAll': 'All',
  'role': 'Role',
  'status': 'Status',
  'details': 'Details',
  'commonLoadFailed': 'Could not load.',
  'jobsClearFilters': 'Clear filters',
  'jobsChangeReason': 'Reason',
  'noTechnicians': 'No staff members yet.',
  'fullNameLabel': 'Full name',
  'fullNameHint': 'Full name',
  'emailLabel': 'Email',
  'technicianEmailHint': 'name@workshop.com',
  'temporaryPassword': 'Password',
  'confirmPasswordLabel': 'Confirm password',
  'passwordPolicy': '12-128 chars with upper, lower, digit, symbol.',
  'staffResetPassword': 'Reset password',
  'deactivate': 'Deactivate',
  'reactivate': 'Reactivate',
  'staffTitle': 'Staff',
  'staffCountSummary': '{count} members · {active} active',
  'staffNoResults': 'No staff match these filters',
  'staffAdd': 'Add staff',
  'staffAccess': 'Access',
  'staffCredentials': 'Credentials',
  'staffLifecycle': 'Lifecycle',
  'transfer': 'Transfer',
  'wsBranch': 'Branch',
  'staffSelfNote': 'You cannot deactivate your own account.',
  'roleTechnician': 'Technician',
  'roleWorkshopAdmin': 'Workshop Admin',
  'statusActive': 'Active',
  'statusDisabled': 'Disabled',
};

const Map<String, String> _arMessages = <String, String>{
  'dashboardTab': 'نظرة عامة',
  'jobsTab': 'المهام',
  'staffTab': 'الفريق',
  'templatesTab': 'القوالب',
  'settings': 'الإعدادات',
  'signOut': 'تسجيل الخروج',
  'navMain': 'التنقل الرئيسي',
  'jobsNotificationsTab': 'الإشعارات',
  'commonBack': 'رجوع',
  'search': 'بحث',
  'filterAll': 'الكل',
  'staffTitle': 'الفريق',
  'staffCountSummary': '{count} أعضاء · {active} نشط',
  'staffAdd': 'إضافة عضو',
  'transfer': 'التحويل',
  'wsBranch': 'الفرع',
  'roleTechnician': 'فني',
  'roleWorkshopAdmin': 'مدير الورشة',
  'statusActive': 'نشط',
  'statusDisabled': 'معطل',
};

const List<ReferenceRecord> _roles = <ReferenceRecord>[
  ReferenceRecord(
    code: 'TECHNICIAN',
    labelKey: 'roleTechnician',
    tone: 'neutral',
    order: 1,
    selectable: true,
  ),
  ReferenceRecord(
    code: 'WORKSHOP_ADMIN',
    labelKey: 'roleWorkshopAdmin',
    tone: 'info',
    order: 2,
    selectable: true,
  ),
];

const List<ReferenceRecord> _workshopStatuses = <ReferenceRecord>[
  ReferenceRecord(
    code: 'ACTIVE',
    labelKey: 'statusActive',
    tone: 'success',
    order: 1,
  ),
  ReferenceRecord(
    code: 'DISABLED',
    labelKey: 'statusDisabled',
    tone: 'danger',
    order: 2,
  ),
];

const List<StaffMember> _members = <StaffMember>[
  StaffMember(
    userId: 'user-admin',
    displayName: 'Nora Al Mansoor',
    emailMasked: 'n***@alrashid.ae',
    role: 'WORKSHOP_ADMIN',
    status: 'ACTIVE',
  ),
  StaffMember(
    userId: 'tech-1',
    displayName: 'Tariq Hassan',
    emailMasked: 't***@alrashid.ae',
    role: 'TECHNICIAN',
    status: 'ACTIVE',
  ),
  StaffMember(
    userId: 'tech-2',
    displayName: 'Sami Haddad',
    emailMasked: 's***@alrashid.ae',
    role: 'TECHNICIAN',
    status: 'DISABLED',
  ),
];

List<Override> _shotOverrides({
  List<StaffMember>? members,
  Future<List<StaffMember>> Function()? staffBuilder,
}) {
  return <Override>[
    ...workshopOverrides(),
    staffProvider.overrideWith(
      (ref) => staffBuilder != null
          ? staffBuilder()
          : Future<List<StaffMember>>.value(members ?? _members),
    ),
    enumsProvider.overrideWith((ref, code) async {
      if (code == 'role') return _roles;
      return const <ReferenceRecord>[];
    }),
    statusesProvider.overrideWith((ref, code) async {
      if (code == 'workshop') return _workshopStatuses;
      return fixtureJobStatuses;
    }),
  ];
}

Widget _shellHost(Widget child, {String location = '/workshop/staff'}) =>
    WorkshopAdminShell(location: location, child: child);

void main() {
  testWidgets('staff_390', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(const StaffTab()),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/staff_390.png'),
    );
  });

  testWidgets('staff_390_rtl', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      overrides: _shotOverrides(),
      messages: _arMessages,
      child: _shellHost(const StaffTab()),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/staff_390_rtl.png'),
    );
  });

  testWidgets('staff_390_200', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(const StaffTab()),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/staff_390_200.png'),
    );
  });

  testWidgets('staff_768', (tester) async {
    await pumpShot(
      tester,
      size: const Size(768, 1024),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(const StaffTab()),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/staff_768.png'),
    );
  });

  testWidgets('staff_1024', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1024, 768),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(const StaffTab()),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/staff_1024.png'),
    );
  });

  testWidgets('staff_1440', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(const StaffTab()),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/staff_1440.png'),
    );
  });

  testWidgets('staff_loading', (tester) async {
    final never = Completer<List<StaffMember>>();
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(staffBuilder: () => never.future),
      messages: _enMessages,
      child: _shellHost(const StaffTab()),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/staff_loading.png'),
    );
  });

  testWidgets('staff_empty', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(members: const []),
      messages: _enMessages,
      child: _shellHost(const StaffTab()),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/staff_empty.png'),
    );
  });

  testWidgets('staff_no_results', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(const StaffTab(initialQuery: 'nobody')),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/staff_no_results.png'),
    );
  });

  testWidgets('staff_error', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(
        staffBuilder: () async => throw Exception('boom'),
      ),
      messages: _enMessages,
      child: _shellHost(const StaffTab()),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/staff_error.png'),
    );
  });

  testWidgets('staff_create', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(
        const StaffCreateFormPage(),
        location: '/workshop/staff/new',
      ),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/staff_create.png'),
    );
  });

  testWidgets('staff_member', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(
        const StaffDossierPage(memberId: 'tech-1'),
        location: '/workshop/staff/tech-1',
      ),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/staff_member.png'),
    );
  });

  testWidgets('staff_member_disabled', (tester) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(
        const StaffDossierPage(memberId: 'tech-2'),
        location: '/workshop/staff/tech-2',
      ),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/staff_member_disabled.png'),
    );
  });

  testWidgets('staff_reset_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(
        const StaffDossierPage(memberId: 'tech-1'),
        location: '/workshop/staff/tech-1',
      ),
    );
    await tester.tap(find.byKey(const Key('staff-dossier-primary')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/staff_reset_sheet.png'),
    );
  });

  testWidgets('staff_deactivate_sheet', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _shotOverrides(),
      messages: _enMessages,
      child: _shellHost(
        const StaffDossierPage(memberId: 'tech-1'),
        location: '/workshop/staff/tech-1',
      ),
    );
    await tester.ensureVisible(
      find.byKey(const Key('staff-deactivate-button')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('staff-deactivate-button')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/staff_deactivate_sheet.png'),
    );
  });
}
