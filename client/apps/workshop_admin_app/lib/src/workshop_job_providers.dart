import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/tenant_scope.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';

/// Key encoding for the clean jobs query: page\u0001size\u0001status\u0001
/// search\u0001from\u0001to. Missing trailing parts default to empty values.
String cleanJobsKey({
  int page = 0,
  int size = 10,
  String status = '',
  String search = '',
  String from = '',
  String to = '',
}) => '$page\u0001$size\u0001$status\u0001$search\u0001$from\u0001$to';

// Every provider below caches branch-scoped server data (M1-06): the
// `tenantKeyProvider` watch makes a tenant switch a dependency change, so the
// provider reloads under the new (oid,wid) key instead of serving the old
// branch's values. Providers that are not branch-scoped stay singleton.

final availableTemplatesProvider =
    FutureProvider.autoDispose<List<AvailableTemplate>>((ref) {
      ref.watch(tenantKeyProvider);
      return ref.watch(adminApiProvider).availableTemplates();
    });

final jobTemplateDetailProvider = FutureProvider.autoDispose
    .family<JobTemplateDetail, String>((ref, versionId) {
      ref.watch(tenantKeyProvider);
      return ref.watch(adminApiProvider).templateVersionDetail(versionId);
    });

final cleanJobsProvider = FutureProvider.autoDispose.family<JobPage, String>((
  ref,
  key,
) {
  ref.watch(tenantKeyProvider);
  final parts = key.split('\u0001');
  int at(int index, int fallback) =>
      index < parts.length ? int.tryParse(parts[index]) ?? fallback : fallback;
  String text(int index) => index < parts.length ? parts[index] : '';
  return ref
      .watch(adminApiProvider)
      .cleanJobs(
        page: at(0, 0),
        size: at(1, 10),
        status: text(2),
        search: text(3),
        from: text(4),
        to: text(5),
      );
});

final cleanJobProvider = FutureProvider.autoDispose.family<CleanJob, String>((
  ref,
  id,
) {
  ref.watch(tenantKeyProvider);
  return ref.watch(adminApiProvider).cleanJob(id);
});

final cleanJobCountsProvider = FutureProvider.autoDispose<CleanJobCounts>((
  ref,
) {
  ref.watch(tenantKeyProvider);
  return ref.watch(adminApiProvider).cleanJobCounts();
});

final workshopDashboardProvider = FutureProvider.autoDispose
    .family<WorkshopDashboard, int>((ref, days) {
      ref.watch(tenantKeyProvider);
      return ref.watch(adminApiProvider).workshopDashboard(days: days);
    });

final jobAssignmentsProvider = FutureProvider.autoDispose
    .family<List<JobAssignment>, String>((ref, jobId) {
      ref.watch(tenantKeyProvider);
      return ref.watch(adminApiProvider).jobAssignments(jobId);
    });

final jobReviewProvider = FutureProvider.autoDispose.family<JobReview, String>((
  ref,
  jobId,
) {
  ref.watch(tenantKeyProvider);
  return ref.watch(adminApiProvider).jobReview(jobId);
});

final publishChecklistProvider = FutureProvider.autoDispose
    .family<PublishChecklist, String>((ref, jobId) {
      ref.watch(tenantKeyProvider);
      return ref.watch(adminApiProvider).publishChecklist(jobId);
    });

final publicLinkProvider = FutureProvider.autoDispose
    .family<PublicLink, String>((ref, jobId) {
      ref.watch(tenantKeyProvider);
      return ref.watch(adminApiProvider).publicLink(jobId);
    });

final jobQrProvider = FutureProvider.autoDispose.family<List<int>, String>((
  ref,
  jobId,
) {
  ref.watch(tenantKeyProvider);
  return ref.watch(adminApiProvider).jobQr(jobId);
});

final jobDocumentsProvider = FutureProvider.autoDispose
    .family<List<JobDocument>, String>((ref, jobId) {
      ref.watch(tenantKeyProvider);
      return ref.watch(adminApiProvider).jobDocuments(jobId);
    });

final notificationsProvider = FutureProvider.autoDispose
    .family<List<WorkshopNotification>, bool>((ref, unreadOnly) {
      ref.watch(tenantKeyProvider);
      return ref.watch(adminApiProvider).notifications(unreadOnly: unreadOnly);
    });

final jobHistoryPageProvider = FutureProvider.autoDispose
    .family<List<JobHistoryEvent>, ({String jobId, int page})>((ref, query) {
      ref.watch(tenantKeyProvider);
      return ref
          .watch(adminApiProvider)
          .jobHistory(query.jobId, page: query.page);
    });

final jobSubmissionsProvider = FutureProvider.autoDispose
    .family<List<SubmissionRevision>, String>((ref, jobId) {
      ref.watch(tenantKeyProvider);
      return ref.watch(adminApiProvider).jobSubmissions(jobId);
    });
