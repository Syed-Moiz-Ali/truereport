import 'package:api_client/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_api.dart';

/// FULLTEST S4 (technician): HttpTechnicianApi over a recording fake
/// ApiClient — endpoint paths, query/body/header construction
/// (idempotency-key generation rules), vehicle-photo octet-stream
/// override and 404-to-null mapping, and notification page guards.
class _Call {
  _Call(
    this.method,
    this.path, {
    this.body,
    this.query,
    this.headers,
    this.contentType,
  });
  final String method;
  final String path;
  final Object? body;
  final Map<String, dynamic>? query;
  final Map<String, String>? headers;
  final String? contentType;
}

class _FakeApiClient extends ApiClient {
  _FakeApiClient()
    : super(
        config: const ApiConfig(baseUrl: 'http://test', environment: 'test'),
      );

  final List<_Call> calls = [];
  Object? response = <String, dynamic>{};
  Object? Function(_Call)? handler;
  List<int> bytesResponse = [1, 2, 3];

  Object? _respond(_Call call) {
    calls.add(call);
    final h = handler;
    if (h != null) return h(call);
    return response;
  }

  _Call get last => calls.last;

  @override
  Future<dynamic> getDynamic(
    String path, {
    Map<String, dynamic>? query,
  }) async => _respond(_Call('GET', path, query: query));

  @override
  Future<dynamic> postDynamic(
    String path, {
    Object? body,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
  }) async =>
      _respond(_Call('POST', path, body: body, query: query, headers: headers));

  @override
  Future<dynamic> putDynamic(
    String path, {
    Object? body,
    Map<String, String>? headers,
    Map<String, dynamic>? query,
  }) async =>
      _respond(_Call('PUT', path, body: body, query: query, headers: headers));

  @override
  Future<dynamic> deleteDynamic(
    String path, {
    Map<String, String>? headers,
  }) async => _respond(_Call('DELETE', path, headers: headers));

  @override
  Future<dynamic> putBytesWithHeaders(
    String path, {
    required List<int> bytes,
    required String contentType,
    Map<String, String>? headers,
    void Function(int sent, int total)? onSendProgress,
    RequestCancellation? cancellation,
  }) async => _respond(
    _Call('PUT', path, body: bytes, headers: headers, contentType: contentType),
  );

  @override
  Future<List<int>> getBytes(String path, {Map<String, dynamic>? query}) async {
    calls.add(_Call('GET', path, query: query));
    return bytesResponse;
  }
}

void main() {
  late _FakeApiClient fake;
  late HttpTechnicianApi api;

  setUp(() {
    fake = _FakeApiClient();
    api = HttpTechnicianApi(fake, const ApiEndpoints(baseUrl: 'http://test'));
  });

  test('jobs list builds page/size/status query', () async {
    fake.response = {
      'items': [
        {'id': 'j1', 'reference': 'R1'},
      ],
      'page': 0,
      'size': 20,
      'total': 1,
      'totalPages': 1,
    };
    final page = await api.technicianJobs(status: 'ASSIGNED');
    expect(page.items.single.id, 'j1');
    expect(fake.last.query, {'page': 0, 'size': 20, 'status': 'ASSIGNED'});

    await api.technicianJobs();
    expect(fake.last.query, {'page': 0, 'size': 20});

    fake.response = {'id': 'j1', 'reference': 'R1'};
    expect((await api.technicianJob('j1')).reference, 'R1');
  });

  test('available templates parse the self-service list', () async {
    fake.response = [
      {
        'versionId': 'tplv-1',
        'templateId': 'tpl-1',
        'code': 'TPL-1',
        'scope': 'WORKSHOP',
        'name': 'Full inspection',
        'versionNo': 2,
        'itemCount': 30,
        'items': [
          {'itemVersionId': 'itv-1', 'stableCode': 'BRK-01', 'label': 'Brakes'},
        ],
      },
    ];

    final templates = await api.availableTemplates();

    expect(fake.last.method, 'GET');
    expect(fake.last.path, '/api/v1/technician/template-versions/available');
    expect(templates.single.versionId, 'tplv-1');
    expect(templates.single.versionNo, 2);
    expect(templates.single.itemCount, 30);
    expect(templates.single.items.single['stableCode'], 'BRK-01');
  });

  test('create posts the job body with a stable idempotency key', () async {
    fake.response = {'id': 'j1', 'reference': 'R1'};

    final job = await api.createJob({
      'templateVersionId': 'tplv-1',
      'consentGranted': true,
    }, idempotencyKey: 'job-create-local-1');

    expect(job.id, 'j1');
    expect(fake.last.method, 'POST');
    expect(fake.last.path, '/api/v1/technician/jobs');
    expect(fake.last.body, {
      'templateVersionId': 'tplv-1',
      'consentGranted': true,
    });
    expect(fake.last.headers?['Idempotency-Key'], 'job-create-local-1');

    // No key supplied: one is generated so every create stays replay-safe.
    await api.createJob({'templateVersionId': 'tplv-1'});
    expect(fake.last.headers?['Idempotency-Key'], isNotEmpty);
  });

  test('accept and decline post versioned bodies', () async {
    await api.acceptAssignment('j1', 3);
    expect(fake.last.path, contains('/accept'));
    expect((fake.last.body as Map)['version'], 3);

    await api.declineAssignment('j1', 3, 'too far');
    expect(fake.last.path, contains('/decline'));
    expect((fake.last.body as Map)['reason'], 'too far');
  });

  test('start posts the job start endpoint and parses the summary', () async {
    fake.response = {
      'id': 'j1',
      'reference': 'JOB-1',
      'status': 'IN_PROGRESS',
      'startedAt': '2026-12-23T10:00:00Z',
    };

    final job = await api.startJob('j1');

    expect(job.status, 'IN_PROGRESS');
    expect(job.startedAt, '2026-12-23T10:00:00Z');
    expect(fake.last.method, 'POST');
    expect(fake.last.path, '/api/v1/technician/jobs/j1/start');
    expect(fake.last.body, isNull, reason: 'the start endpoint has no body');
  });

  test('checklist, summary and review parse', () async {
    fake.response = {
      'job': {'id': 'j1'},
      'categories': <dynamic>[],
      'items': <dynamic>[],
      'progress': {'completed': 0, 'total': 0},
    };
    final checklist = await api.cleanChecklist('j1');
    expect(checklist.job.id, 'j1');
    expect(checklist.pinned, isNull);

    fake.response = {'jobId': 'j1', 'status': 'IN_PROGRESS', 'itemsTotal': 4};
    final summary = await api.summary('j1');
    expect(summary.itemsTotal, 4);

    fake.response = {'jobId': 'j1', 'status': 'PENDING_REVIEW'};
    expect((await api.cleanReview('j1')).ready, isTrue);
  });

  test('idempotency header rules across mutating calls', () async {
    fake.response = {'itemCode': 'BRK-01'};
    const request = AssessmentRequest(
      baseVersion: 0,
      clientRevision: 1,
      resultCode: 'DEFECT_FOUND',
    );
    await api.saveAssessment(
      'j1',
      'BRK-01',
      request,
      idempotencyKey: 'fixed-key',
    );
    expect(fake.last.headers?['Idempotency-Key'], 'fixed-key');

    await api.saveAssessment('j1', 'BRK-01', request, idempotencyKey: '');
    expect(fake.last.headers, isNull, reason: 'empty key omits the header');

    await api.saveAssessment('j1', 'BRK-01', request);
    final generated = fake.last.headers?['Idempotency-Key'];
    expect(generated, isNotNull);
    expect(generated, isNotEmpty);

    fake.response = {'jobId': 'j1', 'signerName': 'Tech'};
    await api.submitSignature(
      'j1',
      const SignatureRequest(signerName: 'Tech', signatureBase64: 'aGk='),
      idempotencyKey: 'sig-key',
    );
    expect(fake.last.headers?['Idempotency-Key'], 'sig-key');

    fake.response = {'jobId': 'j1', 'status': 'PENDING_REVIEW'};
    await api.completeJob(
      'j1',
      const CompleteRequest(clientRevision: 2),
      idempotencyKey: 'complete-key',
    );
    expect(fake.last.headers?['Idempotency-Key'], 'complete-key');
    expect((fake.last.body as Map)['clientRevision'], 2);
  });

  test('sync posts the request and filters conflict rows', () async {
    fake.response = {
      'applied': 1,
      'conflicts': [
        {'itemCode': 'BRK-01', 'clientRevision': 3, 'serverRevision': 4},
      ],
      'jobVersion': 9,
    };
    final result = await api.sync(
      'j1',
      SyncRequest(
        clientRevision: 5,
        mutations: [
          SyncMutation.fromRequest(
            idempotencyKey: 'm1',
            itemCode: 'BRK-01',
            request: const AssessmentRequest(
              baseVersion: 0,
              clientRevision: 5,
              resultCode: 'DEFECT_FOUND',
            ),
          ),
        ],
      ),
    );
    expect(result.applied, 1);
    expect(result.conflicts.single.itemCode, 'BRK-01');
    expect((fake.last.body as Map)['clientRevision'], 5);

    fake.response = [
      {'itemCode': 'BRK-01', 'state': 'OPEN'},
      'junk',
    ];
    final conflicts = await api.syncConflicts('j1');
    expect(conflicts.single.state, 'OPEN');
  });

  test('evidence init/upload/complete/list/content/delete', () async {
    fake.response = {
      'id': 'e1',
      'jobId': 'j1',
      'itemCode': 'BRK-01',
      'type': 'PHOTO',
    };
    final inited = await api.cleanInitEvidence(
      'j1',
      'BRK-01',
      const EvidenceInitRequest(
        type: 'PHOTO',
        mime: 'image/jpeg',
        bytes: 3,
        sha256: 'abc',
      ),
      idempotencyKey: 'ev-key',
    );
    expect(inited.id, 'e1');
    expect(fake.last.headers?['Idempotency-Key'], 'ev-key');

    fake.response = {'id': 'e1', 'type': 'PHOTO', 'status': 'UPLOADED'};
    final uploaded = await api.uploadEvidenceContent('j1', 'BRK-01', 'e1', [
      1,
      2,
      3,
    ], contentType: 'image/jpeg');
    expect(uploaded.status, 'UPLOADED');
    expect(fake.last.contentType, 'image/jpeg');
    expect(fake.last.body, [1, 2, 3]);

    fake.response = {'id': 'e1', 'type': 'PHOTO', 'status': 'VERIFIED'};
    final completed = await api.cleanCompleteEvidence(
      'j1',
      'BRK-01',
      'e1',
      const EvidenceCompleteRequest(captionEn: 'Front'),
    );
    expect(completed.status, 'VERIFIED');
    expect((fake.last.body as Map)['captionEn'], 'Front');

    fake.response = [
      {'id': 'e1', 'type': 'PHOTO'},
    ];
    expect((await api.evidenceList('j1', 'BRK-01')).single.id, 'e1');

    fake.bytesResponse = [9, 8, 7];
    expect(await api.evidenceContent('j1', 'BRK-01', 'e1'), [9, 8, 7]);

    await api.deleteEvidence('j1', 'BRK-01', 'e1');
    expect(fake.last.method, 'DELETE');
    expect(fake.last.path, contains('/evidence/e1'));
  });

  test('vehicle photo lifecycle incl. octet-stream upload override', () async {
    fake.response = {
      'id': 'p1',
      'status': 'READY',
      'mime': 'image/png',
      'bytes': 3,
    };
    final photo = await api.getVehiclePhoto('j1');
    expect(photo?.status, 'READY');

    fake.handler = (_) => throw const ApiFailure(
      code: 'NOT_FOUND',
      messageKey: 'error.notFound',
      statusCode: 404,
    );
    expect(await api.getVehiclePhoto('j1'), isNull, reason: '404 maps to null');

    fake.handler = (_) => throw const ApiFailure(
      code: 'SERVER_ERROR',
      messageKey: 'error.server',
      statusCode: 500,
    );
    await expectLater(api.getVehiclePhoto('j1'), throwsA(isA<ApiFailure>()));
    fake.handler = null;

    fake.response = {'id': 'p1', 'status': 'PENDING_UPLOAD'};
    final inited = await api.initVehiclePhoto(
      'j1',
      const VehiclePhotoInitRequest(
        mime: 'image/png',
        bytes: 3,
        sha256: 'abc',
        capturedAt: '2026-01-01',
        captureSource: 'CAMERA',
      ),
      idempotencyKey: 'vp-key',
    );
    expect(inited.status, 'PENDING_UPLOAD');
    expect(fake.last.headers?['Idempotency-Key'], 'vp-key');

    fake.response = {'id': 'p1', 'status': 'UPLOADED'};
    await api.uploadVehiclePhotoContent('j1', 'p1', [
      1,
      2,
      3,
    ], contentType: 'image/png');
    expect(
      fake.last.contentType,
      'application/octet-stream',
      reason: 'endpoint consumes octet-stream regardless of declared mime',
    );

    fake.response = {'id': 'p1', 'status': 'READY'};
    expect((await api.completeVehiclePhoto('j1', 'p1')).status, 'READY');

    fake.bytesResponse = [5, 5];
    expect(await api.vehiclePhotoContent('j1'), [5, 5]);

    await api.deleteVehiclePhoto('j1');
    expect(fake.last.method, 'DELETE');
  });

  test('notification page guards and read fallbacks', () async {
    fake.handler = (_) => 'not-a-map';
    await expectLater(api.notificationsPage(), throwsFormatException);

    fake.handler = (_) => {
      'items': [
        {'id': 'n1'},
      ],
      'page': 0,
      'size': 25,
      'total': 1,
      'totalPages': 1,
      'unread': 1,
    };
    final page = await api.notificationsPage(
      unreadOnly: true,
      page: 0,
      size: 25,
    );
    expect(page.items.single['id'], 'n1');
    expect(fake.last.query, {'unreadOnly': true, 'page': 0, 'size': 25});

    fake.handler = (_) => {'id': 'n1', 'readAt': '2026-01-02'};
    final read = await api.markNotificationRead('n1');
    expect(read['readAt'], '2026-01-02');

    fake.handler = (_) => 'junk';
    expect(
      await api.markNotificationRead('n1'),
      isEmpty,
      reason: 'non-map read response collapses to empty map',
    );
  });
}
