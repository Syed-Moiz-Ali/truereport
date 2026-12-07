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
import 'package:technician_app/src/features/inspection/vehicle_photo_gate.dart';
import 'package:technician_app/src/features/jobs/queue/jobs_queue_format.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';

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
  'technicianJobPhotoMissing': 'No vehicle photo yet — add a cover photo',
  'technicianJobAddPhoto': 'Add photo',
  'technicianJobContinueWithoutPhoto': 'Continue without photo',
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
};

const _results = <ReferenceRecord>[
  ReferenceRecord(code: 'PASS', labelKey: 'resultPass', selectable: true, order: 1),
  ReferenceRecord(code: 'WARN', labelKey: 'resultWarn', selectable: true, order: 2),
  ReferenceRecord(code: 'FAIL', labelKey: 'resultFail', selectable: true, order: 3),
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
}) {
  final base = fixtures.checklist(completed: answeredCount);
  final j = base.job;
  final job = JobSummary(
    id: j.id,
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
    categories: base.categories,
    items: items,
    progress: ChecklistProgress(completed: answeredCount, total: items.length),
    serverRevision: base.serverRevision,
    reviewComments: reviewComments,
  );
}

Widget _mount({
  required Checklist? checklist,
  VehiclePhoto? photo = _photoReady,
  bool online = true,
  List<SyncOperation> pendingOps = const [],
  Object? checklistError,
  List<String>? pushedRoutes,
  VoidCallback? onChecklistLoad,
  Locale locale = const Locale('en'),
}) {
  final store = OfflineStore(OfflineDatabase(NativeDatabase.memory()));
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
      technicianChecklistProvider('job-1').overrideWith((ref) async {
        onChecklistLoad?.call();
        if (checklistError != null) throw checklistError;
        return checklist!;
      }),
      vehiclePhotoProvider('job-1').overrideWith((ref) async => photo),
      vehiclePhotoContentProvider('job-1').overrideWith((ref) async => <int>[]),
      enumsProvider('result').overrideWith((ref) async => _results),
      pendingOperationsProvider.overrideWith((ref) async => pendingOps),
      connectivityProvider.overrideWith((ref) => Stream<bool>.value(online)),
    ],
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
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

    // Switch to first section (all 5 items answered) -> Jump to next.
    final firstCat = checklist.categories.first.code;
    await tester.tap(find.byKey(ValueKey<String>('job-section-$firstCat')));
    await tester.pumpAndSettle();
    expect(find.text('Jump to next'), findsOneWidget);

    // Tap primary -> opens first unanswered item in checklist.
    await tester.tap(find.byKey(const Key('job-board-primary')));
    await tester.pumpAndSettle();
    expect(pushed, hasLength(1));
    expect(pushed.first, contains('/jobs/job-1/items/'));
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
      final pendingOp = SyncOperation(
        id: 'op-1',
        jobId: 'job-1',
        type: 'ASSESSMENT',
        payload: const {},
        state: 'PENDING',
        attempts: 0,
        lastError: null,
        createdAt: DateTime.utc(2026, 12, 1, 10),
      );

      await tester.pumpWidget(
        _mount(
          checklist: checklist,
          online: false,
          pendingOps: [pendingOp],
          pushedRoutes: pushed,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('job-board-offline-banner')), findsOneWidget);
      expect(
        find.byKey(const Key('job-board-pending-sync-banner')),
        findsOneWidget,
      );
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

      final firstRow = find.byType(PitItemRow).first;
      await tester.tap(firstRow);
      await tester.pumpAndSettle();
      expect(pushed, isEmpty);

      await tester.tap(find.byKey(const Key('job-board-review-comments-open')));
      await tester.pumpAndSettle();
      expect(find.byType(PitDecisionSheet), findsOneWidget);
      expect(
        find.text('Re-check front brake pad thickness.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('1440 primary sits in right pane <= 688 aligned with items', (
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
    final listRect = tester.getRect(find.byType(PitList));
    expect(primaryRect.width, lessThanOrEqualTo(688));
    expect(primaryRect.left, closeTo(listRect.left, 1.0));
    expect(primaryRect.right, closeTo(listRect.right, 1.0));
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

    await tester.tap(find.byKey(const Key('assignment-decline')));
    await tester.pumpAndSettle();
    expect(find.byType(PitDecisionSheet), findsOneWidget);

    await tester.tap(find.byKey(const Key('assignment-decline-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a reason to decline'), findsOneWidget);
  });

  testWidgets('photo gate Continue without photo opens board with banner', (
    tester,
  ) async {
    final checklist = _makeChecklist(answeredCount: 0);
    await tester.pumpWidget(_mount(checklist: checklist, photo: null));
    await tester.pumpAndSettle();

    expect(find.byType(VehiclePhotoGate), findsOneWidget);
    final cont = find.byKey(const Key('vehicle-photo-continue'));
    expect(cont, findsOneWidget);

    await tester.tap(cont);
    await tester.pumpAndSettle();

    expect(find.byType(VehiclePhotoGate), findsNothing);
    expect(find.byKey(const Key('vehicle-photo-banner')), findsOneWidget);
    final addBtn = find.byKey(const Key('vehicle-photo-banner-add'));
    expect(addBtn, findsOneWidget);

    await tester.tap(addBtn);
    await tester.pumpAndSettle();
    expect(find.byType(VehiclePhotoGate), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('read-only board hides banner Add action', (tester) async {
    final checklist = _makeChecklist(
      status: 'SUBMITTED',
      answeredCount: 30,
    );
    await tester.pumpWidget(_mount(checklist: checklist, photo: null));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('vehicle-photo-banner')), findsOneWidget);
    expect(find.byKey(const Key('vehicle-photo-banner-add')), findsNothing);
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

  testWidgets('error state renders PitError and retries', (tester) async {
    var loads = 0;
    await tester.pumpWidget(
      _mount(
        checklist: null,
        checklistError: Exception('network'),
        onChecklistLoad: () => loads++,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PitError), findsOneWidget);
    expect(loads, 1);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(loads, greaterThanOrEqualTo(2));
  });
}
