/// JC-06 golden screenshots of the New Job form: 390, 1440 (expanded), Arabic
/// RTL and 200% text. Real fonts via flutter_test_config; deterministic data.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'new_job_support.dart';

Future<void> _shot(
  WidgetTester tester, {
  required String name,
  required double width,
  required double height,
  bool rtl = false,
  double scale = 1,
}) async {
  final store = await memoryStore();
  final api = FakeTechnicianApi(
    templates: [template('tplv-1', items: 30), template('tplv-2', items: 12)],
  );
  await pumpNewJob(
    tester,
    api: api,
    store: store,
    rtl: rtl,
    scale: scale,
    size: Size(width, height),
  );
  await tester.pumpAndSettle();

  expect(tester.takeException(), isNull);
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('screenshots/$name.png'),
  );
}

void main() {
  testWidgets('new_job_390', (tester) async {
    await _shot(tester, name: 'new_job_390', width: 390, height: 844);
  });

  testWidgets('new_job_1440', (tester) async {
    await _shot(tester, name: 'new_job_1440', width: 1440, height: 900);
  });

  testWidgets('new_job_390_rtl', (tester) async {
    await _shot(
      tester,
      name: 'new_job_390_rtl',
      width: 390,
      height: 844,
      rtl: true,
    );
  });

  testWidgets('new_job_390_200', (tester) async {
    await _shot(
      tester,
      name: 'new_job_390_200',
      width: 390,
      height: 844,
      scale: 2,
    );
  });
}
