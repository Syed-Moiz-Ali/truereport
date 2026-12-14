/// FULLTEST S8: the platform kit's live-counter helper.
///
/// The screen-level wiring is pinned next to each screen's own test
/// (`dashboard`, `audit`, `languages`, `checklist/w6`,
/// `localization/translation_review`); this file pins the helper's contract:
/// one labelled live region, the visible text excluded, one announcement per
/// value change.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';

import 'support/live_region_probe.dart';
import 'support/shot.dart';

void main() {
  testWidgets(
    'PtLiveCounter announces one labelled update and hides the text',
    (tester) async {
      final handle = tester.ensureSemantics();
      final value = ValueNotifier<int>(3);
      addTearDown(value.dispose);
      await pumpShot(
        tester,
        messages: const <String, String>{},
        child: ValueListenableBuilder<int>(
          valueListenable: value,
          builder: (context, n, _) => PtLiveCounter(
            key: const Key('live-counter'),
            label: 'Jobs',
            value: '$n',
            child: Text('$n', key: const Key('visible-value')),
          ),
        ),
      );
      final probe = LiveRegionProbe(tester)..start();

      expectLiveRegion(
        tester,
        find.byKey(const Key('live-counter')),
        'Jobs: 3',
      );
      expect(
        probe.plainLabels(),
        isNot(contains('3')),
        reason: 'the visible Text must be excluded from semantics',
      );

      value.value = 5;
      await tester.pump();

      expect(probe.take(), <String>['Jobs: 5']);
      handle.dispose();
    },
  );
}
