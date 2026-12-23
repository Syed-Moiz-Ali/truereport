/// Behaviour tests for the Torque job board (T3): real page + fake
/// providers. Sections/items/progress render from checklist data, section
/// tap filters, primary targets the first non-done row, summary push
/// invalidates on return, photo banner is non-blocking, pending-ops line
/// shows the real count, and empty/error states render designed panels.
library;

import 'dart:async';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/assignment_invitation.dart';
import 'package:technician_app/src/features/inspection/job_board_page.dart';
import 'package:technician_app/src/features/inspection/job_item_row.dart';
import 'package:technician_app/src/features/inspection/job_start_panel.dart';
import 'package:technician_app/src/features/inspection/job_next_action.dart';
import 'package:technician_app/src/features/inspection/vehicle_photo_gate.dart';
import 'package:technician_app/src/features/jobs/queue/jobs_queue_format.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_api.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import '../support/fixtures.dart' as fixtures;

const _enBundle = <String, String>{
  'technicianJobSections': 'Sections',
  'technicianJobOpenNext': 'Open next item',
  'technicianJobOpenNextItem': 'Open next · {item}',
  'technicianJobJumpNext': 'Jump to next',
  'technicianJobReviewSignOff': 'Review & sign off',
  'technicianJobViewSummary': 'View summary',
  'technicianJobSummary': 'Summary',
  'technicianJobAllAnswered': 'All items answered — ready for sign-off',
  'technicianJobReadOnly': 'Read-only — sent for review',
  'technicianJobChangesRequested': 'Changes requested',
  'technicianJobView': 'View',
  'technicianJobPendingSync': 'Changes saved on device — pending sync',
  'technicianSyncPendingCount': '{count} waiting to sync',
  'technicianJobPhotoMissing': 'No vehicle photo yet — add a cover photo',
  'technicianJobAddPhoto': 'Add photo',
  'technicianJobContinueWithoutPhoto': 'Continue without photo',
  'technicianJobEmptyChecklist': 'This job has no checklist yet.',
  'technicianJobInvitationTitle': 'New job assignment',
  'technicianJobAccept': 'Accept job',
  'technicianJobDecline': 'Decline',
  'technicianJobDeclineConfirm': 'Confirm decline',
  'technicianJobDeclineJob': 'Decline job',
  'technicianJobDeclineReasonRequired': 'Enter a reason to decline',
  'technicianJobEmptySection': 'No items in this section.',
  'technicianJobLoading': 'Loading inspection...',
  'technicianBayItemsOf': '{done} of {total}',
  'technicianBayNext': 'NEXT',
  'technicianBayStartedAt': 'Started {time}',
  'technicianSafetyCritical': 'Safety critical',
  'technicianScheduledAt': 'Scheduled',
  'jobsOpenJob': 'Open job',
  'technicianSignInOffline': "You're offline. Connect to sign in.",
  'genericError': 'Something went wrong.',
  'retry': 'Retry',
  'cancel': 'Cancel',
  'vehiclePhotoTitle': 'Take vehicle cover photo',
  'vehiclePhotoBody': 'Add a clear front-quarter photo before starting.',
  'technicianCapturePhoto': 'Take photo',
  'photoSourceGallery': 'Choose from gallery',
  'vehiclePhotoRetake': 'Retake photo',
  'jobDetailAssignment': 'Assignment',
  'assignmentInvitation': 'Review the job details and accept to start.',
  'assignmentDeclineReason': 'Reason for declining',
  'startInspection': 'Start inspection',
  'technicianStartHint': 'Start the inspection when the vehicle and customer details are confirmed.',
  'networkError': 'Cannot reach the server. Check your connection.',
  'jobsForbidden': 'You are not allowed to view this job.',
  'jobsNotFound': 'This job no longer exists.',
};

const _results = <ReferenceRecord>[
  ReferenceRecord(
    code: 'PASS',
    labelKey: 'resultPass',
    selectable: true,
    order: 1,
  ),
  ReferenceRecord(
    code: 'WARN',
    labelKey: 'resultWarn',
    selectable: true,
    order: 2,
  ),
  ReferenceRecord(
    code: 'FAIL',
    labelKey: 'resultFail',
    selectable: true,
    order: 3,
  ),
  ReferenceRecord(code: 'NA', labelKey: 'resultNa', selectable: true, order: 4),
];

const _photoReady = VehiclePhoto(
  id: 'vp-1',
  status: 'READY',
  mime: 'image/jpeg',
  bytes: 1200,
  sha256: 'abc',
  capturedAt: '2026-12-01T09:00:00Z',
);

Checklist _makeChecklist({
  String status = 'IN_PROGRESS',
  String assignmentStatus = 'ACCEPTED',
  int answeredCount = 5,
  List<Map<String, dynamic>> reviewComments = const [],
  bool emptyChecklist = false,
  String? jobId,
}) {
  final base = fixtures.checklist(completed: answeredCount);
  final j = base.job;
  final job = JobSummary(
    id: jobId ?? j.id,
    reference: j.reference,
    status: status,
    reviewStatus: j.reviewStatus,
    templateVersionId: j.templateVersionId,
    templateName: j.templateName,
    templateVersionNo: j.templateVersionNo,
    assignedTechnicianId: j.assignedTechnicianId,
    customerName: j.customerName,
    customerPhone: j.customerPhone,
    customerEmail: j.customerEmail,
    vehicleVin: j.vehicleVin,
    vehicleMake: j.vehicleMake,
    vehicleModel: j.vehicleModel,
    vehicleYear: j.vehicleYear,
    vehiclePlate: j.vehiclePlate,
    odometerValue: j.odometerValue,
    odometerUnit: j.odometerUnit,
    transmission: j.transmission,
    fuelType: j.fuelType,
    vehicleType: j.vehicleType,
    preferredLanguage: j.preferredLanguage,
    scheduledAt: j.scheduledAt,
    startedAt: j.startedAt,
    assessmentState: j.assessmentState,
    completedItems: answeredCount,
    totalItems: j.totalItems,
    version: j.version,
    assignmentStatus: assignmentStatus,
  );
  final items = <ChecklistItem>[];
  for (var i = 0; i < base.items.length; i++) {
    final item = base.items[i];
    final answered = i < answeredCount;
    items.add(
      ChecklistItem(
        itemCode: item.itemCode,
        itemVersionId: item.itemVersionId,
        categoryCode: item.categoryCode,
        sortOrder: item.sortOrder,
        labelEn: item.labelEn,
        labelAr: item.labelAr,
        instructionEn: item.instructionEn,
        instructionAr: item.instructionAr,
        standardSpecEn: item.standardSpecEn,
        standardSpecAr: item.standardSpecAr,
        measurementUnit: item.measurementUnit,
        sensorTool: item.sensorTool,
        safetyCritical: item.safetyCritical,
        multiPoint: item.multiPoint,
        multiPointIndexes: item.multiPointIndexes,
        allowFreeTextNote: item.allowFreeTextNote,
        noteRequirement: item.noteRequirement,
        evidenceRules: item.evidenceRules,
        resultOptions: item.resultOptions,
        issueFields: item.issueFields,
        measurementBands: item.measurementBands,
        scoreBands: item.scoreBands,
        assessment: answered
            ? Assessment(
                id: 'a-$i',
                itemCode: item.itemCode,
                itemVersionId: item.itemVersionId,
                resultCode: i == 2 ? 'WARN' : 'PASS',
                severityCode: null,
                score: 100,
                suggestedResultCode: null,
                suggestedScore: null,
                bandResultCode: null,
                state: 'SAVED',
                clientRevision: 1,
                serverRevision: 1,
                notesEn: null,
                notesAr: null,
                reasonCode: null,
                version: 1,
                issueValues: const [],
                measurements: const [],
                evidence: const [],
              )
            : null,
      ),
    );
  }
  return Checklist(
    job: job,
    pinned: base.pinned,
    categories: emptyChecklist ? const [] : base.categories,
    items: emptyChecklist ? const [] : items,
    progress: ChecklistProgress(
      completed: emptyChecklist ? 0 : answeredCount,
      total: emptyChecklist ? 0 : items.length,
    ),
    serverRevision: base.serverRevision,
    reviewComments: reviewComments,
  );
}

Widget _mount({
  Checklist? checklist,
  Checklist Function()? reloadChecklist,
  VehiclePhoto? photo = _photoReady,
  bool online = true,
  List<SyncOperation> pendingOps = const [],
  Object? checklistError,
  List<String>? pushedRoutes,
  VoidCallback? onChecklistLoad,
  TechnicianApi? api,
  Locale locale = const Locale('en'),
}) {
  final store = OfflineStore(
    OfflineDatabase(NativeDatabase.memory()),
    strictScope: false,
  );
  final routes = pushedRoutes ?? <String>[];

  final router = GoRouter(
    initialLocation: '/jobs/job-1',
    routes: [
      GoRoute(
        path: '/jobs',
        builder: (_, _) => const Scaffold(body: Text('BAY_HOME')),
      ),
      GoRoute(
        path: '/jobs/:id',
        builder: (_, state) =>
            TechnicianJobBoardPage(jobId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/jobs/:id/items/:code',
        builder: (_, state) {
          final loc =
              '/jobs/${state.pathParameters['id']}/items/${state.pathParameters['code']}';
          routes.add(loc);
          return Scaffold(body: Text('ITEM:$loc'));
        },
      ),
      GoRoute(
        path: '/jobs/:id/summary',
        builder: (_, state) {
          final loc = '/jobs/${state.pathParameters['id']}/summary';
          routes.add(loc);
          return Scaffold(body: Text('SUMMARY:$loc'));
        },
      ),
    ],
  );

  return ProviderScope(
    overrides: [
      offlineStoreProvider.overrideWithValue(store),
      if (api != null) technicianApiProvider.overrideWithValue(api),
      technicianChecklistProvider('job-1').overrideWith((ref) async {
        onChecklistLoad?.call();
        if (checklistError != null) throw checklistError;
        return reloadChecklist?.call() ?? checklist!;
      }),
      vehiclePhotoProvider('job-1').overrideWith((ref) async => photo),
      vehiclePhotoContentProvider('job-1').overrideWith((ref) async => <int>[]),
      enumsProvider('result').overrideWith((ref) async => _results),
      pendingOperationsProvider.overrideWith((ref) async => pendingOps),
      connectivityProvider.overrideWith((ref) => Stream<bool>.value(online)),
    ],
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: buildTorqueTheme(AppTheme.light),
      locale: locale,
      routerConfig: router,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('ar')],
    ),
  );
}

SyncOperation _pendingOp(String id) => SyncOperation(
  id: id,
  jobId: 'job-1',
  type: 'ASSESSMENT',
  payload: const {},
  state: 'PENDING',
  attempts: 0,
  lastError: null,
  createdAt: DateTime.utc(2026, 12, 1, 10),
);

/// Records Start calls; [gate] keeps one in flight, [failure] makes the next
/// call fail (idempotent repeats are just another successful call).
class _StartApi implements TechnicianApi {
  _StartApi({this.failure, this.gate});

  Object? failure;
  Completer<JobSummary>? gate;
  int startCalls = 0;
  String? lastJobId;

  @override
  Future<JobSummary> startJob(String jobId) {
    startCalls += 1;
    lastJobId = jobId;
    final f = failure;
    if (f != null) return Future<JobSummary>.error(f);
    final g = gate;
    if (g != null) return g.future;
    return Future<JobSummary>.value(
      fixtures.jobSummary(
        id: jobId,
        status: 'IN_PROGRESS',
        startedAt: '2026-12-23T10:00:00Z',
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

/// Flips the served assignment status on accept, like the server would.
class _AcceptApi implements TechnicianApi {
  _AcceptApi(this.onAccept);

  final VoidCallback onAccept;
  int accepts = 0;

  @override
  Future<void> acceptAssignment(String jobId, int version) async {
    accepts += 1;
    onAccept();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('Unexpected call: ${invocation.memberName}');
}

void main() {
  setUpAll(() => setRemoteEnglish(_enBundle));

  testWidgets('selects section, names next item, and opens summary action', (
    tester,
  ) async {
    final pushed = <String>[];
    final checklist = _makeChecklist(answeredCount: 12);

    await tester.pumpWidget(_mount(checklist: checklist, pushedRoutes: pushed));
    await tester.pumpAndSettle();

    expect(find.text('Sections'), findsOneWidget);
    expect(find.textContaining('Open next · '), findsOneWidget);
    expect(find.text('NEXT'), findsOneWidget);

    // Header Summary action exists during progress and opens summary route.
    final summaryAction = find.byKey(const Key('job-board-summary-action'));
    expect(summaryAction, findsOneWidget);
    await tester.tap(summaryAction);
    await tester.pumpAndSettle();
    expect(pushed, ['/jobs/job-1/summary']);
  });

  testWidgets('switches sections and opens next unanswered item', (
    tester,
  ) async {
    final pushed = <String>[];
    final checklist = _makeChecklist(answeredCount: 5);

    await tester.pumpWidget(_mount(checklist: checklist, pushedRoutes: pushed));
    await tester.pumpAndSettle();

    // Primary target == first non-done row in the checklist.
    final firstUnanswered = checklist.items.firstWhere(
      (i) => i.assessment?.resultCode == null,
    );

    // Switch to first section (all 5 items answered) -> Jump to next.
    final firstCat = checklist.categories.first.code;
    await tester.tap(find.byKey(ValueKey<String>('job-section-$firstCat')));
    await tester.pumpAndSettle();
    expect(find.text('Jump to next'), findsOneWidget);

    // Tap primary -> opens first unanswered item in checklist.
    await tester.tap(find.byKey(const Key('job-board-primary')));
    await tester.pumpAndSettle();
    expect(pushed, hasLength(1));
    expect(
      pushed.first,
      '/jobs/job-1/items/${Uri.encodeComponent(firstUnanswered.itemCode)}',
    );
  });

  testWidgets('all answered shows banner and navigates to summary', (
    tester,
  ) async {
    final pushed = <String>[];
    final checklist = _makeChecklist(answeredCount: 30);

    await tester.pumpWidget(_mount(checklist: checklist, pushedRoutes: pushed));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('job-board-all-answered-banner')),
      findsOneWidget,
    );
    expect(find.text('Review & sign off'), findsOneWidget);

    await tester.tap(find.byKey(const Key('job-board-primary')));
    await tester.pumpAndSettle();
    expect(pushed, ['/jobs/job-1/summary']);
  });

  testWidgets(
    'read-only shows View summary, hides chevrons, and disables row taps',
    (tester) async {
      final pushed = <String>[];
      final checklist = _makeChecklist(
        status: 'PENDING_REVIEW',
        answeredCount: 12,
        reviewComments: const [
          {
            'authorName': 'Lead Inspector',
            'createdAt': '10:15',
            'body': 'Re-check front brake pad thickness.',
          },
        ],
      );

      await tester.pumpWidget(
        _mount(
          checklist: checklist,
          online: false,
          pendingOps: [_pendingOp('op-1'), _pendingOp('op-2')],
          pushedRoutes: pushed,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('job-board-offline-banner')), findsOneWidget);
      expect(
        find.byKey(const Key('job-board-pending-sync-banner')),
        findsOneWidget,
      );
      expect(find.text('2 waiting to sync'), findsOneWidget);
      expect(
        find.byKey(const Key('job-board-review-comments-banner')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('job-board-readonly-banner')),
        findsOneWidget,
      );

      expect(find.text('View summary'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right), findsNothing);

      final firstRow = find.byType(JobItemRow).first;
      await tester.tap(firstRow);
      await tester.pumpAndSettle();
      expect(pushed, isEmpty);

      await tester.tap(find.byKey(const Key('job-board-review-comments-open')));
      await tester.pumpAndSettle();
      expect(find.text('Changes requested'), findsOneWidget);
      expect(find.text('Re-check front brake pad thickness.'), findsOneWidget);
    },
  );

  testWidgets('1440 primary capped at 360 in right pane aligned with items', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final checklist = _makeChecklist(answeredCount: 12);
    await tester.pumpWidget(_mount(checklist: checklist));
    await tester.pumpAndSettle();

    final primaryRect = tester.getRect(
      find.byKey(const Key('job-board-primary')),
    );
    final listRect = tester.getRect(find.byKey(const Key('job-board-items')));
    // DESIGN QA #11: primary never wider than 360px, start-aligned with
    // the items column in the right pane.
    expect(primaryRect.width, lessThanOrEqualTo(360));
    expect(primaryRect.left, closeTo(listRect.left, 1.0));
  });

  testWidgets('vehicle identity uses queueVehicleLabel in EN and RTL', (
    tester,
  ) async {
    final checklist = _makeChecklist(answeredCount: 12);
    final expected = queueVehicleLabel(checklist.job);

    await tester.pumpWidget(
      _mount(checklist: checklist, locale: const Locale('ar')),
    );
    await tester.pumpAndSettle();

    expect(find.text(expected), findsOneWidget);
  });

  testWidgets('invited job renders AssignmentInvitation and decline sheet', (
    tester,
  ) async {
    final checklist = _makeChecklist(
      assignmentStatus: 'INVITED',
      answeredCount: 0,
    );
    await tester.pumpWidget(_mount(checklist: checklist));
    await tester.pumpAndSettle();

    expect(find.byType(AssignmentInvitation), findsOneWidget);
    expect(find.text(queueVehicleLabel(checklist.job)), findsOneWidget);
    expect(find.text('Accept job'), findsOneWidget);
    // The invitation decides the assignment; the Start gate comes after.
    expect(find.byKey(const Key('job-start-panel')), findsNothing);

    await tester.tap(find.byKey(const Key('assignment-decline')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('assignment-decline-reason')), findsOneWidget);

    await tester.tap(find.byKey(const Key('assignment-decline-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a reason to decline'), findsOneWidget);
  });

  testWidgets('accepting the invitation replaces it with the Start gate', (
    tester,
  ) async {
    var assignmentStatus = 'INVITED';
    final api = _AcceptApi(() => assignmentStatus = 'ACCEPTED');

    await tester.pumpWidget(
      _mount(
        api: api,
        reloadChecklist: () => _makeChecklist(
          status: 'ASSIGNED',
          assignmentStatus: assignmentStatus,
          answeredCount: 0,
          jobId: 'job-1',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AssignmentInvitation), findsOneWidget);
    await tester.tap(find.byKey(const Key('assignment-accept')));
    await tester.pumpAndSettle();

    expect(api.accepts, 1);
    expect(find.byType(AssignmentInvitation), findsNothing);
    expect(find.byKey(const Key('job-start-panel')), findsOneWidget);
  });

  test('jobStartRequired gates ready, accepted jobs only', () {
    expect(jobStartRequired(fixtures.jobSummary(status: 'ASSIGNED')), isTrue);
    expect(jobStartRequired(fixtures.jobSummary(status: 'SCHEDULED')), isTrue);
    expect(jobStartRequired(fixtures.jobSummary(status: 'DRAFT')), isTrue);
    expect(
      jobStartRequired(fixtures.jobSummary(status: 'IN_PROGRESS')),
      isFalse,
    );
    expect(
      jobStartRequired(fixtures.jobSummary(status: 'PENDING_REVIEW')),
      isFalse,
    );
    expect(
      jobStartRequired(
        fixtures.jobSummary(status: 'ASSIGNED', assignmentStatus: 'INVITED'),
      ),
      isFalse,
    );
  });

  testWidgets('ready job is locked behind the explicit Start gate', (
    tester,
  ) async {
    final pushed = <String>[];
    final checklist = _makeChecklist(
      status: 'ASSIGNED',
      answeredCount: 0,
      jobId: 'job-1',
    );

    await tester.pumpWidget(_mount(checklist: checklist, pushedRoutes: pushed));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('job-start-panel')), findsOneWidget);
    expect(find.byKey(const Key('job-start-action')), findsOneWidget);
    // No section, item or summary is reachable before Start.
    expect(find.byType(JobItemRow), findsNothing);
    expect(find.byKey(const Key('job-board-items')), findsNothing);
    expect(find.byKey(const Key('job-board-summary-action')), findsNothing);
    expect(pushed, isEmpty);
  });

  testWidgets('Start unlocks the board and only then opens an item', (
    tester,
  ) async {
    final pushed = <String>[];
    final checklist = _makeChecklist(
      status: 'ASSIGNED',
      answeredCount: 0,
      jobId: 'job-1',
    );
    final api = _StartApi();

    await tester.pumpWidget(
      _mount(checklist: checklist, pushedRoutes: pushed, api: api),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('job-start-action')));
    await tester.pumpAndSettle();

    expect(api.startCalls, 1);
    expect(api.lastJobId, 'job-1');
    expect(find.byKey(const Key('job-start-panel')), findsNothing);
    expect(find.byType(JobItemRow), findsWidgets);

    await tester.tap(find.byKey(const Key('job-board-primary')));
    await tester.pumpAndSettle();
    expect(pushed.single, startsWith('/jobs/job-1/items/'));
  });

  testWidgets('Start disables while in flight and calls the endpoint once', (
    tester,
  ) async {
    final checklist = _makeChecklist(
      status: 'ASSIGNED',
      answeredCount: 0,
      jobId: 'job-1',
    );
    final gate = Completer<JobSummary>();
    final api = _StartApi(gate: gate);

    await tester.pumpWidget(_mount(checklist: checklist, api: api));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('job-start-action')));
    await tester.pump();
    expect(api.startCalls, 1);

    // Busy: the action is disabled, so the second tap never reaches the API.
    await tester.tap(find.byKey(const Key('job-start-action')));
    await tester.pump();
    expect(api.startCalls, 1);

    gate.complete(
      fixtures.jobSummary(
        status: 'IN_PROGRESS',
        startedAt: '2026-12-23T10:00:00Z',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('job-start-panel')), findsNothing);
  });

  testWidgets('Start failure stays retryable with a clear message', (
    tester,
  ) async {
    final checklist = _makeChecklist(
      status: 'ASSIGNED',
      answeredCount: 0,
      jobId: 'job-1',
    );
    final api = _StartApi(
      failure: const AppFailure(code: 'NETWORK', messageKey: 'error.network'),
    );

    await tester.pumpWidget(_mount(checklist: checklist, api: api));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('job-start-action')));
    await tester.pumpAndSettle();

    expect(api.startCalls, 1);
    expect(find.byKey(const Key('job-start-error')), findsOneWidget);
    expect(
      find.text('Cannot reach the server. Check your connection.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('job-start-panel')), findsOneWidget);

    // Retry: the same action stays available and succeeds on the next try.
    api.failure = null;
    await tester.tap(find.byKey(const Key('job-start-action')));
    await tester.pumpAndSettle();

    expect(api.startCalls, 2);
    expect(find.byKey(const Key('job-start-panel')), findsNothing);
  });

  testWidgets('offline Start is blocked with a connect message', (
    tester,
  ) async {
    final checklist = _makeChecklist(
      status: 'ASSIGNED',
      answeredCount: 0,
      jobId: 'job-1',
    );
    final api = _StartApi();

    await tester.pumpWidget(
      _mount(checklist: checklist, api: api, online: false),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('job-start-offline')), findsOneWidget);
    expect(
      find.text('Cannot reach the server. Check your connection.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('job-start-action')));
    await tester.pumpAndSettle();

    expect(api.startCalls, 0, reason: 'offline never calls the endpoint');
    expect(find.byKey(const Key('job-start-panel')), findsOneWidget);
  });

  testWidgets('forbidden and gone starts surface honest messages', (
    tester,
  ) async {
    final checklist = _makeChecklist(
      status: 'ASSIGNED',
      answeredCount: 0,
      jobId: 'job-1',
    );
    final api = _StartApi(
      failure: const AppFailure(
        code: 'FORBIDDEN',
        messageKey: 'error.forbidden',
        statusCode: 403,
      ),
    );

    await tester.pumpWidget(_mount(checklist: checklist, api: api));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('job-start-action')));
    await tester.pumpAndSettle();
    expect(find.text('You are not allowed to view this job.'), findsOneWidget);

    api.failure = const AppFailure(
      code: 'NOT_FOUND',
      messageKey: 'error.notFound',
      statusCode: 404,
    );
    await tester.tap(find.byKey(const Key('job-start-action')));
    await tester.pumpAndSettle();
    expect(find.text('This job no longer exists.'), findsOneWidget);
  });

  testWidgets('in-progress job has no Start gate', (tester) async {
    await tester.pumpWidget(
      _mount(checklist: _makeChecklist(answeredCount: 5)),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('job-start-panel')), findsNothing);
    expect(find.byType(JobItemRow), findsWidgets);
  });

  testWidgets('photo banner is non-blocking; Add opens the gate', (
    tester,
  ) async {
    final checklist = _makeChecklist(answeredCount: 0);
    await tester.pumpWidget(_mount(checklist: checklist, photo: null));
    await tester.pumpAndSettle();

    // Board renders immediately with the banner (never a modal on entry).
    expect(find.byType(VehiclePhotoGate), findsNothing);
    expect(find.byType(JobItemRow), findsWidgets);
    expect(find.byKey(const Key('vehicle-photo-banner')), findsOneWidget);

    await tester.tap(find.byKey(const Key('vehicle-photo-banner-add')));
    await tester.pumpAndSettle();
    expect(find.byType(VehiclePhotoGate), findsOneWidget);

    final cont = find.byKey(const Key('vehicle-photo-continue'));
    expect(cont, findsOneWidget);
    await tester.tap(cont);
    await tester.pumpAndSettle();

    expect(find.byType(VehiclePhotoGate), findsNothing);
    expect(find.byKey(const Key('vehicle-photo-banner')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('read-only board hides banner Add action', (tester) async {
    final checklist = _makeChecklist(status: 'SUBMITTED', answeredCount: 30);
    await tester.pumpWidget(_mount(checklist: checklist, photo: null));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('vehicle-photo-banner')), findsOneWidget);
    expect(find.byKey(const Key('vehicle-photo-banner-add')), findsNothing);
  });

  testWidgets('read-only board hides header retake thumb', (tester) async {
    final checklist = _makeChecklist(status: 'SUBMITTED', answeredCount: 30);
    await tester.pumpWidget(_mount(checklist: checklist, photo: _photoReady));
    await tester.pumpAndSettle();

    // Retake mutates the cover photo: never offered on read-only boards.
    expect(find.byKey(const Key('vehicle-photo-retake')), findsNothing);
  });

  testWidgets('header thumb retake opens VehiclePhotoGate', (tester) async {
    final checklist = _makeChecklist(answeredCount: 2);
    await tester.pumpWidget(_mount(checklist: checklist, photo: _photoReady));
    await tester.pumpAndSettle();

    final thumb = find.byKey(const Key('vehicle-photo-retake'));
    expect(thumb, findsOneWidget);
    await tester.tap(thumb);
    await tester.pumpAndSettle();

    expect(find.byType(VehiclePhotoGate), findsOneWidget);
  });

  testWidgets('error state renders TorqueError and retries', (tester) async {
    var loads = 0;
    await tester.pumpWidget(
      _mount(
        checklist: null,
        checklistError: Exception('network'),
        onChecklistLoad: () => loads++,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TorqueError), findsOneWidget);
    final beforeRetry = loads;
    expect(beforeRetry, greaterThanOrEqualTo(1));

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(loads, greaterThan(beforeRetry));
  });

  // T2.5.1/T3 count integrity: section chips and header progress must
  // equal the rendered rows/totals for 0 / 1 / 5 sections.
  testWidgets('section counts match rendered items (5 sections)', (
    tester,
  ) async {
    final checklist = _makeChecklist(answeredCount: 5);
    await tester.pumpWidget(_mount(checklist: checklist));
    await tester.pumpAndSettle();

    // Header progress = checklist totals.
    expect(find.text('5/30'), findsOneWidget);

    // Each section tile chip shows that section's done/total, derived
    // independently from the fixture items.
    for (final cat in checklist.categories) {
      final catItems = checklist.items
          .where((i) => i.categoryCode == cat.code)
          .toList();
      final done = catItems
          .where((i) => i.assessment?.resultCode != null)
          .length;
      final tile = find.byKey(ValueKey<String>('job-section-${cat.code}'));
      expect(tile, findsOneWidget);
      expect(
        find.descendant(
          of: tile,
          matching: find.text('$done/${catItems.length}'),
        ),
        findsOneWidget,
      );
    }

    // Items header count = selected section's done/total (selected =
    // first unanswered item's category, derived independently here).
    final firstUnanswered = checklist.items.firstWhere(
      (i) => i.assessment?.resultCode == null,
    );
    final selItems = checklist.items
        .where((i) => i.categoryCode == firstUnanswered.categoryCode)
        .toList();
    final selDone = selItems
        .where((i) => i.assessment?.resultCode != null)
        .length;
    expect(
      find.descendant(
        of: find.byType(TorqueSectionHeader),
        matching: find.text('$selDone/${selItems.length}'),
      ),
      findsWidgets,
    );
  });

  testWidgets('single-section checklist counts match', (tester) async {
    final checklist = _makeChecklist(answeredCount: 0);
    await tester.pumpWidget(_mount(checklist: checklist));
    await tester.pumpAndSettle();

    expect(find.text('0/30'), findsOneWidget);
    final firstCat = checklist.categories.first.code;
    final firstCatItems = checklist.items
        .where((i) => i.categoryCode == firstCat)
        .length;
    expect(
      find.descendant(
        of: find.byKey(ValueKey<String>('job-section-$firstCat')),
        matching: find.text('0/$firstCatItems'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('empty checklist renders the designed empty state', (
    tester,
  ) async {
    final checklist = _makeChecklist(answeredCount: 0, emptyChecklist: true);
    await tester.pumpWidget(_mount(checklist: checklist));
    await tester.pumpAndSettle();

    expect(find.text('This job has no checklist yet.'), findsOneWidget);
    // Header progress agrees with the empty checklist (0/0, never stale).
    expect(find.text('0/0'), findsOneWidget);
    expect(find.byType(JobItemRow), findsNothing);
    expect(tester.takeException(), isNull);
  });

  // T3.1 A: pinned footer clearance — scrolled to the end, the last item
  // row sits entirely above the footer's top edge (list bottom padding
  // = footer height + 16).
  testWidgets('last row clears the pinned footer when scrolled to end', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final checklist = _makeChecklist(answeredCount: 12);
    await tester.pumpWidget(_mount(checklist: checklist));
    await tester.pumpAndSettle();

    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await tester.pumpAndSettle();

    final footerRect = tester.getRect(find.byType(JobNextActionBar));
    final lastRowRect = tester.getRect(find.byType(JobItemRow).last);
    expect(lastRowRect.bottom, lessThanOrEqualTo(footerRect.top));
    expect(footerRect.top - lastRowRect.bottom, greaterThanOrEqualTo(80));
    expect(tester.takeException(), isNull);
  });

  // T3.1 B: dense item rows (72-80px) with the long-label fixture.
  testWidgets('item rows are dense: 72-80 tall, title max 2 lines', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final checklist = _makeChecklist(answeredCount: 12);
    await tester.pumpWidget(_mount(checklist: checklist));
    await tester.pumpAndSettle();

    final firstRow = find.byType(JobItemRow).first;
    final height = tester.getSize(firstRow).height;
    expect(height, greaterThanOrEqualTo(72));
    expect(height, lessThanOrEqualTo(80));

    final title = tester.widget<Text>(
      find.descendant(
        of: firstRow,
        matching: find.text('Engine oil level and condition'),
      ),
    );
    expect(title.maxLines, 2);
    expect(tester.takeException(), isNull);
  });

  // T3.1 C/D8: facts card at tablet widths; icon Summary below 768.
  testWidgets('tablet shows facts card; phone hides it with icon Summary', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final checklist = _makeChecklist(answeredCount: 12);
    await tester.pumpWidget(_mount(checklist: checklist));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('job-facts-card')), findsOneWidget);
    expect(find.byKey(const Key('job-facts-photo')), findsOneWidget);
    expect(find.text('Scheduled · 9:30'), findsOneWidget);
    expect(find.text('12 of 30'), findsOneWidget);
    // At >= 768 Summary is a text label.
    expect(find.text('Summary'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('facts card collapses to 60px when height is short', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final checklist = _makeChecklist(answeredCount: 12);
    await tester.pumpWidget(_mount(checklist: checklist));
    await tester.pumpAndSettle();

    expect(tester.getSize(find.byKey(const Key('job-facts-card'))).height, 60);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone hides facts card and uses icon Summary', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final checklist = _makeChecklist(answeredCount: 12);
    await tester.pumpWidget(_mount(checklist: checklist));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('job-facts-card')), findsNothing);
    final action = find.byKey(const Key('job-board-summary-action'));
    expect(find.byType(TorqueIconButton), findsWidgets);
    expect(
      find.descendant(of: action, matching: find.text('Summary')),
      findsNothing,
    );
    expect(find.byTooltip('Summary'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
