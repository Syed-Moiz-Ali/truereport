import 'package:api_client/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/push/device_token_api.dart';

/// M5-07 client half: the device-token endpoints over a recording fake
/// ApiClient - paths, bodies and the never-fake-success parsing.
class _Call {
  _Call(this.method, this.path, {this.body});

  final String method;
  final String path;
  final Object? body;
}

class _FakeApiClient extends ApiClient {
  _FakeApiClient()
    : super(
        config: const ApiConfig(baseUrl: 'http://test', environment: 'test'),
      );

  final List<_Call> calls = <_Call>[];
  Object? response = <String, dynamic>{};

  _Call get last => calls.last;

  @override
  Future<dynamic> postDynamic(
    String path, {
    Object? body,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
  }) async {
    calls.add(_Call('POST', path, body: body));
    return response;
  }

  @override
  Future<dynamic> deleteDynamic(
    String path, {
    Map<String, String>? headers,
  }) async {
    calls.add(_Call('DELETE', path));
    return response;
  }
}

void main() {
  late _FakeApiClient fake;
  late DeviceTokenApi api;

  setUp(() {
    fake = _FakeApiClient();
    api = DeviceTokenApi(fake, const ApiEndpoints(baseUrl: 'http://test'));
  });

  test('register posts the token and platform and parses the row id', () async {
    fake.response = <String, dynamic>{
      'id': 'row-1',
      'platform': 'ANDROID',
      'appClient': 'TECHNICIAN',
      'active': true,
    };

    final row = await api.register(token: 'tok-123456', platform: 'ANDROID');

    expect(row.id, 'row-1');
    expect(row.platform, 'ANDROID');
    expect(fake.last.method, 'POST');
    expect(fake.last.path, '/api/v1/technician/devices');
    expect(fake.last.body, <String, dynamic>{
      'token': 'tok-123456',
      'platform': 'ANDROID',
    });
  });

  test('unregister deletes the registration by row id', () async {
    await api.unregister('row-1');

    expect(fake.last.method, 'DELETE');
    expect(fake.last.path, '/api/v1/technician/devices/row-1');
  });

  test(
    'a malformed register response is a FormatException, not a success',
    () async {
      fake.response = 'not-a-map';

      await expectLater(
        api.register(token: 'tok-123456', platform: 'ANDROID'),
        throwsFormatException,
      );
    },
  );
}
