import 'package:flutter/material.dart';

import 'photo_markup_painter.dart';

/// Stroke draft state machine for the markup canvas (T4b): owns the
/// committed strokes and the in-progress stroke, ported 1:1 from the
/// legacy page state so saved annotation models stay identical.
/// Pure logic — the page wraps calls in setState.
class MarkupDraftController {
  MarkupTool tool = MarkupTool.pen;
  final List<MarkupStroke> strokes = <MarkupStroke>[];
  MarkupStroke? active;

  bool get hasMark => strokes.isNotEmpty;

  void start(Offset normalised, Color color) {
    active = MarkupStroke(
      tool: tool,
      colour: color,
      points: <Offset>[normalised],
    );
  }

  void update(Offset normalised) {
    final current = active;
    if (current == null) {
      return;
    }
    if (current.tool == MarkupTool.pen) {
      current.points.add(normalised);
    } else {
      current.points
        ..removeRange(1, current.points.length)
        ..add(normalised);
    }
  }

  void end() {
    final current = active;
    if (current == null) {
      return;
    }
    final meaningful = current.tool == MarkupTool.pen
        ? current.points.length >= 2
        : (current.end - current.start).distance >= 0.02;
    active = null;
    if (meaningful) {
      strokes.add(current);
    }
  }

  void undo() {
    if (strokes.isEmpty) {
      return;
    }
    strokes.removeLast();
  }

  void clear() {
    if (strokes.isEmpty) {
      return;
    }
    strokes.clear();
  }
}
