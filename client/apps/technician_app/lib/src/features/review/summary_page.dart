import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/item_form_services.dart';
import 'package:technician_app/src/features/jobs/queue/jobs_queue_format.dart';
import 'package:technician_app/src/features/jobs/queue/queue_model.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';
import 'package:technician_app/src/reference_ui.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';
import 'package:uuid/uuid.dart';

import 'score_grade_block.dart';
import 'summary_derived.dart';
import 'summary_footer.dart';
import 'summary_header.dart';
import 'summary_evidence.dart';
import 'summary_issues.dart';
import 'summary_sections.dart';

part 'summary_actions.dart';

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

/// Torque sign-off gate for `/jobs/:id/summary` (T5).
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

  /// setState bridge for the actions extension (part file).
  void _setSummaryState(VoidCallback fn) => setState(fn);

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
    final resultRecords = ref.watch(enumsProvider('result')).asData?.value;
    final jobStatuses = ref.watch(statusesProvider('job')).asData?.value;

    final vehicle = job == null ? '' : queueVehicleLabel(job);
    final plate = (job?.vehiclePlate ?? '').trim();
    final reference = (job?.reference ?? '').trim();
    final customer = (job?.customerName ?? '').trim();
    final meta = [
      reference.isEmpty ? null : reference,
      customer.isEmpty ? null : customer,
    ].whereType<String>().join(' · ');
    final rtl = Directionality.of(context) == TextDirection.rtl;
    void onBack() => Navigator.of(context).maybePop();
    final header = SummaryHeader(
      vehicle: vehicle,
      plate: plate,
      meta: meta,
      leading: TorqueIconButton(
        key: const Key('summary-back'),
        icon: rtl ? Icons.arrow_forward : Icons.arrow_back,
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        onPressed: onBack,
      ),
    );

    return summaryAsync.when(
      loading: () => SummaryFrame(
        header: header,
        body: const SingleChildScrollView(
          padding: EdgeInsets.all(TorqueTokens.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TorqueSkeleton(height: 150),
              SizedBox(height: TorqueTokens.s16),
              TorqueSkeleton(height: 64),
              SizedBox(height: TorqueTokens.s8),
              TorqueSkeleton(height: 64),
              SizedBox(height: TorqueTokens.s8),
              TorqueSkeleton(height: 64),
            ],
          ),
        ),
      ),
      error: (error, _) => SummaryFrame(
        header: header,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: TorqueError(
              message: t(TechnicianKeys.genericError),
              retryLabel: t(TechnicianKeys.retryAction),
              onRetry: () =>
                  ref.invalidate(technicianSummaryProvider(widget.jobId)),
            ),
          ),
        ),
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

        final servedStatus = summary.status.trim();
        final reason = summaryReasonOf(
          canComplete: canComplete,
          readOnly: readOnly,
          inspectBlockers: inspectBlockers,
          syncRows: syncRows,
          conflicts: conflicts,
          signature: signature,
          language: language,
          conflictNote: t(TechnicianKeys.technicianSummaryConflictNote, {
            'count': conflicts.length,
          }),
          readOnlyStatusLabel: servedStatus.isEmpty
              ? null
              : referenceStatusCodeLabel(jobStatuses, servedStatus, strings: t),
        );
        final blockerReason = reason.message;
        final VoidCallback? blockerReasonTap = readOnly
            ? null
            : switch (reason.kind) {
                SummaryReasonKind.inspectBlocker => _openFor(
                  inspectBlockers.first,
                ),
                SummaryReasonKind.conflictList => () => _openSync(conflicts),
                SummaryReasonKind.syncBlocker => _openFor(syncRows.first),
                SummaryReasonKind.signature => _openSignature,
                SummaryReasonKind.none ||
                SummaryReasonKind.servedStatus => null,
              };

        final itemTitles = <String, String>{
          if (checklist != null)
            for (final item in checklist.items)
              item.itemCode: item.labelFor(language),
        };
        final resultLabels = <String, String>{};
        if (resultRecords != null) {
          for (final record in resultRecords) {
            final label = record.labelKey.isEmpty
                ? ''
                : t.raw(record.labelKey).trim();
            if (label.isNotEmpty) {
              resultLabels[record.code] = label;
            }
          }
        }
        final sections = checklist == null
            ? const <SummarySectionData>[]
            : summarySectionsOf(checklist);
        final issues = checklist == null
            ? const <SummaryIssueData>[]
            : summaryIssuesOf(checklist.items);
        final evidence = checklist == null
            ? const <Evidence>[]
            : allEvidenceOf(checklist.items);
        final showEmpty = checklist == null
            ? summary.itemsTotal == 0
            : checklist.items.isEmpty;
        final width = MediaQuery.sizeOf(context).width;
        final hPad = width < TorqueTokens.bpMedium
            ? TorqueTokens.s16
            : TorqueTokens.s24;

        return SummaryFrame(
          header: header,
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
                  maxWidth: SummaryHeader.maxWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!online) ...[
                      TorqueBanner(
                        key: const Key('summary-offline-banner'),
                        message: t(TechnicianKeys.offlineBanner),
                        tone: TorqueBannerTone.signal,
                      ),
                      const SizedBox(height: TorqueTokens.s12),
                    ],
                    ScoreGradeBlock(
                      key: const Key('summary-score-hero'),
                      score: summary.score,
                      gradeCode: summary.gradeCode,
                      label: t(TechnicianKeys.technicianSummaryGrade),
                      notGradedLabel: t(
                        TechnicianKeys.technicianSummaryNotGraded,
                      ),
                    ),
                    const SizedBox(height: TorqueTokens.s12),
                    TorqueProgress(
                      value: summary.itemsTotal == 0
                          ? 0
                          : summary.itemsAssessed / summary.itemsTotal,
                      segments: true,
                      // T6 A1: emerald accent fill; one segment per
                      // item so filled segments == assessed count.
                      segmentTotal: summary.itemsTotal == 0
                          ? TorqueProgress.segmentCount
                          : summary.itemsTotal,
                      fillColor: TorquePalette.accent,
                    ),
                    const SizedBox(height: TorqueTokens.s8),
                    ScoreItemsLine(
                      label: t(TechnicianKeys.technicianItemsAssessed, {
                        'done': summary.itemsAssessed,
                        'total': summary.itemsTotal,
                      }),
                    ),
                    if (summary.safetyCapApplied) ...[
                      const SizedBox(height: TorqueTokens.s12),
                      Wrap(
                        spacing: TorqueTokens.s8,
                        runSpacing: TorqueTokens.s4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          TorquePill(
                            key: const Key('summary-safety-cap'),
                            label: t(TechnicianKeys.technicianSummarySafetyCap),
                            tone: TorquePillTone.signal,
                          ),
                          if ((summary.safetyCapReason ?? '').trim().isNotEmpty)
                            Text(
                              summary.safetyCapReason!.trim(),
                              style: context.torque.type.meta.copyWith(
                                color: TorquePalette.muted,
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: TorqueTokens.s24),
                    if (showEmpty)
                      TorqueEmpty(
                        title: t(TechnicianKeys.technicianSummaryEmpty),
                        icon: Icons.assignment_outlined,
                      )
                    else ...[
                      if (sections.isNotEmpty) ...[
                        SummarySections(
                          sections: sections,
                          language: language,
                          readOnly: readOnly,
                          resultLabels: resultLabels,
                          onOpenItem: _openItem,
                        ),
                        const SizedBox(height: TorqueTokens.s12),
                      ],
                      SummaryIssues(
                        issues: issues,
                        warnings: warnings,
                        itemTitles: itemTitles,
                        language: language,
                        readOnly: readOnly,
                        onOpenItem: _openItem,
                      ),
                      if (issues.isNotEmpty || warnings.isNotEmpty)
                        const SizedBox(height: TorqueTokens.s24),
                      if (evidence.isNotEmpty)
                        SummaryEvidenceSection(
                          total: evidence.length,
                          onViewAll: () => showSummaryEvidenceList(
                            context,
                            evidence: evidence,
                            itemTitles: itemTitles,
                            loadBytes: (item) => evidenceBytesFor(ref, item),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          footer: SummaryFooter(
            primaryLabel: t(TechnicianKeys.technicianSignOff),
            onPrimary: canComplete ? _complete : null,
            completing: _completing && !readOnly,
            actionError: _error,
            blockerReason: blockerReason,
            onBlockerReasonTap: blockerReasonTap,
            openBoardLabel: t(TechnicianKeys.technicianOpenBoard),
            onOpenBoard: () => context.go('/jobs'),
          ),
        );
      },
    );
  }
}
