import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:l10n/ui_strings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// L2-01: single supported-locales constant + persisted bundled selection.
///
/// Indirect date-init assertion (documented): `initializeDateFormatting` is
/// called by platform `main()` for every code in
/// [bundledSupportedLanguageCodes]; here the same loop must yield working
/// `DateFormat` for exactly en/ar/es/fr (no `de`, per Q110).
ProviderContainer _container({
  List<String>? syncCalls,
  bool syncThrows = false,
}) {
  return ProviderContainer(
    overrides: [
      bundledLanguageSyncProvider.overrideWithValue((String code) async {
        syncCalls?.add(code);
        if (syncThrows) throw StateError('sync boom');
      }),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('constant is exactly en/ar/es/fr and codes match locales', () {
    expect(bundledSupportedLanguageCodes, <String>['en', 'ar', 'es', 'fr']);
    expect(
      bundledSupportedLocales.map((locale) => locale.languageCode).toList(),
      bundledSupportedLanguageCodes,
    );
    expect(bundledSupportedLanguageCodes, isNot(contains('de')));
    expect(bundledLocaleForCode('de'), const Locale('en'));
    expect(bundledLocaleForCode('ar-EG'), const Locale('ar'));
    expect(bundledIsRtlCode('ar'), isTrue);
    expect(bundledIsRtlCode('en'), isFalse);
    expect(
      bundledLanguages.map((language) => language.code).toList(),
      bundledSupportedLanguageCodes,
    );
    expect(
      bundledLanguages.singleWhere((language) => language.code == 'ar').isRtl,
      isTrue,
    );
  });

  test('date formatting initializes for exactly the constant codes', () async {
    for (final code in bundledSupportedLanguageCodes) {
      await initializeDateFormatting(code);
      expect(DateFormat.yMd(code).format(DateTime(2026, 12, 16)), isNotEmpty);
    }
  });

  test(
    'restore defaults to en, then honors new persisted preference',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final container = _container();
      addTearDown(container.dispose);
      final controller = container.read(
        bundledLocaleProvider(UiMessageClients.platformAdmin).notifier,
      );
      await controller.restore();
      expect(
        container.read(bundledLocaleProvider(UiMessageClients.platformAdmin)),
        'en',
      );

      await controller.setLanguage('es');
      expect(
        container.read(bundledLocaleProvider(UiMessageClients.platformAdmin)),
        'es',
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('bundled_ui_language_platform_admin'), 'es');
    },
  );

  test('restore migrates the legacy remote selected-language key', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'ui_messages_platform_admin_selected_language': 'ar',
    });
    final container = _container();
    addTearDown(container.dispose);
    final controller = container.read(
      bundledLocaleProvider(UiMessageClients.platformAdmin).notifier,
    );
    await controller.restore();
    expect(
      container.read(bundledLocaleProvider(UiMessageClients.platformAdmin)),
      'ar',
    );
  });

  test(
    'setLanguage syncs best-effort; sync failure never blocks the switch',
    () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final calls = <String>[];
      final container = _container(syncCalls: calls, syncThrows: true);
      addTearDown(container.dispose);
      final controller = container.read(
        bundledLocaleProvider(UiMessageClients.platformAdmin).notifier,
      );
      await controller.setLanguage('fr');
      expect(calls, <String>['fr']);
      expect(
        container.read(bundledLocaleProvider(UiMessageClients.platformAdmin)),
        'fr',
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('bundled_ui_language_platform_admin'), 'fr');
    },
  );

  test('unsupported code falls back to en instead of selecting it', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final container = _container();
    addTearDown(container.dispose);
    final controller = container.read(
      bundledLocaleProvider(UiMessageClients.platformAdmin).notifier,
    );
    await controller.setLanguage('de');
    expect(
      container.read(bundledLocaleProvider(UiMessageClients.platformAdmin)),
      'en',
    );
  });
}
