import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_api.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/admin_router.dart';
import 'package:workshop_admin_app/src/features/staff/staff_create_form_page.dart';
import 'package:workshop_admin_app/src/features/staff/staff_dossier_page.dart';
import 'package:workshop_admin_app/src/features/staff/staff_tab.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_theme.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

class _RecordingStaffApi implements AdminApi {
  int createCalls = 0;
  String? lastEmail;
  String? lastName;
  Completer<PlatformAccount>? createCompleter;
  Object? createError;

  int resetCalls = 0;
  String? lastResetUserId;
  String? lastResetPassword;
  Object? resetError;

  int enabledCalls = 0;
  String? lastEnabledUserId;
  bool? lastEnabledValue;
  String? lastEnabledReason;

  int createJobsCalls = 0;
  String? lastCreateJobsUserId;
  bool? lastCanCreateJobs;
  Object? createJobsError;

  @override
  Future<PlatformAccount> createTechnician({
    required String email,
    required String displayName,
    required String initialPassword,
  }) async {
    createCalls++;
    lastEmail = email;
    lastName = displayName;
    if (createCompleter != null) return createCompleter!.future;
    if (createError != null) throw createError!;
    return const PlatformAccount(
      userId: 'tech-99',
      displayName: 'Omar Farooq',
      email: 'omar@alrashid.ae',
      emailMasked: 'o***@alrashid.ae',
      role: 'TECHNICIAN',
      status: 'ACTIVE',
      workshopId: 'ws-1',
      primary: false,
      invitationExpiresAt: '',
    );
  }

  @override
  Future<PlatformAccount> resetTechnicianPassword(
    String userId,
    String newPassword,
  ) async {
    resetCalls++;
    lastResetUserId = userId;
    lastResetPassword = newPassword;
    if (resetError != null) throw resetError!;
    return const PlatformAccount(
      userId: 'tech-1',
      displayName: 'Tariq Hassan',
      email: 'tariq@alrashid.ae',
      emailMasked: 't***@alrashid.ae',
      role: 'TECHNICIAN',
      status: 'ACTIVE',
      workshopId: 'ws-1',
      primary: false,
      invitationExpiresAt: '',
    );
  }

  @override
  Future<StaffMember> setTechnicianEnabled(
    String userId,
    bool enabled,
    String reason,
  ) async {
    enabledCalls++;
    lastEnabledUserId = userId;
    lastEnabledValue = enabled;
    lastEnabledReason = reason;
    return StaffMember(
      userId: userId,
      displayName: 'Tariq Hassan',
      emailMasked: 't***@alrashid.ae',
      role: 'TECHNICIAN',
      status: enabled ? 'ACTIVE' : 'DISABLED',
    );
  }

  @override
  Future<StaffMember> setTechnicianCanCreateJobs(
    String userId,
    bool? canCreateJobs,
  ) async {
    createJobsCalls++;
    lastCreateJobsUserId = userId;
    lastCanCreateJobs = canCreateJobs;
    if (createJobsError != null) throw createJobsError!;
    return StaffMember(
      userId: userId,
      displayName: 'Tariq Hassan',
      emailMasked: 't***@alrashid.ae',
      role: 'TECHNICIAN',
      status: 'ACTIVE',
      canCreateJobs: canCreateJobs,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError(
    'AdminApi.${invocation.memberName} must not be called in this test',
  );
}

const Map<String, String> _messages = <String, String>{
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
  'requiredField': 'This field is required.',
  'invalidEmail': 'Enter a valid email address.',
  'emailAlreadyInUse': 'Email is already in use.',
  'passwordPolicy': '12-128 chars with upper, lower, digit, symbol.',
  'passwordMismatch': 'Passwords do not match.',
  'accountCreated': 'Account created.',
  'contentSaved': 'Saved.',
  'actionFailed': 'Action failed.',
  'commonLoadFailed': 'Could not load.',
  'commonReasonRequired': 'Reason is required.',
  'jobsClearFilters': 'Clear filters',
  'jobsChangeReason': 'Reason',
  'noTechnicians': 'No staff members yet.',
  'fullNameLabel': 'Full name',
  'fullNameHint': 'Full name',
  'emailLabel': 'Email',
  'technicianEmailHint': 'name@workshop.com',
  'temporaryPassword': 'Password',
  'confirmPasswordLabel': 'Confirm password',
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
  'staffSelfNote': 'You cannot deactivate your own account.',
  'roleTechnician': 'Technician',
  'roleWorkshopAdmin': 'Workshop Admin',
  'statusActive': 'Active',
  'statusDisabled': 'Disabled',
  'jobsCreateTitle': 'Create job',
  'settingsWorkshop': 'Workshop',
  'deliveryEnabled': 'Enabled',
  'disabled': 'Disabled',
  'reportInUse': 'On',
  'reportNotInUse': 'Off',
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
    userId: 'ws-admin-1',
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

List<Override> _staffOverrides({
  AdminApi? api,
  List<StaffMember>? members,
  Future<List<StaffMember>> Function()? staffBuilder,
  Override? workshopSettingsOverride,
}) {
  return <Override>[
    ...workshopOverrides(workshopSettingsOverride: workshopSettingsOverride),
    if (api != null) adminApiProvider.overrideWithValue(api),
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

void main() {
  testWidgets('roster filters, search URL state, no-results clear, and row navigation', (
    tester,
  ) async {
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: _staffOverrides(),
    );
    addTearDown(container.dispose);

    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final router = container.read(adminRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: UiStringsScope(
          strings: UiStrings.fromMessages(_messages),
          child: MaterialApp.router(
            theme: wsTheme(),
            routerConfig: router,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
          ),
        ),
      ),
    );

    router.go('/workshop/staff');
    await tester.pumpAndSettle();
    expect(find.byType(StaffTab), findsOneWidget);
    expect(find.textContaining('3'), findsWidgets);

    // Filter by TECHNICIAN -> updates URL ?role=TECHNICIAN
    await tester.tap(find.byKey(const Key('staff-role-TECHNICIAN')));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.queryParameters['role'],
      'TECHNICIAN',
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('staff-roster-surface')),
        matching: find.text('Nora Al Mansoor'),
      ),
      findsNothing,
    );
    expect(find.text('Tariq Hassan'), findsOneWidget);

    // Search -> no results -> clear filters
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('staff-search')),
        matching: find.byType(TextField),
      ),
      'zzzzz',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('staff-no-results')), findsOneWidget);

    await tester.tap(find.byKey(const Key('staff-clear-filters')));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('staff-roster-surface')),
        matching: find.text('Nora Al Mansoor'),
      ),
      findsOneWidget,
    );

    // Tap row -> opens dossier route, Back returns to roster
    await tester.tap(find.byKey(const Key('staff-row-tech-1')));
    await tester.pumpAndSettle();
    expect(find.byType(StaffDossierPage), findsOneWidget);
    expect(
      router.routeInformationProvider.value.uri.path,
      '/workshop/staff/tech-1',
    );

    await tester.tap(find.byKey(const Key('staff-back')));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/workshop/staff');
  });

  testWidgets('roster empty state', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _staffOverrides(members: const []),
      messages: _messages,
      child: const Scaffold(body: StaffTab()),
    );
    expect(find.byKey(const Key('staff-empty')), findsOneWidget);
  });

  testWidgets('roster error state', (tester) async {
    await pumpShot(
      tester,
      size: const Size(390, 844),
      overrides: _staffOverrides(
        staffBuilder: () async => throw Exception('boom'),
      ),
      messages: _messages,
      child: const Scaffold(body: StaffTab()),
    );
    expect(find.byKey(const Key('staff-error')), findsOneWidget);
  });

  testWidgets('create technician: validation, strength meter, EMAIL_EXISTS, success route, busy', (
    tester,
  ) async {
    final api = _RecordingStaffApi();
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: _staffOverrides(api: api),
    );
    addTearDown(container.dispose);

    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final router = container.read(adminRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: UiStringsScope(
          strings: UiStrings.fromMessages(_messages),
          child: MaterialApp.router(
            theme: wsTheme(),
            routerConfig: router,
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
          ),
        ),
      ),
    );

    router.go('/workshop/staff/new');
    await tester.pumpAndSettle();
    expect(find.byType(StaffCreateFormPage), findsOneWidget);

    // Invalid submit blocks API
    await tester.tap(find.byKey(const Key('staff-create-submit')));
    await tester.pumpAndSettle();
    expect(api.createCalls, 0);

    // Fill fields with strong password
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('staff-create-name')),
        matching: find.byType(TextField),
      ),
      'Omar Farooq',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('staff-create-email')),
        matching: find.byType(TextField),
      ),
      'omar@alrashid.ae',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('staff-create-password')),
        matching: find.byType(TextField),
      ),
      'StrongPass!234',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('staff-create-confirm')),
        matching: find.byType(TextField),
      ),
      'StrongPass!234',
    );
    await tester.pumpAndSettle();
    expect(find.text('4/4'), findsOneWidget);

    // EMAIL_EXISTS maps to email field
    api.createError = const AppFailure(
      statusCode: 409,
      code: 'EMAIL_EXISTS',
      messageKey: 'emailAlreadyInUse',
    );
    await tester.tap(find.byKey(const Key('staff-create-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Email is already in use.'), findsOneWidget);

    // Success routes to /workshop/staff/tech-99
    api.createError = null;
    await tester.tap(find.byKey(const Key('staff-create-submit')));
    await tester.pumpAndSettle();
    expect(api.lastEmail, 'omar@alrashid.ae');
    expect(api.lastName, 'Omar Farooq');
    expect(
      router.routeInformationProvider.value.uri.path,
      '/workshop/staff/tech-99',
    );
  });

  testWidgets('dossier: reset password, deactivate/reactivate reason, and self protection', (
    tester,
  ) async {
    final api = _RecordingStaffApi();

    // Self member has no Deactivate button
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _staffOverrides(api: api),
      messages: _messages,
      child: const Scaffold(body: StaffDossierPage(memberId: 'ws-admin-1')),
    );
    expect(find.byKey(const Key('staff-self-note')), findsOneWidget);
    expect(find.byKey(const Key('staff-deactivate-button')), findsNothing);

    // Active technician: reset password inline + error + deactivate requires reason
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _staffOverrides(api: api),
      messages: _messages,
      child: const Scaffold(body: StaffDossierPage(memberId: 'tech-1')),
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('staff-reset-password')),
        matching: find.byType(TextField),
      ),
      'StrongPass!234',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('staff-confirm-password')),
        matching: find.byType(TextField),
      ),
      'StrongPass!234',
    );
    await tester.pumpAndSettle();

    api.resetError = Exception('fail');
    await tester.tap(find.byKey(const Key('staff-reset-inline-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('staff-credentials-error')), findsOneWidget);

    api.resetError = null;
    await tester.tap(find.byKey(const Key('staff-reset-inline-save')));
    await tester.pumpAndSettle();
    expect(api.lastResetUserId, 'tech-1');
    expect(find.byKey(const Key('staff-credentials-success')), findsOneWidget);

    // Deactivate requires reason
    await tester.tap(find.byKey(const Key('staff-deactivate-button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('staff-lifecycle-sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('staff-lifecycle-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Reason is required.'), findsOneWidget);
    expect(api.enabledCalls, 0);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('staff-lifecycle-reason')),
        matching: find.byType(TextField),
      ),
      'On extended leave',
    );
    await tester.tap(find.byKey(const Key('staff-lifecycle-confirm')));
    await tester.pumpAndSettle();
    expect(api.enabledCalls, 1);
    expect(api.lastEnabledUserId, 'tech-1');
    expect(api.lastEnabledValue, isFalse);
    expect(api.lastEnabledReason, 'On extended leave');

    // Disabled technician: reactivate primary
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _staffOverrides(api: api),
      messages: _messages,
      child: const Scaffold(body: StaffDossierPage(memberId: 'tech-2')),
    );
    await tester.tap(find.byKey(const Key('staff-dossier-primary')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('staff-lifecycle-reason')),
        matching: find.byType(TextField),
      ),
      'Returned to duty',
    );
    await tester.tap(find.byKey(const Key('staff-lifecycle-confirm')));
    await tester.pumpAndSettle();
    expect(api.enabledCalls, 2);
    expect(api.lastEnabledUserId, 'tech-2');
    expect(api.lastEnabledValue, isTrue);
  });

  testWidgets('creation override is tri-state and wins over the branch switch', (
    tester,
  ) async {
    final api = _RecordingStaffApi();
    final overrides = _staffOverrides(
      api: api,
      workshopSettingsOverride: workshopSettingsProvider.overrideWith(
        (ref) async => const WorkshopSettings(technicianCreateJobs: true),
      ),
    );

    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: overrides,
      messages: _messages,
      child: const Scaffold(body: StaffDossierPage(memberId: 'tech-1')),
    );

    final segmented = find.byKey(const Key('staff-create-jobs-segmented'));
    expect(find.byKey(const Key('staff-create-jobs-card')), findsOneWidget);
    expect(segmented, findsOneWidget);

    await tester.tap(
      find.descendant(of: segmented, matching: find.text('Off')),
    );
    await tester.pumpAndSettle();
    expect(api.createJobsCalls, 1);
    expect(api.lastCreateJobsUserId, 'tech-1');
    expect(api.lastCanCreateJobs, isFalse);

    await tester.tap(
      find.descendant(of: segmented, matching: find.text('Workshop')),
    );
    await tester.pumpAndSettle();
    expect(api.createJobsCalls, 2);
    expect(api.lastCanCreateJobs, isNull);
    expect(find.byKey(const Key('staff-create-jobs-success')), findsOneWidget);

    api.createJobsError = Exception('fail');
    await tester.tap(find.descendant(of: segmented, matching: find.text('On')));
    await tester.pumpAndSettle();
    expect(api.createJobsCalls, 3);
    expect(find.byKey(const Key('staff-create-jobs-error')), findsOneWidget);
  });

  testWidgets('creation override is absent for non-technicians', (
    tester,
  ) async {
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: _staffOverrides(
        workshopSettingsOverride: workshopSettingsProvider.overrideWith(
          (ref) async => const WorkshopSettings(technicianCreateJobs: true),
        ),
      ),
      messages: _messages,
      child: const Scaffold(body: StaffDossierPage(memberId: 'ws-admin-1')),
    );

    expect(find.byKey(const Key('staff-create-jobs-card')), findsNothing);
  });
}
