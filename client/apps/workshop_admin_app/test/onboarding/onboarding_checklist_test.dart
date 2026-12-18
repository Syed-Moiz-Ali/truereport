import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/features/onboarding/onboarding_checklist.dart';
import 'package:workshop_admin_app/src/features/onboarding/onboarding_checklist_store.dart';

import '../support/overrides.dart';
import '../support/shot.dart';

List<Override> _overrides({bool dismissed = false}) => <Override>[
  ...workshopOverrides(),
  onboardingChecklistStoreProvider.overrideWithValue(
    MemoryOnboardingChecklistStore(dismissed),
  ),
];

Future<void> _pump(
  WidgetTester tester, {
  int jobCount = 0,
  int? technicianCount = 0,
  bool dismissed = false,
}) {
  return pumpShot(
    tester,
    size: const Size(1280, 900),
    bundled: true,
    overrides: _overrides(dismissed: dismissed),
    child: Scaffold(
      body: SingleChildScrollView(
        child: OnboardingChecklist(
          jobCount: jobCount,
          technicianCount: technicianCount,
          onCreateJob: () {},
          onOpenStaff: () {},
          onOpenTemplates: () {},
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('shows the first-run shortcuts when the workshop has no jobs', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.byKey(const Key('onboarding-checklist-job')), findsOneWidget);
    expect(find.byKey(const Key('onboarding-checklist-team')), findsOneWidget);
    expect(
      find.byKey(const Key('onboarding-checklist-templates')),
      findsOneWidget,
    );
  });

  testWidgets('hides once a job exists', (tester) async {
    await _pump(tester, jobCount: 3);

    expect(find.byKey(const Key('onboarding-checklist-job')), findsNothing);
  });

  testWidgets('hides when dismissed', (tester) async {
    await _pump(tester, dismissed: true);

    expect(find.byKey(const Key('onboarding-checklist-job')), findsNothing);
  });

  testWidgets('team row ticks only when the server reports technicians', (
    tester,
  ) async {
    await _pump(tester, technicianCount: 0);
    expect(find.byIcon(Icons.check_circle), findsNothing);

    await _pump(tester, technicianCount: 2);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets('dismiss persists through the store', (tester) async {
    final store = MemoryOnboardingChecklistStore();
    await pumpShot(
      tester,
      size: const Size(1280, 900),
      bundled: true,
      overrides: <Override>[
        ...workshopOverrides(),
        onboardingChecklistStoreProvider.overrideWithValue(store),
      ],
      child: Scaffold(
        body: SingleChildScrollView(
          child: OnboardingChecklist(
            jobCount: 0,
            technicianCount: 0,
            onCreateJob: () {},
            onOpenStaff: () {},
            onOpenTemplates: () {},
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('onboarding-checklist-dismiss')));
    await tester.pumpAndSettle();

    expect(await store.isDismissed(), isTrue);
    expect(find.byKey(const Key('onboarding-checklist-job')), findsNothing);
  });
}
