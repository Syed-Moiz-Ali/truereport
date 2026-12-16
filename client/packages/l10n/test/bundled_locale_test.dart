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

  test('number + currency formatting is locale-aware for the same codes', () {
    // L6-01 matrix row "date/number/currency formatting": dates are pinned
    // above; this is the number/currency half. Currency is the AED billing
    // default (M3) formatted per locale.
    for (final code in bundledSupportedLanguageCodes) {
      final number = NumberFormat.decimalPattern(code);
      final formatted = number.format(1234567);
      expect(formatted, isNotEmpty, reason: code);
      expect(number.parse(formatted), 1234567, reason: code);
      final currency = NumberFormat.currency(
        locale: code,
        name: 'AED',
        symbol: 'AED',
        decimalDigits: 2,
      );
      expect(currency.format(1234.5), contains('AED'), reason: code);
    }
    // The en grouping is stable and drives the default UI locale.
    expect(NumberFormat.decimalPattern('en').format(1234567), '1,234,567');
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

  // ------------------------------------------------- L4-01 org language subset

  test('org subset filters in bundled order and never leaks unknown codes', () {
    List<String> codes(Iterable<String>? allowed) =>
        bundledLanguagesFor(allowed).map((language) => language.code).toList();

    expect(codes(null), <String>['en', 'ar', 'es', 'fr']);
    expect(codes(<String>['en', 'ar']), <String>['en', 'ar']);
    // Server order is irrelevant: the bundled constant order wins.
    expect(codes(<String>['ar']), <String>['ar']);
    expect(codes(<String>['fr', 'ar']), <String>['ar', 'fr']);
    // Empty or fully unknown lists mean "all" (never lock users out).
    expect(codes(<String>[]), <String>['en', 'ar', 'es', 'fr']);
    expect(codes(<String>['de', 'qq']), <String>['en', 'ar', 'es', 'fr']);
    // Regional forms map to their base code, unknown ones do not become en.
    expect(codes(<String>['ar-EG', 'de']), <String>['ar']);
  });

  test('effective code: stored pref, then default, then en, never blank', () {
    expect(bundledEffectiveCode('es'), 'es');
    expect(
      bundledEffectiveCode('es', allowedCodes: <String>['en', 'ar']),
      'en',
    );
    expect(
      bundledEffectiveCode(
        'fr',
        allowedCodes: <String>['en', 'ar'],
        defaultCode: 'ar',
      ),
      'ar',
    );
    expect(
      bundledEffectiveCode(
        'de',
        allowedCodes: <String>['ar'],
        defaultCode: 'qq',
      ),
      'ar',
    );
    // No pref, no default: first allowed in bundled order (en/ar/es/fr).
    expect(bundledEffectiveCode('', allowedCodes: <String>['es', 'ar']), 'ar');
    expect(bundledEffectiveCode('', allowedCodes: const <String>[]), 'en');
  });

  test('scope controller applies, intersects and resets the server list', () {
    final container = _container();
    addTearDown(container.dispose);
    final notifier = container.read(bundledLanguageScopeProvider.notifier);

    expect(container.read(bundledLanguageScopeProvider).allowedCodes, isNull);

    notifier.apply(
      allowedLanguages: <String>['en', 'ar'],
      defaultLanguage: 'ar',
    );
    var scope = container.read(bundledLanguageScopeProvider);
    expect(scope.allowedCodes, <String>['en', 'ar']);
    expect(scope.defaultCode, 'ar');

    // Unknown default falls back to en; unknown codes are ignored.
    notifier.apply(allowedLanguages: <String>['de'], defaultLanguage: 'de');
    scope = container.read(bundledLanguageScopeProvider);
    expect(scope.allowedCodes, isNull);
    expect(scope.defaultCode, 'en');

    notifier.applyFromMeJson(<String, dynamic>{
      'language': 'es',
      'direction': 'ltr',
      'fallback': 'en',
      'allowedLanguages': <String>['es', 'fr'],
      'defaultLanguage': 'fr',
    });
    scope = container.read(bundledLanguageScopeProvider);
    expect(scope.allowedCodes, <String>['es', 'fr']);
    expect(scope.defaultCode, 'fr');

    notifier.reset();
    expect(
      container.read(bundledLanguageScopeProvider),
      BundledLanguageScope.unrestricted,
    );
  });
}
