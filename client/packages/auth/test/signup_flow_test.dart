import 'dart:convert';
import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// M7-03: the signup round-trips the wizard drives, pinned at the repository
/// boundary with a recording HTTP adapter (no server needed).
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

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this.handler);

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

ResponseBody _json(int status, Object body) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: <String, List<String>>{
    Headers.contentTypeHeader: <String>[Headers.jsonContentType],
  },
);

Map<String, Object?> _problem(String code, int status) => <String, Object?>{
  'code': code,
  'messageKey': 'error.signup',
  'status': status,
};

Map<String, Object?> _sessionJson() => <String, Object?>{
  'accessToken': 'access-signup',
  'refreshToken': 'refresh-signup',
  'user': <String, Object?>{
    'id': 'owner-1',
    'email': 'owner@workshop.test',
    'displayName': 'Owner',
    'platformAdmin': false,
    'totpEnabled': false,
  },
  'memberships': <Object?>[],
  'organisations': <Object?>[
    <String, Object?>{
      'id': 'org-1',
      'name': 'Workshop Group',
      'role': 'ORG_OWNER',
    },
  ],
};

void main() {
  const baseUrl = 'http://test.local';
  const requestPath = '/api/v1/public/signup/request-verification';
  const verifyPath = '/api/v1/public/signup/verify';
  const completePath = '/api/v1/public/signup/complete';

  late _RecordingAdapter adapter;
  late _FakeStore store;
  late AuthRepository repository;

  void build(
    Future<ResponseBody> Function(RequestOptions options) handler, {
    String? accessToken,
  }) {
    adapter = _RecordingAdapter(handler);
    store = _FakeStore();
    final dio = Dio(BaseOptions(baseUrl: baseUrl))..httpClientAdapter = adapter;
    final client = ApiClient(
      config: const ApiConfig(baseUrl: baseUrl, environment: 'dev'),
      dio: dio,
    );
    client.accessToken = accessToken;
    repository = AuthRepository(
      client,
      store,
      const ApiEndpoints(baseUrl: baseUrl),
    );
  }

  Map<String, dynamic> bodyOf(RequestOptions request) =>
      request.data as Map<String, dynamic>;

  test('request-verification posts the email and no captcha token', () async {
    build((_) async => _json(202, <String, Object?>{}));

    await repository.requestSignupVerification(' owner@workshop.test ');

    expect(adapter.requests.single.path, requestPath);
    expect(bodyOf(adapter.requests.single), <String, dynamic>{
      'email': 'owner@workshop.test',
    });
  });

  test(
    'request-verification sends the captcha token when one exists',
    () async {
      build((_) async => _json(202, <String, Object?>{}));

      await repository.requestSignupVerification(
        'owner@workshop.test',
        captchaToken: 'captcha-token',
      );

      expect(bodyOf(adapter.requests.single)['captchaToken'], 'captcha-token');
    },
  );

  test('signup paths never carry a bearer token', () async {
    build(
      (_) async => _json(202, <String, Object?>{}),
      accessToken: 'stale-token',
    );

    await repository.requestSignupVerification('owner@workshop.test');

    expect(
      adapter.requests.single.headers.containsKey('Authorization'),
      isFalse,
    );
  });

  test('verify posts the emailed token and parses the credential', () async {
    build(
      (_) async => _json(200, <String, Object?>{
        'completionToken': 'completion-1',
        'expiresInSeconds': 900,
      }),
    );

    final result = await repository.verifySignup(' emailed-token ');

    expect(adapter.requests.single.path, verifyPath);
    expect(bodyOf(adapter.requests.single), <String, dynamic>{
      'token': 'emailed-token',
    });
    expect(result.completionToken, 'completion-1');
    expect(result.expiresInSeconds, 900);
  });

  test('verify surfaces an expired/unknown token', () async {
    build((_) async => _json(400, _problem('SIGNUP_TOKEN_INVALID', 400)));

    await expectLater(
      repository.verifySignup('gone'),
      throwsA(
        isA<AppFailure>().having(
          (failure) => failure.code,
          'code',
          'SIGNUP_TOKEN_INVALID',
        ),
      ),
    );
  });

  test('verify surfaces an already-used token', () async {
    build((_) async => _json(400, _problem('SIGNUP_TOKEN_USED', 400)));

    await expectLater(
      repository.verifySignup('used'),
      throwsA(
        isA<AppFailure>().having(
          (failure) => failure.code,
          'code',
          'SIGNUP_TOKEN_USED',
        ),
      ),
    );
  });

  test(
    'complete posts every field and persists the auto-login session',
    () async {
      build((_) async => _json(201, _sessionJson()));

      final result = await repository.completeSignup(
        completionToken: 'completion-1',
        orgName: ' Workshop Group ',
        branchName: ' Dubai ',
        ownerName: ' Owner ',
        password: 'Str0ngPassword!',
      );

      expect(adapter.requests.single.path, completePath);
      expect(bodyOf(adapter.requests.single), <String, dynamic>{
        'completionToken': 'completion-1',
        'orgName': 'Workshop Group',
        'branchName': 'Dubai',
        'ownerName': 'Owner',
        'password': 'Str0ngPassword!',
      });
      expect(result, isA<AuthSuccess>());
      expect(store.value?['accessToken'], 'access-signup');
    },
  );

  test('complete surfaces an already-registered mailbox (409)', () async {
    build((_) async => _json(409, _problem('USER_EMAIL_EXISTS', 409)));

    await expectLater(
      repository.completeSignup(
        completionToken: 'completion-1',
        orgName: 'Workshop Group',
        branchName: 'Dubai',
        ownerName: 'Owner',
        password: 'Str0ngPassword!',
      ),
      throwsA(
        isA<AppFailure>()
            .having((failure) => failure.code, 'code', 'USER_EMAIL_EXISTS')
            .having((failure) => failure.statusCode, 'status', 409),
      ),
    );
    expect(store.value, isNull);
  });

  test('complete surfaces a password policy rejection (422)', () async {
    build((_) async => _json(422, _problem('PASSWORD_POLICY_VIOLATION', 422)));

    await expectLater(
      repository.completeSignup(
        completionToken: 'completion-1',
        orgName: 'Workshop Group',
        branchName: 'Dubai',
        ownerName: 'Owner',
        password: 'weak',
      ),
      throwsA(
        isA<AppFailure>().having(
          (failure) => failure.code,
          'code',
          'PASSWORD_POLICY_VIOLATION',
        ),
      ),
    );
  });
}
