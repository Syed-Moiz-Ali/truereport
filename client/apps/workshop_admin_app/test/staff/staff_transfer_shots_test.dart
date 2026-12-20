import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/transfer_support.dart';

void main() {
  testWidgets('staff_transfer_sheet_390', (tester) async {
    await pumpTransferDossier(tester, size: const Size(390, 844));
    await openTransferSheet(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/staff_transfer_sheet_390.png'),
    );
  });

  testWidgets('staff_transfer_sheet_390_rtl', (tester) async {
    await pumpTransferDossier(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      messages: transferMessagesAr,
    );
    await openTransferSheet(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/staff_transfer_sheet_390_rtl.png'),
    );
  });

  testWidgets('staff_transfer_sheet_390_200', (tester) async {
    await pumpTransferDossier(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
    );
    await openTransferSheet(tester);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/staff_transfer_sheet_390_200.png'),
    );
  });
}
