/// JC-06: the sync status strip keeps its three base stats and adds the
/// retained-work counts (rejected creates, held dependents) only when they
/// are non-zero - the default strip is unchanged.
library;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/sync/sync_status_strip.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import '../jobs/new_job_support.dart' show stringsFor;

Future<void> _pump(WidgetTester tester, {int rejected = 0, int held = 0}) {
  return tester.pumpWidget(
    UiStringsScope(
      strings: stringsFor('en'),
      child: MaterialApp(
        theme: buildTorqueTheme(AppTheme.light),
        home: Scaffold(
          body: SyncStatusStrip(
            queued: 1,
            failed: 0,
            conflicts: 0,
            rejected: rejected,
            held: held,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('retained counts render only when non-zero', (tester) async {
    await _pump(tester);
    expect(find.text('JOB REJECTED'), findsNothing);
    expect(find.text('WAITING'), findsNothing);

    await _pump(tester, rejected: 2, held: 1);
    expect(find.text('JOB REJECTED'), findsWidgets);
    expect(find.text('WAITING'), findsWidgets);
  });
}
