import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/jobs/queue/jobs_queue_format.dart';
import 'package:technician_app/src/features/jobs/queue/queue_model.dart';
import 'package:technician_app/src/features/review/summary_view.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:uuid/uuid.dart';

final technicianConflictsProvider = FutureProvider.autoDispose
    .family<List<SyncConflictRecord>, String>((ref, jobId) {
      return ref.watch(offlineStoreProvider).openConflicts(jobId: jobId);
    });

/// Pure completion gate: a summary blocker or an open conflict always wins.
@visibleForTesting
bool technicianCanComplete({
  required bool completing,
  required List<Blocker> blockers,
  required int conflicts,
  required int itemsTotal,
}) => !completing && blockers.isEmpty && conflicts == 0 && itemsTotal > 0;

/// Where a blocker sends the technician. Kept pure so the routing contract is
/// pinned without booting a router.
@visibleForTesting
String? technicianBlockerRoute(String jobId, Blocker blocker) {
  if (blocker.code == 'SIGNATURE_MISSING') {
    return '/jobs/$jobId/signature';
  }
  if (blocker.code == 'SYNC_CONFLICT') {
    return '/sync';
  }
  final itemCode = blocker.itemCode;
  if (itemCode == null || itemCode.isEmpty) {
    return null;
  }
  return '/jobs/$jobId/items/${Uri.encodeComponent(itemCode)}';
}

/// Pit Lane sign-off gate for `/jobs/:id/summary`.
class TechnicianSummaryPage extends ConsumerStatefulWidget {
  const TechnicianSummaryPage({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<TechnicianSummaryPage> createState() =>
      _TechnicianSummaryPageState();
}

class _TechnicianSummaryPageState extends ConsumerState<TechnicianSummaryPage> {
  bool _completing = false;
  final _completionKey = const Uuid().v7();
  String? _error;
  List<Blocker> _completeBlockers = const [];

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final summaryAsync = ref.watch(technicianSummaryProvider(widget.jobId));
    final reviewAsync = ref.watch(technicianReviewProvider(widget.jobId));
    final conflictsAsync = ref.watch(technicianConflictsProvider(widget.jobId));
    final checklist = ref
        .watch(technicianChecklistProvider(widget.jobId))
        .asData
        ?.value;
    final job = ref
        .watch(technicianJobSummaryProvider(widget.jobId))
        .asData
        ?.value;
    final online = ref.watch(connectivityProvider).value ?? true;
    final readOnly = job == null ? true : verbFor(job) == QueueVerb.view;

    final vehicle = job == null ? '' : queueVehicleLabel(job);
    final plate = (job?.vehiclePlate ?? '').trim();
    final reference = (job?.reference ?? '').trim();
    final backTooltip = MaterialLocalizations.of(context).backButtonTooltip;
    void onBack() => Navigator.of(context).maybePop();

    return summaryAsync.when(
      loading: () => SummaryView(
        title: t(TechnicianKeys.technicianJobSummary),
        backTooltip: backTooltip,
        onBack: onBack,
        loading: true,
        onRetryLoad: () =>
            ref.invalidate(technicianSummaryProvider(widget.jobId)),
        retryLabel: t(TechnicianKeys.retryAction),
        errorTitle: t(TechnicianKeys.error),
        errorBody: t(TechnicianKeys.genericError),
        vehicle: vehicle,
        plate: plate,
        reference: reference,
        draftScoreLabel: t(TechnicianKeys.technicianSummaryDraftScore),
        score: null,
        gradeLabel: t(TechnicianKeys.technicianSummaryNotGraded),
        safetyCapApplied: false,
        safetyCapLabel: t(TechnicianKeys.technicianSummarySafetyCap),
        safetyCapReason: null,
        itemsAssessed: 0,
        itemsTotal: 0,
        itemsProgressLabel: '',
        blockersTitle: '',
        blockers: const [],
        fixLabel: t(TechnicianKeys.technicianSummaryFix),
        warningsTitle: '',
        warnings: const [],
        conflictsCount: 0,
        conflictMessage: '',
        readyMessage: '',
        receiptEntries: const [],
        primaryLabel: t(TechnicianKeys.commonBack),
        onPrimary: onBack,
      ),
      error: (error, _) => SummaryView(
        title: t(TechnicianKeys.technicianJobSummary),
        backTooltip: backTooltip,
        onBack: onBack,
        loading: false,
        hasLoadError: true,
        onRetryLoad: () =>
            ref.invalidate(technicianSummaryProvider(widget.jobId)),
        retryLabel: t(TechnicianKeys.retryAction),
        errorTitle: t(TechnicianKeys.error),
        errorBody: t(TechnicianKeys.genericError),
        vehicle: vehicle,
        plate: plate,
        reference: reference,
        draftScoreLabel: t(TechnicianKeys.technicianSummaryDraftScore),
        score: null,
        gradeLabel: t(TechnicianKeys.technicianSummaryNotGraded),
        safetyCapApplied: false,
        safetyCapLabel: t(TechnicianKeys.technicianSummarySafetyCap),
        safetyCapReason: null,
        itemsAssessed: 0,
        itemsTotal: 0,
        itemsProgressLabel: '',
        blockersTitle: '',
        blockers: const [],
        fixLabel: t(TechnicianKeys.technicianSummaryFix),
        warningsTitle: '',
        warnings: const [],
        conflictsCount: 0,
        conflictMessage: '',
        readyMessage: '',
        receiptEntries: const [],
        primaryLabel: t(TechnicianKeys.commonBack),
        onPrimary: onBack,
      ),
      data: (summary) {
        final review = reviewAsync.asData?.value;
        final conflicts =
            conflictsAsync.asData?.value ?? const <SyncConflictRecord>[];
        final blockers = _merge(
          summary.blockers,
          review?.blockers ?? const [],
          _completeBlockers,
        );
        final warnings = _merge(
          summary.warnings,
          review?.warnings ?? const [],
          const [],
        );
        final canComplete =
            !readOnly &&
            technicianCanComplete(
              completing: _completing,
              blockers: blockers,
              conflicts: conflicts.length,
              itemsTotal: summary.itemsTotal,
            );
        final signature = _signatureBlocker(blockers);
        final inspectBlockers = [
          for (final blocker in blockers)
            if (!_isSignature(blocker) &&
                !_isSync(blocker) &&
                blocker.itemCode != null &&
                blocker.itemCode!.isNotEmpty)
              blocker,
        ];
        final syncRows = [
          for (final blocker in blockers)
            if (!_isSignature(blocker) &&
                (blocker.itemCode == null || blocker.itemCode!.isEmpty))
              blocker,
        ];
        final ordered = <Blocker>[
          ...inspectBlockers,
          if (conflicts.isEmpty) ...syncRows,
        ];
        if (signature != null) {
          ordered.add(signature);
        }
        final hasSyncIssue = conflicts.isNotEmpty || syncRows.isNotEmpty;

        final String primaryLabel;
        final VoidCallback? primaryAction;
        if (readOnly) {
          primaryLabel = t(TechnicianKeys.commonBack);
          primaryAction = onBack;
        } else if (canComplete) {
          primaryLabel = t(TechnicianKeys.technicianSummaryComplete);
          primaryAction = _complete;
        } else if (inspectBlockers.isNotEmpty) {
          primaryLabel = inspectBlockers.length == 1
              ? t(TechnicianKeys.technicianSummaryFixOneItem)
              : t(TechnicianKeys.technicianSummaryFixItems, {
                  'count': inspectBlockers.length,
                });
          primaryAction = () => _openBlocker(inspectBlockers.first);
        } else if (hasSyncIssue) {
          primaryLabel = t(TechnicianKeys.technicianSummaryResolveConflict);
          primaryAction = () => _openSync(conflicts);
        } else if (signature != null) {
          primaryLabel = t(TechnicianKeys.technicianSummaryAddSignature);
          primaryAction = _openSignature;
        } else {
          primaryLabel = t(TechnicianKeys.technicianSummaryComplete);
          primaryAction = null;
        }

        final gradeCode = (summary.gradeCode ?? '').trim();
        final gradeText = gradeCode.isEmpty
            ? t(TechnicianKeys.technicianSummaryNotGraded)
            : '${t(TechnicianKeys.technicianSummaryGrade)} $gradeCode';

        final itemTitles = <String, String>{
          if (checklist != null)
            for (final item in checklist.items)
              item.itemCode: item.labelFor(language),
        };

        String? subtitleFor(Blocker entry) {
          final code = entry.itemCode;
          if (code == null || code.isEmpty) {
            return null;
          }
          final label = itemTitles[code];
          if (label == null || label.trim().isEmpty) {
            return null;
          }
          return label;
        }

        final warningsTitle = warnings.isEmpty
            ? ''
            : '${t(TechnicianKeys.technicianWarningsTitle)} · ${warnings.length}';

        final receiptEntries = <SummaryReceiptEntry>[
          if (reference.isNotEmpty)
            SummaryReceiptEntry(
              label: t(TechnicianKeys.technicianSummaryJobReference),
              value: reference,
              ltr: true,
            ),
          if (vehicle.isNotEmpty)
            SummaryReceiptEntry(
              label: t(TechnicianKeys.technicianSummaryVehicle),
              value: vehicle,
              ltr: true,
            ),
          if (plate.isNotEmpty)
            SummaryReceiptEntry(
              label: t(TechnicianKeys.technicianSummaryPlate),
              value: plate,
              ltr: true,
            ),
          SummaryReceiptEntry(
            label: t(TechnicianKeys.technicianSummaryItems),
            value: t(TechnicianKeys.technicianItemsAssessed, {
              'done': summary.itemsAssessed,
              'total': summary.itemsTotal,
            }),
          ),
          SummaryReceiptEntry(
            label: t(TechnicianKeys.technicianSummaryDraftScore),
            value: summary.score != null ? '${summary.score}' : '—',
            ltr: true,
          ),
          SummaryReceiptEntry(
            label: t(TechnicianKeys.technicianSummaryGrade),
            value: gradeCode.isEmpty
                ? t(TechnicianKeys.technicianSummaryNotGraded)
                : gradeCode,
          ),
        ];

        return SummaryView(
          title: t(TechnicianKeys.technicianJobSummary),
          backTooltip: backTooltip,
          onBack: onBack,
          loading: false,
          onRetryLoad: () =>
              ref.invalidate(technicianSummaryProvider(widget.jobId)),
          retryLabel: t(TechnicianKeys.retryAction),
          errorTitle: t(TechnicianKeys.error),
          errorBody: t(TechnicianKeys.genericError),
          vehicle: vehicle,
          plate: plate,
          reference: reference,
          draftScoreLabel: t(TechnicianKeys.technicianSummaryDraftScore),
          score: summary.score,
          gradeLabel: gradeText,
          safetyCapApplied: summary.safetyCapApplied,
          safetyCapLabel: t(TechnicianKeys.technicianSummarySafetyCap),
          safetyCapReason: summary.safetyCapReason,
          itemsAssessed: summary.itemsAssessed,
          itemsTotal: summary.itemsTotal,
          itemsProgressLabel: t(TechnicianKeys.technicianQueueItems, {
            'done': summary.itemsAssessed,
            'total': summary.itemsTotal,
          }),
          blockersTitle: t(TechnicianKeys.technicianBlockersToResolve, {
            'count': ordered.length,
          }),
          blockers: [
            for (final blocker in ordered)
              SummaryBlockerItem(
                kind: _kindFor(blocker, signature),
                title: blocker.messageFor(language),
                subtitle: subtitleFor(blocker),
                onTap: readOnly ? null : _openFor(blocker),
              ),
          ],
          fixLabel: t(TechnicianKeys.technicianSummaryFix),
          warningsTitle: warningsTitle,
          warnings: [
            for (final warning in warnings)
              SummaryWarningItem(
                title: warning.messageFor(language),
                subtitle: subtitleFor(warning),
              ),
          ],
          conflictsCount: conflicts.length,
          conflictMessage: t(TechnicianKeys.technicianSummaryConflictNote, {
            'count': conflicts.length,
          }),
          readyMessage: t(TechnicianKeys.technicianSummaryReady, {
            'total': summary.itemsTotal,
          }),
          receiptEntries: receiptEntries,
          primaryLabel: primaryLabel,
          onPrimary: primaryAction,
          completing: _completing && !readOnly,
          readOnly: readOnly,
          offlineMessage: online ? null : t(TechnicianKeys.offlineBanner),
          actionError: _error,
        );
      },
    );
  }

  SummaryBlockerKind _kindFor(Blocker blocker, Blocker? signature) {
    if (identical(blocker, signature)) {
      return SummaryBlockerKind.signature;
    }
    if (_isSync(blocker)) {
      return SummaryBlockerKind.conflict;
    }
    return SummaryBlockerKind.item;
  }

  VoidCallback? _openFor(Blocker blocker) {
    if (technicianBlockerRoute(widget.jobId, blocker) == null) {
      return null;
    }
    return () => _openBlocker(blocker);
  }

  bool _isSignature(Blocker blocker) => blocker.code == 'SIGNATURE_MISSING';

  bool _isSync(Blocker blocker) => blocker.code == 'SYNC_CONFLICT';

  Blocker? _signatureBlocker(List<Blocker> blockers) {
    for (final blocker in blockers) {
      if (_isSignature(blocker)) {
        return blocker;
      }
    }
    return null;
  }

  Future<void> _openSync(List<SyncConflictRecord> conflicts) async {
    final conflictId = conflicts.firstOrNull?.id.trim() ?? '';
    final route = conflictId.isNotEmpty
        ? '/sync/conflicts/${Uri.encodeComponent(conflictId)}'
        : '/sync';
    await context.push(route);
    if (!mounted) return;
    ref.invalidate(technicianConflictsProvider(widget.jobId));
    ref.invalidate(technicianChecklistProvider(widget.jobId));
    ref.invalidate(technicianSummaryProvider(widget.jobId));
    ref.invalidate(technicianReviewProvider(widget.jobId));
  }

  Future<void> _openSignature() async {
    await context.push('/jobs/${widget.jobId}/signature');
    if (!mounted) return;
    ref.invalidate(technicianSummaryProvider(widget.jobId));
    ref.invalidate(technicianReviewProvider(widget.jobId));
  }

  List<Blocker> _merge(List<Blocker> a, List<Blocker> b, List<Blocker> c) {
    final seen = <String>{};
    final merged = <Blocker>[];
    for (final blocker in [...a, ...b, ...c]) {
      final key = switch (blocker.code) {
        'SIGNATURE_MISSING' || 'SYNC_CONFLICT' => blocker.code,
        _ => '${blocker.code}|${blocker.itemCode}',
      };
      if (seen.add(key)) {
        merged.add(blocker);
      }
    }
    return merged;
  }

  Future<void> _openBlocker(Blocker blocker) async {
    final route = technicianBlockerRoute(widget.jobId, blocker);
    if (route == null) {
      return;
    }
    await context.push(route);
    if (!mounted) {
      return;
    }
    ref.invalidate(technicianSummaryProvider(widget.jobId));
    ref.invalidate(technicianReviewProvider(widget.jobId));
    ref.invalidate(technicianChecklistProvider(widget.jobId));
  }

  Future<void> _complete() async {
    if (_completing) return;
    final t = UiStrings.of(context);
    setState(() {
      _completing = true;
      _error = null;
    });
    try {
      final fresh = await ref.read(technicianApiProvider).summary(widget.jobId);
      if (!mounted) {
        return;
      }
      if (fresh.blockers.isNotEmpty) {
        setState(() {
          _completing = false;
          _completeBlockers = fresh.blockers;
          _error = t(TechnicianKeys.technicianCompleteBlocked);
        });
        return;
      }
      final request = CompleteRequest(
        clientRevision: DateTime.now().millisecondsSinceEpoch,
      );
      final result = await ref
          .read(technicianApiProvider)
          .completeJob(
            widget.jobId,
            request,
            idempotencyKey: _completionKey,
          );
      if (!mounted) {
        return;
      }
      if (result.blockers.isNotEmpty) {
        setState(() {
          _completing = false;
          _completeBlockers = result.blockers;
          _error = t(TechnicianKeys.technicianCompleteBlocked);
        });
        return;
      }
      ref.invalidate(technicianSummaryProvider(widget.jobId));
      ref.invalidate(technicianReviewProvider(widget.jobId));
      ref.invalidate(technicianJobSummaryProvider(widget.jobId));
      ref.invalidate(technicianJobPageProvider);
      setState(() => _completing = false);
      context.go('/jobs/${widget.jobId}/completed');
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      final fields = ApiFieldError.fromFailure(error);
      if (fields.isNotEmpty) {
        setState(() {
          _completing = false;
          _completeBlockers = fields
              .map(
                (value) => Blocker(
                  code: value.code,
                  itemCode: value.field == value.code ? null : value.field,
                  messageEn: value.messageEn,
                  messageAr: value.messageAr,
                ),
              )
              .toList(growable: false);
          _error = t(TechnicianKeys.technicianCompleteBlocked);
        });
        return;
      }
      setState(() {
        _completing = false;
        _error = t(TechnicianKeys.commonActionFailed);
      });
    }
  }
}
