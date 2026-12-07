import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/fieldwork/fieldwork_evidence_viewer.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/pit.dart';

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
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: EvidenceViewerSheet(
          item: item,
          onClose: () {},
          onDelete: onDelete,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => setRemoteEnglish(_enBundle));

  testWidgets('video viewer shows PitDecisionSheet, duration, size, and play/pause toggle', (
    tester,
  ) async {
    await _pumpViewer(tester, item: _evidence(type: 'VIDEO'));

    expect(find.byType(PitDecisionSheet), findsOneWidget);
    expect(find.text('Evidence'), findsOneWidget);
    expect(find.text('Video'), findsOneWidget);
    expect(find.text('0:00 / 0:07'), findsOneWidget);
    expect(find.text('2.0 KB'), findsOneWidget);

    final toggle = find.byKey(const Key('viewer-video-toggle'));
    expect(tester.getRect(toggle).height, greaterThanOrEqualTo(44));
    expect(find.bySemanticsLabel('Play'), findsOneWidget);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Pause'), findsOneWidget);
  });

  testWidgets('document viewer shows subtype, size, Attached document, and delete', (
    tester,
  ) async {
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
  });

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
}
