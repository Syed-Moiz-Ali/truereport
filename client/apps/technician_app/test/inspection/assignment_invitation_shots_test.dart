/// Real-font golden screenshots + behaviour pins for the Torque
/// assignment invitation screen (T8).
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/assignment_invitation.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_api.dart';
import 'package:technician_app/src/technician_providers.dart';

import '../support/fixtures.dart' as fixtures;

const Map<String, String> _enBundle = <String, String>{
  'technicianJobInvitationTitle': 'New job assignment',
  'jobDetailAssignment': 'Assignment',
  'assignmentInvitation': 'Assignment invitation',
  'technicianJobAccept': 'Accept job',
  'technicianJobDecline': 'Decline',
  'technicianJobDeclineJob': 'Decline job',
  'assignmentDeclineReason': 'Reason for declining',
  'technicianJobDeclineReasonRequired': 'Enter a reason to decline',
  'cancel': 'Cancel',
};

const Map<String, String> _arBundle = <String, String>{
  'technicianJobInvitationTitle': 'مهمة جديدة',
  'jobDetailAssignment': 'التكليف',
  'assignmentInvitation': 'دعوة تكليف',
  'technicianJobAccept': 'قبول المهمة',
  'technicianJobDecline': 'رفض',
  'technicianJobDeclineJob': 'رفض المهمة',
  'assignmentDeclineReason': 'سبب الرفض',
  'technicianJobDeclineReasonRequired': 'أدخل سبب الرفض',
  'cancel': 'إلغاء',
};

class _FakeApi implements TechnicianApi {
  final List<(String, int)> accepts = [];
  final List<(String, int, String)> declines = [];

  @override
  Future<void> acceptAssignment(String jobId, int version) async {
    accepts.add((jobId, version));
  }

  @override
  Future<void> declineAssignment(
    String jobId,
    int version,
    String reason,
  ) async {
    declines.add((jobId, version, reason));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

final JobSummary _job = fixtures.jobSummary(status: 'ASSIGNED');

Future<void> _pumpInvitation(
  WidgetTester tester, {
  required Size size,
  required _FakeApi api,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  setRemoteEnglish(locale.languageCode == 'ar' ? _arBundle : _enBundle);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [technicianApiProvider.overrideWithValue(api)],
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
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: AssignmentInvitation(job: _job),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
}

Future<void> _shot(
  WidgetTester tester, {
  required Size size,
  required String name,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  Future<void> Function(WidgetTester tester)? act,
}) async {
  await _pumpInvitation(
    tester,
    size: size,
    api: _FakeApi(),
    locale: locale,
    textScale: textScale,
  );
  if (act != null) {
    await act(tester);
    await tester.pumpAndSettle();
  }
  expect(tester.takeException(), isNull);
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );
}

void main() {
  testWidgets('accept calls the api once with the job version', (tester) async {
    final api = _FakeApi();
    await _pumpInvitation(tester, size: const Size(390, 844), api: api);

    await tester.tap(find.byKey(const Key('assignment-accept')));
    await tester.pumpAndSettle();

    expect(api.accepts, [('job-1001', _job.version)]);
    expect(api.declines, isEmpty);
  });

  testWidgets('decline sheet: required reason, cancel, then submit', (
    tester,
  ) async {
    final api = _FakeApi();
    await _pumpInvitation(tester, size: const Size(390, 844), api: api);

    await tester.tap(find.byKey(const Key('assignment-decline')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('assignment-decline-reason')), findsOneWidget);

    // Empty reason is rejected inline; nothing is sent.
    await tester.tap(find.byKey(const Key('assignment-decline-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a reason to decline'), findsOneWidget);
    expect(api.declines, isEmpty);

    // Cancel closes without sending.
    await tester.tap(find.byKey(const Key('assignment-decline-cancel')));
    await tester.pumpAndSettle();
    expect(api.declines, isEmpty);
    expect(find.byKey(const Key('assignment-decline-reason')), findsNothing);

    // Reopen, type a reason, submit: api receives job + version + text.
    await tester.tap(find.byKey(const Key('assignment-decline')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('assignment-decline-reason')),
      '  No longer available  ',
    );
    await tester.tap(find.byKey(const Key('assignment-decline-confirm')));
    await tester.pumpAndSettle();
    expect(api.declines, [('job-1001', _job.version, 'No longer available')]);
  });

  testWidgets('assignment_invitation_390', (tester) async {
    await _shot(
      tester,
      size: const Size(390, 844),
      name: 'assignment_invitation_390',
    );
  });

  testWidgets('assignment_invitation_390_rtl', (tester) async {
    await _shot(
      tester,
      size: const Size(390, 844),
      name: 'assignment_invitation_390_rtl',
      locale: const Locale('ar'),
    );
  });

  testWidgets('assignment_invitation_390_200', (tester) async {
    await _shot(
      tester,
      size: const Size(390, 844),
      name: 'assignment_invitation_390_200',
      textScale: 2.0,
    );
  });

  testWidgets('assignment_invitation_768', (tester) async {
    await _shot(
      tester,
      size: const Size(768, 1024),
      name: 'assignment_invitation_768',
    );
  });

  testWidgets('assignment_decline_sheet_390', (tester) async {
    await _shot(
      tester,
      size: const Size(390, 844),
      name: 'assignment_decline_sheet_390',
      act: (tester) async {
        await tester.tap(find.byKey(const Key('assignment-decline')));
      },
    );
  });
}
