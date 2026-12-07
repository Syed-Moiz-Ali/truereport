import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/sync/conflict_view.dart';
import 'package:technician_app/src/features/sync/sync_format.dart';
import 'package:technician_app/src/features/sync/sync_providers.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_providers.dart';

/// Pit Lane conflict detail screen for `/sync/conflicts/:id`.
class TechnicianConflictPage extends ConsumerStatefulWidget {
  const TechnicianConflictPage({required this.conflictId, super.key});

  final String conflictId;

  @override
  ConsumerState<TechnicianConflictPage> createState() =>
      _TechnicianConflictPageState();
}

class _TechnicianConflictPageState
    extends ConsumerState<TechnicianConflictPage> {
  bool _busy = false;
  String? _error;

  Future<void> _useWorkshop(
    SyncConflictRecord conflict,
    List<SyncConflictRecord> allConflicts,
  ) async {
    if (_busy) return;
    final t = UiStrings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(offlineStoreProvider).resolveConflict(conflict.id);
      ref.invalidate(allTechnicianConflictsProvider);
      ref.invalidate(syncQueueStatusProvider);
      ref.invalidate(pendingOperationsProvider);
      ref.invalidate(technicianChecklistProvider);
      ref.invalidate(technicianSummaryProvider);
      ref.invalidate(technicianJobPageProvider);
      if (!mounted) {
        return;
      }
      setState(() => _busy = false);
      showAppSnackBar(
        context,
        message: t(TechnicianKeys.technicianConflictReloaded),
      );
      final remaining = allConflicts
          .where((entry) => entry.id != conflict.id)
          .toList(growable: false);
      if (remaining.isNotEmpty) {
        context.pushReplacement(
          '/sync/conflicts/${Uri.encodeComponent(remaining.first.id)}',
        );
      } else {
        context.pop();
      }
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _error = t(TechnicianKeys.commonActionFailed);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final conflictsAsync = ref.watch(allTechnicianConflictsProvider);
    final results =
        ref.watch(enumsProvider('result')).asData?.value ??
        const <ReferenceRecord>[];
    final title = t(TechnicianKeys.technicianConflictTitle);
    final backTooltip = MaterialLocalizations.of(context).backButtonTooltip;
    void onBack() => Navigator.of(context).maybePop();

    return conflictsAsync.when(
      loading: () => ConflictView(
        title: title,
        backTooltip: backTooltip,
        onBack: onBack,
        loading: true,
        hasError: false,
        errorTitle: t(TechnicianKeys.error),
        errorBody: t(TechnicianKeys.genericError),
        retryLabel: t(TechnicianKeys.retryAction),
        onRetryLoad: () => ref.invalidate(allTechnicianConflictsProvider),
        alreadyResolved: false,
        alreadyResolvedMessage: t(
          TechnicianKeys.technicianConflictAlreadyResolved,
        ),
        closeLabel: t(TechnicianKeys.close),
        itemTitle: '',
        subtitle: '',
        vehicle: '',
        plate: '',
        changedLabel: t(TechnicianKeys.technicianConflictChanged),
        workshopTitle: t(TechnicianKeys.technicianConflictWorkshop),
        yoursTitle: t(TechnicianKeys.technicianConflictYours),
        fields: const [],
        workshopNote: t(TechnicianKeys.technicianConflictWorkshopNote),
        useWorkshopLabel: t(TechnicianKeys.technicianConflictUseWorkshop),
        laterLabel: t(TechnicianKeys.technicianConflictLater),
        onUseWorkshop: null,
        onLater: onBack,
      ),
      error: (error, _) => ConflictView(
        title: title,
        backTooltip: backTooltip,
        onBack: onBack,
        loading: false,
        hasError: true,
        errorTitle: t(TechnicianKeys.error),
        errorBody: t(TechnicianKeys.genericError),
        retryLabel: t(TechnicianKeys.retryAction),
        onRetryLoad: () => ref.invalidate(allTechnicianConflictsProvider),
        alreadyResolved: false,
        alreadyResolvedMessage: t(
          TechnicianKeys.technicianConflictAlreadyResolved,
        ),
        closeLabel: t(TechnicianKeys.close),
        itemTitle: '',
        subtitle: '',
        vehicle: '',
        plate: '',
        changedLabel: t(TechnicianKeys.technicianConflictChanged),
        workshopTitle: t(TechnicianKeys.technicianConflictWorkshop),
        yoursTitle: t(TechnicianKeys.technicianConflictYours),
        fields: const [],
        workshopNote: t(TechnicianKeys.technicianConflictWorkshopNote),
        useWorkshopLabel: t(TechnicianKeys.technicianConflictUseWorkshop),
        laterLabel: t(TechnicianKeys.technicianConflictLater),
        onUseWorkshop: null,
        onLater: onBack,
      ),
      data: (conflicts) {
        final index = conflicts.indexWhere(
          (record) => record.id == widget.conflictId,
        );
        if (index == -1) {
          return ConflictView(
            title: title,
            backTooltip: backTooltip,
            onBack: onBack,
            loading: false,
            hasError: false,
            errorTitle: t(TechnicianKeys.error),
            errorBody: t(TechnicianKeys.genericError),
            retryLabel: t(TechnicianKeys.retryAction),
            onRetryLoad: () => ref.invalidate(allTechnicianConflictsProvider),
            alreadyResolved: true,
            alreadyResolvedMessage: t(
              TechnicianKeys.technicianConflictAlreadyResolved,
            ),
            closeLabel: t(TechnicianKeys.close),
            itemTitle: '',
            subtitle: '',
            vehicle: '',
            plate: '',
            changedLabel: t(TechnicianKeys.technicianConflictChanged),
            workshopTitle: t(TechnicianKeys.technicianConflictWorkshop),
            yoursTitle: t(TechnicianKeys.technicianConflictYours),
            fields: const [],
            workshopNote: t(TechnicianKeys.technicianConflictWorkshopNote),
            useWorkshopLabel: t(TechnicianKeys.technicianConflictUseWorkshop),
            laterLabel: t(TechnicianKeys.technicianConflictLater),
            onUseWorkshop: null,
            onLater: onBack,
          );
        }

        final conflict = conflicts[index];
        final job = ref
            .watch(technicianJobSummaryProvider(conflict.jobId))
            .asData
            ?.value;
        final checklist = ref
            .watch(technicianChecklistProvider(conflict.jobId))
            .asData
            ?.value;
        final matchedItem = checklist?.item(conflict.itemCode);
        final itemTitle =
            matchedItem?.labelFor(language) ??
            _humanizeItemCode(conflict.itemCode);
        final identity = resolveHumanJobIdentity(job: job);
        final fields = buildHumanConflictFields(
          t: t,
          clientJson: conflict.clientPayloadJson,
          serverJson: conflict.serverPayloadJson,
          results: results,
        );

        return ConflictView(
          title: title,
          counterLabel: syncConflictCounterLabel(
            t,
            index: index + 1,
            total: conflicts.length,
          ),
          backTooltip: backTooltip,
          onBack: onBack,
          loading: false,
          hasError: false,
          errorTitle: t(TechnicianKeys.error),
          errorBody: t(TechnicianKeys.genericError),
          retryLabel: t(TechnicianKeys.retryAction),
          onRetryLoad: () => ref.invalidate(allTechnicianConflictsProvider),
          alreadyResolved: false,
          alreadyResolvedMessage: t(
            TechnicianKeys.technicianConflictAlreadyResolved,
          ),
          closeLabel: t(TechnicianKeys.close),
          itemTitle: itemTitle,
          subtitle: t(TechnicianKeys.technicianSyncConflictHint),
          vehicle: identity.vehicle,
          plate: identity.plate,
          changedLabel: t(TechnicianKeys.technicianConflictChanged),
          workshopTitle: t(TechnicianKeys.technicianConflictWorkshop),
          yoursTitle: t(TechnicianKeys.technicianConflictYours),
          fields: fields,
          workshopNote: t(TechnicianKeys.technicianConflictWorkshopNote),
          useWorkshopLabel: t(TechnicianKeys.technicianConflictUseWorkshop),
          laterLabel: t(TechnicianKeys.technicianConflictLater),
          onUseWorkshop: () => _useWorkshop(conflict, conflicts),
          onLater: onBack,
          resolving: _busy,
          resolveError: _error,
        );
      },
    );
  }

  String _humanizeItemCode(String code) {
    final cleaned = code.replaceAll('_', ' ').trim();
    if (cleaned.isEmpty) return 'Inspection item';
    return '${cleaned[0].toUpperCase()}${cleaned.substring(1)}';
  }
}
