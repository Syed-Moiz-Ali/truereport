import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/queue/jobs_queue_actions.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_action_set.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_back.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_error_copy.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_source.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/review_finding_details.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';
import 'package:workshop_admin_app/src/workshop_clock.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

/// Workshop Admin Job Record ("The Bench") — renders inside [WorkshopAdminShell]
/// with no `Scaffold` of its own.
class JobRecordPage extends ConsumerStatefulWidget {
  const JobRecordPage({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<JobRecordPage> createState() => _JobRecordPageState();
}

class _JobRecordPageState extends ConsumerState<JobRecordPage> {
  String? _banner;

  void _refresh() {
    setState(() => _banner = null);
    ref.invalidate(cleanJobProvider(widget.jobId));
    ref.invalidate(jobReviewProvider(widget.jobId));
    ref.invalidate(jobAssignmentsProvider(widget.jobId));
    ref.invalidate(jobSubmissionsProvider(widget.jobId));
    ref.invalidate(jobHistoryPageProvider);
    ref.invalidate(jobDocumentsProvider(widget.jobId));
    ref.invalidate(publicLinkProvider(widget.jobId));
    ref.invalidate(reportProvider(widget.jobId));
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final jobAsync = ref.watch(cleanJobProvider(widget.jobId));
    final reviewAsync = ref.watch(jobReviewProvider(widget.jobId));
    final statuses =
        ref.watch(statusesProvider('job')).value ?? const <ReferenceRecord>[];

    final actions = JobsQueueActions(
      context: context,
      ref: ref,
      onRefresh: _refresh,
      onConflict: (message) => setState(() => _banner = message),
    );

    return RefreshIndicator(
      color: WsPalette.accent,
      backgroundColor: WsPalette.card,
      onRefresh: () async {
        _refresh();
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
                loading: () => const _RecordSkeleton(),
                error: (error, _) {
                  final isNotFound =
                      jobErrorCopy(t, error) ==
                      t(WorkshopAdminKeys.jobsNotFound);
                  if (isNotFound) {
                    return WsEmpty(
                      icon: Icons.search_off_outlined,
                      title: t(WorkshopAdminKeys.jobsNotFound),
                      action: WsButton(
                        key: const Key('record-not-found-back'),
                        label: t(WorkshopAdminKeys.jobsRecordBackToJobs),
                        onPressed: () => backToJobs(context),
                      ),
                    );
                  }
                  return WsError(
                    message: t(WorkshopAdminKeys.commonLoadFailed),
                    retryLabel: t(WorkshopAdminKeys.retryAction),
                    onRetry: _refresh,
                  );
                },
                data: (job) => _RecordBody(
                  job: job,
                  reviewAsync: reviewAsync,
                  statuses: statuses,
                  actions: actions,
                  banner: _banner,
                  onDismissBanner: () => setState(() => _banner = null),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordBody extends StatelessWidget {
  const _RecordBody({
    required this.job,
    required this.reviewAsync,
    required this.statuses,
    required this.actions,
    required this.banner,
    required this.onDismissBanner,
  });

  final CleanJob job;
  final AsyncValue<JobReview> reviewAsync;
  final List<ReferenceRecord> statuses;
  final JobsQueueActions actions;
  final String? banner;
  final VoidCallback onDismissBanner;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final review = reviewAsync.value;
    final resolvedActions = _mergeActions(
      effectiveDetailActions(job),
      review?.allowedActions ?? const <JobAction>[],
    );
    final primary = _resolvePrimaryAction(t, job, resolvedActions, actions);
    final overflow = resolvedActions
        .where((a) {
          final code = normalizedJobActionCode(a.code);
          if (!isHandledJobAction(code)) return false;
          if (code == 'OPEN_JOB' || code == 'VIEW') return false;
          return primary == null || !primary.consumedCodes.contains(code);
        })
        .toList(growable: false);

    final isRejectedOrCancelled =
        job.status == 'REJECTED' || job.status == 'CANCELLED';
    final duplicateVin = job.warnings.contains('DUPLICATE_VIN');
    final sideColumn = _SideColumn(job: job, statuses: statuses);
    final mainColumn = _MainColumn(
      key: const Key('record-main-column'),
      job: job,
      reviewAsync: reviewAsync,
      statuses: statuses,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= WsBreakpoints.tablet;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _RecordHeader(
              job: job,
              statuses: statuses,
              primary: primary,
              overflow: overflow,
              actions: actions,
            ),
            if (banner != null) ...[
              const SizedBox(height: 16),
              WsBanner(
                message: banner!,
                tone: WsTone.danger,
                onDismiss: onDismissBanner,
              ),
            ],
            if (isRejectedOrCancelled) ...[
              const SizedBox(height: 16),
              WsBanner(
                key: const Key('record-status-banner'),
                message: _statusBannerText(t, statuses, job),
                tone: WsTone.danger,
              ),
            ],
            if (duplicateVin) ...[
              const SizedBox(height: 16),
              WsBanner(
                message: t(WorkshopAdminKeys.jobsDuplicateVinWarning),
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
              _IdentityCard(key: const Key('record-identity-card'), job: job),
              const SizedBox(height: 16),
              _LifecycleRail(status: job.status, statuses: statuses),
              const SizedBox(height: 16),
              _AssignmentsCard(jobId: job.id),
              const SizedBox(height: 16),
              _ReportAndLinkCard(job: job),
            ],
          ],
        );
      },
    );
  }

  static String _statusBannerText(
    UiStrings t,
    List<ReferenceRecord> statuses,
    CleanJob job,
  ) {
    final label = _statusLabel(t, statuses, job.status);
    final reason = (job.cancelReason ?? '').trim();
    if (reason.isEmpty) return label;
    return '$label · $reason';
  }
}

class _RecordHeader extends StatelessWidget {
  const _RecordHeader({
    required this.job,
    required this.statuses,
    required this.primary,
    required this.overflow,
    required this.actions,
  });

  final CleanJob job;
  final List<ReferenceRecord> statuses;
  final _PrimaryRecordAction? primary;
  final List<JobAction> overflow;
  final JobsQueueActions actions;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final statusInfo = _resolveStatus(t, statuses, job.status);
    final uiLang = Localizations.localeOf(context).languageCode.toLowerCase();
    final prefLang = (job.preferredLanguage ?? '').trim();
    final showPrefLang =
        prefLang.isNotEmpty && prefLang.toLowerCase() != uiLang;

    final identityRow = Row(
      children: [
        WsIconButton(
          key: const Key('record-back'),
          icon: isRtl ? Icons.arrow_forward : Icons.arrow_back,
          semanticLabel: t(WorkshopAdminKeys.commonBack),
          onPressed: () => backToJobs(context),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              WsLtrText(
                job.reference,
                maxLines: 1,
                overflow: TextOverflow.visible,
                style: type.section.copyWith(color: WsPalette.ink),
              ),
              WsPill(label: statusInfo.label, tone: statusInfo.tone),
              if (showPrefLang)
                WsPill(label: prefLang.toUpperCase(), tone: WsTone.neutral),
            ],
          ),
        ),
      ],
    );

    final actionRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (primary != null)
          WsButton(
            key: const Key('record-primary-action'),
            label: primary!.label,
            onPressed: primary!.onPressed,
            variant: WsButtonVariant.primary,
          ),
        if (overflow.isNotEmpty) ...[
          if (primary != null) const SizedBox(width: 8),
          WsIconButton(
            key: const Key('record-overflow'),
            icon: Icons.more_horiz,
            semanticLabel: t(WorkshopAdminKeys.jobDetailMoreActions),
            onPressed: () => _showOverflowSheet(context, overflow),
          ),
        ],
      ],
    );

    if (context.isPhone) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          identityRow,
          if (primary != null || overflow.isNotEmpty) ...[
            const SizedBox(height: 12),
            Align(alignment: AlignmentDirectional.centerEnd, child: actionRow),
          ],
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: identityRow),
        if (primary != null || overflow.isNotEmpty) ...[
          const SizedBox(width: 16),
          actionRow,
        ],
      ],
    );
  }

  void _showOverflowSheet(BuildContext context, List<JobAction> items) {
    final t = UiStrings.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => WsSheet(
        title: t(WorkshopAdminKeys.jobDetailMoreActions),
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < items.length; i++)
              WsRowTile(
                showDivider: i < items.length - 1,
                title: Text(
                  jobActionLabel(items[i], strings: t),
                  style: context.wsType.cardTitle.copyWith(
                    color: items[i].dangerous
                        ? WsPalette.danger
                        : WsPalette.ink,
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  actions.onServerAction(job, items[i]);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _SideColumn extends StatelessWidget {
  const _SideColumn({required this.job, required this.statuses});

  final CleanJob job;
  final List<ReferenceRecord> statuses;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _IdentityCard(key: const Key('record-identity-card'), job: job),
        const SizedBox(height: 16),
        _LifecycleRail(status: job.status, statuses: statuses),
        const SizedBox(height: 16),
        _AssignmentsCard(jobId: job.id),
        const SizedBox(height: 16),
        _ReportAndLinkCard(job: job),
      ],
    );
  }
}

class _MainColumn extends StatelessWidget {
  const _MainColumn({
    required this.job,
    required this.reviewAsync,
    required this.statuses,
    super.key,
  });

  final CleanJob job;
  final AsyncValue<JobReview> reviewAsync;
  final List<ReferenceRecord> statuses;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _ReviewAndFindingsSection(job: job, reviewAsync: reviewAsync),
        const SizedBox(height: 16),
        _SubmissionsSection(jobId: job.id),
        const SizedBox(height: 16),
        _TimelineSection(jobId: job.id, statuses: statuses),
      ],
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.job, super.key});

  final CleanJob job;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final vehicle = wsMetaLine([
      wsJobTitle(make: job.vehicleMake, model: job.vehicleModel, customer: ''),
      if (job.vehicleYear != null) '${job.vehicleYear}',
    ]);
    final odometer = job.odometerValue != null
        ? wsLtr(
            '${job.odometerValue} ${(job.odometerUnit ?? '').trim()}'.trim(),
          )
        : t(WorkshopAdminKeys.commonNotAvailable);
    final template = job.templateVersionNo != null
        ? '${job.templateName} · v${job.templateVersionNo}'
        : job.templateName;
    final scheduled = WorkshopClock.formatInstantWithZone(
      context,
      job.scheduledAt ?? job.createdAt,
      fallback: t(WorkshopAdminKeys.commonNotAvailable),
    );

    return WsSurface(
      header: WsSectionHeader(
        title: vehicle.isEmpty ? job.customerName : vehicle,
        action: (job.vehiclePlate ?? '').trim().isNotEmpty
            ? WsPill(label: wsLtr(job.vehiclePlate!), tone: WsTone.neutral)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if ((job.vehicleVin ?? '').trim().isNotEmpty)
            _FactRow(
              label: t(WorkshopAdminKeys.vehicleVin),
              value: wsLtr(job.vehicleVin!),
            ),
          _FactRow(
            label: t(WorkshopAdminKeys.jobsFieldOdometer),
            value: odometer,
          ),
          _FactRow(
            label: t(WorkshopAdminKeys.jobsCustomer),
            value: wsMetaLine([job.customerName, job.customerPhone]),
          ),
          _FactRow(
            label: t(WorkshopAdminKeys.jobsTechnician),
            value: (job.assignedTechnicianName ?? '').trim().isNotEmpty
                ? job.assignedTechnicianName!
                : t(WorkshopAdminKeys.unassigned),
          ),
          if (jobSourceLabel(t, job.source).isNotEmpty ||
              (job.createdByName ?? '').trim().isNotEmpty)
            _FactRow(
              label: t(WorkshopAdminKeys.templatesSource),
              value: [
                jobSourceLabel(t, job.source),
                (job.createdByName ?? '').trim(),
              ].where((part) => part.isNotEmpty).join(' · '),
            ),
          if (template.trim().isNotEmpty)
            _FactRow(label: t(WorkshopAdminKeys.templatesTab), value: template),
          _FactRow(label: t(WorkshopAdminKeys.scheduledAt), value: scheduled),
          if ((job.preferredLanguage ?? '').trim().isNotEmpty)
            _FactRow(
              label: t(WorkshopAdminKeys.jobsFieldPreferredLanguage),
              value: job.preferredLanguage!.toUpperCase(),
            ),
        ],
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    if (context.isPhone) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: type.meta.copyWith(color: WsPalette.muted)),
            const SizedBox(height: 2),
            Text(
              value,
              textAlign: TextAlign.start,
              style: type.bodyStrong.copyWith(color: WsPalette.ink),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: type.meta.copyWith(color: WsPalette.muted),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.start,
              style: type.body.copyWith(color: WsPalette.ink),
            ),
          ),
        ],
      ),
    );
  }
}

class _LifecycleRail extends StatelessWidget {
  const _LifecycleRail({required this.status, required this.statuses});

  final String status;
  final List<ReferenceRecord> statuses;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final steps =
        statuses
            .where((s) => s.code != 'REJECTED' && s.code != 'CANCELLED')
            .toList(growable: false)
          ..sort((a, b) => a.order.compareTo(b.order));

    if (steps.isEmpty) return const SizedBox.shrink();

    final currentIdx = steps.indexWhere((s) => s.code == status);
    final width = MediaQuery.sizeOf(context).width;

    if (width >= WsBreakpoints.tablet) {
      return WsSurface(
        header: WsSectionHeader(title: t(WorkshopAdminKeys.status)),
        child: _VerticalStepper(steps: steps, currentIndex: currentIdx),
      );
    }

    final locale = Localizations.localeOf(context).toString();
    final stepNumber = currentIdx >= 0 ? currentIdx + 1 : 0;
    final currentLabel = currentIdx >= 0
        ? (referenceLabelFor(steps[currentIdx], strings: t) ??
              humanizeReferenceCode(steps[currentIdx].code))
        : _statusLabel(t, statuses, status);
    final summary = currentIdx >= 0
        ? t(WorkshopAdminKeys.jobsRecordStepOf)
              .replaceAll(
                '{current}',
                wsCompactNumber(stepNumber, locale: locale),
              )
              .replaceAll(
                '{total}',
                wsCompactNumber(steps.length, locale: locale),
              )
              .replaceAll('{label}', currentLabel)
        : currentLabel;

    return WsSurface(
      padding: EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        child: Semantics(
          button: true,
          label: summary,
          child: InkWell(
            key: const Key('record-status-strip'),
            borderRadius: BorderRadius.circular(WsShape.card),
            onTap: () => _showStatusSheet(context, t, steps, currentIdx),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          summary,
                          style: context.wsType.meta.copyWith(
                            color: WsPalette.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.expand_more,
                        size: 18,
                        color: WsPalette.muted,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (var i = 0; i < steps.length; i++) ...[
                        if (i > 0) const SizedBox(width: 4),
                        Expanded(
                          child: Container(
                            height: 6,
                            decoration: BoxDecoration(
                              color: currentIdx >= i
                                  ? WsPalette.accent
                                  : WsPalette.border,
                              borderRadius: BorderRadius.circular(WsShape.pill),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showStatusSheet(
    BuildContext context,
    UiStrings t,
    List<ReferenceRecord> steps,
    int currentIdx,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => WsSheet(
        title: t(WorkshopAdminKeys.status),
        body: _VerticalStepper(steps: steps, currentIndex: currentIdx),
      ),
    );
  }
}

class _VerticalStepper extends StatelessWidget {
  const _VerticalStepper({required this.steps, required this.currentIndex});

  final List<ReferenceRecord> steps;
  final int currentIndex;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          _StepperRow(
            key: Key('record-step-${steps[i].code}'),
            label:
                referenceLabelFor(steps[i], strings: t) ??
                humanizeReferenceCode(steps[i].code),
            completed: currentIndex > i,
            current: currentIndex == i,
            type: type,
          ),
          if (i < steps.length - 1)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 19),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Container(
                  width: 2,
                  height: 24,
                  color: currentIndex > i ? WsPalette.accent : WsPalette.border,
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.label,
    required this.completed,
    required this.current,
    required this.type,
    super.key,
  });

  final String label;
  final bool completed;
  final bool current;
  final WsType type;

  @override
  Widget build(BuildContext context) {
    final Widget indicator;
    if (completed) {
      indicator = Container(
        width: 20,
        height: 20,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: WsPalette.accentSoft,
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.check, size: 12, color: WsPalette.accent),
      );
    } else if (current) {
      indicator = Container(
        width: 20,
        height: 20,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: WsPalette.card,
          shape: BoxShape.circle,
          border: Border.all(color: WsPalette.accent, width: 2),
        ),
        child: Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: WsPalette.accent,
            shape: BoxShape.circle,
          ),
        ),
      );
    } else {
      indicator = Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: WsPalette.border, width: 1.5),
        ),
      );
    }

    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 10,
        vertical: 8,
      ),
      decoration: current
          ? BoxDecoration(
              color: WsPalette.accentSoft,
              borderRadius: BorderRadius.circular(WsShape.control),
            )
          : null,
      child: Row(
        children: [
          indicator,
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: current
                  ? type.cardTitle.copyWith(color: WsPalette.ink)
                  : type.body.copyWith(
                      color: completed ? WsPalette.ink : WsPalette.muted,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AssignmentsCard extends ConsumerWidget {
  const _AssignmentsCard({required this.jobId});

  final String jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final assignmentsAsync = ref.watch(jobAssignmentsProvider(jobId));
    return WsSurface(
      header: WsSectionHeader(title: t(WorkshopAdminKeys.jobsTechnician)),
      child: assignmentsAsync.when(
        loading: () => const WsSkeleton(lines: 2, card: false),
        error: (_, _) => WsError(
          message: t(WorkshopAdminKeys.commonLoadFailed),
          retryLabel: t(WorkshopAdminKeys.retryAction),
          onRetry: () => ref.invalidate(jobAssignmentsProvider(jobId)),
        ),
        data: (items) {
          if (items.isEmpty) {
            return Text(
              t(WorkshopAdminKeys.unassigned),
              style: context.wsType.body.copyWith(color: WsPalette.muted),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < items.length; i++)
                WsRowTile(
                  showDivider: i < items.length - 1,
                  title: Text(
                    items[i].assignedBy ?? items[i].technicianId,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    wsMetaLine([
                      wsRelativeTime(
                        DateTime.tryParse(items[i].assignedAt ?? ''),
                        minutes: t(WorkshopAdminKeys.dashAgoMinutes),
                        hours: t(WorkshopAdminKeys.dashAgoHours),
                        days: t(WorkshopAdminKeys.dashAgoDays),
                      ),
                      items[i].reason,
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ReportAndLinkCard extends ConsumerWidget {
  const _ReportAndLinkCard({required this.job});

  final CleanJob job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final report = ref.watch(reportProvider(job.id)).value;
    final docs = ref.watch(jobDocumentsProvider(job.id)).value ?? const [];
    final link = ref.watch(publicLinkProvider(job.id)).value;
    final pubStatuses =
        ref.watch(statusesProvider('publication')).value ?? const [];

    final readyDocs = docs.where((d) => d.status == 'READY').length;
    final linkStatus = link?.status ?? job.publicationStatus;
    final linkLabel = referenceStatusText(pubStatuses, linkStatus, strings: t);

    return WsSurface(
      header: WsSectionHeader(
        title: t(WorkshopAdminKeys.jobsRecordReportAndLink),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (report != null)
            _FactRow(
              label: t(WorkshopAdminKeys.reportVersionLabel),
              value: wsLtr('v${report.version}'),
            ),
          _FactRow(
            label: t(WorkshopAdminKeys.jobsRecordDocuments),
            value: wsLtr('$readyDocs / ${docs.length}'),
          ),
          _FactRow(
            label: t(WorkshopAdminKeys.jobsPublicationStatus),
            value: linkLabel.isEmpty
                ? t(WorkshopAdminKeys.commonNotAvailable)
                : linkLabel,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              WsButton(
                label: t(WorkshopAdminKeys.jobsRecordOpenReport),
                variant: WsButtonVariant.tonal,
                onPressed: () =>
                    GoRouter.maybeOf(context)
                        ?.go('/workshop/jobs/${job.id}/report'),
              ),
              WsButton(
                label: t(WorkshopAdminKeys.jobsRecordDocuments),
                variant: WsButtonVariant.ghost,
                onPressed: () =>
                    GoRouter.maybeOf(context)
                        ?.go('/workshop/jobs/${job.id}/publish'),
              ),
              WsButton(
                label: t(WorkshopAdminKeys.jobsRecordCustomerLink),
                variant: WsButtonVariant.ghost,
                onPressed: () =>
                    GoRouter.maybeOf(context)
                        ?.go('/workshop/jobs/${job.id}/publish'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReviewAndFindingsSection extends ConsumerWidget {
  const _ReviewAndFindingsSection({
    required this.job,
    required this.reviewAsync,
  });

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
      loading: () => const WsSkeleton(lines: 4),
      error: (_, _) {
        final inProgress = const {
          'DRAFT',
          'SCHEDULED',
          'ASSIGNED',
          'IN_PROGRESS',
        }.contains(job.status);
        if (inProgress) {
          return WsEmpty(
            icon: Icons.hourglass_empty_outlined,
            title: t(WorkshopAdminKeys.jobsAwaitingSubmission),
            body: t(WorkshopAdminKeys.jobsAwaitingSubmissionBody),
          );
        }
        return WsError(
          message: t(WorkshopAdminKeys.commonLoadFailed),
          retryLabel: t(WorkshopAdminKeys.retryAction),
          onRetry: () => ref.invalidate(jobReviewProvider(job.id)),
        );
      },
      data: (review) {
        final awaiting =
            review.itemsAssessed == 0 &&
            review.scorePreview == null &&
            review.findings.isEmpty &&
            const {
              'DRAFT',
              'SCHEDULED',
              'ASSIGNED',
              'IN_PROGRESS',
            }.contains(job.status);

        if (awaiting) {
          return WsEmpty(
            icon: Icons.hourglass_empty_outlined,
            title: t(WorkshopAdminKeys.jobsAwaitingSubmission),
            body: t(WorkshopAdminKeys.jobsAwaitingSubmissionBody),
          );
        }

        final assessedText = t(WorkshopAdminKeys.jobsRecordAssessed)
            .replaceAll(
              '{assessed}',
              wsCompactNumber(review.itemsAssessed, locale: locale),
            )
            .replaceAll(
              '{total}',
              wsCompactNumber(review.itemsTotal, locale: locale),
            );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            WsSurface(
              header: WsSectionHeader(
                title: t(WorkshopAdminKeys.jobsReviewStatus),
                subtitle: assessedText,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: review.scorePreview == null
                        ? Text(
                            t(WorkshopAdminKeys.jobsNotScored),
                            key: const Key('record-not-scored'),
                            style: context.wsType.section.copyWith(
                              color: WsPalette.muted,
                            ),
                          )
                        : WsLtrText(
                            t(WorkshopAdminKeys.jobsRecordScore).replaceAll(
                              '{score}',
                              '${review.scorePreview!.round()}',
                            ),
                            key: const Key('record-score-value'),
                            style: context.wsType.heroNumber.copyWith(
                              color: WsPalette.ink,
                            ),
                          ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if ((review.gradePreview ?? '').trim().isNotEmpty)
                        WsPill(
                          label: wsLtr(review.gradePreview!),
                          tone: WsTone.info,
                        ),
                      if ((review.safetyCapPreview ?? '').trim().isNotEmpty)
                        WsPill(
                          label: review.safetyCapPreview!,
                          tone: WsTone.warning,
                        ),
                    ],
                  ),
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
                          _FindingRow(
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

class _FindingRow extends StatelessWidget {
  const _FindingRow({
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
      key: Key('record-finding-${finding.stableCode}'),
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

class _SubmissionsSection extends ConsumerStatefulWidget {
  const _SubmissionsSection({required this.jobId});

  final String jobId;

  @override
  ConsumerState<_SubmissionsSection> createState() =>
      _SubmissionsSectionState();
}

class _SubmissionsSectionState extends ConsumerState<_SubmissionsSection> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final locale = Localizations.localeOf(context).toString();
    final subsAsync = ref.watch(jobSubmissionsProvider(widget.jobId));

    return WsSurface(
      header: WsSectionHeader(
        title: t(WorkshopAdminKeys.jobsRecordSubmissions),
      ),
      child: subsAsync.when(
        loading: () => const WsSkeleton(lines: 2, card: false),
        error: (_, _) => WsError(
          message: t(WorkshopAdminKeys.commonLoadFailed),
          retryLabel: t(WorkshopAdminKeys.retryAction),
          onRetry: () => ref.invalidate(jobSubmissionsProvider(widget.jobId)),
        ),
        data: (items) {
          if (items.isEmpty) {
            return Text(
              t(WorkshopAdminKeys.commonNotAvailable),
              style: context.wsType.body.copyWith(color: WsPalette.muted),
            );
          }
          final visible = items.length > 5 && !_showAll
              ? items.take(5).toList()
              : items;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < visible.length; i++)
                WsRowTile(
                  showDivider: i < visible.length - 1,
                  title: Text(
                    t(WorkshopAdminKeys.jobsRecordRevision).replaceAll(
                      '{number}',
                      wsCompactNumber(visible[i].revision, locale: locale),
                    ),
                  ),
                  subtitle: Text(
                    wsMetaLine([
                      wsRelativeTime(
                        DateTime.tryParse(visible[i].submittedAt),
                        minutes: t(WorkshopAdminKeys.dashAgoMinutes),
                        hours: t(WorkshopAdminKeys.dashAgoHours),
                        days: t(WorkshopAdminKeys.dashAgoDays),
                      ),
                      if (visible[i].hash.isNotEmpty)
                        wsLtr(
                          visible[i].hash.substring(
                            0,
                            math.min(8, visible[i].hash.length),
                          ),
                        ),
                    ]),
                  ),
                  trailing: visible[i].score != null || visible[i].grade != null
                      ? WsPill(
                          label: wsLtr(
                            [
                              if (visible[i].score != null)
                                '${visible[i].score}',
                              if (visible[i].grade != null) visible[i].grade!,
                            ].join(' · '),
                          ),
                          tone: WsTone.neutral,
                        )
                      : null,
                ),
              if (items.length > 5 && !_showAll) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: WsButton(
                    key: const Key('record-submissions-show-all'),
                    label: t(WorkshopAdminKeys.jobsRecordShowAll).replaceAll(
                      '{count}',
                      wsCompactNumber(items.length, locale: locale),
                    ),
                    variant: WsButtonVariant.ghost,
                    onPressed: () => setState(() => _showAll = true),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _TimelineSection extends ConsumerStatefulWidget {
  const _TimelineSection({required this.jobId, required this.statuses});

  final String jobId;
  final List<ReferenceRecord> statuses;

  @override
  ConsumerState<_TimelineSection> createState() => _TimelineSectionState();
}

class _TimelineSectionState extends ConsumerState<_TimelineSection> {
  int _pages = 1;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final last = ref.watch(
      jobHistoryPageProvider((jobId: widget.jobId, page: _pages - 1)),
    );

    return WsSurface(
      header: WsSectionHeader(title: t(WorkshopAdminKeys.jobsHistory)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var page = 0; page < _pages; page++)
            ref
                .watch(
                  jobHistoryPageProvider((jobId: widget.jobId, page: page)),
                )
                .when(
                  loading: () => const WsSkeleton(lines: 2, card: false),
                  error: (_, _) => WsError(
                    message: t(WorkshopAdminKeys.commonLoadFailed),
                    retryLabel: t(WorkshopAdminKeys.retryAction),
                    onRetry: () => ref.invalidate(jobHistoryPageProvider),
                  ),
                  data: (rows) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < rows.length; i++)
                        WsRowTile(
                          showDivider: i < rows.length - 1,
                          leadingIcon: Icons.history,
                          title:
                              rows[i].fromStatus != null &&
                                  rows[i].fromStatus!.isNotEmpty
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        _statusLabel(
                                          t,
                                          widget.statuses,
                                          rows[i].fromStatus!,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const Icon(
                                      Icons.arrow_forward,
                                      size: 14,
                                      color: WsPalette.muted,
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        _statusLabel(
                                          t,
                                          widget.statuses,
                                          rows[i].toStatus,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                )
                              : Text(
                                  _statusLabel(
                                    t,
                                    widget.statuses,
                                    rows[i].toStatus,
                                  ),
                                ),
                          subtitle: Text(
                            wsMetaLine([
                              rows[i].actorName,
                              wsRelativeTime(
                                DateTime.tryParse(rows[i].occurredAt ?? ''),
                                minutes: t(WorkshopAdminKeys.dashAgoMinutes),
                                hours: t(WorkshopAdminKeys.dashAgoHours),
                                days: t(WorkshopAdminKeys.dashAgoDays),
                              ),
                              rows[i].reason,
                            ]),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                ),
          if ((last.value?.length ?? 0) == 20) ...[
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: WsButton(
                key: const Key('record-timeline-load-more'),
                label: t(WorkshopAdminKeys.jobsLoadMore),
                variant: WsButtonVariant.tonal,
                onPressed: () => setState(() => _pages++),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RecordSkeleton extends StatelessWidget {
  const _RecordSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        WsSkeleton(lines: 2),
        SizedBox(height: 16),
        WsSkeleton(lines: 5),
        SizedBox(height: 16),
        WsSkeleton(lines: 4),
      ],
    );
  }
}

class _PrimaryRecordAction {
  const _PrimaryRecordAction({
    required this.label,
    required this.consumedCodes,
    required this.onPressed,
  });

  final String label;
  final Set<String> consumedCodes;
  final VoidCallback onPressed;
}

_PrimaryRecordAction? _resolvePrimaryAction(
  UiStrings t,
  CleanJob job,
  List<JobAction> served,
  JobsQueueActions actions,
) {
  switch (job.status) {
    case 'PENDING_REVIEW':
      // gate-allow: codes - preference order over served actions, not taxonomy.
      final action = jobActionFor(served, const [
        'REVIEW',
        'APPROVE',
        'REJECT',
      ]);
      if (action == null) return null;
      return _PrimaryRecordAction(
        label: t(WorkshopAdminKeys.jobsRecordReviewAndDecide),
        consumedCodes: const {'REVIEW', 'APPROVE', 'REJECT'},
        onPressed: () => actions.openReview(job),
      );
    case 'APPROVED':
      // gate-allow: codes - preference order over served actions, not taxonomy.
      final action = jobActionFor(served, const [
        'PUBLISH',
        'PUBLISHCHECKLIST',
      ]);
      if (action == null) return null;
      return _PrimaryRecordAction(
        label: t(WorkshopAdminKeys.jobsRecordPublish),
        consumedCodes: const {'PUBLISH', 'PUBLISHCHECKLIST'},
        onPressed: () => actions.openPublish(job),
      );
    case 'PUBLISHED':
      final action = jobActionFor(served, const ['PUBLIC_LINK']);
      if (action == null) return null;
      return _PrimaryRecordAction(
        label: t(WorkshopAdminKeys.jobsRecordCustomerLink),
        consumedCodes: const {'PUBLIC_LINK'},
        onPressed: () => actions.openPublish(job),
      );
    case 'REJECTED':
      final action = jobActionFor(served, const ['REOPEN']);
      if (action == null) return null;
      return _PrimaryRecordAction(
        label: jobActionLabel(action, strings: t),
        consumedCodes: const {'REOPEN'},
        onPressed: () => actions.reopen(job),
      );
    default:
      final assignAction = jobActionFor(served, const ['ASSIGN']);
      if (assignAction != null) {
        return _PrimaryRecordAction(
          label: jobActionLabel(assignAction, strings: t),
          consumedCodes: const {'ASSIGN'},
          onPressed: () => actions.assign(job),
        );
      }
      final editAction = jobActionFor(served, const ['EDIT']);
      if (editAction != null) {
        return _PrimaryRecordAction(
          label: jobActionLabel(editAction, strings: t),
          consumedCodes: const {'EDIT'},
          onPressed: () => actions.openEdit(job),
        );
      }
      return null;
  }
}

List<JobAction> _mergeActions(List<JobAction> primary, List<JobAction> extra) {
  final out = <JobAction>[];
  final seen = <String>{};
  for (final action in [...primary, ...extra]) {
    final code = normalizedJobActionCode(action.code);
    if (seen.add(code)) out.add(action);
  }
  return out;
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

String _statusLabel(UiStrings t, List<ReferenceRecord> statuses, String code) {
  return _resolveStatus(t, statuses, code).label;
}
