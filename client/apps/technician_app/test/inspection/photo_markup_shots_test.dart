/// Real-font golden screenshots for J6b:
/// - PhotoMarkupPage (390, 390 RTL, 390 200%, 1440)
/// - EvidenceViewerSheet (video 390, document 390, 1440, 390 RTL)
/// - ItemMarkPrompt inside ItemSheetPage (item_sheet_mark_390)
library;

import 'dart:typed_data';

import 'package:design_system/design_system.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as codec;
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/evidence_viewer.dart';
import 'package:technician_app/src/features/inspection/item_sheet_page.dart';
import 'package:technician_app/src/features/inspection/job_board_page.dart';
import 'package:technician_app/src/features/inspection/photo_markup_page.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_providers.dart';

import 'support/item_sheet_fixture.dart';

const _enBundle = <String, String>{
  'technicianMarkDamage': 'Mark damage',
  'technicianUndo': 'Undo',
  'technicianClear': 'Clear',
  'technicianMarkupCircle': 'Circle',
  'technicianMarkupPen': 'Pen',
  'technicianMarkupArrow': 'Arrow',
  'technicianMarkupRectangle': 'Rectangle',
  'technicianMarkupSave': 'Save marked photo',
  'technicianMarkupEmpty': 'Draw on the photo first',
  'technicianMarkupColorRed': 'Red',
  'technicianMarkupColorAmber': 'Amber',
  'technicianMarkupColorWhite': 'White',
  'technicianMarkupLoading': 'Loading photo...',
  'technicianEvidenceFailed': 'Upload failed',
  'technicianEvidence': 'Evidence',
  'technicianVideo': 'Video',
  'technicianDocument': 'Document',
  'technicianAttachedDocument': 'Attached document',
  'technicianVideoPlay': 'Play',
  'technicianVideoPause': 'Pause',
  'technicianDeleteEvidence': 'Delete evidence',
  'technicianMarkPhotoTitle': 'Mark the photo',
  'technicianMarkPhotoHint': 'Draw on the photo to show the defect',
  'technicianMarkPhotoAction': 'Mark photo',
  'technicianMarkPhotoDone': 'Marked',
  'technicianMarkPhotoRedo': 'Re-mark',
  'technicianSessionItemOf': 'Item {number} of {total}',
  'technicianSafetyCritical': 'Safety critical',
  'technicianItemMoreOptions': 'More options',
  'technicianItemSkip': 'Skip',
  'technicianItemSaveNext': 'Save & next',
  'technicianItemClose': 'Close',
  'technicianItemScore': 'Score',
  'technicianItemNotesEnglish': 'Notes (English)',
  'technicianItemNotesArabic': 'Notes (Arabic)',
  'technicianItemEvidenceTitle': 'Photos & video',
  'technicianItemEvidenceCount': '{have} of {need} required',
  'technicianEvidencePhotoCount': '{count} / {required} photos',
  'technicianEvidenceVideoCount': '{count} / {required} videos',
  'technicianEvidenceDocumentCount': '{count} / {required} documents',
  'technicianEvidenceStateRequired': 'Required',
  'technicianEvidenceStateComplete': 'Complete',
  'technicianEvidenceStateQueued': 'Queued',
  'technicianEvidenceStateFailed': 'Failed',
  'technicianEvidenceStateUploading': 'Uploading',
  'technicianEvidenceQueued':
      'Saved on this phone. It uploads when you are back online.',
  'rejected': 'Rejected',
  'technicianItemAddPhoto': 'Add photo',
  'technicianItemAddVideo': 'Add video',
  'technicianItemAddDocument': 'Add document',
  'technicianItemMorePhotosRequired': 'At least {count} more photo is required',
  'technicianItemMoreVideosRequired': 'At least {count} more video is required',
  'technicianItemMoreDocsRequired':
      'At least {count} more document is required',
  'technicianIssueDetails': 'Issue details',
  'technicianPhoto': 'Photo',
  'technicianMeasurement': 'Measurement',
  'technicianScoreHint': '{min}–{max}',
  'technicianNotes': 'Notes',
  'technicianNotesCount': '{done}/{required}',
  'technicianJobSummary': 'Summary',
  'technicianJobLoading': 'Loading inspection...',
  'technicianBayItemsOf': '{done} of {total}',
  'technicianBayNext': 'NEXT',
  'resultNoIssue': 'No issue observed',
  'resultAttention': 'Attention recommended',
  'resultDefect': 'Defect found',
  'resultNa': 'Not applicable',
  'retry': 'Retry',
  'cancel': 'Cancel',
};

const _arBundle = <String, String>{
  'technicianMarkDamage': 'تحديد الضرر',
  'technicianUndo': 'تراجع',
  'technicianClear': 'مسح',
  'technicianMarkupCircle': 'دائرة',
  'technicianMarkupPen': 'قلم',
  'technicianMarkupArrow': 'سهم',
  'technicianMarkupRectangle': 'مستطيل',
  'technicianMarkupSave': 'حفظ الصورة المحددة',
  'technicianMarkupEmpty': 'ارسم على الصورة أولاً',
  'technicianMarkupColorRed': 'أحمر',
  'technicianMarkupColorAmber': 'كهرماني',
  'technicianMarkupColorWhite': 'أبيض',
  'technicianMarkupLoading': 'جارٍ تحميل الصورة...',
  'technicianEvidenceFailed': 'فشل الرفع',
  'technicianEvidence': 'الدليل',
  'technicianVideo': 'فيديو',
  'technicianDocument': 'مستند',
  'technicianAttachedDocument': 'مستند مرفق',
  'technicianVideoPlay': 'تشغيل',
  'technicianVideoPause': 'إيقاف مؤقت',
  'technicianDeleteEvidence': 'حذف الدليل',
  'retry': 'إعادة المحاولة',
  'cancel': 'إلغاء',
};

Uint8List _samplePhoto() {
  final img = codec.Image(width: 400, height: 300);
  codec.fill(img, color: codec.ColorRgb8(110, 125, 140));
  codec.fillRect(
    img,
    x1: 60,
    y1: 60,
    x2: 340,
    y2: 240,
    color: codec.ColorRgb8(165, 175, 185),
  );
  return Uint8List.fromList(codec.encodePng(img));
}

Evidence _evidence({
  required String id,
  required String type,
  String mime = 'video/mp4',
  int bytes = 2048,
  int? durationMs = 7000,
}) => Evidence(
  id: id,
  jobId: 'job-1',
  itemCode: 'ac_cooling',
  type: type,
  status: 'RECEIVED',
  mime: mime,
  bytes: bytes,
  sha256: 'sha-$id',
  capturedAt: '2026-12-01T09:00:00Z',
  captureSource: type == 'DOCUMENT' ? 'FILE' : 'CAMERA',
  deviceId: 'dev-1',
  width: 800,
  height: 600,
  durationMs: durationMs,
  captionEn: null,
  captionAr: null,
  posterAvailable: false,
  qualityStatus: null,
  contentUrl: null,
  createdAt: '2026-12-01T09:00:00Z',
);

Future<void> _pumpMarkupShot(
  WidgetTester tester, {
  required String golden,
  Size size = const Size(390, 844),
  Locale locale = const Locale('en'),
  double textScale = 1.0,
}) async {
  setRemoteEnglish(locale.languageCode == 'ar' ? _arBundle : _enBundle);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: PhotoMarkupPage(
        photoBytes: _samplePhoto(),
        title: locale.languageCode == 'ar'
            ? 'خراطيم وخطوط الفرامل'
            : 'Brake lines and hoses',
      ),
    ),
  );
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle();

  // Draw one oval stroke so the active mark & Save state are visible.
  final canvas = find.byKey(const Key('markup-canvas-gesture'));
  final rect = tester.getRect(canvas);
  await tester.dragFrom(
    rect.center - const Offset(45, 30),
    const Offset(90, 60),
  );
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle();

  expect(tester.takeException(), isNull);
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(golden));
}

Future<void> _pumpViewerShot(
  WidgetTester tester, {
  required Evidence item,
  required String golden,
  Size size = const Size(390, 844),
  Locale locale = const Locale('en'),
  Future<Uint8List?> Function(Evidence item)? loadBytes,
}) async {
  setRemoteEnglish(locale.languageCode == 'ar' ? _arBundle : _enBundle);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        body: EvidenceViewerSheet(
          item: item,
          onClose: () {},
          onDelete: () {},
          loadBytes: loadBytes,
          onAnnotate: () {},
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle();

  expect(tester.takeException(), isNull);
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(golden));
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  testWidgets('photo_markup_390', (tester) async {
    await _pumpMarkupShot(tester, golden: 'goldens/photo_markup_390.png');
  });

  testWidgets('photo_markup_390_rtl', (tester) async {
    await _pumpMarkupShot(
      tester,
      golden: 'goldens/photo_markup_390_rtl.png',
      locale: const Locale('ar'),
    );
  });

  testWidgets('photo_markup_390_200', (tester) async {
    await _pumpMarkupShot(
      tester,
      golden: 'goldens/photo_markup_390_200.png',
      textScale: 2.0,
    );
  });

  testWidgets('photo_markup_1440', (tester) async {
    await _pumpMarkupShot(
      tester,
      golden: 'goldens/photo_markup_1440.png',
      size: const Size(1440, 900),
    );
  });

  testWidgets('evidence_viewer_video_390', (tester) async {
    await _pumpViewerShot(
      tester,
      item: _evidence(id: 'ev-v', type: 'VIDEO'),
      golden: 'goldens/evidence_viewer_video_390.png',
    );
  });

  testWidgets('evidence_viewer_document_390', (tester) async {
    await _pumpViewerShot(
      tester,
      item: _evidence(
        id: 'ev-d',
        type: 'DOCUMENT',
        mime: 'application/pdf',
        bytes: 1572864,
        durationMs: null,
      ),
      golden: 'goldens/evidence_viewer_document_390.png',
    );
  });

  testWidgets('evidence_viewer_1440', (tester) async {
    await _pumpViewerShot(
      tester,
      item: _evidence(id: 'ev-v2', type: 'VIDEO'),
      golden: 'goldens/evidence_viewer_1440.png',
      size: const Size(1440, 900),
    );
  });

  testWidgets('evidence_viewer_390_rtl', (tester) async {
    await _pumpViewerShot(
      tester,
      item: _evidence(
        id: 'ev-d2',
        type: 'DOCUMENT',
        mime: 'application/pdf',
        bytes: 1572864,
        durationMs: null,
      ),
      golden: 'goldens/evidence_viewer_390_rtl.png',
      locale: const Locale('ar'),
    );
  });

  testWidgets('item_sheet_mark_390', (tester) async {
    setRemoteEnglish(_enBundle);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final checklist = itemSheetChecklist(
      minPhotos: 2,
      assessment: itemSheetSavedDefectAssessment(),
    );
    final targetCode = checklist.items
        .firstWhere((i) => i.categoryCode == 'BRAKES')
        .itemCode;
    final store = OfflineStore(
      OfflineDatabase(NativeDatabase.memory()),
      strictScope: false,
    );
    final router = GoRouter(
      initialLocation: '/jobs/job-1',
      routes: [
        GoRoute(
          path: '/jobs/:id',
          builder: (_, state) =>
              TechnicianJobBoardPage(jobId: state.pathParameters['id']!),
          routes: [
            GoRoute(
              path: 'items/:itemCode',
              pageBuilder: (_, state) => CustomTransitionPage<void>(
                opaque: false,
                transitionsBuilder: (_, _, _, child) => child,
                child: ItemSheetPage(
                  jobId: state.pathParameters['id']!,
                  itemCode: state.pathParameters['itemCode']!,
                ),
              ),
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          offlineStoreProvider.overrideWithValue(store),
          technicianChecklistProvider('job-1')
              .overrideWith((ref) async => checklist),
          vehiclePhotoProvider('job-1').overrideWith((ref) async => null),
          vehiclePhotoContentProvider('job-1')
              .overrideWith((ref) async => <int>[]),
          technicianEvidenceListProvider.overrideWith(
            (ref, arg) async => [
              _evidence(
                id: 'ev-p1',
                type: 'PHOTO',
                mime: 'image/jpeg',
                durationMs: null,
              ),
            ],
          ),
          enumsProvider('result').overrideWith(
            (ref) async => const [
              ReferenceRecord(
                code: 'NO_ISSUE_OBSERVED',
                labelKey: 'resultNoIssue',
                tone: 'success',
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
          enumsProvider('evidence-type').overrideWith(
            (ref) async => const [
              ReferenceRecord(
                code: 'PHOTO',
                labelKey: 'technicianPhoto',
                selectable: true,
                order: 1,
              ),
            ],
          ),
          pendingOperationsProvider.overrideWith((ref) async => const []),
          connectivityProvider.overrideWith((ref) => Stream<bool>.value(true)),
        ],
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          routerConfig: router,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    router.push('/jobs/job-1/items/${Uri.encodeComponent(targetCode)}');
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    final prompt = find.byKey(const Key('item-mark-prompt'));
    await tester.ensureVisible(prompt);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/item_sheet_mark_390.png'),
    );
  });

  testWidgets('evidence_viewer', (tester) async {
    await _pumpViewerShot(
      tester,
      item: _evidence(id: 'ev-photo', type: 'PHOTO', mime: 'image/jpeg'),
      golden: 'goldens/evidence_viewer.png',
      loadBytes: (_) async => _samplePhoto(),
    );
  });

  testWidgets('evidence_markup', (tester) async {
    await _pumpMarkupShot(tester, golden: 'goldens/evidence_markup.png');
  });
}
