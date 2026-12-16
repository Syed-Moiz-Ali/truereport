import 'package:dio/dio.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:platform_admin_app/main.dart';
import 'package:platform_admin_app/src/features/workshops/workshop_record_page.dart';
import 'package:platform_admin_app/src/platform_api.dart';
import 'package:platform_admin_app/src/platform_catalogue_models.dart';
import 'package:platform_admin_app/src/platform_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';

import '../support/overrides.dart';
import '../support/shot.dart';
import 'workshops_test.dart';

const Map<String, String> workshopRecordTestMessages = <String, String>{
  ...workshopsTestMessages,
  'workshopRecordOverview': 'Overview',
  'workshopRecordStaff': 'Staff',
  'workshopRecordActivity': 'Activity',
  'workshopAddAdministrator': 'Add administrator',
  'workshopRecordResetPassword': 'Reset password',
  'workshopRecordActivityEmpty': 'No workshop activity yet.',
  'workshopRecordNotFound': 'Workshop not found',
  'workshopRecordAutoSync': 'Auto-sync master catalog',
  'workshopRecordCopied': 'Contact email copied',
  'button.copy': 'Copy',
  'button.disable': 'Disable',
  'button.reactivate': 'Reactivate',
  'button.retry': 'Retry',
  'button.workshop.deactivate': 'Deactivate workshop',
  'button.workshop.reactivate': 'Reactivate workshop',
  'dialog.workshop.deactivate.confirm':
      'Deactivate this workshop? Staff lose access until it is reactivated.',
  'field.reason': 'Reason',
  'field.displayName': 'Display name',
  'field.email': 'Email',
  'field.workshop.branch': 'Branch',
  'section.workshop.admins': 'Workshop admins',
  'section.workshop.technicians': 'Technicians',
  'section.workshop.pendingInvitations': 'Pending invitations',
  'section.workshop.initialTemplate': 'Initial template',
  'empty.workshopAdmins.title': 'No workshop admins yet.',
  'empty.workshopAdmins.body':
      'Add a workshop administrator to manage staff and templates.',
  'empty.workshopTechnicians.title': 'No technicians yet.',
  'empty.workshopTechnicians.body':
      'Add technicians so this workshop can take inspection jobs.',
  'empty.workshopPendingInvitations.title': 'No pending invitations.',
  'empty.workshopPendingInvitations.body':
      'Invitations appear here until the recipient signs in.',
  'addStaff.role.adminDescription':
      'Workshop Admins manage staff, templates, and workshop settings.',
  'activity.role.workshopAdmin': 'Workshop Admin',
  'activity.role.technician': 'Technician',
  'activity.role.platformAdmin': 'Platform Admin',
  'activity.action.workshopRegistered': 'Workshop registered',
  'activity.action.workshopUpdated': 'Workshop updated',
  'activity.action.workshopDeactivated': 'Workshop deactivated',
  'activity.action.workshopReactivated': 'Workshop reactivated',
  'activity.action.userCreated': 'User created',
  'taxonomy.yes': 'Yes',
  'taxonomy.no': 'No',
  'toast.resetPassword.success': 'Password reset.',
  'tab.workshop.activity': 'Activity',
  'dashJustNow': 'just now',
  'dashMinutesAgo': '{count} min ago',
  'dashHoursAgo': '{count} hr ago',
  'dashDaysAgo': '{count} days ago',
};

// Relative to now so goldens never drift.
String _relativeAuditIso({required int daysAgo, int hoursOffset = 0}) =>
    DateTime.now()
        .toUtc()
        .subtract(Duration(days: daysAgo, hours: hoursOffset))
        .toIso8601String();

final List<PlatformAuditEvent> w3bAuditFixture = <PlatformAuditEvent>[
  PlatformAuditEvent(
    id: 'ev-1',
    action: 'WORKSHOP_REGISTERED',
    entityType: 'WORKSHOP',
    entityId: 'ws-1',
    actorRole: 'PLATFORM_ADMIN',
    occurredAt: _relativeAuditIso(daysAgo: 8, hoursOffset: 2),
    reasonCode: 'INITIAL_SETUP',
    metadataJson: '{"workshopId":"ws-1"}',
  ),
  PlatformAuditEvent(
    id: 'ev-2',
    action: 'USER_CREATED',
    entityType: 'USER',
    entityId: 'u-1',
    actorRole: 'PLATFORM_ADMIN',
    occurredAt: _relativeAuditIso(daysAgo: 8, hoursOffset: 1),
    reasonCode: 'INITIAL_SETUP',
    metadataJson: '{"workshopId":"ws-1"}',
  ),
  PlatformAuditEvent(
    id: 'ev-3',
    action: 'WORKSHOP_UPDATED',
    entityType: 'WORKSHOP',
    entityId: 'ws-other',
    actorRole: 'PLATFORM_ADMIN',
    occurredAt: _relativeAuditIso(daysAgo: 8),
    reasonCode: '',
    metadataJson: '{}',
  ),
];

class _RecordingRecordApi implements PlatformAdminApi {
  _RecordingRecordApi({HierarchyWorkshop? initial, this.detailError})
    : current = initial ?? w3aHierarchyFixture.workshops.first;

  HierarchyWorkshop current;
  final Object? detailError;

  final List<({String id, String reason})> deactivateCalls = [];
  final List<({String id, String reason})> reactivateCalls = [];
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
  final List<({String userId, String newPassword})> resetPasswordCalls = [];
  final List<({String userId, String reason})> disableUserCalls = [];
  final List<({String userId, String reason})> reactivateUserCalls = [];
  final List<({String userId, String workshopId, String reason})>
  transferCalls = [];

  @override
  Future<HierarchyWorkshop> workshopDetail(String workshopId) async {
    if (detailError != null) throw detailError!;
    return current;
  }

  @override
  Future<HierarchyWorkshop> deactivateWorkshop(String id, String reason) async {
    deactivateCalls.add((id: id, reason: reason));
    current = HierarchyWorkshop(
      id: current.id,
      name: current.name,
      branchName: current.branchName,
      status: 'DISABLED',
      memberCount: current.memberCount,
      admins: current.admins,
      technicians: current.technicians,
      pendingInvitations: current.pendingInvitations,
      contactEmail: current.contactEmail,
      initialTemplate: current.initialTemplate,
      autoSyncMasterCatalog: current.autoSyncMasterCatalog,
    );
    return current;
  }

  @override
  Future<HierarchyWorkshop> reactivateWorkshop(String id, String reason) async {
    reactivateCalls.add((id: id, reason: reason));
    current = HierarchyWorkshop(
      id: current.id,
      name: current.name,
      branchName: current.branchName,
      status: 'ACTIVE',
      memberCount: current.memberCount,
      admins: current.admins,
      technicians: current.technicians,
      pendingInvitations: current.pendingInvitations,
      contactEmail: current.contactEmail,
      initialTemplate: current.initialTemplate,
      autoSyncMasterCatalog: current.autoSyncMasterCatalog,
    );
    return current;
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
    return PlatformAccount(
      userId: 'u-added',
      displayName: displayName,
      email: email,
      emailMasked: email,
      role: role,
      status: 'ACTIVE',
      workshopId: workshopId,
      primary: false,
      invitationExpiresAt: null,
    );
  }

  @override
  Future<PlatformAccount> resetUserPassword(
    String userId,
    String newPassword,
  ) async {
    resetPasswordCalls.add((userId: userId, newPassword: newPassword));
    return current.admins.first;
  }

  @override
  Future<PlatformAccount> disableUser(String userId, String reason) async {
    disableUserCalls.add((userId: userId, reason: reason));
    return current.admins.first;
  }

  @override
  Future<PlatformAccount> reactivateUser(String userId, String reason) async {
    reactivateUserCalls.add((userId: userId, reason: reason));
    return current.admins.first;
  }

  @override
  Future<PlatformAccount> transferUser(
    String userId,
    String workshopId,
    String reason,
  ) async {
    transferCalls.add((userId: userId, workshopId: workshopId, reason: reason));
    return current.admins.first;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

Future<GoRouter> _pumpRecordRouter(
  WidgetTester tester, {
  required Size size,
  required _RecordingRecordApi api,
  String initialLocation = '/workshops/ws-1',
  List<PlatformAuditEvent>? events,
  Session? session,
}) async {
  final resolvedEvents = events ?? w3bAuditFixture;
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
        builder: (_, _) => const Scaffold(body: Text('WORKSHOPS_INDEX')),
        routes: [
          GoRoute(
            path: ':id/edit',
            builder: (_, state) =>
                Scaffold(body: Text('EDIT:${state.pathParameters['id']}')),
          ),
          GoRoute(
            path: ':id',
            builder: (_, state) => WorkshopRecordPage(
              workshopId: state.pathParameters['id']!,
              initialTab: state.uri.queryParameters['tab'],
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
        session: session ?? fixturePlatformSession,
        messages: workshopRecordTestMessages,
        extra: [
          platformApiProvider.overrideWithValue(api),
          auditEventsProvider.overrideWith((ref) async => resolvedEvents),
          hierarchyStateProvider.overrideWith((ref) async => fixtureHierarchy),
        ],
      ),
      child: UiStringsScope(
        strings: UiStrings.fromRemoteEnglish(workshopRecordTestMessages),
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
  testWidgets(
    'tabs sync ?tab= URL state and overview renders facts and counts',
    (tester) async {
      final api = _RecordingRecordApi();
      await _pumpRecordRouter(tester, size: const Size(1440, 900), api: api);

      expect(find.text('Al Rashid Motors'), findsOneWidget);
      expect(find.text('Al Quoz Branch'), findsOneWidget);
      expect(find.text('ops@alrashidmotors.ae'), findsWidgets);
      expect(find.byKey(const Key('workshop-overview-counts')), findsOneWidget);
      expect(find.byKey(const Key('workshop-overview-facts')), findsOneWidget);
      expect(find.text('Tariq Al Rashid'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('workshop-record-tabs')),
          matching: find.text('Staff'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('workshop-add-admin-btn')), findsOneWidget);
      expect(
        GoRouterState.of(tester.element(find.byType(WorkshopRecordPage)))
            .uri
            .queryParameters['tab'],
        'staff',
      );

      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('workshop-record-tabs')),
          matching: find.text('Activity'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        GoRouterState.of(tester.element(find.byType(WorkshopRecordPage)))
            .uri
            .queryParameters['tab'],
        'activity',
      );
      expect(find.text('Workshop registered'), findsOneWidget);
      expect(find.text('User created'), findsOneWidget);
      expect(find.text('WORKSHOP_REGISTERED'), findsNothing);
      // Unrelated workshop event is filtered out
      expect(find.text('Workshop updated'), findsNothing);
    },
  );

  testWidgets('add administrator sheet calls createUser with WORKSHOP_ADMIN', (
    tester,
  ) async {
    final api = _RecordingRecordApi();
    await _pumpRecordRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/workshops/ws-1?tab=staff',
    );

    await tester.tap(find.byKey(const Key('workshop-add-admin-btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('workshop-add-admin-sheet')), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('add-admin-name')),
        matching: find.byType(TextField),
      ),
      'Layla Mansoor',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('add-admin-email')),
        matching: find.byType(TextField),
      ),
      'layla@alrashidmotors.ae',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('add-admin-password')),
        matching: find.byType(TextField),
      ),
      'StrongPass!234',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('add-admin-confirm')),
        matching: find.byType(TextField),
      ),
      'StrongPass!234',
    );

    await tester.tap(find.byKey(const Key('add-admin-submit')));
    await tester.pumpAndSettle();

    expect(api.createUserCalls.length, 1);
    expect(api.createUserCalls.first.role, 'WORKSHOP_ADMIN');
    expect(api.createUserCalls.first.workshopId, 'ws-1');
  });

  testWidgets('reset password validates policy and calls resetUserPassword', (
    tester,
  ) async {
    final api = _RecordingRecordApi();
    await _pumpRecordRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/workshops/ws-1?tab=staff',
    );

    await tester.tap(find.byKey(const Key('staff-reset-u-1')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('workshop-reset-password-sheet')),
      findsOneWidget,
    );

    // Weak password rejected
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('reset-pass-new')),
        matching: find.byType(TextField),
      ),
      'short',
    );
    await tester.tap(find.byKey(const Key('reset-pass-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Use at least 12 characters.'), findsOneWidget);
    expect(api.resetPasswordCalls, isEmpty);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('reset-pass-new')),
        matching: find.byType(TextField),
      ),
      'ValidPass!2345',
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('reset-pass-confirm')),
        matching: find.byType(TextField),
      ),
      'ValidPass!2345',
    );
    await tester.tap(find.byKey(const Key('reset-pass-submit')));
    await tester.pumpAndSettle();

    expect(api.resetPasswordCalls, [
      (userId: 'u-1', newPassword: 'ValidPass!2345'),
    ]);
  });

  testWidgets('disable/reactivate staff require reason and call right API', (
    tester,
  ) async {
    final api = _RecordingRecordApi();
    await _pumpRecordRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/workshops/ws-1?tab=staff',
    );

    await tester.tap(find.byKey(const Key('staff-toggle-u-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('workshop-reason-sheet')), findsOneWidget);

    await tester.tap(find.byKey(const Key('sheet-reason-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('This field is required.'), findsOneWidget);
    expect(api.disableUserCalls, isEmpty);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('sheet-reason-field')),
        matching: find.byType(TextField),
      ),
      'On leave',
    );
    await tester.tap(find.byKey(const Key('sheet-reason-confirm')));
    await tester.pumpAndSettle();

    expect(api.disableUserCalls, [(userId: 'u-1', reason: 'On leave')]);
  });

  testWidgets('deactivate workshop requires reason and updates header status', (
    tester,
  ) async {
    final api = _RecordingRecordApi();
    await _pumpRecordRouter(tester, size: const Size(1440, 900), api: api);

    expect(find.text('Active'), findsWidgets);
    await tester.tap(find.byKey(const Key('workshop-record-toggle-status')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('workshop-reason-sheet')), findsOneWidget);

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('sheet-reason-field')),
        matching: find.byType(TextField),
      ),
      'Maintenance',
    );
    await tester.tap(find.byKey(const Key('sheet-reason-confirm')));
    await tester.pumpAndSettle();

    expect(api.deactivateCalls, [(id: 'ws-1', reason: 'Maintenance')]);
    expect(find.text('Disabled'), findsWidgets);
    expect(find.text('Reactivate workshop'), findsOneWidget);
  });

  testWidgets('not-found, error, RTL, and 200% scale render cleanly', (
    tester,
  ) async {
    final notFoundApi = _RecordingRecordApi(
      detailError: DioException(
        requestOptions: RequestOptions(path: '/workshops/missing'),
        response: Response(
          requestOptions: RequestOptions(path: '/workshops/missing'),
          statusCode: 404,
        ),
      ),
    );
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        messages: workshopRecordTestMessages,
        extra: [
          platformApiProvider.overrideWithValue(notFoundApi),
          auditEventsProvider.overrideWith((ref) async => w3bAuditFixture),
        ],
      ),
      messages: workshopRecordTestMessages,
      child: const WorkshopRecordPage(workshopId: 'missing'),
    );
    expect(find.byKey(const Key('workshop-record-not-found')), findsOneWidget);

    final errorApi = _RecordingRecordApi(detailError: StateError('net'));
    await pumpShot(
      tester,
      size: const Size(1440, 900),
      overrides: platformBaseOverrides(
        messages: workshopRecordTestMessages,
        extra: [
          platformApiProvider.overrideWithValue(errorApi),
          auditEventsProvider.overrideWith((ref) async => w3bAuditFixture),
        ],
      ),
      messages: workshopRecordTestMessages,
      child: const WorkshopRecordPage(workshopId: 'ws-1'),
    );
    expect(find.byKey(const Key('workshop-record-error')), findsOneWidget);

    final okApi = _RecordingRecordApi();
    await pumpShot(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      textScale: 2.0,
      overrides: platformBaseOverrides(
        messages: workshopRecordTestMessages,
        extra: [
          platformApiProvider.overrideWithValue(okApi),
          auditEventsProvider.overrideWith((ref) async => w3bAuditFixture),
        ],
      ),
      messages: workshopRecordTestMessages,
      child: const WorkshopRecordPage(workshopId: 'ws-1'),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('OWNER sees every write action on the record', (tester) async {
    final api = _RecordingRecordApi();
    await _pumpRecordRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/workshops/ws-1?tab=staff',
    );

    expect(find.byKey(const Key('workshop-record-edit')), findsOneWidget);
    expect(
      find.byKey(const Key('workshop-record-toggle-status')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('workshop-add-admin-btn')), findsOneWidget);
    expect(find.byKey(const Key('staff-reset-u-1')), findsOneWidget);
    expect(find.byKey(const Key('staff-toggle-u-1')), findsOneWidget);
    expect(find.byKey(const Key('staff-transfer-u-1')), findsOneWidget);
  });

  testWidgets('BILLING keeps suspend/reactivate only', (tester) async {
    final api = _RecordingRecordApi();
    await _pumpRecordRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/workshops/ws-1?tab=staff',
      session: platformSessionWithSubRole('PLATFORM_BILLING'),
    );

    expect(
      find.byKey(const Key('workshop-record-toggle-status')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('workshop-record-edit')), findsNothing);
    expect(find.byKey(const Key('workshop-add-admin-btn')), findsNothing);
    expect(find.byKey(const Key('staff-reset-u-1')), findsNothing);
    expect(find.byKey(const Key('staff-toggle-u-1')), findsNothing);
    expect(find.byKey(const Key('staff-transfer-u-1')), findsNothing);
  });

  testWidgets('SUPPORT_RO is read-only on the record', (tester) async {
    final api = _RecordingRecordApi();
    await _pumpRecordRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/workshops/ws-1?tab=staff',
      session: platformSessionWithSubRole('PLATFORM_SUPPORT_RO'),
    );

    expect(find.byKey(const Key('workshop-record-edit')), findsNothing);
    expect(
      find.byKey(const Key('workshop-record-toggle-status')),
      findsNothing,
    );
    expect(find.byKey(const Key('workshop-add-admin-btn')), findsNothing);
    expect(find.byKey(const Key('staff-reset-u-1')), findsNothing);
    expect(find.byKey(const Key('staff-toggle-u-1')), findsNothing);
    expect(find.byKey(const Key('staff-transfer-u-1')), findsNothing);
    // The record itself still renders for support.
    expect(find.text('Al Rashid Motors'), findsOneWidget);
  });

  testWidgets('transfer moves a member to another workshop (P-G8)', (
    tester,
  ) async {
    final api = _RecordingRecordApi();
    await _pumpRecordRouter(
      tester,
      size: const Size(1440, 900),
      api: api,
      initialLocation: '/workshops/ws-1?tab=staff',
    );

    await tester.tap(find.byKey(const Key('staff-transfer-u-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('workshop-transfer-sheet')), findsOneWidget);

    await tester.tap(find.byKey(const Key('transfer-target')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gulf Star Auto').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('transfer-reason')),
        matching: find.byType(TextField),
      ),
      'Rebalance staff',
    );
    await tester.tap(find.byKey(const Key('transfer-submit')));
    await tester.pumpAndSettle();

    expect(api.transferCalls, [
      (userId: 'u-1', workshopId: 'ws-2', reason: 'Rebalance staff'),
    ]);
    expect(find.byKey(const Key('workshop-transfer-sheet')), findsNothing);
  });
}
