/// Real-font golden screenshots for J7b: Pit Lane signature screen.
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/review/signature/signature_pad.dart';
import 'package:technician_app/src/features/review/signature_screen.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';

import '../support/fixtures.dart' as fixtures;

const Map<String, String> _enBundle = <String, String>{
  'technicianSignature': 'Signature',
  'technicianSignatureTitle': 'Customer signature',
  'technicianSignatureHint': 'Sign inside the box.',
  'technicianSignerName': 'Signer name',
  'fullNameHint': 'Enter full name',
  'technicianSignerHelper': 'The person handing over the car.',
  'technicianSignerNameRequired': 'Enter the customer name.',
  'technicianSignHere': 'Sign here',
  'technicianUndo': 'Undo',
  'technicianClearSignature': 'Clear',
  'technicianSignatureRequiredHelper': 'Type the name and sign to save.',
  'technicianSaveSignature': 'Save signature',
  'technicianBackToSummary': 'Back to summary',
  'technicianSigned': 'Signed',
  'technicianSignatureReadOnly': 'Signature already recorded.',
  'commonBack': 'Back',
};

const Map<String, String> _arBundle = <String, String>{
  'technicianSignature': 'التوقيع',
  'technicianSignatureTitle': 'توقيع العميل',
  'technicianSignatureHint': 'وقّع داخل الإطار.',
  'technicianSignerName': 'اسم الموقّع',
  'fullNameHint': 'أدخل الاسم الكامل',
  'technicianSignerHelper': 'الشخص الذي يسلّم المركبة.',
  'technicianSignerNameRequired': 'أدخل اسم العميل.',
  'technicianSignHere': 'وقّع هنا',
  'technicianUndo': 'تراجع',
  'technicianClearSignature': 'مسح',
  'technicianSignatureRequiredHelper': 'اكتب الاسم ووقّع للحفظ.',
  'technicianSaveSignature': 'حفظ التوقيع',
  'technicianBackToSummary': 'العودة إلى الملخص',
  'technicianSigned': 'تم التوقيع',
  'technicianSignatureReadOnly': 'تم تسجيل التوقيع مسبقًا.',
  'commonBack': 'رجوع',
};

Future<void> _pumpSignature(
  WidgetTester tester, {
  required Size size,
  JobSummary? job,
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
      overrides: [
        technicianJobSummaryProvider('job-1001')
            .overrideWith((ref) async => job ?? fixtures.jobSummary()),
      ],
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
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: const TechnicianSignaturePage(jobId: 'job-1001'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _draw(WidgetTester tester) async {
  final center = tester.getCenter(find.byType(SignaturePad));
  await tester.dragFrom(center - const Offset(70, 10), const Offset(140, 20));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('signature_390_empty', (tester) async {
    await _pumpSignature(
      tester,
      size: const Size(390, 844),
      job: fixtures.jobSummary(customerName: ''),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/signature_390_empty.png'),
    );
  });

  testWidgets('signature_390_drawing', (tester) async {
    await _pumpSignature(
      tester,
      size: const Size(390, 844),
      job: fixtures.jobSummary(customerName: ''),
    );
    await _draw(tester);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/signature_390_drawing.png'),
    );
  });

  testWidgets('signature_390_signed', (tester) async {
    await _pumpSignature(
      tester,
      size: const Size(390, 844),
      job: fixtures.jobSummary(customerName: 'Samir Haddad'),
    );
    await _draw(tester);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/signature_390_signed.png'),
    );
  });

  testWidgets('signature_390_readonly', (tester) async {
    await _pumpSignature(
      tester,
      size: const Size(390, 844),
      job: fixtures.jobSummary(
        status: 'SUBMITTED',
        customerName: 'Samir Haddad',
      ),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/signature_390_readonly.png'),
    );
  });

  testWidgets('signature_390_rtl', (tester) async {
    await _pumpSignature(
      tester,
      size: const Size(390, 844),
      locale: const Locale('ar'),
      job: fixtures.jobSummary(customerName: 'Samir Haddad'),
    );
    await _draw(tester);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/signature_390_rtl.png'),
    );
  });

  testWidgets('signature_390_200', (tester) async {
    await _pumpSignature(
      tester,
      size: const Size(390, 844),
      textScale: 2.0,
      job: fixtures.jobSummary(customerName: 'Samir Haddad'),
    );
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/signature_390_200.png'),
    );
  });

  testWidgets('signature_1440', (tester) async {
    await _pumpSignature(
      tester,
      size: const Size(1440, 900),
      job: fixtures.jobSummary(customerName: 'Samir Haddad'),
    );
    await _draw(tester);
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/signature_1440.png'),
    );
  });
}
