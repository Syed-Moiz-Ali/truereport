/// Test probe for accessibility live regions.
///
/// Flutter exposes a live-region change as a semantics-tree update; the
/// platform screen reader turns that update into a polite announcement. This
/// probe snapshots the label of every live region after each pump and reports
/// the labels that changed - the test-visible half of that announcement
/// stream - so a counter change can be asserted to announce exactly once.
library;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

class LiveRegionProbe {
  LiveRegionProbe(this.tester);

  final WidgetTester tester;
  Map<int, String> _last = <int, String>{};

  /// The semantics owner of the first render view that has one.
  SemanticsOwner? get _owner {
    for (final view in tester.binding.renderViews) {
      final owner = view.owner?.semanticsOwner;
      if (owner != null) return owner;
    }
    return null;
  }

  /// Records the current tree as the baseline. Call after the first pump.
  void start() {
    _last = _snapshot();
  }

  Map<int, String> _snapshot() {
    final owner = _owner;
    final next = <int, String>{};
    if (owner == null) return next;
    void visit(SemanticsNode node) {
      final data = node.getSemanticsData();
      if (data.flagsCollection.isLiveRegion && data.label.trim().isNotEmpty) {
        next[node.id] = data.label;
      }
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    final root = owner.rootSemanticsNode;
    if (root != null) visit(root);
    return next;
  }

  /// Live-region labels that changed since the previous [take] (or [start]).
  List<String> take() {
    final next = _snapshot();
    final announced = <String>[];
    for (final entry in next.entries) {
      if (_last[entry.key] != entry.value) announced.add(entry.value);
    }
    _last = next;
    return announced;
  }

  /// Every label in the current tree that is not a live region. The visible
  /// text behind a counter must not appear here, or it would be announced
  /// twice.
  List<String> plainLabels() {
    final labels = <String>[];
    void visit(SemanticsNode node) {
      final data = node.getSemanticsData();
      if (!data.flagsCollection.isLiveRegion && data.label.trim().isNotEmpty) {
        labels.add(data.label);
      }
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    final root = _owner?.rootSemanticsNode;
    if (root != null) visit(root);
    return labels;
  }
}

/// Asserts [finder] resolves to one live region labelled exactly [expected].
void expectLiveRegion(
  WidgetTester tester,
  Finder finder,
  String expected, {
  String? reason,
}) {
  final node = tester.getSemantics(finder);
  expect(
    node.getSemanticsData().flagsCollection.isLiveRegion,
    isTrue,
    reason: reason ?? 'expected a live region',
  );
  expect(node.label, expected, reason: reason);
}
