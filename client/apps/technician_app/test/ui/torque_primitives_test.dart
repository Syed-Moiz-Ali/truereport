/// Torque kit smoke + contract tests (T1): every primitive renders in its
/// variants/states, glove sizes hold (>=56 controls, >=48 targets), the
/// segmented control reports selection, progress segments count fills, the
/// modal switches chrome at 600 px, and reduced motion never throws.
library;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  bool reduceMotion = false,
  double scale = 1,
}) async {
  tester.view.physicalSize = const Size(800, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTorqueTheme(ThemeData.light()),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduceMotion,
          textScaler: TextScaler.linear(scale),
        ),
        child: child ?? const SizedBox.shrink(),
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('buttons render all variants at 56px and fire', (tester) async {
    var taps = 0;
    await _pump(
      tester,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final variant in TorqueButtonVariant.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TorqueButton(
                label: variant.name,
                variant: variant,
                onPressed: () => taps++,
              ),
            ),
          const TorqueButton(label: 'Disabled', onPressed: null),
          TorqueButton(
            label: 'Loading',
            loading: true,
            onPressed: () => taps++,
          ),
        ],
      ),
    );
    expect(tester.takeException(), isNull);
    for (final variant in TorqueButtonVariant.values) {
      final finder = find.text(variant.name);
      expect(finder, findsOneWidget);
      final button = find.byWidgetPredicate(
        (w) => w is TorqueButton && w.label == variant.name,
      );
      expect(tester.getSize(button).height, greaterThanOrEqualTo(56.0));
    }
    await tester.tap(find.text('primary'));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('icon button is 48px with tooltip semantics', (tester) async {
    await _pump(
      tester,
      TorqueIconButton(icon: Icons.add, tooltip: 'Add', onPressed: () {}),
    );
    expect(find.byTooltip('Add'), findsOneWidget);
    final size = tester.getSize(find.byType(TorqueIconButton));
    expect(size.width, greaterThanOrEqualTo(48.0));
    expect(size.height, greaterThanOrEqualTo(48.0));
  });

  testWidgets('icon button keeps its tooltip and one semantics announcement', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await _pump(
      tester,
      TorqueIconButton(
        icon: Icons.add,
        tooltip: 'Add',
        onPressed: () => taps++,
      ),
    );

    // Pointer users keep the real tooltip...
    expect(find.byTooltip('Add'), findsOneWidget);
    // ...while assistive tech gets exactly one node with the label.
    expect(find.bySemanticsLabel('Add'), findsOneWidget);
    final node = tester.getSemantics(find.byType(TorqueIconButton));
    expect(node.label, 'Add');
    expect(node.getSemanticsData().flagsCollection.isButton, isTrue);
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);

    await tester.tap(find.byType(TorqueIconButton));
    expect(taps, 1);
    handle.dispose();
  });

  testWidgets('primary wraps to 2 lines at 200% without ellipsis', (
    tester,
  ) async {
    await _pump(
      tester,
      SizedBox(
        width: 200,
        child: TorqueButton(
          label: 'Open next · Engine idle quality',
          expand: true,
          onPressed: () {},
        ),
      ),
      scale: 2.0,
    );
    expect(tester.takeException(), isNull);
    final text = tester.widget<Text>(
      find.text('Open next · Engine idle quality'),
    );
    expect(text.maxLines, 2);
    expect(text.overflow, isNot(TextOverflow.ellipsis));
    // Minimum height grows with the wrapped text (never clips).
    expect(tester.getSize(find.byType(TorqueButton)).height, greaterThan(56));
  });

  testWidgets('field renders label/hint and validates inline', (tester) async {
    final formKey = GlobalKey<FormState>();
    await _pump(
      tester,
      Form(
        key: formKey,
        child: TorqueField(
          label: 'Email',
          hint: 'name@workshop.com',
          validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
        ),
      ),
    );
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('name@workshop.com'), findsOneWidget);
    expect(
      tester.getSize(find.byType(TextField)).height,
      greaterThanOrEqualTo(56.0),
    );
    expect(formKey.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('Required'), findsOneWidget);
  });

  testWidgets('surface variants, row, pill, banner, empty, error render', (
    tester,
  ) async {
    await _pump(
      tester,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final v in TorqueSurfaceVariant.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TorqueSurface(
                variant: v,
                padding: const EdgeInsets.all(12),
                child: Text('surface ${v.name}'),
              ),
            ),
          const TorqueRow(title: 'Row title', subtitle: 'Row subtitle'),
          const TorquePill(label: '3 queued', tone: TorquePillTone.signal),
          const TorquePill(label: 'Done', tone: TorquePillTone.done),
          const TorqueBanner(
            message: 'Offline soon',
            tone: TorqueBannerTone.signal,
          ),
          const TorqueEmpty(title: 'Nothing here'),
          TorqueError(
            message: 'Could not load',
            retryLabel: 'Retry',
            onRetry: () {},
          ),
        ],
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Row title'), findsOneWidget);
    expect(find.text('3 queued'), findsOneWidget);
    expect(find.text('Offline soon'), findsOneWidget);
    expect(find.text('Nothing here'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    // 60px glove row
    expect(tester.getSize(find.text('Row title')).height, lessThan(60.0));
    final rowSize = tester.getSize(find.byType(TorqueRow));
    expect(rowSize.height, greaterThanOrEqualTo(60.0));
  });

  testWidgets('progress bar and 30-segment variant fill counts', (
    tester,
  ) async {
    await _pump(
      tester,
      const Column(
        children: [
          TorqueProgress(value: 0.5),
          SizedBox(height: 12),
          TorqueProgress(value: 0.5, segments: true),
          SizedBox(height: 12),
          TorqueProgress(value: 1, segments: true, done: true),
        ],
      ),
    );
    expect(tester.takeException(), isNull);
    final segments = find.byType(TorqueProgress).at(1);
    expect(segments, findsOneWidget);
    // 30 segment boxes inside the segmented progress.
    final boxes = find.descendant(
      of: segments,
      matching: find.byType(Expanded),
    );
    expect(boxes, findsNWidgets(30));
  });

  testWidgets('segmented control reports selection', (tester) async {
    String? picked;
    await _pump(
      tester,
      TorqueSegmented<String>(
        options: const [('a', 'One'), ('b', 'Two')],
        value: 'a',
        onChanged: (v) => picked = v,
      ),
    );
    await tester.tap(find.text('Two'));
    await tester.pump();
    expect(picked, 'b');
  });

  testWidgets('skeleton renders static under reduced motion', (tester) async {
    await _pump(tester, const TorqueSkeleton(height: 60), reduceMotion: true);
    expect(find.byType(TorqueSkeleton), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _pump(
      tester,
      const TorqueButton(label: 'Busy', loading: true),
      reduceMotion: true,
    );
    expect(find.text('Busy'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('modal is a sheet below 600 and a dialog at >=600', (
    tester,
  ) async {
    Future<void> openAt(double width) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTorqueTheme(ThemeData.light()),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  key: const Key('open'),
                  onPressed: () => showTorqueModal<void>(
                    context: context,
                    builder: (_) => const Text('MODAL_BODY'),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('open')));
      await tester.pumpAndSettle();
      expect(find.text('MODAL_BODY'), findsOneWidget);
    }

    await openAt(500);
    // Sheet grabber present below the breakpoint.
    expect(find.byType(BottomSheet), findsOneWidget);
    await tester.tapAt(const Offset(250, 40));
    await tester.pumpAndSettle();

    await openAt(800);
    // Dialog branch: no bottom sheet (and no grabber) at >=600.
    expect(find.byType(BottomSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });

  // T6 A1: filled segments == assessed count, emerald accent fill.
  testWidgets('segmented progress fills exactly N of M in accent', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: TorqueProgress(
            value: 28 / 30,
            segments: true,
            segmentTotal: 30,
            fillColor: TorquePalette.accent,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    int countOf(Color color) {
      var count = 0;
      for (final widget in tester.widgetList<Container>(
        find.descendant(
          of: find.byType(TorqueProgress),
          matching: find.byType(Container),
        ),
      )) {
        final decoration = widget.decoration;
        if (decoration is BoxDecoration && decoration.color == color) {
          count++;
        }
      }
      return count;
    }

    expect(countOf(TorquePalette.accent), 28);
    expect(countOf(TorquePalette.surfaceSunken), 2);
  });
}
