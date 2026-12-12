import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, dynamic> loadLocale(String code) {
    final file = File(
      '../../../server/src/main/resources/i18n/workshop_admin/$code.json',
    );
    expect(file.existsSync(), isTrue, reason: 'Missing ${file.path}');
    return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  }

  test('en, ar, es, fr workshop_admin i18n key sets are identical', () {
    final en = loadLocale('en').keys.toSet();
    final ar = loadLocale('ar').keys.toSet();
    final es = loadLocale('es').keys.toSet();
    final fr = loadLocale('fr').keys.toSet();

    expect(ar.difference(en), isEmpty, reason: 'Extra keys in ar.json');
    expect(en.difference(ar), isEmpty, reason: 'Missing keys in ar.json');
    expect(es.difference(en), isEmpty, reason: 'Extra keys in es.json');
    expect(en.difference(es), isEmpty, reason: 'Missing keys in es.json');
    expect(fr.difference(en), isEmpty, reason: 'Extra keys in fr.json');
    expect(en.difference(fr), isEmpty, reason: 'Missing keys in fr.json');
  });

  test('every WorkshopAdminKeys.* used in lib/ exists in all 4 locales', () {
    final keysFile = File(
      '../../packages/l10n/lib/src/ui_messages/keys/workshop_admin_keys.dart',
    );
    expect(keysFile.existsSync(), isTrue);
    final keysSource = keysFile.readAsStringSync();
    final defPattern = RegExp(
      r"static const (\w+) = UiMessageKey\.workshopAdmin\(\s*'([^']+)'",
    );
    final dartNameToWireKey = <String, String>{};
    for (final m in defPattern.allMatches(keysSource)) {
      dartNameToWireKey[m.group(1)!] = m.group(2)!;
    }

    final en = loadLocale('en').keys.toSet();
    final ar = loadLocale('ar').keys.toSet();
    final es = loadLocale('es').keys.toSet();
    final fr = loadLocale('fr').keys.toSet();

    final usedPattern = RegExp(r'WorkshopAdminKeys\.(\w+)');
    final libFiles = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));

    final missingInAny = <String>[];
    for (final file in libFiles) {
      final text = file.readAsStringSync();
      for (final m in usedPattern.allMatches(text)) {
        final dartName = m.group(1)!;
        final wireKey = dartNameToWireKey[dartName];
        if (wireKey == null) {
          missingInAny.add('$dartName (undefined in WorkshopAdminKeys)');
          continue;
        }
        if (!en.contains(wireKey) ||
            !ar.contains(wireKey) ||
            !es.contains(wireKey) ||
            !fr.contains(wireKey)) {
          missingInAny.add('$dartName -> $wireKey');
        }
      }
    }
    expect(
      missingInAny,
      isEmpty,
      reason: 'Keys used in lib/ missing from locale JSON: $missingInAny',
    );
  });
}
