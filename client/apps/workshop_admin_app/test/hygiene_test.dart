import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

bool hasRawHexColor(String source) => source.contains('Color(0x');

bool hasRawFontSize(String source) => source.contains('fontSize:');

List<String> findDisallowedTextLiterals(
  String source, {
  Set<String> allowlist = const <String>{
    "'TR'",
    "'TrueReport'",
    "'404'",
    "'EN'",
    "'AR'",
    "' · '",
    "'· \$roleLabel'",
    "'/ 100'",
    "'v\${job!.templateVersionNo}'",
    "'v\${template.versionNo}'",
    "'v\${report.version}'",
    "'v\$versionNo'",
    "'v\${item.versionNo}'",
  },
}) {
  final pattern = RegExp(r"Text\(\s*'[^']*'");
  final bad = <String>[];
  for (final match in pattern.allMatches(source)) {
    final snippet = match.group(0) ?? '';
    final literal = snippet.substring(snippet.indexOf("'"));
    if (literal.startsWith(r"'$")) continue;
    if (!allowlist.contains(literal)) {
      bad.add(literal);
    }
  }
  return bad;
}

void main() {
  List<File> dartFilesUnder(String relativeDir) {
    final dir = Directory(relativeDir);
    if (!dir.existsSync()) {
      return const <File>[];
    }
    return dir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList(growable: false);
  }

  bool isInUiTokens(File file) {
    final normalized = file.path.replaceAll('\\', '/');
    return normalized.startsWith('lib/src/ui/') ||
        normalized.contains('/lib/src/ui/');
  }

  test('hygiene detectors catch deliberate violations', () {
    expect(hasRawHexColor('color: Color(0xFF123456)'), isTrue);
    expect(hasRawFontSize('style: TextStyle(fontSize: 14)'), isTrue);
    expect(
      findDisallowedTextLiterals("child: Text('Hardcoded label')"),
      ["'Hardcoded label'"],
    );
  });

  test('no raw Color(0x...) outside ws_palette.dart across lib/', () {
    final files = dartFilesUnder('lib');
    expect(files, isNotEmpty);
    for (final file in files) {
      if (file.path.endsWith('ws_palette.dart')) continue;
      final text = file.readAsStringSync();
      expect(
        hasRawHexColor(text),
        isFalse,
        reason: 'Raw hex colour found in ${file.path}',
      );
    }
  });

  test('no raw Text(\'...\') literals outside brand/allowlist across lib/', () {
    final files = dartFilesUnder('lib');
    for (final file in files) {
      final text = file.readAsStringSync();
      final violations = findDisallowedTextLiterals(text);
      expect(
        violations,
        isEmpty,
        reason: 'Raw Text literals $violations in ${file.path}',
      );
    }
  });

  test('no raw fontSize: outside lib/src/ui across lib/', () {
    final files = dartFilesUnder('lib');
    expect(files, isNotEmpty);
    for (final file in files) {
      if (isInUiTokens(file)) continue;
      final text = file.readAsStringSync();
      expect(
        hasRawFontSize(text),
        isFalse,
        reason: 'Raw fontSize: found in ${file.path}',
      );
    }
  });

  test('toIso8601String only used in wire/API serialization', () {
    const allowedWireFiles = <String>{
      'job_setup_page.dart',
      'wizard_form_state.dart',
      'jobs_queue_actions.dart',
      'reschedule_sheet.dart',
      'admin_api.dart',
    };
    final files = dartFilesUnder('lib');
    for (final file in files) {
      final name = file.uri.pathSegments.last;
      if (allowedWireFiles.contains(name)) continue;
      final text = file.readAsStringSync();
      expect(
        text.contains('toIso8601String'),
        isFalse,
        reason: 'Non-wire toIso8601String found in ${file.path}',
      );
    }
  });
}
