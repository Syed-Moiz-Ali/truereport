import 'package:auth/auth.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/clean_shared.dart';
import 'package:technician_app/src/features/inspection/evidence_capture_service.dart';
import 'package:technician_app/src/features/jobs/job_create_service.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_scope_providers.dart'
    show offlineStoreProvider;
import 'package:technician_app/src/offline/sync_service.dart';
import 'package:technician_app/src/technician_api.dart';

// Bundled-locale wiring (technicianBundledLocaleProvider, technicianAppScope,
// uiStringsProvider) lives in technician_bundled_locale.dart and is
// re-exported here so existing importers are unchanged (L2-03; this file
// stays under the 400-line hygiene cap).
export 'technician_bundled_locale.dart';

// offlineStoreProvider + technicianSignOutCleanupProvider (M1-11) live in
// offline/offline_scope_providers.dart and are re-exported here.
export 'offline/offline_scope_providers.dart';

final technicianApiProvider = Provider<TechnicianApi>((ref) {
  return HttpTechnicianApi(
    ref.watch(apiClientProvider),
    ref.watch(apiEndpointsProvider),
  );
});

/// The client slice for bundled language persistence keys.
const String technicianUiMessageClient = UiMessageClients.technician;

final connectivityProvider = StreamProvider<bool>((ref) {
  return Connectivity().onConnectivityChanged.map(
    (results) => results.any((result) => result != ConnectivityResult.none),
  );
});

final pendingOperationsProvider =
    FutureProvider.autoDispose<List<SyncOperation>>((ref) {
      return ref.watch(offlineStoreProvider).pendingOperations();
    });

final syncServiceProvider = Provider<SyncService>((ref) {
  return SyncService(
    ref.watch(technicianApiProvider),
    ref.watch(offlineStoreProvider),
  );
});

/// JC-05: the create seam used by the New Job screens (JC-06).
final jobCreateServiceProvider = Provider<JobCreateService>((ref) {
  return JobCreateService(
    ref.watch(technicianApiProvider),
    ref.watch(offlineStoreProvider),
  );
});

// ------------------------------------------------- clean technician API
typedef TechnicianJobsQuery = ({int page, int size, String? status});

typedef TechnicianEvidenceQuery = ({String jobId, String itemCode});

final technicianJobPageProvider = FutureProvider.autoDispose
    .family<JobSummaryPage, TechnicianJobsQuery>((ref, query) async {
      final store = ref.watch(offlineStoreProvider);
      final key = '${query.page}:${query.size}:${query.status ?? ''}';
      try {
        final page = await ref
            .watch(technicianApiProvider)
            .technicianJobs(
              page: query.page,
              size: query.size,
              status: query.status,
            );
        await store.saveCleanJobsPage(key, page);
        return page;
      } on Object catch (error) {
        if (!isNetworkFailure(error)) {
          rethrow;
        }
        final cached = await store.loadCleanJobsPage(key);
        if (cached != null) {
          return cached;
        }
        rethrow;
      }
    });

final technicianJobSummaryProvider = FutureProvider.autoDispose
    .family<JobSummary, String>((ref, id) {
      return ref.watch(technicianApiProvider).technicianJob(id);
    });

final technicianChecklistProvider = FutureProvider.autoDispose
    .family<Checklist, String>((ref, jobId) async {
      final store = ref.watch(offlineStoreProvider);
      try {
        final checklist = await ref
            .watch(technicianApiProvider)
            .cleanChecklist(jobId);
        await store.saveCleanChecklist(checklist);
        return checklist;
      } on Object catch (error) {
        if (!isNetworkFailure(error)) {
          rethrow;
        }
        final cached = await store.loadCleanChecklist(jobId);
        if (cached != null) {
          return cached;
        }
        rethrow;
      }
    });

/// Capture service used by the vehicle-photo gate.
///
/// Overridden in tests so the gate never touches a platform image picker.
final evidenceCaptureServiceProvider = Provider<EvidenceCaptureService>(
  (ref) => EvidenceCaptureService(),
);

/// The job's single report-cover photo, or null when the server has none.
///
/// The summary already tells us whether a photo exists (QD-3), so jobs
/// without one never fire a request that can only 404. The 404-to-null
/// mapping below stays as the offline/delete-race fallback.
final vehiclePhotoProvider = FutureProvider.autoDispose
    .family<VehiclePhoto?, String>((ref, jobId) async {
      try {
        final summary = await ref.watch(
          technicianSummaryProvider(jobId).future,
        );
        if (!summary.hasVehiclePhoto) {
          return null;
        }
      } catch (_) {
        // Offline or summary unavailable: fall through to the direct fetch,
        // which still maps a missing photo to null.
      }
      return ref.watch(technicianApiProvider).getVehiclePhoto(jobId);
    });

/// Bytes for the hub thumbnail. Gated on [vehiclePhotoProvider] (QD-3/QD-6):
/// jobs without a photo never fire the content request, and a 404 (delete
/// race) maps to empty so the console stays quiet. Only a real photo renders
/// bytes; missing stays as the placeholder icon.
final vehiclePhotoContentProvider = FutureProvider.autoDispose
    .family<List<int>, String>((ref, jobId) async {
      final photo = await ref.watch(vehiclePhotoProvider(jobId).future);
      if (photo == null) {
        return const <int>[];
      }
      try {
        return await ref
            .watch(technicianApiProvider)
            .vehiclePhotoContent(jobId);
      } on AppFailure catch (error) {
        // 404 here only means the photo vanished between the metadata and
        // content reads (delete race); stay quiet and show the placeholder.
        if (error.statusCode == 404) {
          return const <int>[];
        }
        rethrow;
      }
    });

final technicianSummaryProvider = FutureProvider.autoDispose
    .family<Summary, String>((ref, jobId) {
      return ref.watch(technicianApiProvider).summary(jobId);
    });

final technicianReviewProvider = FutureProvider.autoDispose
    .family<Review, String>((ref, jobId) {
      return ref.watch(technicianApiProvider).cleanReview(jobId);
    });

final technicianEvidenceListProvider = FutureProvider.autoDispose
    .family<List<Evidence>, TechnicianEvidenceQuery>((ref, query) async {
      final store = ref.watch(offlineStoreProvider);
      List<Evidence> server;
      try {
        server = await ref
            .watch(technicianApiProvider)
            .evidenceList(query.jobId, query.itemCode);
        await store.saveCleanEvidence(query.jobId, query.itemCode, server);
      } on Object catch (error) {
        if (!isNetworkFailure(error)) {
          rethrow;
        }
        server =
            await store.loadCleanEvidence(query.jobId, query.itemCode) ??
            const <Evidence>[];
      }
      final local = await store.evidenceForItem(query.jobId, query.itemCode);
      final queued = local
          .where((value) => value.state != 'RECEIVED')
          .map(
            (value) => Evidence(
              id: 'local-${value.id}',
              jobId: value.jobId,
              itemCode: value.itemId,
              type: value.type,
              status: 'PENDING',
              mime: value.mimeType,
              bytes: value.bytes.length,
              sha256: value.sha256,
              capturedAt: value.createdAt.toUtc().toIso8601String(),
              captureSource: value.captureSource,
              deviceId: value.deviceId,
              width: value.width,
              height: value.height,
              durationMs: value.durationMs,
              captionEn: value.captionEn,
              captionAr: value.captionAr,
              posterAvailable: value.posterBase64 != null,
              qualityStatus: null,
              contentUrl: null,
              createdAt: value.createdAt.toUtc().toIso8601String(),
              rejection: EvidenceRejection.tryParse(value.rejectReason),
            ),
          )
          .toList(growable: false);
      final seen = server
          .map((value) => value.sha256)
          .whereType<String>()
          .toSet();
      return <Evidence>[
        ...server,
        ...queued.where((value) => !seen.contains(value.sha256)),
      ];
    });

// syncQueueStatusProvider moved to offline/offline_scope_providers.dart with
// the T-05 storage providers (re-exported above, importers unchanged).

class NotificationInboxState {
  const NotificationInboxState({
    required this.items,
    required this.page,
    required this.size,
    required this.total,
    required this.totalPages,
    required this.unread,
    this.loadingMore = false,
  });

  final List<Map<String, dynamic>> items;
  final int page;
  final int size;
  final int total;
  final int totalPages;
  final int unread;
  final bool loadingMore;

  bool get hasMore => page + 1 < totalPages;

  NotificationInboxState copyWith({
    List<Map<String, dynamic>>? items,
    int? page,
    int? size,
    int? total,
    int? totalPages,
    int? unread,
    bool? loadingMore,
  }) => NotificationInboxState(
    items: items ?? this.items,
    page: page ?? this.page,
    size: size ?? this.size,
    total: total ?? this.total,
    totalPages: totalPages ?? this.totalPages,
    unread: unread ?? this.unread,
    loadingMore: loadingMore ?? this.loadingMore,
  );
}

class TechnicianInboxController extends AsyncNotifier<NotificationInboxState> {
  static const int pageSize = 25;

  @override
  Future<NotificationInboxState> build() async {
    final first = await ref
        .watch(technicianApiProvider)
        .notificationsPage(page: 0, size: pageSize);
    return NotificationInboxState(
      items: first.items,
      page: first.page,
      size: first.size,
      total: first.total,
      totalPages: first.totalPages,
      unread: first.unread,
    );
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }

  Future<void> loadMore() async {
    final current = state.asData?.value;
    if (current == null || current.loadingMore || !current.hasMore) {
      return;
    }
    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final next = await ref
          .read(technicianApiProvider)
          .notificationsPage(page: current.page + 1, size: current.size);
      final seen = <String>{
        for (final row in current.items) (row['id'] ?? '').toString(),
      };
      final merged = <Map<String, dynamic>>[
        ...current.items,
        for (final row in next.items)
          if (seen.add((row['id'] ?? '').toString())) row,
      ];
      state = AsyncData(
        NotificationInboxState(
          items: merged,
          page: next.page,
          size: next.size,
          total: next.total,
          totalPages: next.totalPages,
          unread: next.unread,
        ),
      );
    } on Object {
      state = AsyncData(current.copyWith(loadingMore: false));
      rethrow;
    }
  }

  Future<void> markRead(String id) async {
    final updatedRow = await ref
        .read(technicianApiProvider)
        .markNotificationRead(id);
    final current = state.asData?.value;
    if (current == null) {
      ref.invalidateSelf();
      return;
    }
    var wasUnread = false;
    final nextItems = current.items
        .map((row) {
          if ((row['id'] ?? '').toString() == id) {
            wasUnread = row['readAt'] == null;
            if (updatedRow.isNotEmpty) {
              return updatedRow;
            }
            return <String, dynamic>{
              ...row,
              'readAt': DateTime.now().toUtc().toIso8601String(),
            };
          }
          return row;
        })
        .toList(growable: false);
    final nextUnread = wasUnread && current.unread > 0
        ? current.unread - 1
        : current.unread;
    state = AsyncData(current.copyWith(items: nextItems, unread: nextUnread));
  }
}

final technicianInboxProvider =
    AsyncNotifierProvider.autoDispose<
      TechnicianInboxController,
      NotificationInboxState
    >(TechnicianInboxController.new);

final technicianNotificationsProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
      final data = await ref
          .watch(apiClientProvider)
          .getDynamic('/api/v1/technician/notifications');
      if (data is! List) {
        throw const FormatException('Expected notification list');
      }
      return data
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList(growable: false);
    });

final technicianUnreadNotificationsCountProvider = Provider.autoDispose<int>((
  ref,
) {
  final paged = ref.watch(technicianInboxProvider).asData?.value;
  if (paged != null) return paged.unread;
  return 0;
});
