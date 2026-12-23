import 'package:api_client/api_client.dart';

/// Metadata for one registered device token (M5-07 DTO).
///
/// The server never returns the token or its hash; the client only needs the
/// row id to deactivate the registration on sign-out.
class DeviceTokenRow {
  const DeviceTokenRow({required this.id, required this.platform});

  factory DeviceTokenRow.fromJson(Map<String, dynamic> json) {
    return DeviceTokenRow(
      id: json['id']?.toString() ?? '',
      platform: json['platform']?.toString() ?? '',
    );
  }

  final String id;
  final String platform;
}

/// M5-07 client half: `POST/DELETE /api/v1/technician/devices`.
///
/// Registration is an idempotent server upsert on (user, platform, token);
/// unregistration is a soft deactivation by row id.
class DeviceTokenApi {
  DeviceTokenApi(this._api, this._endpoints);

  final ApiClient _api;
  final ApiEndpoints _endpoints;

  Future<DeviceTokenRow> register({
    required String token,
    required String platform,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.technicianDevices,
      body: <String, dynamic>{'token': token, 'platform': platform},
    );
    if (data is! Map) {
      throw const FormatException('Expected device token metadata');
    }
    return DeviceTokenRow.fromJson(Map<String, dynamic>.from(data));
  }

  Future<void> unregister(String id) async {
    await _api.deleteDynamic(_endpoints.technicianDevice(id));
  }
}
