/// Seeds the FT- edge fixtures through the public API from inside the app
/// process (the integration suite runs in the browser, so `package:http`
/// works on web and the dev server already allows `http://localhost:*`).
///
/// What is created:
/// - an FT- workshop with its own workshop admin and technician (platform
///   edges: tenant list, second admin, audit);
/// - an FT- job in the demo workshop built from its published 30-point
///   template and assigned to `tech.a` (technician / workshop edges). A brand
///   new workshop has no templates (probed 2026-12-15), so the job cannot be
///   created inside the FT- workshop itself.
///
/// Teardown is best effort: the FT- prefix makes leftovers identifiable.
library;

import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://127.0.0.1:8080',
);

/// Dev seed password, passed by tools/e2e/run_integration.ps1 from the
/// gitignored server/.env.local (never committed, never printed).
const String e2ePassword = String.fromEnvironment('E2E_PASSWORD');

const String platformEmail = 'platform@truereport.test';
const String platformSecondEmail = 'platform.b@truereport.test';
const String workshopEmail = 'admin.a@truereport.test';
const String workshopSecondEmail = 'admin.b@truereport.test';
const String technicianEmail = 'tech.a@truereport.test';

class SeededEdges {
  const SeededEdges({
    required this.run,
    required this.workshopId,
    required this.adminEmail,
    required this.technicianEmail,
    required this.jobId,
    required this.jobReference,
    required this.vehiclePlate,
    required this.itemCodes,
    required this.tenantNote,
  });

  final String run;
  final String workshopId;
  final String adminEmail;
  final String technicianEmail;
  final String jobId;
  final String jobReference;
  final String vehiclePlate;
  final List<String> itemCodes;

  /// Why the FT- tenant users could not be created, when that call is
  /// refused by the running deployment (empty when it worked).
  final String tenantNote;
}

class _Api {
  _Api(this._client);

  final http.Client _client;

  Future<Map<String, String>> _headers(String? token) async => <String, String>{
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    if (token != null) 'Authorization': 'Bearer $token',
  };

  Future<http.Response> send(
    String method,
    String path, {
    Object? body,
    String? token,
    String? idempotencyKey,
  }) async {
    final request = http.Request(method, Uri.parse('$apiBaseUrl/api/v1$path'));
    request.headers.addAll(await _headers(token));
    if (idempotencyKey != null) {
      request.headers['Idempotency-Key'] = idempotencyKey;
    }
    if (body != null) request.body = jsonEncode(body);
    final streamed = await _client.send(request);
    return http.Response.fromStream(streamed);
  }

  Future<dynamic> json(
    String method,
    String path, {
    Object? body,
    String? token,
    String? idempotencyKey,
  }) async {
    final response = await send(
      method,
      path,
      body: body,
      token: token,
      idempotencyKey: idempotencyKey,
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        '$method $path -> ${response.statusCode}: '
        '${response.body.length > 300 ? response.body.substring(0, 300) : response.body}',
      );
    }
    if (response.body.trim().isEmpty) return null;
    return jsonDecode(response.body);
  }

  Future<String> login(String email, String password) async {
    final response = await send(
      'POST',
      '/auth/login',
      body: {'email': email, 'password': password},
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'login $email -> ${response.statusCode}: '
        '${response.body.length > 200 ? response.body.substring(0, 200) : response.body}',
      );
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final token = data['accessToken'];
    if (token is! String || token.isEmpty) {
      throw StateError('login for $email returned no accessToken');
    }
    return token;
  }
}

String _key(String label) =>
    '$label-${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 30)}';

/// Creates the FT- fixtures and returns the ids the suites drive with.
Future<SeededEdges> seedEdges() async {
  if (e2ePassword.isEmpty) {
    throw StateError('E2E_PASSWORD is empty (pass --dart-define=E2E_PASSWORD)');
  }
  final client = http.Client();
  final api = _Api(client);
  final run =
      'FT-${DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase()}';
  final lower = run.toLowerCase();
  final adminEmail = 'admin.$lower@truereport.test';
  final ftTechnicianEmail = 'tech.$lower@truereport.test';

  final platformToken = await api.login(platformEmail, e2ePassword);
  final workshop = await api.json(
    'POST',
    '/platform/workshops',
    token: platformToken,
    body: {'name': run, 'contactEmail': 'ops.$lower@truereport.test'},
  );
  final workshopId = (workshop as Map<String, dynamic>)['id'] as String;

  // The platform API deliberately creates Workshop Admins only; a
  // technician is created by their workshop admin (403 ROLE_NOT_PERMITTED
  // otherwise, verified 2026-12-15).
  await api.json(
    'POST',
    '/platform/users',
    token: platformToken,
    idempotencyKey: _key('user'),
    body: {
      'email': adminEmail,
      'displayName': '$run Admin',
      'temporaryPassword': e2ePassword,
      'role': 'WORKSHOP_ADMIN',
      'workshopId': workshopId,
    },
  );
  final ftAdminToken = await api.login(adminEmail, e2ePassword);
  await api.json(
    'POST',
    '/workshop/technicians',
    token: ftAdminToken,
    idempotencyKey: _key('tech'),
    body: {
      'email': ftTechnicianEmail,
      'displayName': '$run Tech',
      'initialPassword': e2ePassword,
    },
  );
  const tenantNote = '';

  // The FT- job lives in the demo workshop: a new workshop has no template.
  final workshopToken = await api.login(workshopEmail, e2ePassword);
  final templates = await api.json(
    'GET',
    '/workshop/templates',
    token: workshopToken,
  ) as List<dynamic>;
  String? templateVersionId;
  for (final template in templates) {
    final id = (template as Map<String, dynamic>)['id'] as String;
    var detail = await api.json(
      'GET',
      '/workshop/templates/$id',
      token: workshopToken,
    ) as Map<String, dynamic>;
    var versions = (detail['versions'] as List<dynamic>? ?? const []);
    if (versions.isEmpty) continue;
    var version = versions.first as Map<String, dynamic>;
    if ((version['itemCount'] as num? ?? 0) < 3) continue;
    if (version['status'] != 'PUBLISHED') {
      // A job can only be built from a published template version.
      await api.json(
        'POST',
        '/workshop/templates/$id/publish',
        token: workshopToken,
      );
      detail = await api.json(
        'GET',
        '/workshop/templates/$id',
        token: workshopToken,
      ) as Map<String, dynamic>;
      versions = (detail['versions'] as List<dynamic>? ?? const []);
      if (versions.isEmpty) continue;
      version = versions.first as Map<String, dynamic>;
    }
    templateVersionId = version['id'] as String;
    break;
  }
  if (templateVersionId == null) {
    throw StateError('no workshop template with items to build the FT- job');
  }

  // Book after the technician's latest job so repeated runs never collide
  // on the scheduler (a conflict is a 409 on assign).
  final technicianToken = await api.login(technicianEmail, e2ePassword);
  final me = await api.json(
    'GET',
    '/auth/me',
    token: technicianToken,
  ) as Map<String, dynamic>;
  final technicianId = ((me['user'] as Map<String, dynamic>)['id']) as String;
  final booked = await api.json(
    'GET',
    '/technician/jobs?page=0&size=100',
    token: technicianToken,
  ) as Map<String, dynamic>;
  var slot = DateTime.now().toUtc().add(const Duration(minutes: 30));
  for (final item in (booked['items'] as List<dynamic>? ?? const [])) {
    final at = DateTime.tryParse(
      ((item as Map<String, dynamic>)['scheduledAt'] as String?) ?? '',
    );
    if (at != null && at.isAfter(slot)) {
      slot = at.add(const Duration(minutes: 61));
    }
  }

  final plate = 'FT-${DateTime.now().millisecondsSinceEpoch % 100000}';
  final job = await api.json(
    'POST',
    '/workshop/jobs',
    token: workshopToken,
    idempotencyKey: _key('job'),
    body: {
      'templateVersionId': templateVersionId,
      'customerName': '$run Owner',
      'customerPhone': '+971500000000',
      'vehicleVin': '9BWZZZ377VT123456',
      'vehicleMake': 'Toyota',
      'vehicleModel': 'Yaris',
      'vehicleYear': 2022,
      'vehiclePlate': plate,
      'odometerValue': 10,
      'odometerUnit': 'KM',
      'transmission': 'AUTOMATIC',
      'fuelType': 'PETROL',
      'preferredLanguage': 'en',
      // Today, so the job lands in the bay's default Today bucket.
      'scheduledAt': slot.toIso8601String(),
      'durationMinutes': 60,
    },
  );
  final jobMap = job as Map<String, dynamic>;
  final jobId = jobMap['id'] as String;
  final jobReference = (jobMap['reference'] as String?) ?? jobId;

  await api.json(
    'POST',
    '/workshop/jobs/$jobId/assign',
    token: workshopToken,
    body: {
      'technicianId': technicianId,
      'reason': 'FULLTEST integration seed',
      'version': jobMap['version'],
    },
  );

  final checklist = await api.json(
    'GET',
    '/technician/jobs/$jobId/checklist',
    token: technicianToken,
  ) as Map<String, dynamic>;
  final items = (checklist['items'] as List<dynamic>? ?? const []);
  final itemCodes = <String>[
    for (final item in items.take(3))
      (item as Map<String, dynamic>)['itemCode'] as String,
  ];

  return SeededEdges(
    run: run,
    workshopId: workshopId,
    adminEmail: adminEmail,
    technicianEmail: ftTechnicianEmail,
    jobId: jobId,
    jobReference: jobReference,
    vehiclePlate: plate,
    itemCodes: itemCodes,
    tenantNote: tenantNote,
  );
}

/// Best-effort teardown: deactivates the FT- workshop. The FT- job in the
/// demo workshop is left for the workshop suite to publish, and the FT-
/// prefix makes it identifiable afterwards.
Future<void> cleanupEdges(SeededEdges edges) async {
  final client = http.Client();
  try {
    final api = _Api(client);
    final platformToken = await api.login(platformEmail, e2ePassword);
    await api.json(
      'POST',
      '/platform/workshops/${edges.workshopId}/deactivate',
      token: platformToken,
      body: {'reason': 'FULLTEST integration cleanup'},
    );
  } catch (_) {
    // Cleanup is best effort; the FT- prefix makes leftovers identifiable.
  } finally {
    client.close();
  }
}
