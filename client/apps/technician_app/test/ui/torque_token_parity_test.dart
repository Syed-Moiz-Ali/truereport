/// Token parity (T1.1): every palette/shape value documented in
/// docs/redesign/technician/DESIGN.md must match the Torque constants
/// exactly, and every documented token must exist. Drift in either
/// direction fails here.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

int _argb(String hex) {
  final digits = hex.replaceFirst('#', '');
  return int.parse(digits.length == 6 ? 'FF$digits' : digits, radix: 16);
}

String _hexOf(Color color) =>
    '#${color.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';

void main() {
  final design = File('../../../docs/redesign/technician/DESIGN.md')
      .readAsStringSync();
  final paletteLines = design
      .split('\n')
      .where((l) => l.startsWith('| `'))
      .toList();

  test('palette table matches TorquePalette exactly', () {
    final expected = <String, Color>{
      'canvas': TorquePalette.canvas,
      'card': TorquePalette.card,
      'rail': TorquePalette.rail,
      'sunken': TorquePalette.sunken,
      'track': TorquePalette.track,
      'border': TorquePalette.border,
      'ink': TorquePalette.ink,
      'muted': TorquePalette.muted,
      'accent': TorquePalette.accent,
      'accentHover': TorquePalette.accentHover,
      'accentSoft': TorquePalette.accentSoft,
      'onAccent': TorquePalette.onAccent,
      'focus': TorquePalette.focus,
      'success': TorquePalette.success,
      'successSoft': TorquePalette.successSoft,
      'warning': TorquePalette.warning,
      'warningSoft': TorquePalette.warningSoft,
      'danger': TorquePalette.danger,
      'dangerSoft': TorquePalette.dangerSoft,
    };
    final violations = <String>[];
    final documented = <String>{};
    final rowPattern = RegExp(r'^\|\s*`(\w+)`\s*\|\s*(#[0-9A-Fa-f]+)\s*\|');
    for (final line in paletteLines) {
      final m = rowPattern.firstMatch(line);
      if (m == null) continue;
      final name = m.group(1)!;
      if (name == 'lift1' || name == 'lift2') continue;
      documented.add(name);
      final actual = expected[name];
      if (actual == null) {
        violations.add('$name: documented but not in TorquePalette map');
      } else if (_argb(m.group(2)!) != actual.toARGB32()) {
        violations.add(
          '$name: DESIGN.md ${m.group(2)} != TorquePalette ${_hexOf(actual)}',
        );
      }
    }
    for (final name in expected.keys) {
      if (!documented.contains(name)) {
        violations.add('$name: in TorquePalette but missing from DESIGN.md');
      }
    }
    // Lifts: shadow colours documented in order.
    final liftHexes = <String, List<String>>{};
    for (final line in paletteLines) {
      final m = RegExp(r'^\|\s*`(lift\d)`\s*\|').firstMatch(line);
      if (m != null) {
        liftHexes[m.group(1)!] = RegExp(r'#[0-9A-Fa-f]+')
            .allMatches(line)
            .map((mm) => mm.group(0)!)
            .toList();
      }
    }
    final lift1Actual = TorquePalette.lift1
        .map((s) => _hexOf(s.color))
        .toList();
    final lift2Actual = TorquePalette.lift2
        .map((s) => _hexOf(s.color))
        .toList();
    if (!_listEquals(liftHexes['lift1'] ?? const [], lift1Actual)) {
      violations.add('lift1: DESIGN.md ${liftHexes['lift1']} != $lift1Actual');
    }
    if (!_listEquals(liftHexes['lift2'] ?? const [], lift2Actual)) {
      violations.add('lift2: DESIGN.md ${liftHexes['lift2']} != $lift2Actual');
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('shape table matches TorqueTokens radii exactly', () {
    const expected = <String, double>{
      'radiusCard': TorqueTokens.radiusCard,
      'radiusLarge': TorqueTokens.radiusLarge,
      'radiusControl': TorqueTokens.radiusControl,
      'radiusField': TorqueTokens.radiusField,
      'radiusPill': TorqueTokens.radiusPill,
      'radiusSheet': TorqueTokens.radiusSheet,
    };
    final violations = <String>[];
    final documented = <String>{};
    final rowPattern = RegExp(
      r'^\|\s*`(radius\w+)`\s*\|\s*(\d+(?:\.\d+)?)\s*\|',
    );
    for (final line in paletteLines) {
      final m = rowPattern.firstMatch(line);
      if (m == null) continue;
      final name = m.group(1)!;
      documented.add(name);
      final actual = expected[name];
      final documentedValue = double.parse(m.group(2)!);
      if (actual == null) {
        violations.add('$name: documented but not in radius map');
      } else if (actual != documentedValue) {
        violations.add(
          '$name: DESIGN.md $documentedValue != TorqueTokens $actual',
        );
      }
    }
    for (final name in expected.keys) {
      if (!documented.contains(name)) {
        violations.add('$name: in TorqueTokens but missing from DESIGN.md');
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });
}

bool _listEquals(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i].toUpperCase() != b[i].toUpperCase()) return false;
  }
  return true;
}
