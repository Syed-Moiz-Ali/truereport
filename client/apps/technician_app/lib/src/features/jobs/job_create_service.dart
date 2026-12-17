import 'package:technician_app/src/features/inspection/item_assessment_logic.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_store.dart';
import 'package:technician_app/src/technician_api.dart';
import 'package:uuid/uuid.dart';

/// JC-05: the technician job-create seam the New Job screens (JC-06) call.
///
/// Online the job is created on the server immediately. When the API is
/// unreachable the request is saved in Drift (`offline_jobs` + a `job_create`
/// op, scoped to the signed-in org/workshop/user) and replayed by
/// `SyncService` on reconnect. A server rejection while online is rethrown
/// unchanged (nothing is queued): only transport failures go local.
class JobCreateService {
  JobCreateService(this._api, this._store);

  final TechnicianApi _api;
  final OfflineStore _store;

  Future<JobCreateOutcome> createJob(Map<String, dynamic> request) async {
    // One stable idempotency key for this create, online or replayed: if the
    // POST reached the server but its response was lost, the offline replay
    // returns the already-created job and adopts its id instead of
    // duplicating it.
    final localId = const Uuid().v7();
    try {
      return JobCreateOutcome.online(
        await _api.createJob(
          request,
          idempotencyKey: OfflineStore.jobCreateOpId(localId),
        ),
      );
    } on Object catch (error) {
      if (!isNetworkFailure(error)) rethrow;
      return JobCreateOutcome.queued(
        await _store.createLocalJob(request, localId: localId),
      );
    }
  }
}

/// A create that either reached the server or was saved for replay.
class JobCreateOutcome {
  const JobCreateOutcome.online(JobSummary this.job) : localJob = null;
  const JobCreateOutcome.queued(LocalJob this.localJob) : job = null;

  final JobSummary? job;
  final LocalJob? localJob;

  bool get isQueued => localJob != null;
}
