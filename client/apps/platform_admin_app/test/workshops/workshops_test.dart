import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/features/workshops/workshop_form.dart';
import 'package:platform_admin_app/src/features/workshops/workshops_screen.dart';
import 'package:platform_admin_app/src/platform_api.dart';
import 'package:platform_admin_app/src/platform_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

const Map<String, String> workshopsTestMessages = <String, String>{
  ...platformShellMessages,
  'workshopsCountSummary': '{total} workshops · {active} active',
  'workshopsNew': 'New workshop',
  'workshopsMembersSummary':
      '{admins} admins · {techs} technicians · {pending} pending',
  'workshopsListView': 'List view',
  'workshopsGridView': 'Grid view',
  'workshopsCreate': 'Create',
  'workshopsPartialAdminTitle': 'Workshop created — administrator not added',
  'workshopsAddAdmin': 'Add administrator',
  'workshopsContinue': 'Continue',
  'workshopsColName': 'Workshop',
  'workshopsColStatus': 'Status',
  'workshopsColMembers': 'Members',
  'workshopsColContact': 'Contact',
  'workshopsCountOne': '{count} workshop',
  'workshopsCountMany': '{count} workshops',
  'workshopsActiveOne': '{count} active',
  'workshopsActiveMany': '{count} active',
  'membersAdminsOne': '{count} admin',
  'membersAdminsMany': '{count} admins',
  'membersTechniciansOne': '{count} technician',
  'membersTechniciansMany': '{count} technicians',
  'membersPendingOne': '{count} pending',
  'membersPendingMany': '{count} pending',
  'filter.all': 'All',
  'filter.workshops.search': 'Search workshops by name, branch, or status',
  'button.clearFilters': 'Clear filters',
  'button.back': 'Back',
  'button.save': 'Save',
  'button.showPassword': 'Show password',
  'dashboard.insights.retry': 'Retry',
  'empty.workshops.title': 'No workshops yet',
  'empty.workshops.body': 'Add your first workshop to start onboarding staff.',
  'empty.workshops.filteredTitle': 'No workshops match these filters',
  'empty.workshops.filteredBody':
      'Try adjusting your search terms or clearing your status filter.',
  'page.workshops.edit': 'Edit workshop',
  'section.workshop.identity': 'Workshop identity',
  'section.workshop.administrator': 'First administrator',
  'section.workshop.administratorHelp':
      'The first admin signs in with the contact email above.',
  'field.workshop.name': 'Workshop name',
  'field.workshop.timezone': 'Timezone',
  'field.workshop.contactEmail': 'Contact email',
  'field.workshop.emailHelper':
      'Also the sign-in email for the workshop\'s first administrator.',
  'field.temporaryPassword': 'Temporary password',
  'field.confirmPassword': 'Confirm password',
  'addStaff.helper.temporaryPassword':
      '12–128 characters with upper, lower, digit, and symbol.',
  'validation.requiredField': 'This field is required.',
  'validation.invalidEmail': 'Enter a valid email address.',
  'validation.password.minLength': 'Use at least 12 characters.',
  'validation.password.policy':
      'Include uppercase, lowercase, digit, and symbol.',
  'validation.password.mismatch': 'Passwords do not match.',
  'statusActive': 'Active',
  'statusDisabled': 'Disabled',
};

const HierarchyResponse w3aHierarchyFixture = HierarchyResponse(
  totalWorkshops: 3,
  totalAccounts: 19,
  workshops: <HierarchyWorkshop>[
    HierarchyWorkshop(
      id: 'ws-1',
      name: 'Al Rashid Motors',
      branchName: 'Al Quoz Branch',
      status: 'ACTIVE',
      memberCount: 16,
      contactEmail: 'ops@alrashidmotors.ae',
      timezone: 'Asia/Riyadh',
      admins: <PlatformAccount>[
        PlatformAccount(
          userId: 'u-1',
          displayName: 'Tariq Al Rashid',
          email: 'tariq@alrashidmotors.ae',
          emailMasked: 't***@alrashidmotors.ae',
          role: 'WORKSHOP_ADMIN',
          status: 'ACTIVE',
          workshopId: 'ws-1',
          primary: true,
          invitationExpiresAt: null,
        ),
        PlatformAccount(
          userId: 'u-2',
          displayName: 'Nadia Hassan',
          email: 'nadia@alrashidmotors.ae',
          emailMasked: 'n***@alrashidmotors.ae',
          role: 'WORKSHOP_ADMIN',
          status: 'ACTIVE',
          workshopId: 'ws-1',
          primary: false,
          invitationExpiresAt: null,
        ),
        PlatformAccount(
          userId: 'u-3',
          displayName: 'Karim Mansour',
          email: 'karim@alrashidmotors.ae',
          emailMasked: 'k***@alrashidmotors.ae',
          role: 'WORKSHOP_ADMIN',
          status: 'ACTIVE',
          workshopId: 'ws-1',
          primary: false,
          invitationExpiresAt: null,
        ),
      ],
      technicians: <PlatformAccount>[
        PlatformAccount(
          userId: 'u-4',
          displayName: 'Omar Farooq',
          email: 'omar@alrashidmotors.ae',
          emailMasked: 'o***@alrashidmotors.ae',
          role: 'TECHNICIAN',
          status: 'ACTIVE',
          workshopId: 'ws-1',
          primary: false,
          invitationExpiresAt: null,
        ),
      ],
      pendingInvitations: <PlatformAccount>[
        PlatformAccount(
          userId: 'u-5',
          displayName: 'Zaid Ali',
          email: 'zaid@alrashidmotors.ae',
          emailMasked: 'z***@alrashidmotors.ae',
          role: 'TECHNICIAN',
          status: 'PENDING',
          workshopId: 'ws-1',
          primary: false,
          invitationExpiresAt: '2026-12-16T00:00:00Z',
        ),
      ],
    ),
    HierarchyWorkshop(
      id: 'ws-2',
      name: 'Gulf Star Auto',
      branchName: 'Deira',
      status: 'ACTIVE',
      memberCount: 2,
      contactEmail: 'service@gulfstar.ae',
      admins: <PlatformAccount>[
        PlatformAccount(
          userId: 'u-6',
          displayName: 'Salma Noor',
          email: 'salma@gulfstar.ae',
          emailMasked: 's***@gulfstar.ae',
          role: 'WORKSHOP_ADMIN',
          status: 'ACTIVE',
          workshopId: 'ws-2',
          primary: true,
          invitationExpiresAt: null,
        ),
      ],
      technicians: <PlatformAccount>[],
      pendingInvitations: <PlatformAccount>[],
    ),
    HierarchyWorkshop(
      id: 'ws-3',
      name: 'Crescent Garage',
      branchName: null,
      status: 'DISABLED',
      memberCount: 1,
      contactEmail: 'admin@crescentgarage.ae',
      admins: <PlatformAccount>[
        PlatformAccount(
          userId: 'u-7',
          displayName: 'Faisal Kareem',
          email: 'faisal@crescentgarage.ae',
          emailMasked: 'f***@crescentgarage.ae',
          role: 'WORKSHOP_ADMIN',
          status: 'DISABLED',
          workshopId: 'ws-3',
          primary: true,
          invitationExpiresAt: null,
        ),
      ],
      technicians: <PlatformAccount>[],
      pendingInvitations: <PlatformAccount>[],
    ),
  ],
);

class _RecordingWorkshopApi implements PlatformAdminApi {
  _RecordingWorkshopApi({this.createUserError, this.registerDelay});

  final Object? createUserError;
  final Completer<HierarchyWorkshop>? registerDelay;

  final List<({String name, String contactEmail, String? timezone})>
  registerCalls = [];
  final List<
    ({
      String email,
      String displayName,
      String temporaryPassword,
      String role,
      String workshopId,
    })
  >
  createUserCalls = [];
  final List<
    ({
      String id,
      String? name,
      String? contactEmail,
      String? timezone,
      List<String>? enabledLanguages,
      String? defaultLanguage,
    })
  >
  updateCalls = [];

  @override
  Future<HierarchyWorkshop> registerWorkshop({
    required String name,
    required String contactEmail,
    String? timezone,
  }) async {
    registerCalls.add((
      name: name,
      contactEmail: contactEmail,
      timezone: timezone,
    ));
    if (registerDelay != null) {
      return registerDelay!.future;
    }
    return HierarchyWorkshop(
      id: 'ws-created',
      name: name,
      branchName: null,
      status: 'ACTIVE',
      memberCount: 0,
      contactEmail: contactEmail,
      admins: const <PlatformAccount>[],
      technicians: const <PlatformAccount>[],
      pendingInvitations: const <PlatformAccount>[],
    );
  }

  @override
  Future<PlatformAccount> createUser({
    required String email,
    required String displayName,
    required String temporaryPassword,
    required String role,
    required String workshopId,
    String? bayAssignment,
    String? certifications,
  }) async {
    createUserCalls.add((
      email: email,
      displayName: displayName,
      temporaryPassword: temporaryPassword,
      role: role,
      workshopId: workshopId,
    ));
    if (createUserError != null) {
      throw createUserError!;
    }
    return PlatformAccount(
      userId: 'u-new',
      displayName: displayName,
      email: email,
      emailMasked: email,
      role: role,
      status: 'ACTIVE',
      workshopId: workshopId,
      primary: true,
      invitationExpiresAt: null,
    );
  }

  @override
  Future<HierarchyWorkshop> updateWorkshop(
    String id, {
    String? name,
    String? location,
    String? contactEmail,
    String? timezone,
    List<String>? enabledLanguages,
    String? defaultLanguage,
  }) async {
    updateCalls.add((
      id: id,
      name: name,
      contactEmail: contactEmail,
      timezone: timezone,
      enabledLanguages: enabledLanguages,
      defaultLanguage: defaultLanguage,
    ));
    return HierarchyWorkshop(
      id: id,
      name: name ?? 'Updated',
      branchName: null,
      status: 'ACTIVE',
      memberCount: 1,
      contactEmail: contactEmail,
      admins: const <PlatformAccount>[],
      technicians: const <PlatformAccount>[],
      pendingInvitations: const <PlatformAccount>[],
    );
  }

  @override
  Future<List<String>> timezones() async {
    return const <String>['Asia/Dubai', 'Asia/Riyadh', 'Europe/Berlin', 'UTC'];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<GoRouter> _pumpRouterApp(
  WidgetTester tester, {
  required Size size,
  required String initialLocation,
  required _RecordingWorkshopApi api,
  HierarchyResponse? hierarchy,
  bool timezonesFail = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: '/workshops',
        builder: (context, state) => inShell(
          '/workshops',
          WorkshopsScreen(
            initialQuery: state.uri.queryParameters['q'] ?? '',
            initialStatus: state.uri.queryParameters['status'] ?? '',
            initialView: state.uri.queryParameters['view'],
          ),
        ),
        routes: [
          GoRoute(
            path: 'new',
            builder: (context, state) =>
                inShell('/workshops', const WorkshopFormPage()),
          ),
          GoRoute(
            path: ':id/edit',
            builder: (context, state) => inShell(
              '/workshops',
              WorkshopFormPage(workshopId: state.pathParameters['id']),
            ),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) => Scaffold(
              body: Text(
                'DETAIL:${state.pathParameters['id']}:${state.uri.queryParameters['tab'] ?? ''}',
              ),
            ),
          ),
        ],
      ),
    ],
  );

  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: platformBaseOverrides(
        messages: workshopsTestMessages,
        extra: [
          hierarchyStateProvider.overrideWith(
            (ref) async => hierarchy ?? w3aHierarchyFixture,
          ),
          platformApiProvider.overrideWithValue(api),
          if (timezonesFail)
            timezonesProvider.overrideWith(
              (ref) async => throw StateError('catalog down'),
            )
          else
            timezonesProvider.overrideWith((ref) async => fixtureTimezones),
        ],
      ),
      child: UiStringsScope(
        strings: UiStrings.fromRemoteEnglish(workshopsTestMessages),
        child: MaterialApp.router(
          theme: platformTheme(),
          locale: const Locale('en'),
          supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          routerConfig: router,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets('search, status, and view URL state persist and filter rows', (
    tester,
  ) async {
    final api = _RecordingWorkshopApi();
    final router = await _pumpRouterApp(
      tester,
      size: const Size(1440, 900),
      initialLocation: '/workshops?q=Gulf&status=ACTIVE&view=list',
      api: api,
    );

    expect(find.text('Workshops'), findsWidgets);
    expect(find.text('3 workshops · 2 active'), findsOneWidget);
    expect(find.byKey(const Key('workshops-table')), findsOneWidget);
    expect(find.text('Gulf Star Auto'), findsOneWidget);
    expect(find.text('Al Rashid Motors'), findsNothing);
    expect(find.text('Crescent Garage'), findsNothing);

    await tester.tap(find.byKey(const Key('workshops-view-grid')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('workshops-grid')), findsOneWidget);
    expect(find.text('Gulf Star Auto'), findsOneWidget);
    expect(
      router.routeInformationProvider.value.uri.queryParameters['view'],
      'grid',
    );

    await tester.tap(find.byKey(const Key('workshops-status-ALL')));
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.queryParameters.containsKey(
        'status',
      ),
      isFalse,
    );
  });

  testWidgets('list and grid render identical data and row routes to record', (
    tester,
  ) async {
    final api = _RecordingWorkshopApi();
    final router = await _pumpRouterApp(
      tester,
      size: const Size(1440, 900),
      initialLocation: '/workshops',
      api: api,
    );

    expect(find.byKey(const Key('workshops-table')), findsOneWidget);
    expect(find.text('Al Rashid Motors'), findsOneWidget);
    expect(find.text('3 admins · 1 technician · 1 pending'), findsOneWidget);
    expect(find.text('1 admin · 0 technicians · 0 pending'), findsNWidgets(2));
    expect(find.textContaining('1 admins'), findsNothing);
    expect(find.text('ops@alrashidmotors.ae'), findsOneWidget);

    await tester.tap(find.byKey(const Key('workshops-view-grid')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('workshops-grid')), findsOneWidget);
    expect(find.text('Al Rashid Motors'), findsOneWidget);
    expect(find.text('3 admins · 1 technician · 1 pending'), findsOneWidget);
    expect(find.text('ops@alrashidmotors.ae'), findsOneWidget);

    await tester.tap(find.byKey(const Key('workshop-card-ws-1')));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/workshops/ws-1');
  });

  testWidgets(
    '390 phone layout has zero overflow and keeps rows fully visible',
    (tester) async {
      final api = _RecordingWorkshopApi();
      await _pumpRouterApp(
        tester,
        size: const Size(390, 844),
        initialLocation: '/workshops',
        api: api,
      );

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('workshops-phone-list')), findsOneWidget);
      final rowRect = tester.getRect(
        find.byKey(const Key('workshop-row-ws-1')),
      );
      expect(rowRect.right, lessThanOrEqualTo(390.0));
      expect(rowRect.left, greaterThanOrEqualTo(0.0));
    },
  );

  testWidgets(
    'empty, no-results clear filters, error retry, RTL and 200% scale work',
    (tester) async {
      var shouldFail = true;
      await pumpShot(
        tester,
        size: const Size(390, 844),
        overrides: platformBaseOverrides(
          messages: workshopsTestMessages,
          extra: [
            hierarchyStateProvider.overrideWith((ref) async {
              if (shouldFail) throw StateError('offline');
              return const HierarchyResponse(
                workshops: <HierarchyWorkshop>[],
                totalWorkshops: 0,
                totalAccounts: 0,
              );
            }),
          ],
        ),
        messages: workshopsTestMessages,
        child: const WorkshopsScreen(),
      );
      expect(find.byKey(const Key('workshops-error-card')), findsOneWidget);
      shouldFail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('workshops-empty-card')), findsOneWidget);

      await pumpShot(
        tester,
        size: const Size(390, 844),
        overrides: platformBaseOverrides(
          messages: workshopsTestMessages,
          extra: [
            hierarchyStateProvider.overrideWith(
              (ref) async => w3aHierarchyFixture,
            ),
          ],
        ),
        messages: workshopsTestMessages,
        child: const WorkshopsScreen(initialQuery: 'no-such-workshop'),
      );
      expect(
        find.byKey(const Key('workshops-no-results-card')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('workshops-clear-filters-btn')));
      await tester.pumpAndSettle();
      expect(find.text('Al Rashid Motors'), findsOneWidget);

      await pumpShot(
        tester,
        size: const Size(390, 844),
        locale: const Locale('ar'),
        textScale: 2.0,
        overrides: platformBaseOverrides(
          messages: workshopsTestMessages,
          extra: [
            hierarchyStateProvider.overrideWith(
              (ref) async => w3aHierarchyFixture,
            ),
          ],
        ),
        messages: workshopsTestMessages,
        child: const WorkshopsScreen(),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'create calls registerWorkshop + createUser and routes to record',
    (tester) async {
      final api = _RecordingWorkshopApi();
      final router = await _pumpRouterApp(
        tester,
        size: const Size(1440, 900),
        initialLocation: '/workshops/new',
        api: api,
      );

      expect(
        tester.getSize(find.byKey(const Key('workshop-form-column'))).width,
        lessThanOrEqualTo(720.0),
      );
      expect(
        tester.getSize(find.byKey(const Key('input-workshop-name'))).width,
        lessThanOrEqualTo(720.0),
      );
      expect(
        tester.getSize(find.byKey(const Key('input-workshop-email'))).width,
        lessThanOrEqualTo(720.0),
      );

      // Invalid submit focuses first invalid field (name)
      await tester.tap(find.byKey(const Key('workshop-form-submit')));
      await tester.pumpAndSettle();
      expect(find.text('This field is required.'), findsWidgets);
      expect(
        FocusManager.instance.primaryFocus?.enclosingScope?.focusedChild,
        isNotNull,
      );

      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('input-workshop-name')),
          matching: find.byType(TextField),
        ),
        'Oasis Motors',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('input-workshop-email')),
          matching: find.byType(TextField),
        ),
        'ops@oasismotors.ae',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('input-workshop-admin-password')),
          matching: find.byType(TextField),
        ),
        'StrongPass!234',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('input-workshop-admin-password-confirm')),
          matching: find.byType(TextField),
        ),
        'StrongPass!234',
      );

      await tester.tap(find.byKey(const Key('workshop-form-submit')));
      await tester.pumpAndSettle();

      expect(api.registerCalls, [
        (
          name: 'Oasis Motors',
          contactEmail: 'ops@oasismotors.ae',
          timezone: 'Asia/Dubai',
        ),
      ]);
      expect(api.createUserCalls.length, 1);
      expect(api.createUserCalls.first.role, 'WORKSHOP_ADMIN');
      expect(api.createUserCalls.first.workshopId, 'ws-created');
      expect(
        router.routeInformationProvider.value.uri.path,
        '/workshops/ws-created',
      );
    },
  );

  testWidgets(
    'partial admin failure shows blocking banner with Add administrator and Continue',
    (tester) async {
      final api = _RecordingWorkshopApi(
        createUserError: StateError('email taken'),
      );
      final router = await _pumpRouterApp(
        tester,
        size: const Size(1440, 900),
        initialLocation: '/workshops/new',
        api: api,
      );

      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('input-workshop-name')),
          matching: find.byType(TextField),
        ),
        'Oasis Motors',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('input-workshop-email')),
          matching: find.byType(TextField),
        ),
        'ops@oasismotors.ae',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('input-workshop-admin-password')),
          matching: find.byType(TextField),
        ),
        'StrongPass!234',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('input-workshop-admin-password-confirm')),
          matching: find.byType(TextField),
        ),
        'StrongPass!234',
      );

      await tester.tap(find.byKey(const Key('workshop-form-submit')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('workshop-partial-admin-banner')),
        findsOneWidget,
      );
      expect(
        find.text('Workshop created — administrator not added'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('workshop-partial-add-admin')));
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.toString(),
        '/workshops/ws-created?tab=staff',
      );
    },
  );

  testWidgets(
    'edit pre-selects stored timezone, sends it, and disables submit while busy',
    (tester) async {
      final api = _RecordingWorkshopApi();
      final router = await _pumpRouterApp(
        tester,
        size: const Size(1440, 900),
        initialLocation: '/workshops/ws-1/edit',
        api: api,
      );

      expect(find.text('Edit workshop'), findsOneWidget);
      expect(
        find.byKey(const Key('input-workshop-admin-password')),
        findsNothing,
      );
      // Stored zone (fixture ws-1) is pre-selected in the picker.
      expect(
        find.descendant(
          of: find.byKey(const Key('input-workshop-timezone')),
          matching: find.text('Asia/Riyadh'),
        ),
        findsOneWidget,
      );

      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('input-workshop-name')),
          matching: find.byType(TextField),
        ),
        'Al Rashid Motors HQ',
      );
      await tester.tap(find.byKey(const Key('workshop-form-submit')));
      await tester.pumpAndSettle();

      // A record holding a List cannot be compared with ==; check each field.
      final updateCall = api.updateCalls.single;
      expect(updateCall.id, 'ws-1');
      expect(updateCall.name, 'Al Rashid Motors HQ');
      expect(updateCall.contactEmail, 'ops@alrashidmotors.ae');
      expect(updateCall.timezone, 'Asia/Riyadh');
      // No stored subset: every bundled language is sent back (the server
      // stores NULL for the full list).
      expect(updateCall.enabledLanguages, <String>['en', 'ar', 'es', 'fr']);
      expect(updateCall.defaultLanguage, 'en');
      expect(router.routeInformationProvider.value.uri.path, '/workshops/ws-1');

      // Busy disables primary on create

      final completer = Completer<HierarchyWorkshop>();
      final busyApi = _RecordingWorkshopApi(registerDelay: completer);
      await _pumpRouterApp(
        tester,
        size: const Size(1440, 900),
        initialLocation: '/workshops/new',
        api: busyApi,
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('input-workshop-name')),
          matching: find.byType(TextField),
        ),
        'Busy Motors',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('input-workshop-email')),
          matching: find.byType(TextField),
        ),
        'busy@motors.ae',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('input-workshop-admin-password')),
          matching: find.byType(TextField),
        ),
        'StrongPass!234',
      );
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('input-workshop-admin-password-confirm')),
          matching: find.byType(TextField),
        ),
        'StrongPass!234',
      );
      await tester.tap(find.byKey(const Key('workshop-form-submit')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('workshop-form-submit')));
      await tester.pump();
      expect(busyApi.registerCalls.length, 1);

      completer.complete(
        const HierarchyWorkshop(
          id: 'ws-busy',
          name: 'Busy Motors',
          branchName: null,
          status: 'ACTIVE',
          memberCount: 0,
          contactEmail: 'busy@motors.ae',
          admins: <PlatformAccount>[],
          technicians: <PlatformAccount>[],
          pendingInvitations: <PlatformAccount>[],
        ),
      );
      await tester.pumpAndSettle();
    },
  );

  testWidgets('edit saves the org language subset and default', (tester) async {
    final api = _RecordingWorkshopApi();
    await _pumpRouterApp(
      tester,
      size: const Size(1440, 900),
      initialLocation: '/workshops/ws-1/edit',
      api: api,
    );

    // Uncheck French, then make Arabic the organisation default.
    await tester.ensureVisible(find.byKey(const Key('org-language-fr')));
    await tester.tap(find.byKey(const Key('org-language-fr')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('input-org-default-language')),
    );
    await tester.tap(find.byKey(const Key('input-org-default-language')));
    await tester.pumpAndSettle();
    // PtDropdown items are language codes, not native names.
    await tester.tap(find.text('ar').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('workshop-form-submit')));
    await tester.pumpAndSettle();

    expect(api.updateCalls.single.enabledLanguages, <String>['en', 'ar', 'es']);
    expect(api.updateCalls.single.defaultLanguage, 'ar');
  });

  testWidgets('create timezone picker selection is submitted', (tester) async {
    final api = _RecordingWorkshopApi();
    await _pumpRouterApp(
      tester,
      size: const Size(1440, 900),
      initialLocation: '/workshops/new',
      api: api,
    );

    expect(find.byKey(const Key('input-workshop-timezone')), findsOneWidget);
    await tester.tap(find.byKey(const Key('input-workshop-timezone')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Europe/Berlin').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('input-workshop-name')),
        matching: find.byType(TextField),
      ),
      'Oasis Motors',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('input-workshop-email')),
        matching: find.byType(TextField),
      ),
      'ops@oasismotors.ae',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('input-workshop-admin-password')),
        matching: find.byType(TextField),
      ),
      'StrongPass!234',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('input-workshop-admin-password-confirm')),
        matching: find.byType(TextField),
      ),
      'StrongPass!234',
    );

    await tester.tap(find.byKey(const Key('workshop-form-submit')));
    await tester.pumpAndSettle();

    expect(api.registerCalls.single.timezone, 'Europe/Berlin');
  });

  testWidgets('timezone catalog failure falls back to the selected zone', (
    tester,
  ) async {
    final api = _RecordingWorkshopApi();
    await _pumpRouterApp(
      tester,
      size: const Size(1440, 900),
      initialLocation: '/workshops/new',
      api: api,
      timezonesFail: true,
    );

    expect(
      find.descendant(
        of: find.byKey(const Key('input-workshop-timezone')),
        matching: find.text('Asia/Dubai'),
      ),
      findsOneWidget,
    );

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('input-workshop-name')),
        matching: find.byType(TextField),
      ),
      'Oasis Motors',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('input-workshop-email')),
        matching: find.byType(TextField),
      ),
      'ops@oasismotors.ae',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('input-workshop-admin-password')),
        matching: find.byType(TextField),
      ),
      'StrongPass!234',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('input-workshop-admin-password-confirm')),
        matching: find.byType(TextField),
      ),
      'StrongPass!234',
    );

    await tester.tap(find.byKey(const Key('workshop-form-submit')));
    await tester.pumpAndSettle();

    expect(api.registerCalls.single.timezone, 'Asia/Dubai');
  });
}
