import 'dart:convert';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/sync/conflict_view.dart';
import 'package:technician_app/src/features/sync/sync_format.dart';
import 'package:technician_app/src/features/sync/sync_providers.dart';
import 'package:technician_app/src/inspection_models.dart';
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

  Future<void> _finishResolution(
    SyncConflictRecord conflict,
    List<SyncConflictRecord> allConflicts,
    String snackMessage,
  ) async {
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
    showAppSnackBar(context, message: snackMessage);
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
  }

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
      await _finishResolution(
        conflict,
        allConflicts,
        t(TechnicianKeys.technicianConflictReloaded),
      );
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

  Future<Map<String, dynamic>?> _loadLocalAssessmentMap(
    SyncConflictRecord conflict,
  ) async {
    try {
      final raw = conflict.clientPayloadJson;
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final map = Map<String, dynamic>.from(decoded);
          if (_hasAssessmentFields(map)) {
            return map;
          }
        }
      }
    } on FormatException {
      // Fall through to queued sync operation lookup.
    }
    final ops = await ref
        .read(offlineStoreProvider)
        .pendingOperations(jobId: conflict.jobId);
    for (final op in ops) {
      if (op.id == 'assessment-clean-${conflict.jobId}-${conflict.itemCode}' ||
          (op.type == 'assessment_clean' &&
              op.payload['itemCode'] == conflict.itemCode)) {
        final mutation = op.payload['mutation'];
        if (mutation is Map) {
          final map = Map<String, dynamic>.from(mutation);
          if (_hasAssessmentFields(map)) {
            return map;
          }
        }
      }
    }
    return null;
  }

  bool _hasAssessmentFields(Map<String, dynamic> map) {
    final resultCode = map['resultCode'] as String?;
    return resultCode != null && resultCode.trim().isNotEmpty;
  }

  AssessmentRequest _buildAssessmentRequest(
    Map<String, dynamic> map, {
    required int baseVersion,
    required int fallbackClientRevision,
  }) {
    final issueValues = (map['issueValues'] is List
            ? map['issueValues'] as List
            : const [])
        .whereType<Map>()
        .map((m) => IssueValue.fromJson(Map<String, dynamic>.from(m)))
        .toList(growable: false);
    final measurements = (map['measurements'] is List
            ? map['measurements'] as List
            : const [])
        .whereType<Map>()
        .map((m) => Measurement.fromJson(Map<String, dynamic>.from(m)))
        .toList(growable: false);
    return AssessmentRequest(
      baseVersion: baseVersion,
      clientRevision:
          (map['clientRevision'] as num?)?.toInt() ?? fallbackClientRevision,
      resultCode: map['resultCode'] as String,
      score: (map['score'] as num?)?.toInt(),
      severityCode: map['severityCode'] as String?,
      notesEn: map['notesEn'] as String?,
      notesAr: map['notesAr'] as String?,
      reasonCode: map['reasonCode'] as String?,
      issueValues: issueValues,
      measurements: measurements,
    );
  }

  bool _isConflictFailure(AppFailure error) =>
      error.statusCode == 409 ||
      error.code.contains('CONFLICT') ||
      error.code.contains('VERSION');

  Future<void> _keepMine(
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
      final localMap = await _loadLocalAssessmentMap(conflict);
      if (localMap == null) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _error = t(TechnicianKeys.technicianConflictCannotReapply);
        });
        return;
      }

      final api = ref.read(technicianApiProvider);
      final idemKey =
          'keep-${conflict.id}-${DateTime.now().millisecondsSinceEpoch}';
      Assessment saved;
      try {
        saved = await api.saveAssessment(
          conflict.jobId,
          conflict.itemCode,
          _buildAssessmentRequest(
            localMap,
            baseVersion: conflict.serverRevision,
            fallbackClientRevision: conflict.clientRevision,
          ),
          idempotencyKey: idemKey,
        );
      } on AppFailure catch (error) {
        if (!_isConflictFailure(error)) rethrow;
        final checklist = await api.cleanChecklist(conflict.jobId);
        final latestVersion =
            checklist.item(conflict.itemCode)?.assessment?.version ??
            (conflict.serverRevision + 1);
        try {
          saved = await api.saveAssessment(
            conflict.jobId,
            conflict.itemCode,
            _buildAssessmentRequest(
              localMap,
              baseVersion: latestVersion,
              fallbackClientRevision: conflict.clientRevision,
            ),
            idempotencyKey: '$idemKey-r1',
          );
        } on AppFailure catch (retryError) {
          if (_isConflictFailure(retryError)) {
            if (!mounted) return;
            setState(() {
              _busy = false;
              _error = t(TechnicianKeys.technicianConflictChangedAgain);
            });
            return;
          }
          rethrow;
        }
      }

      final store = ref.read(offlineStoreProvider);
      await store.markCleanAssessmentReceived(
        jobId: conflict.jobId,
        itemCode: conflict.itemCode,
        assessment: saved.toJson(),
      );
      await store.resolveConflict(conflict.id);
      await _finishResolution(
        conflict,
        allConflicts,
        t(TechnicianKeys.technicianConflictKept),
      );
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
    final online = ref.watch(connectivityProvider).value ?? true;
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
          keepMineNote: t(TechnicianKeys.technicianConflictKeepMineNote),
          useWorkshopLabel: t(TechnicianKeys.technicianConflictUseWorkshop),
          keepMineLabel: t(TechnicianKeys.technicianConflictKeepMine),
          laterLabel: t(TechnicianKeys.technicianConflictLater),
          offline: !online,
          onUseWorkshop: () => _useWorkshop(conflict, conflicts),
          onKeepMine: () => _keepMine(conflict, conflicts),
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
