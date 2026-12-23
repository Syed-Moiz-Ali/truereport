import 'package:api_client/api_client.dart';
import 'package:core/core.dart';
import 'package:technician_app/src/features/jobs/new_job/new_job_models.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:uuid/uuid.dart';

abstract class TechnicianApi {
  // ------------------------------------------------- clean technician API

  /// JC-06: published self-service template versions for the caller's branch
  /// (JC-03 endpoint). The server gates this with 403 `JOB_CREATE_DISABLED`
  /// when the branch switch or the per-technician override is off (JC-04).
  Future<List<SelfServiceTemplate>> availableTemplates();

  Future<JobSummaryPage> technicianJobs({
    int page = 0,
    int size = 20,
    String? status,
  });

  Future<JobSummary> technicianJob(String id);

  /// T-08/REC-10: explicit Start. The server sets IN_PROGRESS + startedAt
  /// once the assignment is accepted and is idempotent for an already-started
  /// job (it returns the current summary), so callers treat a repeat as
  /// success. The returned summary is the server truth for status/startedAt.
  Future<JobSummary> startJob(String jobId);

  /// JC-05: creates a job for the signed-in technician. [request] is the
  /// server `CreateJobRequest` body (no `assignedTechnicianId` - the server
  /// forces the caller). [idempotencyKey] must be stable across retries of the
  /// same job (the offline replay uses the `job_create` op id) so a retried
  /// create returns the existing job instead of duplicating it.
  Future<JobSummary> createJob(
    Map<String, dynamic> request, {
    String? idempotencyKey,
  });

  Future<void> acceptAssignment(String jobId, int version);

  Future<void> declineAssignment(String jobId, int version, String reason);

  Future<Checklist> cleanChecklist(String jobId);

  Future<Assessment> saveAssessment(
    String jobId,
    String itemCode,
    AssessmentRequest request, {
    String? idempotencyKey,
  });

  Future<Summary> summary(String jobId);

  Future<Review> cleanReview(String jobId);

  Future<Signature> submitSignature(
    String jobId,
    SignatureRequest request, {
    String? idempotencyKey,
  });

  Future<CompleteResult> completeJob(
    String jobId,
    CompleteRequest request, {
    String? idempotencyKey,
  });

  Future<SyncResult> sync(String jobId, SyncRequest request);

  /// Open server-side sync conflicts for a job (QD-4). Used to confirm the
  /// server state on the conflicts screen; the local outbox stays the source
  /// of truth offline, so callers must tolerate failures.
  Future<List<ServerConflict>> syncConflicts(String jobId);

  Future<Evidence> cleanInitEvidence(
    String jobId,
    String itemCode,
    EvidenceInitRequest request, {
    String? idempotencyKey,
  });

  Future<Evidence> uploadEvidenceContent(
    String jobId,
    String itemCode,
    String evidenceId,
    List<int> bytes, {
    required String contentType,
    void Function(int sent, int total)? onSendProgress,
    RequestCancellation? cancellation,
  });

  Future<Evidence> cleanCompleteEvidence(
    String jobId,
    String itemCode,
    String evidenceId,
    EvidenceCompleteRequest request,
  );

  Future<List<Evidence>> evidenceList(String jobId, String itemCode);

  Future<List<int>> evidenceContent(
    String jobId,
    String itemCode,
    String evidenceId,
  );

  Future<void> deleteEvidence(String jobId, String itemCode, String evidenceId);

  Future<VehiclePhoto?> getVehiclePhoto(String jobId);

  Future<VehiclePhoto> initVehiclePhoto(
    String jobId,
    VehiclePhotoInitRequest request, {
    String? idempotencyKey,
  });

  Future<VehiclePhoto> uploadVehiclePhotoContent(
    String jobId,
    String photoId,
    List<int> bytes, {
    required String contentType,
    void Function(int sent, int total)? onSendProgress,
    RequestCancellation? cancellation,
  });

  Future<VehiclePhoto> completeVehiclePhoto(String jobId, String photoId);

  Future<List<int>> vehiclePhotoContent(String jobId);

  Future<void> deleteVehiclePhoto(String jobId);

  Future<NotificationPage> notificationsPage({
    bool unreadOnly = false,
    int page = 0,
    int size = 25,
  });

  Future<Map<String, dynamic>> markNotificationRead(String id);

  /// Best-effort UI language preference sync (L2-03): PUTs the existing
  /// `/i18n/me` endpoint; callers ignore failures (local switch stands).
  Future<void> setMeLanguage(String code);
}

class HttpTechnicianApi implements TechnicianApi {
  HttpTechnicianApi(this._api, this._endpoints);

  final ApiClient _api;
  final ApiEndpoints _endpoints;

  @override
  Future<List<SelfServiceTemplate>> availableTemplates() async {
    final data = await _api.getDynamic(_endpoints.technicianAvailableTemplates);
    if (data is! List) return const <SelfServiceTemplate>[];
    return data
        .whereType<Map>()
        .map(
          (row) => SelfServiceTemplate.fromJson(Map<String, dynamic>.from(row)),
        )
        .toList(growable: false);
  }

  @override
  Future<JobSummaryPage> technicianJobs({
    int page = 0,
    int size = 20,
    String? status,
  }) async {
    final data = await _api.getDynamic(
      _endpoints.technicianCleanJobs,
      query: {
        'page': page,
        'size': size,
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    return JobSummaryPage.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<void> acceptAssignment(String jobId, int version) async {
    await _api.postDynamic(
      '${_endpoints.technicianCleanJob(jobId)}/accept',
      body: {'version': version},
    );
  }

  @override
  Future<void> declineAssignment(
    String jobId,
    int version,
    String reason,
  ) async {
    await _api.postDynamic(
      '${_endpoints.technicianCleanJob(jobId)}/decline',
      body: {'version': version, 'reason': reason},
    );
  }

  @override
  Future<JobSummary> technicianJob(String id) async {
    final data = await _api.getDynamic(_endpoints.technicianCleanJob(id));
    return JobSummary.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<JobSummary> startJob(String jobId) async {
    final data = await _api.postDynamic(_endpoints.technicianCleanStart(jobId));
    return JobSummary.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<JobSummary> createJob(
    Map<String, dynamic> request, {
    String? idempotencyKey,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.technicianCleanJobs,
      body: request,
      headers: _idempotencyHeaders(idempotencyKey),
    );
    return JobSummary.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<Checklist> cleanChecklist(String jobId) async {
    final data = await _api.getDynamic(
      _endpoints.technicianCleanChecklist(jobId),
    );
    return Checklist.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<Assessment> saveAssessment(
    String jobId,
    String itemCode,
    AssessmentRequest request, {
    String? idempotencyKey,
  }) async {
    final data = await _api.putDynamic(
      _endpoints.technicianCleanItem(jobId, itemCode),
      body: request.toJson(),
      headers: _idempotencyHeaders(idempotencyKey),
    );
    return Assessment.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<Summary> summary(String jobId) async {
    final data = await _api.getDynamic(
      _endpoints.technicianCleanSummary(jobId),
    );
    return Summary.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<Review> cleanReview(String jobId) async {
    final data = await _api.getDynamic(_endpoints.technicianCleanReview(jobId));
    return Review.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<Signature> submitSignature(
    String jobId,
    SignatureRequest request, {
    String? idempotencyKey,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.technicianCleanSignature(jobId),
      body: request.toJson(),
      headers: _idempotencyHeaders(idempotencyKey),
    );
    return Signature.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<CompleteResult> completeJob(
    String jobId,
    CompleteRequest request, {
    String? idempotencyKey,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.technicianCleanComplete(jobId),
      body: request.toJson(),
      headers: _idempotencyHeaders(idempotencyKey),
    );
    return CompleteResult.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<SyncResult> sync(String jobId, SyncRequest request) async {
    final data = await _api.postDynamic(
      _endpoints.technicianCleanSync(jobId),
      body: request.toJson(),
    );
    return SyncResult.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<ServerConflict>> syncConflicts(String jobId) async {
    final data = await _api.getDynamic(
      _endpoints.technicianSyncConflicts(jobId),
    );
    final list = data as List<dynamic>;
    return list
        .whereType<Map<String, dynamic>>()
        .map(ServerConflict.fromJson)
        .toList(growable: false);
  }

  @override
  Future<Evidence> cleanInitEvidence(
    String jobId,
    String itemCode,
    EvidenceInitRequest request, {
    String? idempotencyKey,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.technicianCleanEvidenceInit(jobId, itemCode),
      body: request.toJson(),
      headers: _idempotencyHeaders(idempotencyKey),
    );
    return Evidence.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<Evidence> uploadEvidenceContent(
    String jobId,
    String itemCode,
    String evidenceId,
    List<int> bytes, {
    required String contentType,
    void Function(int sent, int total)? onSendProgress,
    RequestCancellation? cancellation,
  }) async {
    final data = await _api.putBytesWithHeaders(
      _endpoints.technicianCleanEvidenceContent(jobId, itemCode, evidenceId),
      bytes: bytes,
      contentType: contentType,
      onSendProgress: onSendProgress,
      cancellation: cancellation,
    );
    return Evidence.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<Evidence> cleanCompleteEvidence(
    String jobId,
    String itemCode,
    String evidenceId,
    EvidenceCompleteRequest request,
  ) async {
    final data = await _api.postDynamic(
      _endpoints.technicianCleanEvidenceComplete(jobId, itemCode, evidenceId),
      body: request.toJson(),
    );
    return Evidence.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<Evidence>> evidenceList(String jobId, String itemCode) async {
    final data = await _api.getDynamic(
      _endpoints.technicianCleanEvidenceList(jobId, itemCode),
    );
    return (data as List<dynamic>)
        .map((item) => Evidence.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
  }

  @override
  Future<List<int>> evidenceContent(
    String jobId,
    String itemCode,
    String evidenceId,
  ) {
    return _api.getBytes(
      _endpoints.technicianCleanEvidenceContent(jobId, itemCode, evidenceId),
    );
  }

  @override
  Future<void> deleteEvidence(
    String jobId,
    String itemCode,
    String evidenceId,
  ) async {
    await _api.deleteDynamic(
      _endpoints.technicianCleanEvidence(jobId, itemCode, evidenceId),
    );
  }

  @override
  Future<VehiclePhoto?> getVehiclePhoto(String jobId) async {
    try {
      final data = await _api.getDynamic(
        _endpoints.technicianCleanVehiclePhoto(jobId),
      );
      return VehiclePhoto.fromJson(data as Map<String, dynamic>);
    } on AppFailure catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<VehiclePhoto> initVehiclePhoto(
    String jobId,
    VehiclePhotoInitRequest request, {
    String? idempotencyKey,
  }) async {
    final data = await _api.postDynamic(
      _endpoints.technicianCleanVehiclePhoto(jobId),
      body: request.toJson(),
      headers: _idempotencyHeaders(idempotencyKey),
    );
    return VehiclePhoto.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<VehiclePhoto> uploadVehiclePhotoContent(
    String jobId,
    String photoId,
    List<int> bytes, {
    required String contentType,
    void Function(int sent, int total)? onSendProgress,
    RequestCancellation? cancellation,
  }) async {
    final data = await _api.putBytesWithHeaders(
      _endpoints.technicianCleanVehiclePhotoUpload(jobId, photoId),
      bytes: bytes,
      // The endpoint consumes application/octet-stream; the real mime is
      // declared at init and verified when the upload completes.
      contentType: 'application/octet-stream',
      onSendProgress: onSendProgress,
      cancellation: cancellation,
    );
    return VehiclePhoto.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<VehiclePhoto> completeVehiclePhoto(
    String jobId,
    String photoId,
  ) async {
    final data = await _api.postDynamic(
      _endpoints.technicianCleanVehiclePhotoComplete(jobId, photoId),
    );
    return VehiclePhoto.fromJson(data as Map<String, dynamic>);
  }

  @override
  Future<List<int>> vehiclePhotoContent(String jobId) {
    return _api.getBytes(_endpoints.technicianCleanVehiclePhotoContent(jobId));
  }

  @override
  Future<void> deleteVehiclePhoto(String jobId) async {
    await _api.deleteDynamic(_endpoints.technicianCleanVehiclePhoto(jobId));
  }

  @override
  Future<NotificationPage> notificationsPage({
    bool unreadOnly = false,
    int page = 0,
    int size = 25,
  }) async {
    final data = await _api.getDynamic(
      '/api/v1/technician/notifications/paged',
      query: {'unreadOnly': unreadOnly, 'page': page, 'size': size},
    );
    if (data is! Map) {
      throw const FormatException('Expected notification page');
    }
    return NotificationPage.fromJson(Map<String, dynamic>.from(data));
  }

  @override
  Future<Map<String, dynamic>> markNotificationRead(String id) async {
    final data = await _api.postDynamic(
      '/api/v1/technician/notifications/$id/read',
      body: const {},
    );
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return const <String, dynamic>{};
  }

  @override
  Future<void> setMeLanguage(String code) async {
    await _api.putDynamic(_endpoints.i18nMe, body: {'language': code});
  }

  Map<String, String>? _idempotencyHeaders(String? idempotencyKey) {
    final key = idempotencyKey ?? const Uuid().v7();
    if (key.isEmpty) {
      return null;
    }
    return {'Idempotency-Key': key};
  }
}
