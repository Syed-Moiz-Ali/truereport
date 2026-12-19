import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_action_set.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_error_copy.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/review_finding_details.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

/// Workshop Admin Review & Decide ("The Bench") — renders inside
/// [WorkshopAdminShell] at `/workshop/jobs/:id/review` with no `Scaffold` of
/// its own.
class JobReviewPage extends ConsumerStatefulWidget {
  const JobReviewPage({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<JobReviewPage> createState() => _JobReviewPageState();
}

class _JobReviewPageState extends ConsumerState<JobReviewPage> {
  bool _busy = false;
  bool _busyIsReject = false;
  bool _consentBusy = false;
  String? _error;
  bool _errorIsConflict = false;

  void _backToRecord() {
    final router = GoRouter.maybeOf(context);
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    if (router != null) {
      router.go('/workshop/jobs/${widget.jobId}');
    }
  }

  void _goToRecord() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/workshop/jobs/${widget.jobId}');
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _reload() {
    setState(() {
      _error = null;
      _errorIsConflict = false;
    });
    ref.invalidate(cleanJobProvider(widget.jobId));
    ref.invalidate(jobReviewProvider(widget.jobId));
  }

  void _invalidateOnSuccess() {
    ref.invalidate(cleanJobProvider(widget.jobId));
    ref.invalidate(cleanJobsProvider);
    ref.invalidate(cleanJobCountsProvider);
    ref.invalidate(jobReviewProvider(widget.jobId));
    ref.invalidate(jobHistoryPageProvider);
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: WsPalette.ink,
      ),
    );
  }

  Future<void> _grantConsent(CleanJob job) async {
    final t = UiStrings.of(context);
    if (job.version == null) {
      setState(() => _error = t(WorkshopAdminKeys.jobsNoVersion));
      return;
    }
    setState(() {
      _consentBusy = true;
      _error = null;
      _errorIsConflict = false;
    });
    try {
      await ref
          .read(adminApiProvider)
          .updateJobConsent(job.id, consentGranted: true, version: job.version);
      if (!mounted) return;
      ref.invalidate(cleanJobProvider(widget.jobId));
      ref.invalidate(cleanJobsProvider);
      ref.invalidate(cleanJobCountsProvider);
      ref.invalidate(jobReviewProvider(widget.jobId));
      _toast(t(WorkshopAdminKeys.consentRecorded));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = jobErrorCopy(t, error);
        _errorIsConflict = _isConflict(error);
      });
    } finally {
      if (mounted) {
        setState(() => _consentBusy = false);
      }
    }
  }

  Future<void> _openApproveSheet(CleanJob job) async {
    final t = UiStrings.of(context);
    if (job.version == null) {
      setState(() => _error = t(WorkshopAdminKeys.jobsNoVersion));
      return;
    }
    final result = await showModalBottomSheet<_ApproveSheetResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _ApproveConfirmSheet(),
    );
    if (result == null || !result.confirmed || !mounted) return;
    await _submitApprove(job, note: result.note);
  }

  Future<void> _submitApprove(CleanJob job, {String? note}) async {
    final t = UiStrings.of(context);
    if (job.version == null) {
      setState(() => _error = t(WorkshopAdminKeys.jobsNoVersion));
      return;
    }
    setState(() {
      _busy = true;
      _busyIsReject = false;
      _error = null;
      _errorIsConflict = false;
    });
    try {
      await ref
          .read(adminApiProvider)
          .approveJob(widget.jobId, reason: note, version: job.version);
      if (!mounted) return;
      _invalidateOnSuccess();
      _toast(t(WorkshopAdminKeys.jobsApproved));
      _goToRecord();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = jobErrorCopy(t, error);
        _errorIsConflict = _isConflict(error);
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _openRejectSheet(CleanJob job, JobReview? review) async {
    final t = UiStrings.of(context);
    if (job.version == null) {
      setState(() => _error = t(WorkshopAdminKeys.jobsNoVersion));
      return;
    }
    final result = await showModalBottomSheet<_RejectSheetResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RejectConfirmSheet(
        findings: review?.findings ?? const <ReviewFinding>[],
      ),
    );
    if (result == null || !mounted) return;
    await _submitReject(job, result.reason, result.comments);
  }

  Future<void> _submitReject(
    CleanJob job,
    String reason,
    Map<String, String> itemComments,
  ) async {
    final t = UiStrings.of(context);
    if (job.version == null) {
      setState(() => _error = t(WorkshopAdminKeys.jobsNoVersion));
      return;
    }
    setState(() {
      _busy = true;
      _busyIsReject = true;
      _error = null;
      _errorIsConflict = false;
    });
    try {
      await ref
          .read(adminApiProvider)
          .rejectJob(
            widget.jobId,
            reason,
            version: job.version,
            itemComments: itemComments,
          );
      if (!mounted) return;
      _invalidateOnSuccess();
      _toast(t(WorkshopAdminKeys.jobsRejected));
      _goToRecord();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = jobErrorCopy(t, error);
        _errorIsConflict = _isConflict(error);
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final jobAsync = ref.watch(cleanJobProvider(widget.jobId));
    final reviewAsync = ref.watch(jobReviewProvider(widget.jobId));
    final statuses =
        ref.watch(statusesProvider('job')).value ?? const <ReferenceRecord>[];

    final job = jobAsync.value;
    final review = reviewAsync.value;
    final actions = job == null
        ? const <JobAction>[]
        : (review != null && review.allowedActions.isNotEmpty
              ? review.allowedActions
              : effectiveReviewActions(job, review: review));
    // gate-allow: codes - preference order over served actions, not taxonomy.
    final approveAction = jobActionFor(actions, const <String>[
      'APPROVE',
      'REVIEWAPPROVE',
    ]);
    final rejectAction = jobActionFor(actions, const <String>['REJECT']);
    final hasOutcomes = approveAction != null || rejectAction != null;
    final isPending = job?.status == 'PENDING_REVIEW';
    final canDecide = job != null && job.version != null && isPending && !_busy;

    final wide = MediaQuery.sizeOf(context).width >= WsBreakpoints.tablet;
    final showPhoneBar =
        !wide && job != null && isPending && hasOutcomes && review != null;

    final scrollBody = RefreshIndicator(
      color: WsPalette.accent,
      backgroundColor: WsPalette.card,
      onRefresh: () async {
        _reload();
        try {
          await ref.read(cleanJobProvider(widget.jobId).future);
        } catch (_) {
          // Error state renders inline.
        }
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: context.gutter.add(
              const EdgeInsetsDirectional.symmetric(vertical: 24),
            ),
            sliver: SliverToBoxAdapter(
              child: jobAsync.when(
                loading: () => const _ReviewSkeleton(),
                error: (error, _) => WsError(
                  key: const Key('review-load-error'),
                  message: jobErrorCopy(t, error),
                  retryLabel: t(WorkshopAdminKeys.retryAction),
                  onRetry: _reload,
                ),
                data: (loadedJob) => _ReviewBody(
                  job: loadedJob,
                  reviewAsync: reviewAsync,
                  statuses: statuses,
                  approveAction: approveAction,
                  rejectAction: rejectAction,
                  hasOutcomes: hasOutcomes,
                  canDecide: canDecide,
                  busy: _busy,
                  busyIsReject: _busyIsReject,
                  consentBusy: _consentBusy,
                  error: _error,
                  errorIsConflict: _errorIsConflict,
                  onBack: _backToRecord,
                  onReload: _reload,
                  onGrantConsent: () => _grantConsent(loadedJob),
                  onApprove: () => _openApproveSheet(loadedJob),
                  onReject: () => _openRejectSheet(loadedJob, review),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (!showPhoneBar) {
      return scrollBody;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: scrollBody),
        _PhoneDecisionBar(
          key: const Key('review-phone-bar'),
          approveLabel: approveAction == null
              ? null
              : t(WorkshopAdminKeys.jobsReviewApprove),
          rejectLabel: rejectAction == null
              ? null
              : t(WorkshopAdminKeys.jobsReviewReject),
          enabled: canDecide,
          busy: _busy,
          busyIsReject: _busyIsReject,
          onApprove: approveAction == null
              ? null
              : () => _openApproveSheet(job),
          onReject: rejectAction == null
              ? null
              : () => _openRejectSheet(job, review),
        ),
      ],
    );
  }
}

class _ReviewBody extends ConsumerWidget {
  const _ReviewBody({
    required this.job,
    required this.reviewAsync,
    required this.statuses,
    required this.approveAction,
    required this.rejectAction,
    required this.hasOutcomes,
    required this.canDecide,
    required this.busy,
    required this.busyIsReject,
    required this.consentBusy,
    required this.error,
    required this.errorIsConflict,
    required this.onBack,
    required this.onReload,
    required this.onGrantConsent,
    required this.onApprove,
    required this.onReject,
  });

  final CleanJob job;
  final AsyncValue<JobReview> reviewAsync;
  final List<ReferenceRecord> statuses;
  final JobAction? approveAction;
  final JobAction? rejectAction;
  final bool hasOutcomes;
  final bool canDecide;
  final bool busy;
  final bool busyIsReject;
  final bool consentBusy;
  final String? error;
  final bool errorIsConflict;
  final VoidCallback onBack;
  final VoidCallback onReload;
  final VoidCallback onGrantConsent;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final isPending = job.status == 'PENDING_REVIEW';
    final readOnly = !isPending || job.version == null || !hasOutcomes;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= WsBreakpoints.tablet;
        final mainColumn = _MainReviewColumn(
          job: job,
          reviewAsync: reviewAsync,
        );
        final sideColumn = _SideDecisionColumn(
          job: job,
          isPending: isPending,
          hasOutcomes: hasOutcomes,
          readOnly: readOnly,
          hasApprove: approveAction != null,
          hasReject: rejectAction != null,
          busy: busy,
          consentBusy: consentBusy,
          onBack: onBack,
          onReload: onReload,
          onGrantConsent: onGrantConsent,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _ReviewHeader(
              job: job,
              statuses: statuses,
              wide: wide,
              approveLabel: approveAction == null
                  ? null
                  : t(WorkshopAdminKeys.jobsReviewApprove),
              rejectLabel: rejectAction == null
                  ? null
                  : t(WorkshopAdminKeys.jobsReviewReject),
              canDecide: canDecide,
              busy: busy,
              busyIsReject: busyIsReject,
              onBack: onBack,
              onApprove: onApprove,
              onReject: onReject,
            ),
            if (error != null) ...[
              const SizedBox(height: 16),
              WsBanner(
                key: const Key('review-error-banner'),
                message: error!,
                tone: WsTone.danger,
                actionLabel: errorIsConflict
                    ? t(WorkshopAdminKeys.refresh)
                    : null,
                onAction: errorIsConflict ? onReload : null,
              ),
            ],
            if (job.version == null) ...[
              const SizedBox(height: 16),
              WsBanner(
                key: const Key('review-no-version-banner'),
                message: t(WorkshopAdminKeys.jobsNoVersion),
                tone: WsTone.warning,
                actionLabel: t(WorkshopAdminKeys.refresh),
                onAction: onReload,
              ),
            ],
            if (!isPending) ...[
              const SizedBox(height: 16),
              WsBanner(
                key: const Key('review-read-only-banner'),
                message: t(WorkshopAdminKeys.jobsNotEditable),
                tone: WsTone.warning,
              ),
            ] else if (!hasOutcomes) ...[
              const SizedBox(height: 16),
              WsBanner(
                key: const Key('review-no-outcomes-banner'),
                message: t(WorkshopAdminKeys.jobsReviewNoOutcomes),
                tone: WsTone.warning,
                actionLabel: t(WorkshopAdminKeys.commonBack),
                onAction: onBack,
              ),
            ],
            if (!job.consentGranted &&
                job.status != 'PUBLISHED' &&
                job.status != 'CANCELLED') ...[
              const SizedBox(height: 16),
              WsBanner(
                key: const Key('jobs-consent-bar'),
                message: t(WorkshopAdminKeys.consentPublicLink),
                tone: WsTone.warning,
              ),
            ],
            const SizedBox(height: 20),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 8, child: mainColumn),
                  const SizedBox(width: 20),
                  Expanded(flex: 4, child: sideColumn),
                ],
              )
            else ...[
              mainColumn,
              const SizedBox(height: 16),
              sideColumn,
            ],
          ],
        );
      },
    );
  }
}

class _ReviewHeader extends StatelessWidget {
  const _ReviewHeader({
    required this.job,
    required this.statuses,
    required this.wide,
    required this.approveLabel,
    required this.rejectLabel,
    required this.canDecide,
    required this.busy,
    required this.busyIsReject,
    required this.onBack,
    required this.onApprove,
    required this.onReject,
  });

  final CleanJob job;
  final List<ReferenceRecord> statuses;
  final bool wide;
  final String? approveLabel;
  final String? rejectLabel;
  final bool canDecide;
  final bool busy;
  final bool busyIsReject;
  final VoidCallback onBack;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final statusInfo = _resolveStatus(t, statuses, job.status);

    final identity = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WsIconButton(
          key: const Key('review-back'),
          icon: isRtl ? Icons.arrow_forward : Icons.arrow_back,
          semanticLabel: t(WorkshopAdminKeys.commonBack),
          onPressed: onBack,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  WsLtrText(
                    job.reference,
                    maxLines: 1,
                    overflow: TextOverflow.visible,
                    style: type.meta.copyWith(
                      color: WsPalette.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  WsPill(label: statusInfo.label, tone: statusInfo.tone),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                t(WorkshopAdminKeys.jobsRecordReviewAndDecide),
                style: type.page.copyWith(color: WsPalette.ink),
              ),
            ],
          ),
        ),
      ],
    );

    if (!wide) {
      return identity;
    }

    final hasActions = approveLabel != null || rejectLabel != null;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: identity),
        if (hasActions) ...[
          const SizedBox(width: 16),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (rejectLabel != null)
                WsButton(
                  key: const Key('jobs-reject-button'),
                  label: rejectLabel!,
                  variant: WsButtonVariant.dangerTonal,
                  loading: busy && busyIsReject,
                  onPressed: canDecide ? onReject : null,
                ),
              if (rejectLabel != null && approveLabel != null)
                const SizedBox(width: 10),
              if (approveLabel != null)
                WsButton(
                  key: const Key('jobs-approve-button'),
                  label: approveLabel!,
                  variant: WsButtonVariant.primary,
                  loading: busy && !busyIsReject,
                  onPressed: canDecide ? onApprove : null,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _MainReviewColumn extends ConsumerWidget {
  const _MainReviewColumn({required this.job, required this.reviewAsync});

  final CleanJob job;
  final AsyncValue<JobReview> reviewAsync;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final locale = Localizations.localeOf(context).toString();
    final resultStatuses =
        ref.watch(statusesProvider('finding_result')).value ??
        const <ReferenceRecord>[];

    return reviewAsync.when(
      loading: () => const WsSkeleton(lines: 5),
      error: (error, _) => WsError(
        message: jobErrorCopy(t, error),
        retryLabel: t(WorkshopAdminKeys.retryAction),
        onRetry: () => ref.invalidate(jobReviewProvider(job.id)),
      ),
      data: (review) {
        final assessedText = t(WorkshopAdminKeys.jobsRecordAssessed)
            .replaceAll(
              '{assessed}',
              wsCompactNumber(review.itemsAssessed, locale: locale),
            )
            .replaceAll(
              '{total}',
              wsCompactNumber(review.itemsTotal, locale: locale),
            );
        final safetyCap = (review.safetyCapPreview ?? '').trim();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            WsSurface(
              header: WsSectionHeader(
                title: t(WorkshopAdminKeys.jobsReviewTitle),
                subtitle: assessedText,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: review.scorePreview == null
                            ? Text(
                                t(WorkshopAdminKeys.jobsNotScored),
                                key: const Key('review-not-scored'),
                                style: context.wsType.section.copyWith(
                                  color: WsPalette.muted,
                                ),
                              )
                            : WsLtrText(
                                t(WorkshopAdminKeys.jobsRecordScore).replaceAll(
                                  '{score}',
                                  '${review.scorePreview!.round()}',
                                ),
                                key: const Key('review-score-value'),
                                style: context.wsType.heroNumber.copyWith(
                                  color: WsPalette.ink,
                                ),
                              ),
                      ),
                      if ((review.gradePreview ?? '').trim().isNotEmpty)
                        WsPill(
                          label: wsLtr(review.gradePreview!),
                          tone: WsTone.info,
                        ),
                    ],
                  ),
                  if (safetyCap.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    WsBanner(
                      key: const Key('review-safety-cap-banner'),
                      message:
                          '${t(WorkshopAdminKeys.jobsSafetyCapPreview)}: $safetyCap',
                      tone: WsTone.danger,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            WsSurface(
              header: WsSectionHeader(title: t(WorkshopAdminKeys.findings)),
              child: review.findings.isEmpty
                  ? Text(
                      t(WorkshopAdminKeys.jobsNoFindings),
                      style: context.wsType.body.copyWith(
                        color: WsPalette.muted,
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < review.findings.length; i++)
                          _ReviewFindingRow(
                            jobId: job.id,
                            finding: review.findings[i],
                            resultStatuses: resultStatuses,
                            showDivider: i < review.findings.length - 1,
                          ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _ReviewFindingRow extends StatelessWidget {
  const _ReviewFindingRow({
    required this.jobId,
    required this.finding,
    required this.resultStatuses,
    required this.showDivider,
  });

  final String jobId;
  final ReviewFinding finding;
  final List<ReferenceRecord> resultStatuses;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final locale = Localizations.localeOf(context).toString();
    final resultCode = finding.resultCode ?? '';
    final resultInfo = _resolveStatus(t, resultStatuses, resultCode);
    final photos = finding.evidencePhotos.length;
    final videos = finding.evidenceVideos.length;
    final documents = finding.evidenceDocuments.length;
    final photoLabel = t(
      photos == 1
          ? WorkshopAdminKeys.jobsRecordPhotoOne
          : WorkshopAdminKeys.jobsRecordPhotoMany,
    ).replaceAll('{count}', wsCompactNumber(photos, locale: locale));
    final videoLabel = t(
      videos == 1
          ? WorkshopAdminKeys.jobsRecordVideoOne
          : WorkshopAdminKeys.jobsRecordVideoMany,
    ).replaceAll('{count}', wsCompactNumber(videos, locale: locale));

    return WsRowTile(
      key: Key('review-finding-${finding.stableCode}'),
      showDivider: showDivider,
      onTap: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => WsSheet(
          title: finding.label,
          body: ReviewFindingDetails(jobId: jobId, finding: finding),
        ),
      ),
      title: Text(finding.label, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Wrap(
        spacing: 12,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (finding.score != null)
            WsLtrText(
              t(WorkshopAdminKeys.jobsRecordScore)
                  .replaceAll('{score}', '${finding.score}'),
              style: context.wsType.meta.copyWith(color: WsPalette.ink),
            ),
          if (photos > 0)
            _EvidenceCount(icon: Icons.photo_outlined, label: photoLabel),
          if (videos > 0)
            _EvidenceCount(icon: Icons.videocam_outlined, label: videoLabel),
          if (documents > 0)
            _EvidenceCount(
              icon: Icons.description_outlined,
              label: t(WorkshopAdminKeys.jobsRecordDocuments),
            ),
        ],
      ),
      trailing: resultCode.isEmpty
          ? null
          : WsPill(label: resultInfo.label, tone: resultInfo.tone),
    );
  }
}

class _SideDecisionColumn extends StatelessWidget {
  const _SideDecisionColumn({
    required this.job,
    required this.isPending,
    required this.hasOutcomes,
    required this.readOnly,
    required this.hasApprove,
    required this.hasReject,
    required this.busy,
    required this.consentBusy,
    required this.onBack,
    required this.onReload,
    required this.onGrantConsent,
  });

  final CleanJob job;
  final bool isPending;
  final bool hasOutcomes;
  final bool readOnly;
  final bool hasApprove;
  final bool hasReject;
  final bool busy;
  final bool consentBusy;
  final VoidCallback onBack;
  final VoidCallback onReload;
  final VoidCallback onGrantConsent;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;

    if (readOnly) {
      final message = !isPending
          ? t(WorkshopAdminKeys.jobsNotEditable)
          : (job.version == null
                ? t(WorkshopAdminKeys.jobsNoVersion)
                : t(WorkshopAdminKeys.jobsReviewNoOutcomes));
      return WsSurface(
        key: const Key('review-side-readonly'),
        header: WsSectionHeader(title: t(WorkshopAdminKeys.reviewAndFinalize)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, style: type.body.copyWith(color: WsPalette.muted)),
            const SizedBox(height: 16),
            WsButton(
              key: const Key('review-readonly-back'),
              label: job.version == null
                  ? t(WorkshopAdminKeys.refresh)
                  : t(WorkshopAdminKeys.commonBack),
              variant: WsButtonVariant.tonal,
              expand: true,
              onPressed: job.version == null ? onReload : onBack,
            ),
          ],
        ),
      );
    }

    return WsSurface(
      key: const Key('review-side-decision'),
      header: WsSectionHeader(title: t(WorkshopAdminKeys.reviewAndFinalize)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (hasApprove)
                WsPill(
                  key: const Key('review-outcome-pill-approve'),
                  label: t(WorkshopAdminKeys.jobsReviewApprove),
                  tone: WsTone.success,
                ),
              if (hasReject)
                WsPill(
                  key: const Key('review-outcome-pill-reject'),
                  label: t(WorkshopAdminKeys.jobsReviewReject),
                  tone: WsTone.danger,
                ),
            ],
          ),
          if (hasApprove) ...[
            const SizedBox(height: 14),
            Text(
              t(WorkshopAdminKeys.jobsReviewApprove),
              style: type.cardTitle.copyWith(color: WsPalette.ink),
            ),
            const SizedBox(height: 2),
            Text(
              t(WorkshopAdminKeys.jobsReviewApproveBody),
              style: type.meta.copyWith(color: WsPalette.muted),
            ),
          ],
          if (hasReject) ...[
            const SizedBox(height: 14),
            Text(
              t(WorkshopAdminKeys.jobsReviewReject),
              style: type.cardTitle.copyWith(color: WsPalette.ink),
            ),
            const SizedBox(height: 2),
            Text(
              t(WorkshopAdminKeys.jobsRejectHint),
              style: type.meta.copyWith(color: WsPalette.muted),
            ),
          ],
          const SizedBox(height: 16),
          Container(height: 1, color: WsPalette.border),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  t(WorkshopAdminKeys.consentPublicLink),
                  style: type.meta.copyWith(color: WsPalette.muted),
                ),
              ),
              const SizedBox(width: 8),
              WsPill(
                key: const Key('review-decision-consent-pill'),
                label: job.consentGranted
                    ? t(WorkshopAdminKeys.consentGranted)
                    : t(WorkshopAdminKeys.consentNotGranted),
                tone: job.consentGranted ? WsTone.success : WsTone.warning,
              ),
            ],
          ),
          if (!job.consentGranted &&
              job.status != 'PUBLISHED' &&
              job.status != 'CANCELLED') ...[
            const SizedBox(height: 12),
            WsButton(
              key: const Key('review-decision-record-consent'),
              label: t(WorkshopAdminKeys.jobsConsentGrant),
              variant: WsButtonVariant.tonal,
              loading: consentBusy,
              expand: true,
              onPressed: consentBusy || busy || job.version == null
                  ? null
                  : onGrantConsent,
            ),
          ],
        ],
      ),
    );
  }
}

class _PhoneDecisionBar extends StatelessWidget {
  const _PhoneDecisionBar({
    required this.approveLabel,
    required this.rejectLabel,
    required this.enabled,
    required this.busy,
    required this.busyIsReject,
    required this.onApprove,
    required this.onReject,
    super.key,
  });

  final String? approveLabel;
  final String? rejectLabel;
  final bool enabled;
  final bool busy;
  final bool busyIsReject;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 16,
        vertical: 10,
      ),
      decoration: const BoxDecoration(
        color: WsPalette.card,
        border: Border(top: BorderSide(color: WsPalette.border)),
        boxShadow: WsPalette.lift1,
      ),
      child: Row(
        children: [
          if (rejectLabel != null)
            Expanded(
              child: SizedBox(
                height: 52,
                child: WsButton(
                  key: const Key('jobs-reject-button'),
                  label: rejectLabel!,
                  variant: WsButtonVariant.dangerTonal,
                  loading: busy && busyIsReject,
                  expand: true,
                  onPressed: enabled ? onReject : null,
                ),
              ),
            ),
          if (rejectLabel != null && approveLabel != null)
            const SizedBox(width: 12),
          if (approveLabel != null)
            Expanded(
              child: SizedBox(
                height: 52,
                child: WsButton(
                  key: const Key('jobs-approve-button'),
                  label: approveLabel!,
                  variant: WsButtonVariant.primary,
                  loading: busy && !busyIsReject,
                  expand: true,
                  onPressed: enabled ? onApprove : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EvidenceCount extends StatelessWidget {
  const _EvidenceCount({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(child: Icon(icon, size: 15, color: WsPalette.muted)),
          const SizedBox(width: 4),
          ExcludeSemantics(
            child: Text(
              label,
              style: context.wsType.meta.copyWith(color: WsPalette.muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewSkeleton extends StatelessWidget {
  const _ReviewSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        WsSkeleton(lines: 2),
        SizedBox(height: 16),
        WsSkeleton(lines: 4),
        SizedBox(height: 16),
        WsSkeleton(lines: 5),
      ],
    );
  }
}

bool _isConflict(Object error) {
  if (error is AppFailure) {
    return error.code == 'JOB_VERSION_CONFLICT' ||
        error.code == 'VERSION_CONFLICT';
  }
  return error.toString().contains('VERSION_CONFLICT');
}

({String label, WsTone tone}) _resolveStatus(
  UiStrings t,
  List<ReferenceRecord> statuses,
  String code,
) {
  final record = referenceRecordFor(statuses, code);
  if (record != null) {
    final label =
        referenceLabelFor(record, strings: t) ??
        humanizeReferenceCode(record.code);
    return (label: label, tone: wsToneFromString(record.tone));
  }
  return (label: humanizeReferenceCode(code), tone: WsTone.neutral);
}

class _ApproveSheetResult {
  const _ApproveSheetResult({required this.confirmed, this.note});

  final bool confirmed;
  final String? note;
}

class _ApproveConfirmSheet extends StatefulWidget {
  const _ApproveConfirmSheet();

  @override
  State<_ApproveConfirmSheet> createState() => _ApproveConfirmSheetState();
}

class _ApproveConfirmSheetState extends State<_ApproveConfirmSheet> {
  final TextEditingController _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: WsSheet(
        title: t(WorkshopAdminKeys.jobsReviewApprove),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              t(WorkshopAdminKeys.jobsReviewApproveBody),
              style: context.wsType.body.copyWith(color: WsPalette.ink),
            ),
            const SizedBox(height: 16),
            WsField(
              key: const Key('review-approve-note-field'),
              controller: _noteController,
              label: t(WorkshopAdminKeys.jobsApproveReasonOptional),
            ),
          ],
        ),
        actions: Row(
          children: [
            Expanded(
              child: WsButton(
                label: t(WorkshopAdminKeys.cancel),
                variant: WsButtonVariant.ghost,
                onPressed: () =>
                    Navigator.of(context)
                        .pop(const _ApproveSheetResult(confirmed: false)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: WsButton(
                key: const Key('review-sheet-approve-confirm'),
                label: t(WorkshopAdminKeys.jobsReviewApprove),
                variant: WsButtonVariant.primary,
                onPressed: () {
                  final note = _noteController.text.trim();
                  Navigator.of(context).pop(
                    _ApproveSheetResult(
                      confirmed: true,
                      note: note.isEmpty ? null : note,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RejectSheetResult {
  const _RejectSheetResult({required this.reason, required this.comments});

  final String reason;
  final Map<String, String> comments;
}

class _RejectConfirmSheet extends StatefulWidget {
  const _RejectConfirmSheet({required this.findings});

  final List<ReviewFinding> findings;

  @override
  State<_RejectConfirmSheet> createState() => _RejectConfirmSheetState();
}

class _RejectConfirmSheetState extends State<_RejectConfirmSheet> {
  final TextEditingController _reasonController = TextEditingController();
  final FocusNode _sheetFocus = FocusNode();
  final Map<String, TextEditingController> _commentControllers =
      <String, TextEditingController>{};
  bool _reasonMissing = false;
  bool _showFeedback = false;

  @override
  void initState() {
    super.initState();
    for (final finding in widget.findings) {
      _commentControllers[finding.stableCode] = TextEditingController();
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _sheetFocus.dispose();
    for (final controller in _commentControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: WsSheet(
        title: t(WorkshopAdminKeys.jobsReviewReject),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            WsField(
              key: const Key('review-sheet-reason-field'),
              controller: _reasonController,
              focusNode: _sheetFocus,
              label: t(WorkshopAdminKeys.jobsRejectReason),
              helperText: t(WorkshopAdminKeys.jobsRejectHint),
              errorText: _reasonMissing
                  ? t(WorkshopAdminKeys.jobsReviewReasonRequired)
                  : null,
              onChanged: (_) {
                if (_reasonMissing) {
                  setState(() => _reasonMissing = false);
                }
              },
            ),
            if (widget.findings.isNotEmpty) ...[
              const SizedBox(height: 16),
              WsButton(
                key: const Key('review-sheet-feedback-toggle'),
                label: t(WorkshopAdminKeys.jobsItemChanges),
                icon: _showFeedback
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
                variant: WsButtonVariant.ghost,
                expand: true,
                onPressed: () => setState(() => _showFeedback = !_showFeedback),
              ),
              if (_showFeedback) ...[
                const SizedBox(height: 12),
                for (final finding in widget.findings) ...[
                  WsField(
                    key: Key('review-sheet-comment-${finding.stableCode}'),
                    controller: _commentControllers[finding.stableCode],
                    label: finding.label,
                    hintText: t(WorkshopAdminKeys.jobsReviewComment),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ],
          ],
        ),
        actions: Row(
          children: [
            Expanded(
              child: WsButton(
                label: t(WorkshopAdminKeys.cancel),
                variant: WsButtonVariant.ghost,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: WsButton(
                key: const Key('review-sheet-reject-submit'),
                label: t(WorkshopAdminKeys.jobsReviewReject),
                variant: WsButtonVariant.danger,
                onPressed: () {
                  final reason = _reasonController.text.trim();
                  if (reason.isEmpty) {
                    setState(() => _reasonMissing = true);
                    _sheetFocus.requestFocus();
                    return;
                  }
                  final comments = <String, String>{};
                  for (final entry in _commentControllers.entries) {
                    final text = entry.value.text.trim();
                    if (text.isNotEmpty) {
                      comments[entry.key] = text;
                    }
                  }
                  Navigator.of(
                    context,
                  ).pop(_RejectSheetResult(reason: reason, comments: comments));
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
