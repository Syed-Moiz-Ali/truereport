/// J10 final audit matrix: multi-breakpoint layout (360..1440), EN/AR/200%/1.5x,
/// F1-F7 regression pins, and Flutter accessibility guidelines.
library;

import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/auth/signin/technician_sign_in_page.dart';
import 'package:technician_app/src/features/profile/notification_inbox_page.dart';
import 'package:technician_app/src/features/profile/profile_page.dart';
import 'package:technician_app/src/features/review/signature_screen.dart';
import 'package:technician_app/src/features/review/technician_completed_page.dart';
import 'package:technician_app/src/features/sync/sync_conflict_page.dart';
import 'package:technician_app/src/features/sync/sync_providers.dart';
import 'package:technician_app/src/features/sync/sync_screen.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';

import '../support/fixtures.dart' as fixtures;

class _SignedIn extends AuthController {
  @override
  Future<Session?> build() async => const Session(
    accessToken: 'audit-token',
    refreshToken: 'audit-refresh',
    user: User(
      id: 'tech-17',
      email: 'omar.haddad@truereport.test',
      displayName: 'Omar Haddad',
      platformAdmin: false,
      totpEnabled: false,
    ),
    memberships: <Membership>[
      Membership(
        workshopId: 'ws-1',
        workshopName: 'Al Quoz Auto Care',
        role: Role.technician,
      ),
    ],
  );
}

const Map<String, String> _bundle = <String, String>{
  'appTitle': 'TrueReport',
  'appTitleTechnician': 'TrueReport Technician',
  'roleTechnician': 'Technician',
  'technicianSignInSheetTitle': 'Sign in',
  'emailLabel': 'Email',
  'passwordLabel': 'Password',
  'technicianEmailHint': 'name@workshop.com',
  'technicianPasswordHint': 'Enter your password',
  'signInButton': 'Sign in',
  'signingIn': 'Signing in...',
  'showPassword': 'Show password',
  'hidePassword': 'Hide password',
  'technicianSignInOffline': 'Offline',
  'technicianSignInAccessLine': 'Workshop technician access',
  'technicianSignInProofInspections': 'Structured checklists',
  'technicianSignInProofOffline': 'Works offline',
  'technicianSignInProofVerified': 'Verified reports',
  'technicianProfileTitle': 'Profile',
  'technicianSyncTitle': 'Sync',
  'technicianSyncChange': '{count} change',
  'technicianSyncChanges': '{count} changes',
  'technicianSyncChangesOnPhone': '{count, plural, =1{1 change on this phone} other{{count} changes on this phone}}',
  'technicianSyncWaiting': 'Waiting to sync',
  'technicianSyncOldest': 'Oldest {time}',
  'technicianSyncNow': 'Sync now',
  'technicianSyncAllClear': 'Everything is synced',
  'technicianSyncOnline': 'Online',
  'technicianSyncOffline': 'Offline',
  'technicianSyncJobSingle': '{count} job',
  'technicianSyncJobsCount': '{count} jobs',
  'technicianConflictSingle': '{count} conflict',
  'technicianSyncConflictsCount': '{count} conflicts',
  'technicianSyncStateWaiting': 'Waiting',
  'technicianSyncStateQueued': 'Queued',
  'technicianSyncTypeInspection': 'Inspection answer',
  'technicianSyncFailedOpen': 'Open item',
  'technicianSyncFailedRetry': 'Retry',
  'technicianSyncReview': 'Review',
  'technicianSessionSyncPending': 'Sync pending',
  'technicianAllSynced': 'No changes waiting to sync',
  'successSynced': 'Synced',
  'jobsNotificationsTab': 'Notifications',
  'technicianInboxTitle': 'Inbox',
  'technicianInboxUnread': '{count} unread',
  'technicianInboxEmpty': 'You\'re all caught up',
  'technicianInboxMarkRead': 'Mark read',
  'technicianInboxFallbackTitle': 'Notification',
  'technicianInboxTodayAt': 'Today, {time}',
  'technicianInboxHoursAgo': '{count}h ago',
  'technicianInboxMinutesAgo': '{count}m ago',
  'technicianInboxJustNow': 'Just now',
  'technicianInboxLoadMore': 'Load more',
  'notification.JOB_ASSIGNED': 'Inspection assigned',
  'settingsLanguage': 'Language',
  'signOut': 'Sign out',
  'technicianSignOutBody': 'You will need to sign in again.',
  'technicianConflictTitle': 'Conflict',
  'technicianConflictCounter': '{index} of {total} total',
  'technicianSyncConflictHint': 'This item changed on the workshop\'s side.',
  'technicianConflictWorkshop': 'Workshop\'s version',
  'technicianConflictYours': 'Your version',
  'technicianConflictChanged': 'Changed',
  'technicianConflictUseWorkshop': 'Use the workshop\'s version',
  'technicianConflictKeepMine': 'Keep my version',
  'technicianConflictLater': 'Decide later',
  'technicianConflictWorkshopNote':
      'Your entry on this phone will be replaced by the workshop\'s version.',
  'technicianConflictKeepMineNote':
      'Keeping your version will overwrite the workshop\'s version.',
  'technicianSyncConflictsLabel': 'Conflicts',
  'technicianSyncRetryAll': 'Retry all',
  'technicianSyncConnectToSync': 'Connect to sync',
  'technicianConflictServer': 'Server',
  'technicianConflictUseServer': 'Use server version',
  'technicianConflictServerNote':
      'Your entry on this phone will be replaced by the server version.',
  'technicianConflictMineNote': 'Your version will upload again using the latest server revision as its base.',
  'technicianConflictResolvedServer': 'Server version applied on this phone.',
  'technicianConflictResolvedMine':
      'Your version kept. It uploads again on the next sync.',
  'technicianBackToSync': 'Back to sync',
  'technicianEvidenceCancel': 'Cancel upload',
  'severity': 'Severity',
  'technicianScore': 'Score',
  'technicianMeasurement': 'Measurement',
  'technicianNotes': 'Notes',
  'attentionRecommended': 'Attention recommended',
  'notApplicable': 'Not applicable',
  'notChecked': 'Not checked',
  'moderate': 'Moderate',
  'major': 'Major',
  'safetyCritical': 'Safety critical',
  'technicianSyncStateFailed': 'Failed',
  'technicianSyncStateSyncing': 'Syncing',
  'technicianSyncTypeEvidence': 'Photos & video',
  'technicianSyncFailedBody': 'Could not upload yet. Open the item or retry.',
  'technicianSignatureTitle': 'Customer signature',
  'technicianSignerNameLabel': 'Signer name',
  'technicianSignerNameHint': 'Full name',
  'technicianSignerHelper': 'The person handing over the car.',
  'technicianSignaturePadLabel': 'Sign below',
  'technicianSignatureRequiredHelper': 'Type the name and sign to save.',
  'technicianClear': 'Clear',
  'technicianUndo': 'Undo',
  'technicianSaveSignature': 'Save signature',
  'technicianBackToSummary': 'Back to summary',
  'technicianCompletedTitle': 'Inspection complete',
  'technicianCompletedBody': 'Sent for review.',
  'technicianBackToJobs': 'Back to jobs',
  'technicianSummaryJobReference': 'Job reference',
  'technicianSummaryVehicle': 'Vehicle',
  'technicianSummaryPlate': 'Plate',
  'technicianSummaryItems': 'Items',
  'technicianSummaryDraftScore': 'Draft score',
  'technicianSummaryGrade': 'Grade',
  'technicianSummaryNotGraded': 'Not graded',
  'technicianItemsAssessed': '{done} of {total} assessed',
  'technicianCompletedErrorBody':
      'Could not load the handover receipt. Check your connection and retry.',
  'statusPendingReview': 'Pending Review',
  'result': 'Result',
  'noIssueObserved': 'No issue observed',
  'defectFound': 'Defect found',
  'commonBack': 'Back',
  'close': 'Close',
  'error': 'Something went wrong',
  'genericError': 'Something went wrong. Try again.',
  'retryAction': 'Retry',
};

const _matrixSizes = <Size>[
  Size(360, 800),
  Size(390, 844),
  Size(744, 1133),
  Size(768, 1024),
  Size(1024, 768),
  Size(1180, 820),
  Size(1440, 900),
];

List<Override> _overrides({String jobStatus = 'PENDING_REVIEW'}) => [
  authControllerProvider.overrideWith(_SignedIn.new),
  connectivityProvider.overrideWith((ref) => Stream.value(true)),
  syncQueueStatusProvider.overrideWith(
    (ref) async => const SyncQueueStatus(pending: 3, failed: 0, conflicts: 0),
  ),
  pendingOperationsProvider.overrideWith(
    (ref) async => [
      SyncOperation(
        id: 'op-1',
        jobId: 'job-1001',
        type: 'assessment_clean',
        payload: const {'itemCode': 'brake_pads_front'},
        state: 'PENDING',
        attempts: 0,
        lastError: null,
        createdAt: DateTime(2026, 12, 7, 9, 15),
      ),
    ],
  ),
  allTechnicianConflictsProvider.overrideWith(
    (ref) async => [
      SyncConflictRecord(
        id: 'c-1',
        jobId: 'job-1001',
        itemCode: 'brake_pads_front',
        clientRevision: 3,
        serverRevision: 4,
        serverPayloadJson: '{"resultCode":"NO_ISSUE"}',
        clientPayloadJson: '{"resultCode":"DEFECT_FOUND"}',
        state: 'OPEN',
        createdAt: DateTime(2026, 12, 7, 9, 20),
      ),
    ],
  ),
  technicianInboxProvider.overrideWithBuild(
    (ref, _) async => const NotificationInboxState(
      items: [
        {
          'id': 'n-1',
          'type': 'JOB_ASSIGNED',
          'readAt': null,
          'createdAt': '2026-12-03T05:12:00Z',
          'payloadJson': '{"jobId":"job-1001","reference":"AUD-354626"}',
        },
      ],
      page: 0,
      size: 25,
      total: 1,
      totalPages: 1,
      unread: 1,
    ),
  ),
  technicianJobSummaryProvider('job-1001').overrideWith(
    (ref) async => fixtures.jobSummary(id: 'job-1001', status: jobStatus),
  ),
  technicianChecklistProvider('job-1001')
      .overrideWith((ref) async => fixtures.checklist(completed: 12)),
  technicianSummaryProvider('job-1001').overrideWith(
    (ref) async => const Summary(
      jobId: 'job-1001',
      status: 'PENDING_REVIEW',
      itemsAssessed: 30,
      itemsTotal: 30,
      score: 92,
      gradeCode: 'A',
      safetyCapApplied: false,
      safetyCapReason: null,
      blockers: [],
      warnings: [],
    ),
  ),
  enumsProvider('result')
      .overrideWith((ref) async => const <ReferenceRecord>[]),
  statusesProvider('job').overrideWith(
    (ref) async => const <ReferenceRecord>[
      ReferenceRecord(
        code: 'PENDING_REVIEW',
        labelKey: 'statusPendingReview',
        tone: 'info',
        selectable: true,
        order: 1,
      ),
    ],
  ),
];

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('ar');
    setRemoteEnglish(_bundle);
  });

  testWidgets('F1, F4, F6, F7 regression checks', (tester) async {
    // F7: buildPitTheme installs PitTheme in extensions and sets Pit canvas.
    final theme = buildPitTheme(AppTheme.build());
    expect(theme.extensions.values.whereType<PitTheme>(), isNotEmpty);
    expect(theme.scaffoldBackgroundColor, PitTokens.canvas);

    // F1: at 200% text scale, sign-in hints are dropped so nothing ellipsizes.
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          connectivityProvider.overrideWith((ref) => Stream.value(true)),
        ],
        child: MaterialApp(
          theme: theme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: const TechnicianSignInPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('name@workshop.com'), findsNothing);
    expect(find.text('Enter your password'), findsNothing);
    expect(tester.takeException(), isNull);

    // F4: signature removes duplicate bottom back action; completed normalizes status.
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: _overrides(jobStatus: 'IN_PROGRESS'),
        child: MaterialApp(
          theme: theme,
          home: const TechnicianSignaturePage(jobId: 'job-1001'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('signature-back')), findsOneWidget);
    expect(find.byKey(const Key('signature-back-summary')), findsNothing);

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: _overrides(),
        child: MaterialApp(
          theme: theme,
          home: const TechnicianCompletedPage(jobId: 'job-1001'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Pending review'), findsOneWidget);
    expect(find.text('Pending Review'), findsNothing);
  });

  testWidgets('audit matrix across 7 sizes + RTL + 200% + a11y guidelines', (
    tester,
  ) async {
    final screens = <Widget>[
      const TechnicianProfilePage(),
      const NotificationInboxPage(),
      const TechnicianSyncPage(),
      const TechnicianConflictPage(conflictId: 'c-1'),
      const TechnicianCompletedPage(jobId: 'job-1001'),
    ];

    for (final screen in screens) {
      for (final size in _matrixSizes) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: _overrides(),
            child: MaterialApp(
              theme: buildPitTheme(AppTheme.build()),
              localizationsDelegates: const [
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: const [Locale('en'), Locale('ar')],
              home: screen,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      // 390 AR/RTL + 200% text scale
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: _overrides(),
          child: MaterialApp(
            theme: buildPitTheme(AppTheme.build()),
            locale: const Locale('ar'),
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('en'), Locale('ar')],
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: screen,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    // Flutter accessibility guidelines on key light screens at 390x844
    tester.view.physicalSize = const Size(390, 844);
    for (final screen in const <Widget>[
      TechnicianProfilePage(),
      NotificationInboxPage(),
      TechnicianSyncPage(),
      TechnicianConflictPage(conflictId: 'c-1'),
    ]) {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: _overrides(),
          child: MaterialApp(
            theme: buildPitTheme(AppTheme.build()),
            home: screen,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
