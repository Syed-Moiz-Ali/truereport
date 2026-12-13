import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/sync/conflict_chrome.dart';
import 'package:technician_app/src/features/sync/conflict_diff.dart';
import 'package:technician_app/src/features/sync/sync_diff.dart';
import 'package:technician_app/src/features/sync/sync_format.dart';
import 'package:technician_app/src/features/sync/sync_providers.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Torque conflict detail for `/sync/conflicts/:id` (T6): served
/// identity header, the parsed SERVER | YOURS diff, and only the
/// resolution outcomes the store actually implements — "Use server"
/// adopts the served payload locally; "Keep mine" re-queues the local
/// payload on the server revision. Both work offline.
class TechnicianConflictPage extends ConsumerStatefulWidget {
  const TechnicianConflictPage({required this.conflictId, super.key});

  final String conflictId;

  @override
  ConsumerState<TechnicianConflictPage> createState() =>
      _TechnicianConflictPageState();
}

class _TechnicianConflictPageState
    extends ConsumerState<TechnicianConflictPage> {
  ConflictChoice? _busyChoice;
  String? _error;
  ConflictChoice? _resolvedChoice;

  bool get _busy => _busyChoice != null;

  void _invalidateAfterResolve() {
    ref.invalidate(allTechnicianConflictsProvider);
    ref.invalidate(syncQueueStatusProvider);
    ref.invalidate(pendingOperationsProvider);
    ref.invalidate(technicianChecklistProvider);
    ref.invalidate(technicianSummaryProvider);
    ref.invalidate(technicianJobPageProvider);
  }

  Future<void> _useServer(SyncConflictRecord conflict) async {
    if (_busy) return;
    setState(() {
      _busyChoice = ConflictChoice.server;
      _error = null;
    });
    try {
      await ref
          .read(offlineStoreProvider)
          .resolveConflictUseServer(conflict.id);
      _invalidateAfterResolve();
      if (!mounted) return;
      setState(() {
        _busyChoice = null;
        _resolvedChoice = ConflictChoice.server;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _busyChoice = null;
        _error = UiStrings.of(context)(TechnicianKeys.commonActionFailed);
      });
    }
  }

  Future<void> _keepMine(SyncConflictRecord conflict) async {
    if (_busy) return;
    final t = UiStrings.of(context);
    setState(() {
      _busyChoice = ConflictChoice.mine;
      _error = null;
    });
    try {
      await ref.read(offlineStoreProvider).resolveConflictKeepMine(conflict.id);
      _invalidateAfterResolve();
      if (!mounted) return;
      setState(() {
        _busyChoice = null;
        _resolvedChoice = ConflictChoice.mine;
      });
    } on StateError {
      if (!mounted) return;
      setState(() {
        _busyChoice = null;
        _error = t(TechnicianKeys.technicianConflictCannotReapply);
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _busyChoice = null;
        _error = t(TechnicianKeys.commonActionFailed);
      });
    }
  }

  bool _keepMineAvailable(SyncConflictRecord conflict) {
    final raw = conflict.clientPayloadJson?.trim() ?? '';
    if (raw.isEmpty) return false;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return false;
      final resultCode = (decoded['resultCode'] as String?)?.trim() ?? '';
      return resultCode.isNotEmpty;
    } on Object {
      return false;
    }
  }

  void _backToSync() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/sync');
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
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final width = MediaQuery.sizeOf(context).width;
    final hPad = width < TorqueTokens.bpMedium
        ? TorqueTokens.s16
        : TorqueTokens.s24;

    if (_resolvedChoice != null) {
      return ConflictResolvedPanel(
        message: _resolvedChoice == ConflictChoice.server
            ? t(TechnicianKeys.technicianConflictResolvedServer)
            : t(TechnicianKeys.technicianConflictResolvedMine),
        onBackToSync: _backToSync,
      );
    }

    return conflictsAsync.when(
      loading: () => ConflictFrame(
        hPad: hPad,
        rtl: rtl,
        body: const SingleChildScrollView(
          padding: EdgeInsets.all(TorqueTokens.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TorqueSkeleton(height: 96),
              SizedBox(height: TorqueTokens.s16),
              TorqueSkeleton(height: 220),
            ],
          ),
        ),
      ),
      error: (error, _) => ConflictFrame(
        hPad: hPad,
        rtl: rtl,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: TorqueError(
              message: t(TechnicianKeys.genericError),
              retryLabel: t(TechnicianKeys.retryAction),
              onRetry: () => ref.invalidate(allTechnicianConflictsProvider),
            ),
          ),
        ),
      ),
      data: (conflicts) {
        final index = conflicts.indexWhere(
          (record) => record.id == widget.conflictId,
        );
        if (index == -1) {
          return ConflictResolvedPanel(
            message: t(TechnicianKeys.technicianConflictAlreadyResolved),
            onBackToSync: _backToSync,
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
            matchedItem?.labelFor(language).trim().isNotEmpty == true
            ? matchedItem!.labelFor(language).trim()
            : humanizeServedWords(conflict.itemCode);
        final identity = resolveHumanJobIdentity(job: job);
        final reference = job?.reference.trim() ?? '';
        final meta = [
          itemTitle,
          if (reference.isNotEmpty) reference,
        ].join(' · ');
        final fields = buildConflictDiff(
          t: t,
          language: language,
          clientJson: conflict.clientPayloadJson,
          serverJson: conflict.serverPayloadJson,
          item: matchedItem,
          results: results,
        );
        final keepMineAvailable = _keepMineAvailable(conflict);
        final detectedLabel = MaterialLocalizations.of(context)
            .formatShortDate(conflict.createdAt.toLocal());
        final counterLabel = syncConflictCounterLabel(
          t,
          index: index + 1,
          total: conflicts.length,
        );

        return ConflictFrame(
          hPad: hPad,
          rtl: rtl,
          title: identity.vehicle,
          plate: identity.plate,
          meta: meta,
          body: SingleChildScrollView(
            padding: EdgeInsetsDirectional.fromSTEB(
              hPad,
              TorqueTokens.s16,
              hPad,
              TorqueTokens.s24,
            ),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: ConflictFrame.maxWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      t(TechnicianKeys.technicianSyncConflictHint),
                      style: context.torque.type.body.copyWith(
                        color: TorquePalette.muted,
                      ),
                    ),
                    const SizedBox(height: TorqueTokens.s4),
                    Text(
                      counterLabel,
                      style: context.torque.type.meta
                          .copyWith(color: TorquePalette.muted)
                          .tabular(),
                    ),
                    const SizedBox(height: TorqueTokens.s16),
                    ConflictDiffCard(
                      fields: fields,
                      serverTitle: t(TechnicianKeys.technicianConflictServer),
                      yoursTitle: t(TechnicianKeys.technicianConflictYours),
                      changedLabel: t(
                        TechnicianKeys.technicianConflictChangedCount,
                        <String, Object?>{
                          'count':
                              '${fields.where((f) => f.changed).length}',
                        },
                      ),
                    ),
                    const SizedBox(height: TorqueTokens.s12),
                    Text(
                      '${t(TechnicianKeys.technicianConflictChanged)} · '
                      '$detectedLabel',
                      style: context.torque.type.meta.copyWith(
                        color: TorquePalette.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          footer: ConflictFooter(
            error: _error,
            keepMineAvailable: keepMineAvailable,
            busyChoice: _busyChoice,
            onUseServer: () => _useServer(conflict),
            onKeepMine: () => _keepMine(conflict),
          ),
        );
      },
    );
  }
}
