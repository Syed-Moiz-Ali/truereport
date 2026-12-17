import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:technician_app/src/features/inspection/item_assessment_logic.dart'
    show isNetworkFailure;
import 'package:technician_app/src/features/jobs/new_job/new_job_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/offline/offline_scope_providers.dart'
    show offlineStoreProvider;
import 'package:technician_app/src/technician_providers.dart'
    show technicianApiProvider;

/// JC-06: the self-service templates the technician may create jobs from.
///
/// Online every detail (items included) is prefetched into Drift for offline
/// checklists. Offline the cached details are served instead; with no cache
/// the network failure propagates so the picker can show its error state.
/// A server error (403 `JOB_CREATE_DISABLED`, ...) propagates unchanged.
final selfServiceTemplatesProvider =
    FutureProvider.autoDispose<List<SelfServiceTemplate>>((ref) async {
      final store = ref.watch(offlineStoreProvider);
      try {
        final templates = await ref
            .watch(technicianApiProvider)
            .availableTemplates();
        for (final template in templates) {
          await store.saveSelfServiceTemplate(
            template.versionId,
            template.toJson(),
          );
        }
        return templates;
      } on Object catch (error) {
        if (!isNetworkFailure(error)) rethrow;
        final cached = await store.loadSelfServiceTemplates();
        if (cached.isEmpty) rethrow;
        return cached.map(SelfServiceTemplate.fromJson).toList(growable: false);
      }
    });

/// Background template refresh on bay-home load (founder decision
/// 2026-12-10). The result is ignored and every failure is swallowed: the bay
/// never renders template state, it only warms the Drift cache.
final templatePrefetchProvider = FutureProvider.autoDispose<void>((ref) async {
  try {
    await ref.watch(selfServiceTemplatesProvider.future);
  } catch (_) {
    // Best effort: the picker surfaces the error when it is opened.
  }
});

/// Every job created on this device (LOCAL / SYNCING / SYNCED / REJECTED),
/// oldest first, scoped to the signed-in branch and user.
final localJobsProvider = FutureProvider.autoDispose<List<LocalJob>>((ref) {
  return ref.watch(offlineStoreProvider).localJobs();
});
