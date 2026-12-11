import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/evidence_capture_service.dart';
import 'package:technician_app/src/features/inspection/evidence_capture_sheet.dart';
import 'package:technician_app/src/ui/pit.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

const _enBundle = <String, String>{
  'technicianEvidence': 'Evidence',
  'technicianItemAddPhoto': 'Add photo',
  'technicianItemAddVideo': 'Add video',
  'technicianItemAddDocument': 'Add document',
  'technicianPhotoGuide': 'Use the camera at 640 x 480 or larger.',
  'technicianVideoWindow': '5–10.5 seconds, up to 15 MB',
  'technicianDocumentGuide': 'PDF, JPEG, PNG, HEIC, HEIF or WebP, up to 20 MB.',
  'technicianEvidenceTakePhoto': 'Take photo',
  'technicianEvidenceRecordVideo': 'Record video',
  'technicianEvidenceChooseGallery': 'Choose from gallery',
  'technicianEvidenceChooseFile': 'Choose file',
  'cancel': 'Cancel',
};

const _arBundle = <String, String>{
  'technicianEvidence': 'الدليل',
  'technicianItemAddPhoto': 'إضافة صورة',
  'technicianItemAddVideo': 'إضافة فيديو',
  'technicianItemAddDocument': 'إضافة مستند',
  'technicianPhotoGuide': 'التقط صورة بدقة 640 × 480 أو أعلى.',
  'technicianVideoWindow': '٥ إلى ١٠٫٥ ثوانٍ، بحد أقصى ١٥ ميجابايت',
  'technicianDocumentGuide': 'PDF أو صورة، بحد أقصى 20 ميجابايت.',
  'technicianEvidenceTakePhoto': 'التقاط صورة',
  'technicianEvidenceRecordVideo': 'تسجيل فيديو',
  'technicianEvidenceChooseGallery': 'اختيار من المعرض',
  'technicianEvidenceChooseFile': 'اختيار ملف',
  'cancel': 'إلغاء',
};

const _types = <ReferenceRecord>[
  ReferenceRecord(
    code: 'PHOTO',
    labelKey: 'technicianPhoto',
    selectable: true,
    order: 1,
  ),
  ReferenceRecord(
    code: 'VIDEO',
    labelKey: 'technicianVideo',
    selectable: true,
    order: 2,
  ),
  ReferenceRecord(
    code: 'DOCUMENT',
    labelKey: 'technicianDocument',
    selectable: true,
    order: 3,
  ),
];

Future<void> _pumpLauncher(
  WidgetTester tester, {
  required String evidenceType,
  required ValueChanged<EvidenceCaptureRequest?> onResult,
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
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: PitButton(
              key: const Key('open-capture-sheet'),
              label: 'Open',
              onPressed: () async {
                final result = await showEvidenceCaptureSheet(
                  context,
                  evidenceTypes: _types,
                  evidenceType: evidenceType,
                );
                onResult(result);
              },
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('open-capture-sheet')));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => setRemoteEnglish(_enBundle));

  testWidgets(
    'photo sheet is source-only (no caption/poster) and returns camera/file',
    (tester) async {
      EvidenceCaptureRequest? captured;
      await _pumpLauncher(
        tester,
        evidenceType: 'PHOTO',
        onResult: (r) => captured = r,
      );

      expect(find.byType(EvidenceCaptureSheet), findsOneWidget);
      expect(find.text('Evidence'), findsOneWidget);
      expect(find.text('Add photo'), findsOneWidget);
      expect(
        find.text('Use the camera at 640 x 480 or larger.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('evidence-caption-en')), findsNothing);
      expect(find.byKey(const Key('evidence-capture-poster')), findsNothing);
      expect(find.byType(TorqueField), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
      expect(find.byType(AppButton), findsNothing);
      expect(find.byType(TechnicianSectionTitle), findsNothing);
      expect(find.byType(AppTextField), findsNothing);

      final cameraRect = tester.getRect(
        find.byKey(const Key('evidence-capture-camera')),
      );
      final galleryRect = tester.getRect(
        find.byKey(const Key('evidence-capture-files')),
      );
      expect(cameraRect.height, greaterThanOrEqualTo(48));
      expect(galleryRect.height, greaterThanOrEqualTo(48));

      await tester.tap(find.byKey(const Key('evidence-capture-files')));
      await tester.pumpAndSettle();
      expect(captured, isNotNull);
      expect(captured!.source, EvidenceSource.file);

      await tester.tap(find.byKey(const Key('open-capture-sheet')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('evidence-capture-camera')));
      await tester.pumpAndSettle();
      expect(captured!.source, EvidenceSource.camera);
    },
  );

  testWidgets(
    'video sheet shows 5-10.5s hint, no poster, and returns camera/file',
    (tester) async {
      EvidenceCaptureRequest? captured;
      await _pumpLauncher(
        tester,
        evidenceType: 'VIDEO',
        onResult: (r) => captured = r,
      );

      expect(find.text('Add video'), findsOneWidget);
      expect(find.text('5–10.5 seconds, up to 15 MB'), findsOneWidget);
      expect(find.text('Record video'), findsOneWidget);
      expect(find.text('Choose from gallery'), findsOneWidget);
      expect(find.byType(Checkbox), findsNothing);
      expect(find.byKey(const Key('evidence-capture-poster')), findsNothing);
      expect(find.byKey(const Key('evidence-caption-en')), findsNothing);

      await tester.tap(find.byKey(const Key('evidence-capture-camera')));
      await tester.pumpAndSettle();
      expect(captured, isNotNull);
      expect(captured!.source, EvidenceSource.camera);
    },
  );

  testWidgets('document sheet shows document guide and Choose file primary', (
    tester,
  ) async {
    EvidenceCaptureRequest? captured;
    await _pumpLauncher(
      tester,
      evidenceType: 'DOCUMENT',
      onResult: (r) => captured = r,
    );

    expect(find.text('Add document'), findsOneWidget);
    expect(
      find.text('PDF, JPEG, PNG, HEIC, HEIF or WebP, up to 20 MB.'),
      findsOneWidget,
    );
    final docBtn = find.byKey(const Key('evidence-capture-document'));
    expect(docBtn, findsOneWidget);
    expect(tester.getRect(docBtn).height, greaterThanOrEqualTo(48));

    await tester.tap(docBtn);
    await tester.pumpAndSettle();

    expect(captured, isNotNull);
    expect(captured!.source, EvidenceSource.file);
  });

  testWidgets('cancel returns null without submitting', (tester) async {
    EvidenceCaptureRequest? captured = const EvidenceCaptureRequest();
    await _pumpLauncher(
      tester,
      evidenceType: 'PHOTO',
      onResult: (r) => captured = r,
    );

    final cancelBtn = find.byKey(const Key('evidence-capture-cancel'));
    expect(tester.getRect(cancelBtn).height, greaterThanOrEqualTo(44));
    await tester.tap(cancelBtn);
    await tester.pumpAndSettle();

    expect(captured, isNull);
  });

  testWidgets('RTL and 200% text scale stack footer without overflow', (
    tester,
  ) async {
    setRemoteEnglish(_arBundle);
    await _pumpLauncher(
      tester,
      evidenceType: 'VIDEO',
      locale: const Locale('ar'),
      textScale: 2.0,
      onResult: (_) {},
    );

    expect(find.text('إضافة فيديو'), findsOneWidget);
    final camRect = tester.getRect(
      find.byKey(const Key('evidence-capture-camera')),
    );
    final filesRect = tester.getRect(
      find.byKey(const Key('evidence-capture-files')),
    );
    expect(filesRect.top, greaterThanOrEqualTo(camRect.bottom));
    expect(tester.takeException(), isNull);
  });

  // T4b QA B1: the type picker changes what the service is asked for.
  testWidgets('type picker selection is returned on submit', (tester) async {
    EvidenceCaptureRequest? captured;
    await _pumpLauncher(
      tester,
      evidenceType: 'PHOTO',
      onResult: (r) => captured = r,
    );

    await tester.tap(find.text('Video'));
    await tester.pumpAndSettle();
    expect(find.text('Record video'), findsOneWidget);

    await tester.tap(find.byKey(const Key('evidence-capture-camera')));
    await tester.pumpAndSettle();
    expect(captured, isNotNull);
    expect(captured!.type, 'VIDEO');
    expect(captured!.source, EvidenceSource.camera);
  });
}
