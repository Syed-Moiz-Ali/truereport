/// M5-07/REC-07: the push registration seam and its sign-in/sign-out wiring.
///
/// Credential-independent part only: no push SDK exists, so these tests pin
/// the lifecycle contract with fakes - a provider that yields a token is
/// registered on sign-in and unregistered on sign-out, and a provider with no
/// token (the no-op default) never touches registration at all.
library;

import 'dart:convert';

import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeStore implements SessionStore {
  Map<String, dynamic>? value;

  @override
  Future<void> save(Map<String, dynamic> session) async {
    value = Map<String, dynamic>.from(session);
  }

  @override
  Future<Map<String, dynamic>?> read() async {
    final current = value;
    return current == null ? null : Map<String, dynamic>.from(current);
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

class _FakePushProvider implements PushRegistrationProvider {
  _FakePushProvider({this.token});

  String? token;
  bool throwOnRegister = false;
  bool throwOnUnregister = false;
  final List<String> registers = <String>[];
  final List<String> unregisters = <String>[];

  @override
  Future<String?> obtainToken() async => token;

  @override
  Future<void> register(String token, String platform) async {
    if (throwOnRegister) throw StateError('push boom');
    registers.add('$token:$platform');
  }

  @override
  Future<void> unregister(String token) async {
    if (throwOnUnregister) throw StateError('push boom');
    unregisters.add(token);
  }
}

ResponseBody _json(int status, Object body) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: <String, List<String>>{
    Headers.contentTypeHeader: <String>[Headers.jsonContentType],
  },
);

Map<String, Object?> _sessionJson() => <String, Object?>{
  'accessToken': 'access-1',
  'refreshToken': 'refresh-1',
  'user': <String, Object?>{
    'id': 'user-1',
    'email': 'tech@truereport.test',
    'displayName': 'Tech',
    'platformAdmin': false,
    'totpEnabled': false,
  },
  'memberships': <Object?>[],
};

ProviderContainer _container({
  required PushRegistrationProvider push,
  String? platform = 'ANDROID',
}) {
  final adapter = _StubAdapter((options) async {
    if (options.path == '/api/v1/auth/login') {
      return _json(200, _sessionJson());
    }
    return _json(200, const <String, Object?>{});
  });
  final dio = Dio(BaseOptions(baseUrl: 'http://test.local'))
    ..httpClientAdapter = adapter;
  final client = ApiClient(
    config: const ApiConfig(baseUrl: 'http://test.local', environment: 'test'),
    dio: dio,
  );
  return ProviderContainer(
    overrides: [
      sessionStoreProvider.overrideWithValue(_FakeStore()),
      apiClientProvider.overrideWithValue(client),
      pushRegistrationProvider.overrideWithValue(push),
      pushPlatformProvider.overrideWithValue(platform),
    ],
  );
}

void main() {
  group('pushPlatformFor', () {
    test('maps web first, then the mobile targets, and nothing else', () {
      expect(
        pushPlatformFor(isWeb: true, platform: TargetPlatform.android),
        'WEB',
      );
      expect(
        pushPlatformFor(isWeb: false, platform: TargetPlatform.android),
        'ANDROID',
      );
      expect(
        pushPlatformFor(isWeb: false, platform: TargetPlatform.iOS),
        'IOS',
      );
      expect(
        pushPlatformFor(isWeb: false, platform: TargetPlatform.windows),
        isNull,
      );
      expect(
        pushPlatformFor(isWeb: false, platform: TargetPlatform.macOS),
        isNull,
      );
    });
  });

  group('NoopPushRegistrationProvider', () {
    test('yields no token, logs once and registers nothing', () async {
      final logs = <String>[];
      final noop = NoopPushRegistrationProvider(log: logs.add);

      expect(await noop.obtainToken(), isNull);
      expect(await noop.obtainToken(), isNull);
      await noop.register('tok-123456', 'ANDROID');
      await noop.unregister('tok-123456');

      expect(logs, hasLength(1));
    });
  });

  group('AuthController push lifecycle', () {
    test('sign-in registers the token the provider yields', () async {
      final push = _FakePushProvider(token: 'tok-123456');
      final container = _container(push: push);
      addTearDown(container.dispose);
      await container.read(authControllerProvider.future);

      await container
          .read(authControllerProvider.notifier)
          .signIn('tech@truereport.test', 'secret');
      await pumpEventQueue();

      expect(push.registers, <String>['tok-123456:ANDROID']);
      expect(push.unregisters, isEmpty);
    });

    test('sign-out unregisters the token registered at sign-in', () async {
      final push = _FakePushProvider(token: 'tok-123456');
      final container = _container(push: push);
      addTearDown(container.dispose);
      await container.read(authControllerProvider.future);
      final controller = container.read(authControllerProvider.notifier);

      await controller.signIn('tech@truereport.test', 'secret');
      await pumpEventQueue();
      await controller.signOut();

      expect(push.registers, <String>['tok-123456:ANDROID']);
      expect(push.unregisters, <String>['tok-123456']);
    });

    test('no token: nothing is registered or unregistered', () async {
      final push = _FakePushProvider();
      final container = _container(push: push);
      addTearDown(container.dispose);
      await container.read(authControllerProvider.future);
      final controller = container.read(authControllerProvider.notifier);

      await controller.signIn('tech@truereport.test', 'secret');
      await pumpEventQueue();
      await controller.signOut();

      expect(push.registers, isEmpty);
      expect(push.unregisters, isEmpty);
    });

    test('unsupported platform: a token is not registered', () async {
      final push = _FakePushProvider(token: 'tok-123456');
      final container = _container(push: push, platform: null);
      addTearDown(container.dispose);
      await container.read(authControllerProvider.future);

      await container
          .read(authControllerProvider.notifier)
          .signIn('tech@truereport.test', 'secret');
      await pumpEventQueue();

      expect(push.registers, isEmpty);
    });

    test('a failing push provider never blocks sign-in or sign-out', () async {
      final push = _FakePushProvider(token: 'tok-123456')
        ..throwOnRegister = true
        ..throwOnUnregister = true;
      final container = _container(push: push);
      addTearDown(container.dispose);
      await container.read(authControllerProvider.future);
      final controller = container.read(authControllerProvider.notifier);

      await controller.signIn('tech@truereport.test', 'secret');
      await pumpEventQueue();
      expect(container.read(authControllerProvider).value, isNotNull);

      await expectLater(controller.signOut(), completes);
      expect(container.read(authControllerProvider).value, isNull);
    });
  });
}
