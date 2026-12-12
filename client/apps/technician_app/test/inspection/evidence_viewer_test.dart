import 'dart:typed_data';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/evidence_viewer.dart';
import 'package:technician_app/src/inspection_models.dart';

const _enBundle = <String, String>{
  'technicianEvidence': 'Evidence',
  'technicianVideo': 'Video',
  'technicianDocument': 'Document',
  'technicianAttachedDocument': 'Attached document',
  'technicianVideoPlay': 'Play',
  'technicianVideoPause': 'Pause',
  'technicianDeleteEvidence': 'Delete evidence',
  'commonLoadFailed': 'Could not load.',
  'retry': 'Retry',
  'technicianMarkupLoading': 'Loading photo...',
  'technicianMarkPhotoAction': 'Mark photo',
};

const _arBundle = <String, String>{
  'technicianEvidence': 'الدليل',
  'technicianVideo': 'فيديو',
  'technicianDocument': 'مستند',
  'technicianAttachedDocument': 'مستند مرفق',
  'technicianVideoPlay': 'تشغيل',
  'technicianVideoPause': 'إيقاف مؤقت',
  'technicianDeleteEvidence': 'حذف الدليل',
  'commonLoadFailed': 'تعذر التحميل.',
  'retry': 'إعادة المحاولة',
};

Evidence _evidence({
  required String type,
  String mime = 'video/mp4',
  int bytes = 2048,
  int? durationMs = 7000,
}) => Evidence(
  id: 'ev-1',
  jobId: 'job-1',
  itemCode: 'ac_cooling',
  type: type,
  status: 'RECEIVED',
  mime: mime,
  bytes: bytes,
  sha256: 'sha-ev-1',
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

Future<void> _pumpViewer(
  WidgetTester tester, {
  required Evidence item,
  VoidCallback? onDelete,
  VoidCallback? onAnnotate,
  TransformationController? transformationController,
  Future<Uint8List?> Function(Evidence item)? loadBytes,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    MaterialApp(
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
      home: Scaffold(
        body: EvidenceViewerSheet(
          item: item,
          onClose: () {},
          onDelete: onDelete,
          loadBytes: loadBytes,
          onAnnotate: onAnnotate,
          transformationController: transformationController,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => setRemoteEnglish(_enBundle));

  testWidgets(
    'video viewer shows sheet, duration, size, and play/pause toggle',
    (tester) async {
      await _pumpViewer(tester, item: _evidence(type: 'VIDEO'));

      expect(find.byType(EvidenceViewerSheet), findsOneWidget);
      expect(find.text('Video'), findsOneWidget);
      expect(find.text('0:00 / 0:07'), findsOneWidget);
      // Metadata row + player controls both carry the size.
      expect(find.textContaining('2.0 KB'), findsWidgets);

      final toggle = find.byKey(const Key('viewer-video-toggle'));
      expect(tester.getRect(toggle).height, greaterThanOrEqualTo(44));
      expect(find.bySemanticsLabel('Play'), findsOneWidget);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Pause'), findsOneWidget);
    },
  );

  testWidgets(
    'document viewer shows subtype, size, Attached document, and delete',
    (tester) async {
      var deleted = false;
      await _pumpViewer(
        tester,
        item: _evidence(
          type: 'DOCUMENT',
          mime: 'application/pdf',
          bytes: 1572864,
          durationMs: null,
        ),
        onDelete: () => deleted = true,
      );

      expect(find.text('Document'), findsOneWidget);
      expect(find.text('PDF · 1.5 MB'), findsOneWidget);
      expect(find.text('Attached document'), findsOneWidget);

      await tester.tap(find.byKey(const Key('viewer-delete')));
      await tester.pumpAndSettle();
      expect(deleted, isTrue);
    },
  );

  testWidgets('RTL, 200% text scale, and 1440 render without overflow', (
    tester,
  ) async {
    setRemoteEnglish(_arBundle);
    await _pumpViewer(
      tester,
      item: _evidence(type: 'DOCUMENT', mime: 'image/png'),
      locale: const Locale('ar'),
      textScale: 2.0,
    );
    expect(find.text('مستند مرفق'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _pumpViewer(
      tester,
      item: _evidence(type: 'VIDEO'),
      size: const Size(1440, 900),
    );
    expect(tester.takeException(), isNull);
  });

  // T4b QA: photo viewer zooms (pan changes transform) and annotates.
  testWidgets('photo viewer zooms and annotates', (tester) async {
    var annotated = false;
    const png = <int>[
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      0x00,
      0x00,
      0x00,
      0x0D,
      0x49,
      0x48,
      0x44,
      0x52,
      0x00,
      0x00,
      0x00,
      0x01,
      0x00,
      0x00,
      0x00,
      0x01,
      0x08,
      0x06,
      0x00,
      0x00,
      0x00,
      0x1F,
      0x15,
      0xC4,
      0x89,
      0x00,
      0x00,
      0x00,
      0x0A,
      0x49,
      0x44,
      0x41,
      0x54,
      0x78,
      0x9C,
      0x63,
      0x00,
      0x01,
      0x00,
      0x00,
      0x05,
      0x00,
      0x01,
      0x0D,
      0x0A,
      0x2D,
      0x42,
      0x60,
      0x82,
      0x74,
      0x01,
      0x00,
      0x00,
      0x00,
      0x00,
      0x49,
      0x45,
      0x4E,
      0x44,
      0xAE,
      0x42,
      0x60,
      0x82,
    ];
    final zoom = TransformationController();
    addTearDown(zoom.dispose);
    await _pumpViewer(
      tester,
      item: _evidence(type: 'PHOTO', mime: 'image/jpeg', durationMs: null),
      loadBytes: (_) async => Uint8List.fromList(png),
      onAnnotate: () => annotated = true,
      transformationController: zoom,
    );

    final viewer = find.byKey(const Key('evidence-viewer-photo'));
    expect(viewer, findsOneWidget);
    final before = zoom.value.clone();
    await tester.timedDrag(
      viewer,
      const Offset(60, 30),
      const Duration(milliseconds: 200),
    );
    await tester.pumpAndSettle();
    expect(zoom.value, isNot(before));

    await tester.tap(find.byKey(const Key('evidence-viewer-annotate')));
    await tester.pumpAndSettle();
    expect(annotated, isTrue);
    expect(tester.takeException(), isNull);
  });
}
