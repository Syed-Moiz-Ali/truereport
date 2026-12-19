/// T-10: technician execution board grouped by stage - served order, counts,
/// blocked badge with reason, prerequisite state and the untouched flat board.
library;

import 'package:design_system/design_system.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/job_board_page.dart';
import 'package:technician_app/src/features/inspection/job_item_row.dart';
import 'package:technician_app/src/features/inspection/job_section_tile.dart';
import 'package:technician_app/src/features/inspection/job_stage_view.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_database.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import '../support/fixtures.dart' as fixtures;

const _enBundle = <String, String>{
  'technicianJobSections': 'Sections',
  'technicianJobOpenNext': 'Open next item',
  'technicianJobOpenNextItem': 'Open next · {item}',
  'technicianJobJumpNext': 'Jump to next',
  'technicianJobReviewSignOff': 'Review & sign off',
  'technicianJobViewSummary': 'View summary',
  'technicianJobSummary': 'Summary',
  'technicianJobAllAnswered': 'All items answered — ready for sign-off',
  'technicianJobReadOnly': 'Read-only — sent for review',
  'technicianJobChangesRequested': 'Changes requested',
  'technicianJobView': 'View',
  'technicianJobEmptyChecklist': 'This job has no checklist yet.',
  'technicianJobEmptySection': 'No items in this section.',
  'technicianJobLoading': 'Loading inspection...',
  'technicianBayItemsOf': '{done} of {total}',
  'technicianBayNext': 'NEXT',
  'technicianSafetyCritical': 'Safety critical',
  'blocked': 'Blocked',
  'genericError': 'Something went wrong.',
  'retry': 'Retry',
  'cancel': 'Cancel',
  'resultPass': 'Pass',
  'resultWarn': 'Warning',
  'resultFail': 'Fail',
  'resultNa': 'N/A',
};

const _results = <ReferenceRecord>[
  ReferenceRecord(
    code: 'PASS',
    labelKey: 'resultPass',
    selectable: true,
    order: 1,
  ),
  ReferenceRecord(
    code: 'WARN',
    labelKey: 'resultWarn',
    selectable: true,
    order: 2,
  ),
  ReferenceRecord(
    code: 'FAIL',
    labelKey: 'resultFail',
    selectable: true,
    order: 3,
  ),
  ReferenceRecord(code: 'NA', labelKey: 'resultNa', selectable: true, order: 4),
];

const _photoReady = VehiclePhoto(
  id: 'vp-1',
  status: 'READY',
  mime: 'image/jpeg',
  bytes: 1200,
  sha256: 'abc',
  capturedAt: '2026-12-01T09:00:00Z',
);

/// pre (0) = items 0-9, road (1, requires pre) = 10-19, post (2) = 20-29.
List<ChecklistStage> _stages() {
  final codes = [for (final item in fixtures.inspectionItems()) item.itemCode];
  return [
    ChecklistStage(
      code: 'pre',
      nameEn: 'Pre-drive',
      nameAr: 'قبل القيادة',
      sortOrder: 0,
      itemCodes: codes.sublist(0, 10),
    ),
    ChecklistStage(
      code: 'road',
      nameEn: 'Road test',
      nameAr: 'اختبار الطريق',
      sortOrder: 1,
      itemCodes: codes.sublist(10, 20),
      prerequisiteStageCode: 'pre',
    ),
    ChecklistStage(
      code: 'post',
      nameEn: 'Post-drive',
      nameAr: 'بعد القيادة',
      sortOrder: 2,
      itemCodes: codes.sublist(20),
    ),
  ];
}

/// Stages served shuffled: the board must still order them by sortOrder.
Checklist _checklist({
  Map<String, Assessment> assessments = const {},
  List<ChecklistStage>? servedStages,
}) {
  final stages = servedStages ?? _stages();
  return fixtures.checklist(
    // IN_PROGRESS: no explicit Start gate in front of the board.
    job: fixtures.jobSummary(
      status: 'IN_PROGRESS',
      startedAt: '2026-03-12T10:00:00',
    ),
    stages: stages,
    assessments: assessments,
    completed: assessments.length,
  );
}

Widget _mount({
  required Checklist checklist,
  Locale locale = const Locale('en'),
}) {
  final store = OfflineStore(
    OfflineDatabase(NativeDatabase.memory()),
    strictScope: false,
  );
  final router = GoRouter(
    initialLocation: '/jobs/job-1',
    routes: [
      GoRoute(
        path: '/jobs/:id',
        builder: (_, state) =>
            TechnicianJobBoardPage(jobId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/jobs/:id/items/:code',
        builder: (_, _) => const Scaffold(body: Text('ITEM')),
      ),
      GoRoute(
        path: '/jobs/:id/summary',
        builder: (_, _) => const Scaffold(body: Text('SUMMARY')),
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      offlineStoreProvider.overrideWithValue(store),
      technicianChecklistProvider('job-1')
          .overrideWith((ref) async => checklist),
      vehiclePhotoProvider('job-1').overrideWith((ref) async => _photoReady),
      vehiclePhotoContentProvider('job-1').overrideWith((ref) async => <int>[]),
      enumsProvider('result').overrideWith((ref) async => _results),
      pendingOperationsProvider.overrideWith((ref) async => const []),
      connectivityProvider.overrideWith((ref) => Stream<bool>.value(true)),
    ],
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: buildTorqueTheme(AppTheme.light),
      locale: locale,
      routerConfig: router,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('ar')],
    ),
  );
}

void main() {
  setUpAll(() => setRemoteEnglish(_enBundle));

  testWidgets('stage tiles render in served sortOrder, not server order', (
    tester,
  ) async {
    final stages = _stages();
    await tester.pumpWidget(
      _mount(
        checklist: _checklist(servedStages: [stages[2], stages[0], stages[1]]),
      ),
    );
    await tester.pumpAndSettle();

    final tiles = tester
        .widgetList<JobSectionTile>(find.byType(JobSectionTile))
        .map((tile) => tile.section.code)
        .toList();
    expect(tiles, ['pre', 'road', 'post']);

    // Selected = first incomplete stage; its header carries the counts.
    final header = find.byType(JobStageHeader);
    expect(header, findsOneWidget);
    expect(
      find.descendant(of: header, matching: find.text('Pre-drive')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: header, matching: find.text('0/10')),
      findsOneWidget,
    );
    // Road is locked by its prerequisite, shown on its tile.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('job-section-road')),
        matching: find.text('Pre-drive'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('switching stage shows its header and blocked rows with reason', (
    tester,
  ) async {
    await tester.pumpWidget(_mount(checklist: _checklist()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('job-section-road')));
    await tester.pumpAndSettle();

    final header = find.byType(JobStageHeader);
    expect(
      find.descendant(of: header, matching: find.text('Road test')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: header, matching: find.text('Blocked')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: header, matching: find.text('Pre-drive')),
      findsOneWidget,
    );

    final firstRow = find.byType(JobItemRow).first;
    expect(
      find.descendant(of: firstRow, matching: find.text('Blocked')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: firstRow, matching: find.text('Pre-drive')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a recorded block shows its reason and never a pass label', (
    tester,
  ) async {
    final codes = [
      for (final item in fixtures.inspectionItems()) item.itemCode,
    ];
    final assessments = {
      for (final code in codes.sublist(0, 10))
        code: fixtures.assessment(itemCode: code),
      codes[10]: fixtures.assessment(
        itemCode: codes[10],
        resultCode: 'COULD_NOT_VERIFY',
        reasonCode: 'VEHICLE_UNSAFE',
      ),
    };
    await tester.pumpWidget(
      _mount(checklist: _checklist(assessments: assessments)),
    );
    await tester.pumpAndSettle();

    // pre complete -> road selected and executable.
    final header = find.byType(JobStageHeader);
    expect(
      find.descendant(of: header, matching: find.text('Road test')),
      findsOneWidget,
    );
    final blockedRow = find.byKey(ValueKey<String>('job-item-${codes[10]}'));
    expect(blockedRow, findsOneWidget);
    expect(
      find.descendant(of: blockedRow, matching: find.text('Blocked')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: blockedRow, matching: find.text('VEHICLE_UNSAFE')),
      findsOneWidget,
    );
    // The stage header summarises the recorded block too.
    expect(
      find.descendant(of: header, matching: find.text('VEHICLE_UNSAFE')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping a blocked row opens the item reason entry point', (
    tester,
  ) async {
    await tester.pumpWidget(_mount(checklist: _checklist()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey<String>('job-section-road')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(JobItemRow).first);
    await tester.pumpAndSettle();

    expect(find.text('ITEM'), findsOneWidget);
  });

  testWidgets('no stages: flat category board, no stage chrome', (
    tester,
  ) async {
    await tester.pumpWidget(
      _mount(
        checklist: fixtures.checklist(
          job: fixtures.jobSummary(status: 'IN_PROGRESS'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(JobStageHeader), findsNothing);
    expect(find.byKey(const ValueKey<String>('job-section-pre')), findsNothing);
    // The existing category section is still the first one.
    final firstCategory = fixtures.inspectionCategories().first.code;
    expect(
      find.byKey(ValueKey<String>('job-section-$firstCategory')),
      findsOneWidget,
    );
    expect(find.byType(JobItemRow), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RTL renders the Arabic stage name', (tester) async {
    await tester.pumpWidget(
      _mount(checklist: _checklist(), locale: const Locale('ar')),
    );
    await tester.pumpAndSettle();

    final header = find.byType(JobStageHeader);
    expect(
      find.descendant(of: header, matching: find.text('قبل القيادة')),
      findsOneWidget,
    );
    expect(Directionality.of(tester.element(header)), TextDirection.rtl);
    expect(tester.takeException(), isNull);
  });
}
