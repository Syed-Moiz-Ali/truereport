/// M1-11: the sign-out cleanup hook shared by every app.
library;

import 'package:auth/auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _EmptySessionStore implements SessionStore {
  @override
  Future<void> save(Map<String, dynamic> session) async {}

  @override
  Future<Map<String, dynamic>?> read() async => null;

  @override
  Future<void> clear() async {}
}

ProviderContainer _container(Future<void> Function() cleanup) {
  return ProviderContainer(
    overrides: [
      sessionStoreProvider.overrideWithValue(_EmptySessionStore()),
      signOutCleanupProvider.overrideWith((ref) => cleanup),
    ],
  );
}

void main() {
  test('sign-out runs the app cleanup hook exactly once', () async {
    var calls = 0;
    final container = _container(() async => calls++);
    addTearDown(container.dispose);
    await container.read(authControllerProvider.future);

    await container.read(authControllerProvider.notifier).signOut();

    expect(calls, 1);
    expect(container.read(authControllerProvider).value, isNull);
  });

  test('a failing cleanup never blocks the sign-out', () async {
    final container = _container(() async => throw StateError('wipe boom'));
    addTearDown(container.dispose);
    await container.read(authControllerProvider.future);

    await expectLater(
      container.read(authControllerProvider.notifier).signOut(),
      completes,
    );

    expect(container.read(authControllerProvider).value, isNull);
  });
}
