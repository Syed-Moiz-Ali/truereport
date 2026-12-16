import 'dart:convert';
import 'dart:typed_data';

import 'package:api_client/api_client.dart';
import 'package:auth/auth.dart';
import 'package:dio/dio.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

/// M1-06 switch protocol at the repository layer: the select endpoints
/// re-bind the session scope on the SAME refresh family, so the response
/// carries `refreshToken: null` and the stored token must survive the swap.

class _FakeStore implements SessionStore {
  _FakeStore([this.value]);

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

ResponseBody _json(int status, Object body) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: <String, List<String>>{
    Headers.contentTypeHeader: <String>[Headers.jsonContentType],
  },
);

const _orgId = '11111111-1111-1111-1111-111111111111';
const _branchId = '22222222-2222-2222-2222-222222222222';

Map<String, Object?> _storedSession() => <String, Object?>{
  'accessToken': 'access-old',
  'refreshToken': 'refresh-keep',
  'user': <String, Object?>{
    'id': 'user-1',
    'email': 'owner@truereport.test',
    'displayName': 'Owner',
    'platformAdmin': false,
    'totpEnabled': false,
  },
  'memberships': <Object?>[],
  'organisations': <Object?>[],
};

Map<String, Object?> _selectResponse({
  required String access,
  required String? oid,
  required String? wid,
  required String scope,
}) => <String, Object?>{
  'accessToken': access,
  'refreshToken': null,
  'tokenType': 'Bearer',
  'expiresInSeconds': 900,
  'user': _storedSession()['user'],
  'memberships': <Object?>[
    <String, Object?>{
      'workshopId': _branchId,
      'workshopName': 'Al Quoz',
      'role': 'ORG_OWNER',
      'organisationId': _orgId,
      'organisationName': 'TrueReport Group',
      'orgRole': 'ORG_OWNER',
    },
  ],
  'organisations': <Object?>[
    <String, Object?>{
      'id': _orgId,
      'name': 'TrueReport Group',
      'slug': 'truereport-group',
      'role': 'ORG_OWNER',
    },
  ],
  'requiresTwoFactor': false,
  'activeOrganisationId': oid,
  'activeWorkshopId': wid,
  'scope': scope,
};

void main() {
  const baseUrl = 'http://test.local';
  late _StubAdapter adapter;
  late _FakeStore store;
  late ApiClient client;
  late AuthRepository repository;

  void build(Future<ResponseBody> Function(RequestOptions) handler) {
    adapter = _StubAdapter(handler);
    store = _FakeStore(_storedSession());
    final dio = Dio(BaseOptions(baseUrl: baseUrl))..httpClientAdapter = adapter;
    client = ApiClient(
      config: const ApiConfig(baseUrl: baseUrl, environment: 'dev'),
      dio: dio,
    );
    repository = AuthRepository(
      client,
      store,
      const ApiEndpoints(baseUrl: baseUrl),
    );
  }

  test('selectOrganisation swaps the access token, keeps the refresh', () async {
    build(
      (_) async => _json(
        200,
        _selectResponse(
          access: 'access-org',
          oid: _orgId,
          wid: null,
          scope: 'ORG',
        ),
      ),
    );

    final session = await repository.selectOrganisation(_orgId);

    expect(adapter.requests.single.path, '/api/v1/auth/select-organisation');
    expect(adapter.requests.single.data, <String, Object?>{
      'organisationId': _orgId,
    });
    // The token swap is real: memory, session and store all carry the new one.
    expect(client.accessToken, 'access-org');
    expect(session.accessToken, 'access-org');
    expect(session.refreshToken, 'refresh-keep');
    expect(session.activeOrganisationId, _orgId);
    expect(session.activeWorkshopId, isNull);
    expect(store.value?['accessToken'], 'access-org');
    expect(store.value?['refreshToken'], 'refresh-keep');
  });

  test(
    'selectWorkshop sends org guard and homes the session on the branch',
    () async {
      build(
        (_) async => _json(
          200,
          _selectResponse(
            access: 'access-branch',
            oid: _orgId,
            wid: _branchId,
            scope: 'WORKSHOP',
          ),
        ),
      );

      final session = await repository.selectWorkshop(
        _branchId,
        organisationId: _orgId,
      );

      expect(adapter.requests.single.path, '/api/v1/auth/select-workshop');
      expect(adapter.requests.single.data, <String, Object?>{
        'workshopId': _branchId,
        'organisationId': _orgId,
      });
      expect(session.activeWorkshopId, _branchId);
      expect(session.workshopId, _branchId);
      expect(session.role, Role.orgOwner);
    },
  );

  test('select without a stored session cannot re-bind', () async {
    build((_) async => _json(200, <String, Object?>{}));
    store.value = null;

    await expectLater(
      repository.selectOrganisation(_orgId),
      throwsA(isA<StateError>()),
    );
    expect(adapter.requests, isEmpty);
  });
}
