/// Baseline Tier B screenshot captures for surfaces without existing goldens.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/photo_markup_page.dart';
import 'package:technician_app/src/technician_router.dart';

Future<Uint8List> _onePxPng() async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    const Rect.fromLTWH(0, 0, 120, 90),
    Paint()..color = const Color(0xFF2D5A3D),
  );
  final img = await recorder.endRecording().toImage(120, 90);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Future<void> _pumpApp(
  WidgetTester tester, {
  required Widget home,
  double width = 390,
  double height = 844,
}) async {
  tester.view.physicalSize = Size(width * 2, height * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    ProviderScope(
      child: UiStringsScope(
        strings: UiStrings.fromMessages(const <String, String>{
          'technicianHomeTitle': 'Technician',
          'technicianMarkupTitle': 'Mark damage',
          'technicianMarkupSave': 'Save',
          'technicianMarkupCancel': 'Cancel',
        }),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          locale: const Locale('en'),
          supportedLocales: const <Locale>[Locale('en'), Locale('ar')],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: home,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets('tier_b_photo_markup_390', (tester) async {
    final bytes = await tester.runAsync(_onePxPng);
    await _pumpApp(
      tester,
      home: PhotoMarkupPage(
        photoBytes: bytes!,
        title: 'Front bumper',
      ),
    );
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('screenshots/photo_markup_390.png'),
    );
  });

  testWidgets('tier_b_404_390', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final router = container.read(technicianRouterProvider);
    router.go('/this-route-does-not-exist');

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: UiStringsScope(
          strings: UiStrings.fromMessages(const <String, String>{}),
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('screenshots/not_found_390.png'),
    );
  });
}
