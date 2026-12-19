/// Real-font golden screenshots of the Torque job board (T3):
/// 390 / RTL / 200% / 768 / 1024 / loading / empty / error / photo gate /
/// complete. Replaces the pit-era job_board_* set.
library;

import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/job_board_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_store.dart';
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
  'technicianEvidenceStateRequired': 'Required',
  'technicianEvidenceStateUploading': 'Uploading',
  'technicianEvidenceStateFailed': 'Failed',
  'technicianEvidenceStateQueued': 'Queued',
  'blocked': 'Blocked',
  'rejected': 'Rejected',
  'resultPass': 'Pass',
  'resultWarn': 'Warning',
  'resultFail': 'Fail',
  'resultNa': 'N/A',
};

const _results = <ReferenceRecord>[
  ReferenceRecord(
    code: 'PASS',
    labelKey: 'resultPass',
    tone: 'positive',
    selectable: true,
    order: 1,
  ),
  ReferenceRecord(
    code: 'WARN',
    labelKey: 'resultWarn',
    tone: 'warning',
    selectable: true,
    order: 2,
  ),
  ReferenceRecord(
    code: 'FAIL',
    labelKey: 'resultFail',
    tone: 'danger',
    selectable: true,
    order: 3,
  ),
  ReferenceRecord(
    code: 'NA',
    labelKey: 'resultNa',
    tone: 'neutral',
    selectable: true,
    order: 4,
  ),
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
  int answeredCount = 12,
  bool emptyChecklist = false,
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
    assignmentStatus: j.assignmentStatus,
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
    reviewComments: const [],
  );
}

enum _ShotState { jobs, loading, empty, error, photoGate, complete, stages }

/// T-10 stages: pre (0) = items 0-9, road (1, requires pre) = 10-19,
/// post (2) = 20-29.
List<ChecklistStage> _stages() {
  final codes = [for (final item in fixtures.inspectionItems()) item.itemCode];
  return [
    ChecklistStage(
      code: 'pre',
      nameEn: 'Pre-drive',
      nameAr: 'قبل القيادة',
      sortOrder: 0,
      itemCodes: codes.sublist(0, 10),
    ),
    ChecklistStage(
      code: 'road',
      nameEn: 'Road test',
      nameAr: 'اختبار الطريق',
      sortOrder: 1,
      itemCodes: codes.sublist(10, 20),
      prerequisiteStageCode: 'pre',
    ),
    ChecklistStage(
      code: 'post',
      nameEn: 'Post-drive',
      nameAr: 'بعد القيادة',
      sortOrder: 2,
      itemCodes: codes.sublist(20),
    ),
  ];
}

/// Staged board shot: pre-drive complete, road selected with one recorded
/// block (reason visible in the header and on the row).
Checklist _makeStagedChecklist() {
  final codes = [for (final item in fixtures.inspectionItems()) item.itemCode];
  final assessments = <String, Assessment>{
    for (final code in codes.sublist(0, 10))
      code: fixtures.assessment(itemCode: code),
    codes[10]: fixtures.assessment(
      itemCode: codes[10],
      resultCode: 'COULD_NOT_VERIFY',
      reasonCode: 'VEHICLE_UNSAFE',
    ),
  };
  return fixtures.checklist(
    job: fixtures.jobSummary(status: 'IN_PROGRESS'),
    stages: _stages(),
    assessments: assessments,
    completed: assessments.length,
  );
}

Future<void> _shot(
  WidgetTester tester, {
  required String name,
  required Size size,
  _ShotState state = _ShotState.jobs,
  bool rtl = false,
  double scale = 1,
  double? scroll,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  final store = OfflineStore(
    OfflineDatabase(NativeDatabase.memory()),
    strictScope: false,
  );
  addTearDown(store.close);
  final gate = Completer<Checklist>();
  final checklist = state == _ShotState.stages
      ? _makeStagedChecklist()
      : _makeChecklist(
          answeredCount: state == _ShotState.complete
              ? 30
              : state == _ShotState.photoGate
              ? 0
              : 12,
          emptyChecklist: state == _ShotState.empty,
        );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        offlineStoreProvider.overrideWithValue(store),
        technicianChecklistProvider('job-1').overrideWith((ref) async {
          if (state == _ShotState.loading) return gate.future;
          if (state == _ShotState.error) throw Exception('boom');
          return checklist;
        }),
        vehiclePhotoProvider('job-1').overrideWith(
          (ref) async => state == _ShotState.photoGate ? null : _photoReady,
        ),
        vehiclePhotoContentProvider('job-1')
            .overrideWith((ref) async => <int>[]),
        enumsProvider('result').overrideWith((ref) async => _results),
        pendingOperationsProvider.overrideWith((ref) async => const []),
        connectivityProvider.overrideWith((ref) => Stream.value(true)),
      ],
      child: UiStringsScope(
        strings: UiStrings.fromMessages(_enBundle),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTorqueTheme(AppTheme.light),
          locale: Locale(rtl ? 'ar' : 'en'),
          supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: const Scaffold(
                  body: TechnicianJobBoardPage(jobId: 'job-1'),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 150));
  if (state != _ShotState.loading) {
    await tester.pumpAndSettle();
  }
  if (scroll != null) {
    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    scrollable.position.jumpTo(scroll);
    await tester.pumpAndSettle();
  }

  expect(tester.takeException(), isNull);
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  setUpAll(() => setRemoteEnglish(_enBundle));

  testWidgets('job_board_390', (tester) async {
    await _shot(tester, name: 'job_board_390', size: const Size(390, 844));
  });

  testWidgets('job_board_390_rtl', (tester) async {
    await _shot(
      tester,
      name: 'job_board_390_rtl',
      size: const Size(390, 844),
      rtl: true,
    );
  });

  testWidgets('job_board_390_200', (tester) async {
    await _shot(
      tester,
      name: 'job_board_390_200',
      size: const Size(390, 844),
      scale: 2.0,
    );
  });

  testWidgets('job_board_768', (tester) async {
    await _shot(tester, name: 'job_board_768', size: const Size(768, 1024));
  });

  testWidgets('job_board_1024', (tester) async {
    await _shot(tester, name: 'job_board_1024', size: const Size(1024, 768));
  });

  testWidgets('job_board_loading', (tester) async {
    await _shot(
      tester,
      name: 'job_board_loading',
      size: const Size(390, 844),
      state: _ShotState.loading,
    );
  });

  testWidgets('job_board_empty', (tester) async {
    await _shot(
      tester,
      name: 'job_board_empty',
      size: const Size(390, 844),
      state: _ShotState.empty,
    );
  });

  testWidgets('job_board_error', (tester) async {
    await _shot(
      tester,
      name: 'job_board_error',
      size: const Size(390, 844),
      state: _ShotState.error,
    );
  });

  testWidgets('job_board_photo_gate', (tester) async {
    await _shot(
      tester,
      name: 'job_board_photo_gate',
      size: const Size(390, 844),
      state: _ShotState.photoGate,
    );
  });

  testWidgets('job_board_complete', (tester) async {
    await _shot(
      tester,
      name: 'job_board_complete',
      size: const Size(390, 844),
      state: _ShotState.complete,
    );
  });

  testWidgets('job_board_stages_390', (tester) async {
    await _shot(
      tester,
      name: 'job_board_stages_390',
      size: const Size(390, 844),
      state: _ShotState.stages,
    );
  });

  testWidgets('job_board_stages_390_rtl', (tester) async {
    await _shot(
      tester,
      name: 'job_board_stages_390_rtl',
      size: const Size(390, 844),
      state: _ShotState.stages,
      rtl: true,
    );
  });

  testWidgets('job_board_stages_390_200', (tester) async {
    await _shot(
      tester,
      name: 'job_board_stages_390_200',
      size: const Size(390, 844),
      state: _ShotState.stages,
      scale: 2.0,
      // The 200% shot reviews the stage header and rows, not the tile grid.
      scroll: 480,
    );
  });
}
