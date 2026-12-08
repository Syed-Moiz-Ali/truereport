import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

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

  test('no raw Color(0x...) in lib/src/ui or lib/src/features/overview', () {
    final files = <File>[
      ...dartFilesUnder('lib/src/ui'),
      ...dartFilesUnder('lib/src/features/overview'),
    ];
    expect(files, isNotEmpty);
    for (final file in files) {
      if (file.path.endsWith('ws_palette.dart')) continue;
      final text = file.readAsStringSync();
      expect(
        text.contains('Color(0x'),
        isFalse,
        reason: 'Raw hex colour found in ${file.path}',
      );
    }
  });

  test('no raw Text(\'...\') literals outside allowlist in W1 code', () {
    const allowlist = <String>{"'TR'", "'TrueReport'", "'404'"};
    final files = <File>[
      ...dartFilesUnder('lib/src/ui'),
      ...dartFilesUnder('lib/src/features/overview'),
    ];
    final pattern = RegExp(r"Text\(\s*'[^']*'");
    for (final file in files) {
      final text = file.readAsStringSync();
      for (final match in pattern.allMatches(text)) {
        final snippet = match.group(0) ?? '';
        final literal = snippet.substring(snippet.indexOf("'"));
        expect(
          allowlist.contains(literal),
          isTrue,
          reason: 'Raw Text literal $literal in ${file.path}',
        );
      }
    }
  });

  test('no fontSize: in W1 feature code outside lib/src/ui', () {
    final files = <File>[
      ...dartFilesUnder('lib/src/features/overview'),
      ...dartFilesUnder('lib/src/features/home'),
    ];
    expect(files, isNotEmpty);
    for (final file in files) {
      final text = file.readAsStringSync();
      expect(
        text.contains('fontSize:'),
        isFalse,
        reason: 'Raw fontSize: found in ${file.path}',
      );
    }
  });
}
