/// Real-font golden screenshots for J6c: Vehicle Cover Photo.
/// - vehicle_photo_gate_390, _390_rtl, _390_200, _1440
/// - vehicle_photo_sheet_390 (source-only capture sheet opened from gate)
/// - vehicle_photo_banner_390 (JobBoardPage with missing-photo Torque banner)
/// - vehicle_photo_thumb_390 (JobBoardPage header with 44px cover thumbnail)
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:design_system/design_system.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/job_board_page.dart';
import 'package:technician_app/src/features/inspection/vehicle_photo_gate.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'support/item_sheet_fixture.dart';

const _enBundle = <String, String>{
  'technicianInspectionHub': 'Inspection hub',
  'technicianChecklistOrder': 'Run sheet',
  'technicianSessionNext': 'Up next',
  'technicianQueueItems': '{done} of {total}',
  'technicianSessionAllAnswered': 'All {total} answered',
  'technicianNoItems': 'No items',
  'technicianDeckSummaryAction': 'Summary',
  'technicianJobSummary': 'Summary',
  'technicianJobReviewSignOff': 'Review & sign off',
  'technicianJobOpenNextItem': 'Open next item',
  'technicianJobViewSummary': 'View summary',
  'technicianJobSections': 'Sections',
  'technicianJobEmptySection': 'No items in this section',
  'technicianJobLoading': 'Loading inspection...',
  'technicianBayItemsOf': '{done} of {total}',
  'technicianBayNext': 'NEXT',
  'technicianQueueActionFinish': 'Finish',
  'technicianQueueActionContinue': 'Continue',
  'technicianSessionSyncPending': 'Sync pending',
  'technicianSessionOffline': 'Offline',
  'technicianSafetyCritical': 'Safety critical',
  'technicianNotes': 'Notes',
  'technicianRequiredCount': '{count} required',
  'technicianStartHint': 'Start hint',
  'technicianSummaryReadyBody': 'Ready body',
  'technicianNoCategories': 'No categories',
  'notChecked': 'Not checked',
  'technicianMeasurement': 'Measurement',
  'technicianScore': 'Score',
  'technicianChecklistNote': 'Note',
  'vehiclePhotoTitle': 'Take vehicle cover photo',
  'vehiclePhotoBody': 'Add a clear front-quarter photo before starting.',
  'vehiclePhotoFailed': 'Upload failed',
  'vehiclePhotoUnsupportedType': 'Unsupported type',
  'vehiclePhotoTooSmall': 'Too small',
  'vehiclePhotoTooLarge': 'Too large',
  'vehiclePhotoUploading': 'Uploading vehicle photo',
  'vehiclePhotoRetake': 'Retake photo',
  'technicianJobAddPhoto': 'Add photo',
  'technicianJobContinueWithoutPhoto': 'Continue without photo',
  'technicianJobPhotoMissing': 'Vehicle photo missing',
  'technicianEvidence': 'Evidence',
  'technicianItemAddPhoto': 'Add photo',
  'technicianPhotoGuide': 'Use the camera at 640 x 480 or larger.',
  'technicianEvidenceTakePhoto': 'Take photo',
  'technicianEvidenceChooseGallery': 'Choose from gallery',
  'technicianRetryUpload': 'Retry upload',
  'technicianEvidenceStateRequired': 'Required',
  'technicianEvidenceStateUploading': 'Uploading',
  'technicianEvidenceStateFailed': 'Failed',
  'technicianEvidenceStateQueued': 'Queued',
  'rejected': 'Rejected',
  'technicianEvidenceFailed': 'Upload failed',
  'technicianItemOf': 'Item {number} of {total}',
  'startInspection': 'Start inspection',
  'genericError': 'Something went wrong.',
  'retryAction': 'Retry',
  'technicianSessionItemOf': 'Item {number} of {total}',
  'cancel': 'Cancel',
};

const _arBundle = <String, String>{
  'vehiclePhotoTitle': 'التقط صورة غلاف المركبة',
  'vehiclePhotoBody': 'أضف صورة واضحة للواجهة الأمامية قبل البدء.',
  'vehiclePhotoUploading': 'جارٍ رفع صورة المركبة',
  'vehiclePhotoRetake': 'إعادة التقاط الصورة',
  'technicianJobAddPhoto': 'إضافة صورة',
  'technicianJobContinueWithoutPhoto': 'المتابعة بدون صورة',
  'technicianJobPhotoMissing': 'صورة المركبة مفقودة',
  'technicianEvidence': 'الدليل',
  'technicianItemAddPhoto': 'إضافة صورة',
  'technicianPhotoGuide': 'التقط صورة بدقة 640 × 480 أو أعلى.',
  'technicianEvidenceTakePhoto': 'التقاط صورة',
  'technicianEvidenceChooseGallery': 'اختيار من المعرض',
  'technicianEvidenceStateRequired': 'مطلوب',
  'technicianEvidenceStateUploading': 'جارٍ الرفع',
  'technicianEvidenceStateFailed': 'فشل',
  'technicianEvidenceStateQueued': 'في الانتظار',
  'rejected': 'مرفوض',
  'cancel': 'إلغاء',
};

const _types = <ReferenceRecord>[
  ReferenceRecord(
    code: 'PHOTO',
    labelKey: 'technicianPhoto',
    selectable: true,
    order: 1,
  ),
];

/// Valid 1x1 PNG bytes for VehiclePhotoThumb golden rendering.
final Uint8List _kPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

const _photoReady = VehiclePhoto(
  id: 'vp-1',
  status: 'READY',
  mime: 'image/jpeg',
  bytes: 42,
  sha256: 'sha',
  capturedAt: '2026-12-01T09:00:00Z',
);

Future<void> _pumpGate(
  WidgetTester tester, {
  required Size size,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  setRemoteEnglish(locale.languageCode == 'ar' ? _arBundle : _enBundle);

  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        locale: locale,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          backgroundColor: TorquePalette.canvas,
          body: SafeArea(
            child: Column(
              children: [
                Container(
                  decoration: const BoxDecoration(
                    color: TorquePalette.surface,
                    border: Border(
                      bottom: BorderSide(color: TorquePalette.border),
                    ),
                  ),
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    TorqueTokens.s16,
                    TorqueTokens.s12,
                    TorqueTokens.s16,
                    TorqueTokens.s12,
                  ),
                  child: Row(
                    children: [
                      TorqueIconButton(
                        icon: Icons.arrow_back,
                        tooltip: 'Back',
                        onPressed: () {},
                      ),
                      const SizedBox(width: TorqueTokens.s8),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Toyota Land Cruiser 2023',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 2,
                            ),
                            Text(
                              'JOB-1001',
                              style: TextStyle(
                                fontSize: 13,
                                color: TorquePalette.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: VehiclePhotoGate(
                    jobId: 'job-1',
                    evidenceTypes: _types,
                    onDone: () {},
                    onContinueWithoutPhoto: () {},
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpBoard(
  WidgetTester tester, {
  required VehiclePhoto? photo,
  bool continuedWithoutPhoto = false,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  setRemoteEnglish(_enBundle);

  final db = OfflineDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  final store = OfflineStore(db, strictScope: false);

  final checklist = itemSheetChecklist();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        offlineStoreProvider.overrideWithValue(store),
        technicianChecklistProvider('job-1')
            .overrideWith((ref) async => checklist),
        vehiclePhotoProvider('job-1').overrideWith((ref) async => photo),
        vehiclePhotoContentProvider('job-1').overrideWith((ref) async => _kPng),
        enumsProvider('result').overrideWith(
          (ref) async => const [
            ReferenceRecord(
              code: 'NO_ISSUE',
              labelKey: 'resultNoIssue',
              tone: 'positive',
              selectable: true,
              order: 1,
            ),
            ReferenceRecord(
              code: 'ATTENTION_RECOMMENDED',
              labelKey: 'resultAttention',
              tone: 'warning',
              selectable: true,
              order: 2,
            ),
            ReferenceRecord(
              code: 'DEFECT_FOUND',
              labelKey: 'resultDefect',
              tone: 'danger',
              selectable: true,
              order: 3,
            ),
            ReferenceRecord(
              code: 'NOT_APPLICABLE',
              labelKey: 'resultNa',
              tone: 'neutral',
              selectable: true,
              order: 4,
            ),
          ],
        ),
        enumsProvider('evidence-type').overrideWith((ref) async => _types),
        pendingOperationsProvider.overrideWith((ref) async => const []),
        connectivityProvider.overrideWith((ref) => Stream<bool>.value(true)),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: const TechnicianJobBoardPage(jobId: 'job-1'),
      ),
    ),
  );
  await tester.pumpAndSettle();

  if (continuedWithoutPhoto) {
    final cont = find.byKey(const Key('vehicle-photo-continue'));
    if (cont.evaluate().isNotEmpty) {
      await tester.tap(cont);
      await tester.pumpAndSettle();
    }
  }
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  testWidgets('vehicle_photo_gate_390', (tester) async {
    await _pumpGate(tester, size: const Size(390, 844));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/vehicle_photo_gate_390.png'),
    );
  });

  testWidgets('vehicle_photo_gate_390_rtl', (tester) async {
    await _pumpGate(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/vehicle_photo_gate_390_rtl.png'),
    );
  });

  testWidgets('vehicle_photo_gate_390_200', (tester) async {
    await _pumpGate(tester, size: const Size(390, 844), textScale: 2.0);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/vehicle_photo_gate_390_200.png'),
    );
  });

  testWidgets('vehicle_photo_gate_1440', (tester) async {
    await _pumpGate(tester, size: const Size(1440, 900));
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/vehicle_photo_gate_1440.png'),
    );
  });

  testWidgets('vehicle_photo_sheet_390', (tester) async {
    await _pumpGate(tester, size: const Size(390, 844));
    await tester.tap(find.byKey(const Key('vehicle-photo-add')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/vehicle_photo_sheet_390.png'),
    );
  });

  testWidgets('vehicle_photo_banner_390', (tester) async {
    await _pumpBoard(tester, photo: null, continuedWithoutPhoto: true);
    expect(find.byKey(const Key('vehicle-photo-banner')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/vehicle_photo_banner_390.png'),
    );
  });

  testWidgets('vehicle_photo_thumb_390', (tester) async {
    await _pumpBoard(tester, photo: _photoReady);
    expect(find.byKey(const Key('vehicle-photo-retake')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/vehicle_photo_thumb_390.png'),
    );
  });
}
