import 'dart:typed_data';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as codec;
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/photo_markup_gestures.dart';
import 'package:technician_app/src/features/inspection/photo_markup_page.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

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
  'retry': 'إعادة المحاولة',
  'cancel': 'إلغاء',
};

Uint8List _testPngBytes() {
  final img = codec.Image(width: 80, height: 60);
  codec.fill(img, color: codec.ColorRgb8(180, 190, 200));
  return Uint8List.fromList(codec.encodePng(img));
}

Future<void> _pumpMarkup(
  WidgetTester tester, {
  required Uint8List bytes,
  String title = 'Brake lines and hoses',
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  Size size = const Size(390, 844),
  ValueChanged<MarkedPhoto?>? onResult,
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
            child: ElevatedButton(
              key: const Key('open-markup'),
              onPressed: () async {
                final result = await Navigator.of(context).push<MarkedPhoto>(
                  MaterialPageRoute(
                    builder: (_) =>
                        PhotoMarkupPage(photoBytes: bytes, title: title),
                  ),
                );
                onResult?.call(result);
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('open-markup')));
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pump(const Duration(milliseconds: 350));
}

void main() {
  setUp(() => setRemoteEnglish(_enBundle));

  testWidgets(
    'draw -> undo -> clear, tool switch, red-only colour, and targets',
    (tester) async {
      await _pumpMarkup(tester, bytes: _testPngBytes());
      await tester.pumpAndSettle();

      // Targets >= 44/48 and semantics present.
      expect(tester.getRect(find.byKey(const Key('markup-close'))).height, 48);
      expect(tester.getRect(find.byKey(const Key('markup-undo'))).height, 48);
      expect(tester.getRect(find.byKey(const Key('markup-clear'))).height, 48);
      expect(
        tester.getRect(find.byKey(const Key('markup-tool-pen'))).height,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester.getRect(find.byKey(const Key('markup-tool-arrow'))).height,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester.getRect(find.byKey(const Key('markup-tool-rectangle'))).height,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester.getRect(find.byKey(const Key('markup-colour-red'))).height,
        44,
      );
      expect(find.bySemanticsLabel('Red'), findsOneWidget);
      expect(find.bySemanticsLabel('Amber'), findsNothing);
      expect(find.bySemanticsLabel('White'), findsNothing);

      // Save disabled when no stroke.
      expect(find.text('Draw on the photo first'), findsOneWidget);

      // Switch to Pen (colour fixed signal red), draw a stroke.
      await tester.tap(find.byKey(const Key('markup-tool-pen')));
      await tester.pumpAndSettle();

      final canvas = find.byKey(const Key('markup-canvas-gesture'));
      final rect = tester.getRect(canvas);
      await tester.dragFrom(
        rect.center - const Offset(15, 10),
        const Offset(30, 20),
      );
      await tester.pumpAndSettle();
      expect(find.text('Save marked photo'), findsOneWidget);

      // Undo clears the stroke.
      await tester.tap(find.byKey(const Key('markup-undo')));
      await tester.pumpAndSettle();
      expect(find.text('Draw on the photo first'), findsOneWidget);

      // Draw again and Clear.
      await tester.dragFrom(
        rect.center - const Offset(15, 10),
        const Offset(30, 20),
      );
      await tester.pumpAndSettle();
      expect(find.text('Save marked photo'), findsOneWidget);
      await tester.tap(find.byKey(const Key('markup-clear')));
      await tester.pumpAndSettle();
      expect(find.text('Draw on the photo first'), findsOneWidget);
    },
  );

  testWidgets('save returns MarkedPhoto and cancel returns null', (
    tester,
  ) async {
    MarkedPhoto? result;
    await _pumpMarkup(
      tester,
      bytes: _testPngBytes(),
      onResult: (r) => result = r,
    );
    await tester.pumpAndSettle();

    final rect = tester.getRect(find.byKey(const Key('markup-canvas-gesture')));
    await tester.dragFrom(
      rect.center - const Offset(15, 10),
      const Offset(30, 20),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('markup-save')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.bytes, isNotEmpty);
    expect(result!.width, 80);
    expect(result!.height, 60);

    // Reopen and cancel.
    result = MarkedPhoto(bytes: Uint8List(0), width: 0, height: 0);
    await tester.tap(find.byKey(const Key('open-markup')));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('markup-cancel')));
    await tester.pumpAndSettle();
    expect(result, isNull);
  });

  testWidgets('decode error shows retry and close actions', (tester) async {
    await _pumpMarkup(tester, bytes: Uint8List.fromList([1, 2, 3, 4]));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('markup-retry')), findsOneWidget);
    expect(find.byKey(const Key('markup-error-close')), findsOneWidget);

    await tester.tap(find.byKey(const Key('markup-retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('markup-retry')), findsOneWidget);

    await tester.tap(find.byKey(const Key('markup-error-close')));
    await tester.pumpAndSettle();
    expect(find.byType(PhotoMarkupPage), findsNothing);
  });

  testWidgets('RTL and 200% text scale render without overflow', (
    tester,
  ) async {
    setRemoteEnglish(_arBundle);
    await _pumpMarkup(
      tester,
      bytes: _testPngBytes(),
      title: 'خراطيم وخطوط الفرامل',
      locale: const Locale('ar'),
      textScale: 2.0,
    );
    await tester.pumpAndSettle();

    expect(find.byType(PhotoMarkupPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // T4b: saved annotation model equivalence (legacy stroke semantics).
  group('MarkupDraftController model', () {
    test('pen keeps every point; rectangle/arrow keep start+end', () {
      final draft = MarkupDraftController();
      draft.start(const Offset(0.2, 0.3), TorquePalette.danger);
      draft.update(const Offset(0.4, 0.5));
      draft.update(const Offset(0.6, 0.5));
      draft.end();
      expect(draft.strokes, [
        MarkupStroke(
          tool: MarkupTool.pen,
          colour: TorquePalette.danger,
          points: const [Offset(0.2, 0.3), Offset(0.4, 0.5), Offset(0.6, 0.5)],
        ),
      ]);

      draft.tool = MarkupTool.rectangle;
      draft.start(const Offset(0.1, 0.1), TorquePalette.danger);
      draft.update(const Offset(0.3, 0.4));
      draft.update(const Offset(0.5, 0.6));
      draft.end();
      expect(draft.strokes.last.tool, MarkupTool.rectangle);
      expect(draft.strokes.last.points, [
        const Offset(0.1, 0.1),
        const Offset(0.5, 0.6),
      ]);

      draft.tool = MarkupTool.arrow;
      draft.start(const Offset(0.1, 0.9), TorquePalette.danger);
      draft.update(const Offset(0.8, 0.2));
      draft.end();
      expect(draft.strokes.last.tool, MarkupTool.arrow);
      expect(draft.strokes.last.points, [
        const Offset(0.1, 0.9),
        const Offset(0.8, 0.2),
      ]);
    });

    test('tiny drags are dropped; undo and clear match legacy', () {
      final draft = MarkupDraftController();
      draft.start(const Offset(0.5, 0.5), TorquePalette.danger);
      draft.end();
      expect(draft.strokes, isEmpty);

      draft.start(const Offset(0.2, 0.2), TorquePalette.danger);
      draft.update(const Offset(0.9, 0.9));
      draft.end();
      expect(draft.strokes, hasLength(1));

      draft.undo();
      expect(draft.strokes, isEmpty);
      draft.undo();
      expect(draft.strokes, isEmpty);

      draft.start(const Offset(0.2, 0.2), TorquePalette.danger);
      draft.update(const Offset(0.9, 0.9));
      draft.end();
      draft.clear();
      expect(draft.strokes, isEmpty);
    });
  });
}
