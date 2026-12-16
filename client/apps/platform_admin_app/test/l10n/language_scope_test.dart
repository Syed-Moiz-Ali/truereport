import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:l10n/ui_strings.dart';

/// L4-01: the startup `/i18n/me` read seeds the shared selector scope and a
/// failure keeps every bundled language (the documented fallback).
ProviderContainer _container(Future<BundledLanguageScope?> Function() fetch) {
  final container = ProviderContainer(
    overrides: [bundledLanguageScopeFetcherProvider.overrideWithValue(fetch)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('startup seed applies the organisation subset from /i18n/me', () async {
    final container = _container(
      () async => const BundledLanguageScope(
        allowedCodes: <String>['en', 'ar'],
        defaultCode: 'ar',
      ),
    );

    await container.read(languageScopeSeedProvider.future);

    final scope = container.read(bundledLanguageScopeProvider);
    expect(scope.allowedCodes, <String>['en', 'ar']);
    expect(scope.defaultCode, 'ar');
  });

  test('startup seed failure keeps every bundled language', () async {
    final container = _container(() async => throw StateError('offline'));

    await container.read(languageScopeSeedProvider.future);

    expect(
      container.read(bundledLanguageScopeProvider),
      BundledLanguageScope.unrestricted,
    );
  });

  test(
    'no fetcher override (offline default) keeps every bundled language',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(languageScopeSeedProvider.future);

      expect(
        container.read(bundledLanguageScopeProvider),
        BundledLanguageScope.unrestricted,
      );
    },
  );
}
