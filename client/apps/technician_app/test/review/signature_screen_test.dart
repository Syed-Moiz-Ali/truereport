/// Widget contract for the Torque signature screen (T5).
library;

import 'dart:convert';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/review/signature_pad_surface.dart';
import 'package:technician_app/src/features/review/signature_page.dart';
import 'package:technician_app/src/features/review/signature_screen.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_api.dart';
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
  'technicianSignatureRequired': 'Name and signature are required.',
  'technicianSaveSignature': 'Save signature',
  'technicianConfirmSignature': 'Confirm signature',
  'technicianBackToSummary': 'Back to summary',
  'technicianSigned': 'Signed',
  'technicianSignatureReadOnly': 'Signature already recorded.',
  'technicianSignatureSuccess': 'Signature saved.',
  'technicianSignatureFailed': 'Could not save signature. Try again.',
  'commonBack': 'Back',
};

class _FakeSignatureApi implements TechnicianApi {
  _FakeSignatureApi({this.errorOnce = false});

  bool errorOnce;

  int submitCalls = 0;
  SignatureRequest? lastRequest;
  String? lastIdempotencyKey;

  @override
  Future<Signature> submitSignature(
    String jobId,
    SignatureRequest request, {
    String? idempotencyKey,
  }) async {
    submitCalls++;
    lastRequest = request;
    lastIdempotencyKey = idempotencyKey;
    if (errorOnce) {
      errorOnce = false;
      throw Exception('network');
    }
    return Signature(
      jobId: jobId,
      signerName: request.signerName,
      signedAt: '2026-12-07T12:00:00Z',
      deviceId: request.deviceId,
      method: request.method,
      signatureHash: 'hash',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

Widget _mount({
  required TechnicianApi api,
  JobSummary? job,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  NavigatorObserver? observer,
}) {
  return ProviderScope(
    overrides: [
      technicianJobSummaryProvider('job-1001')
          .overrideWith((ref) async => job ?? fixtures.jobSummary()),
      technicianApiProvider.overrideWith((ref) => api),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      locale: locale,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('ar')],
      navigatorObservers: [?observer],
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: const _PushSignatureHome(),
    ),
  );
}

/// Pushes the signature page onto a dummy root so back-pop is real
/// (the production router always pushes this page).
class _PushSignatureHome extends StatefulWidget {
  const _PushSignatureHome();

  @override
  State<_PushSignatureHome> createState() => _PushSignatureHomeState();
}

class _PushSignatureHomeState extends State<_PushSignatureHome> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const TechnicianSignaturePage(jobId: 'job-1001'),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: SizedBox.shrink());
}

class _PopObserver extends NavigatorObserver {
  int pops = 0;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pops++;
  }
}

Future<void> _drawStroke(WidgetTester tester) async {
  final pad = find.byType(SignaturePadSurface);
  final center = tester.getCenter(pad);
  await tester.dragFrom(center - const Offset(40, 0), const Offset(80, 12));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => setRemoteEnglish(_enBundle));

  testWidgets('name error after blur and save disabled with helper', (
    tester,
  ) async {
    final api = _FakeSignatureApi();
    await tester.pumpWidget(
      _mount(
        api: api,
        job: fixtures.jobSummary(customerName: ''),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('signature-required-helper')), findsOneWidget);
    expect(find.text('Type the name and sign to save.'), findsOneWidget);

    // Focus then blur empty name field -> inline error.
    await tester.tap(find.byKey(const Key('signature-name')));
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(find.text('Enter the customer name.'), findsOneWidget);

    // Confirm stays disabled until both name and stroke exist.
    final saveBtn = find.byKey(const Key('signature-save'));
    await tester.tap(saveBtn);
    await tester.pump();
    expect(api.submitCalls, 0);
  });

  // FULLTEST S6: both halves of the save gate are required — a name
  // without a stroke and a stroke without a name must both stay blocked.
  testWidgets('save blocked with name only and with stroke only', (
    tester,
  ) async {
    final api = _FakeSignatureApi();
    await tester.pumpWidget(_mount(api: api));
    await tester.pumpAndSettle();

    // Name entered, nothing drawn yet.
    await tester.enterText(
      find.byKey(const Key('signature-name')),
      'Ahmed Al Mansoori',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('signature-save')));
    await tester.pump();
    expect(
      api.submitCalls,
      0,
      reason: 'a name without a signature cannot submit',
    );
    expect(find.text('Sign here'), findsOneWidget);

    // Stroke drawn, name cleared again.
    await tester.enterText(find.byKey(const Key('signature-name')), '');
    await _drawStroke(tester);
    await tester.tap(find.byKey(const Key('signature-save')));
    await tester.pump();
    expect(
      api.submitCalls,
      0,
      reason: 'a signature without a name cannot submit',
    );
  });

  testWidgets('undo and clear order with >= 48 targets', (tester) async {
    final api = _FakeSignatureApi();
    await tester.pumpWidget(_mount(api: api));
    await tester.pumpAndSettle();

    final undo = find.byKey(const Key('signature-undo'));
    final clear = find.byKey(const Key('signature-clear'));
    final back = find.byKey(const Key('signature-back'));
    final save = find.byKey(const Key('signature-save'));
    expect(tester.getSize(undo).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(clear).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(back).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(save).height, greaterThanOrEqualTo(56));

    await _drawStroke(tester);
    await _drawStroke(tester);
    expect(find.text('Sign here'), findsNothing);

    await tester.tap(undo);
    await tester.pumpAndSettle();
    expect(find.text('Sign here'), findsNothing);

    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(find.text('Sign here'), findsOneWidget);
  });

  testWidgets('draw and save submits legacy payload, hash key, shows signed', (
    tester,
  ) async {
    final api = _FakeSignatureApi();
    final observer = _PopObserver();

    await tester.pumpWidget(
      _mount(
        api: api,
        observer: observer,
        job: fixtures.jobSummary(customerName: 'Samir Haddad'),
      ),
    );
    await tester.pumpAndSettle();

    // Prefilled customer name.
    expect(find.text('Samir Haddad'), findsOneWidget);

    await _drawStroke(tester);
    expect(find.byKey(const Key('signature-required-helper')), findsNothing);

    final saveBtn = find.byKey(const Key('signature-save'));
    await tester.tap(saveBtn);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    // Payload identical to legacy: trimmed signer, DRAWN, PNG,
    // device id, base64 PNG bytes, fingerprint-stable idempotency.
    expect(api.submitCalls, 1);
    expect(api.lastRequest!.signerName, 'Samir Haddad');
    expect(api.lastRequest!.method, 'DRAWN');
    expect(api.lastRequest!.mime, 'image/png');
    expect(api.lastRequest!.deviceId, isNotEmpty);
    expect(base64Decode(api.lastRequest!.signatureBase64), isNotEmpty);
    expect(api.lastIdempotencyKey, isNotNull);

    // Submitted state: signed confirmation with signer + served time,
    // no pop, no pad, no re-sign path.
    expect(observer.pops, 0);
    expect(find.byKey(const Key('signature-signed-card')), findsOneWidget);
    expect(find.text('Signed'), findsOneWidget);
    expect(find.text('Samir Haddad'), findsOneWidget);
    expect(find.textContaining(RegExp(r'\d{2}:\d{2}')), findsOneWidget);
    expect(find.byType(SignaturePadSurface), findsNothing);
    expect(find.byKey(const Key('signature-save')), findsNothing);

    await tester.tap(find.byKey(const Key('signature-back-summary')));
    await tester.pumpAndSettle();
    expect(observer.pops, 1);
  });

  testWidgets('failed submit shows error note and retries with same key', (
    tester,
  ) async {
    final api = _FakeSignatureApi(errorOnce: true);

    await tester.pumpWidget(
      _mount(
        api: api,
        job: fixtures.jobSummary(customerName: 'Samir Haddad'),
      ),
    );
    await tester.pumpAndSettle();

    await _drawStroke(tester);
    final saveBtn = find.byKey(const Key('signature-save'));
    await tester.tap(saveBtn);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('signature-error-note')), findsOneWidget);
    expect(find.text('Could not save signature. Try again.'), findsOneWidget);
    final firstKey = api.lastIdempotencyKey;

    await tester.tap(saveBtn);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(api.submitCalls, 2);
    expect(api.lastIdempotencyKey, firstKey);
    expect(find.byKey(const Key('signature-signed-card')), findsOneWidget);
  });

  testWidgets('read-only shows signed state without pad', (tester) async {
    final api = _FakeSignatureApi();
    await tester.pumpWidget(
      _mount(
        api: api,
        job: fixtures.jobSummary(
          status: 'SUBMITTED',
          customerName: 'Samir Haddad',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('signature-readonly-card')), findsOneWidget);
    expect(find.text('Signed'), findsOneWidget);
    expect(find.text('Samir Haddad'), findsOneWidget);
    expect(find.byType(SignaturePadSurface), findsNothing);
    expect(find.byKey(const Key('signature-save')), findsNothing);
  });

  testWidgets('RTL, 200% text scale, and 1440 maxWidth 620 layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _mount(
        api: _FakeSignatureApi(),
        locale: const Locale('ar'),
        textScale: 2.0,
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    // QA blocker #1: the full served vehicle identity must be present
    // at 200% (the signature_390_200 golden proves it is not clipped).
    expect(find.text('Toyota Land Cruiser 2023'), findsOneWidget);
    final cardWidth = tester
        .getSize(find.byKey(const Key('signature-card')))
        .width;
    expect(cardWidth, lessThanOrEqualTo(SignaturePage.maxWidth));
  });
}
