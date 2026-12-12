/// RELEASE.1 guard: a shots fixture that feeds a relative-time label
/// (`wsRelativeTime` buckets) must never use a literal ISO date — the
/// rendered "Nd ago" would drift every day and churn goldens.
/// Fixtures must be computed relative to now (see
/// `notifications_shots_test.dart` `_isoAgo`, 4d+2h margin).
///
/// Allowlisted files render their ISO fields absolutely (or only
/// inside tooltips), verified during the RELEASE.1 sweep:
/// - jobs/review_shots_test.dart — completedAt rendered absolute.
/// - jobs/publish_shots_test.dart — relative fields (revokedAt,
///   generatedAt) are null in fixtures; activatedAt/finalizedAt are
///   not rendered relatively on the publish page.
/// - jobs/report_shots_test.dart — finalizedAt/nextAttemptAt empty;
///   createdAt/updatedAt rendered absolute.
/// - templates/builder_shots_test.dart — publishedAt relative only
///   inside a Tooltip; displayed absolute.
/// - templates/templates_shots_test.dart — publishedAt absolute
///   (tooltip-only relative); updatedAt empty.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const Set<String> _absoluteOnlyShots = <String>{
  'test/jobs/review_shots_test.dart',
  'test/jobs/publish_shots_test.dart',
  'test/jobs/report_shots_test.dart',
  'test/templates/builder_shots_test.dart',
  'test/templates/templates_shots_test.dart',
};

void main() {
  test('shots fixtures feeding relative labels use now-relative times', () {
    final violations = <String>[];
    final isoLiteral = RegExp(r"""['"]20\d\d-""");
    for (final entity in Directory('test').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('_shots_test.dart')) {
        continue;
      }
      final normalized = entity.path.replaceAll('\\', '/');
      if (_absoluteOnlyShots.contains(normalized)) {
        continue;
      }
      final lines = entity.readAsStringSync().split('\n');
      for (var i = 0; i < lines.length; i++) {
        if (isoLiteral.hasMatch(lines[i])) {
          violations.add('$normalized:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(
      violations,
      isEmpty,
      reason:
          'Literal ISO dates in shots fixtures drift relative-time '
          'goldens daily. Compute them from DateTime.now() with a '
          'bucket margin (see notifications_shots_test _isoAgo), or '
          'allowlist the file here with proof its dates render '
          'absolute:\n${violations.join('\n')}',
    );
  });
}
