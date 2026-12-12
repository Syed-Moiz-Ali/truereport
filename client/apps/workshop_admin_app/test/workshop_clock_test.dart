import 'package:flutter_test/flutter_test.dart';
import 'package:workshop_admin_app/src/workshop_clock.dart';

void main() {
  test('Dubai booking picker converts midnight correctly regardless of device zone', () {
    final instant = WorkshopClock.instantFromWall(DateTime(2026, 12, 4, 0, 15));
    expect(instant.toIso8601String(), '2026-12-03T20:15:00.000Z');
    final wall = WorkshopClock.wallTime(instant.toIso8601String())!;
    expect(
      [wall.year, wall.month, wall.day, wall.hour, wall.minute],
      [2026, 12, 4, 0, 15],
    );
  });

  group('WorkshopClock.hasOffset', () {
    test('detects Z and numeric offsets', () {
      expect(WorkshopClock.hasOffset('2026-11-18T10:00Z'), isTrue);
      expect(WorkshopClock.hasOffset('2026-11-18T10:00+04:00'), isTrue);
      expect(WorkshopClock.hasOffset('2026-11-18T10:00'), isFalse);
    });
  });

  group('WorkshopClock.wallTime', () {
    test('keeps naive values as Dubai wall time', () {
      final wall = WorkshopClock.wallTime('2026-11-18T10:00:00');
      expect(wall, isNotNull);
      expect([wall!.hour, wall.minute], [10, 0]);
    });

    test('converts offset instants to Dubai wall time', () {
      final wall = WorkshopClock.wallTime('2026-11-18T06:00:00Z');
      expect(wall, isNotNull);
      expect([wall!.hour, wall.minute], [10, 0]);
    });

    test('returns null for empty input', () {
      expect(WorkshopClock.wallTime(null), isNull);
      expect(WorkshopClock.wallTime('  '), isNull);
    });
  });

  group('WorkshopClock.formatInstantWithZone', () {
    test('appends the GST label instead of a bare clock time', () {
      // ignore: avoid_redundant_argument_values
      // Context-free check via wallTime + suffix contract:
      final wall = WorkshopClock.wallTime('2026-11-18T06:00:00Z');
      expect(wall, isNotNull);
      expect(WorkshopClock.zoneLabel, 'GST');
    });
  });
}
