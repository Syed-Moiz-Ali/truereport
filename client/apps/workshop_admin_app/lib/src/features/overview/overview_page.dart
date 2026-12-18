import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/features/jobs/record/job_record_page.dart';
import 'package:workshop_admin_app/src/features/onboarding/onboarding_checklist.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

/// Workshop Overview ("The Bench") â€” command centre composed from `Ws*`
/// primitives and real API data (`cleanJobCountsProvider`, `cleanJobsProvider`,
/// `workshopDashboardProvider`).
class OverviewPage extends ConsumerStatefulWidget {
  const OverviewPage({
    this.onOpenJobs,
    this.onOpenNewJob,
    this.onOpenJobsStatus,
    this.onOpenStaff,
    this.onOpenTemplates,
    super.key,
  });

  final VoidCallback? onOpenJobs;

  /// First-run shortcut straight into job creation (falls back to the list).
  final VoidCallback? onOpenNewJob;
  final ValueChanged<String>? onOpenJobsStatus;
  final VoidCallback? onOpenStaff;
  final VoidCallback? onOpenTemplates;

  @override
  ConsumerState<OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends ConsumerState<OverviewPage> {
  static final String _pendingKey = cleanJobsKey(
    size: 5,
    status: 'PENDING_REVIEW',
  );

  int _days = 14;
  WorkshopDashboard? _lastInsights;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);

    final countsAsync = ref.watch(cleanJobCountsProvider);
    final pendingAsync = ref.watch(cleanJobsProvider(_pendingKey));
    final insightsAsync = ref.watch(workshopDashboardProvider(_days));
    final statuses = ref.watch(statusesProvider('job')).value ?? const [];

    final latestInsights = insightsAsync.value;
    if (latestInsights != null) {
      _lastInsights = latestInsights;
    }
    final insights = latestInsights ?? _lastInsights;

    void refresh() {
      ref.invalidate(cleanJobCountsProvider);
      ref.invalidate(cleanJobsProvider(_pendingKey));
      ref.invalidate(workshopDashboardProvider(_days));
    }

    void openJobDetail(String jobId) {
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.go('/workshop/jobs/$jobId');
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            backgroundColor: WsPalette.page,
            body: JobRecordPage(jobId: jobId),
          ),
        ),
      );
    }

    final counts = countsAsync.value;
    final isInitialLoading = countsAsync.isLoading && counts == null;
    final hasCountsError = countsAsync.hasError && counts == null;
    final isEmptyWorkshop = counts != null && counts.total == 0;

    return RefreshIndicator(
      color: WsPalette.accent,
      backgroundColor: WsPalette.card,
      onRefresh: () async {
        refresh();
        try {
          await ref.read(cleanJobCountsProvider.future);
        } catch (_) {
          // Header / error surface owns the error state.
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _HeaderBand(
                    days: _days,
                    generatedAt: insights?.generatedAt,
                    onDaysChanged: (value) => setState(() => _days = value),
                    onRefresh: refresh,
                  ),
                  const SizedBox(height: 20),
                  if (counts != null)
                    OnboardingChecklist(
                      jobCount: counts.total,
                      technicianCount: insights?.staff.technicians,
                      onCreateJob:
                          widget.onOpenNewJob ?? widget.onOpenJobs ?? () {},
                      onOpenStaff: widget.onOpenStaff ?? () {},
                      onOpenTemplates: widget.onOpenTemplates ?? () {},
                    ),
                  if (isInitialLoading)
                    const _OverviewSkeleton()
                  else if (hasCountsError)
                    WsError(
                      message: t(WorkshopAdminKeys.error),
                      retryLabel: t(WorkshopAdminKeys.retry),
                      onRetry: refresh,
                    )
                  else if (isEmptyWorkshop)
                    WsEmpty(
                      title: t(WorkshopAdminKeys.dashFloorEmpty),
                      body: t(WorkshopAdminKeys.dashFloorEmptyBody),
                      action: WsButton(
                        label: t(WorkshopAdminKeys.jobsTab),
                        onPressed: widget.onOpenJobs,
                        variant: WsButtonVariant.primary,
                      ),
                    )
                  else ...[
                    if (insightsAsync.hasError) ...[
                      WsBanner(
                        message: t(WorkshopAdminKeys.error),
                        tone: WsTone.warning,
                        actionLabel: t(WorkshopAdminKeys.retry),
                        onAction: () =>
                            ref.invalidate(workshopDashboardProvider(_days)),
                      ),
                      const SizedBox(height: 20),
                    ],
                    _OverviewGrid(
                      counts: counts!,
                      pendingAsync: pendingAsync,
                      insights: insights,
                      insightsLoading:
                          insightsAsync.isLoading && insights == null,
                      days: _days,
                      statuses: statuses,
                      onOpenJobs: widget.onOpenJobs ?? () {},
                      onOpenJobsStatus: (status) {
                        if (widget.onOpenJobsStatus != null) {
                          widget.onOpenJobsStatus!(status);
                          return;
                        }
                        GoRouter.maybeOf(context)
                            ?.go('/workshop/jobs?status=$status');
                      },
                      onOpenStaff: widget.onOpenStaff ?? () {},
                      onOpenTemplates: widget.onOpenTemplates ?? () {},
                      onOpenJobDetail: openJobDetail,
                      onRetryPending: () =>
                          ref.invalidate(cleanJobsProvider(_pendingKey)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderBand extends StatelessWidget {
  const _HeaderBand({
    required this.days,
    required this.generatedAt,
    required this.onDaysChanged,
    required this.onRefresh,
  });

  final int days;
  final String? generatedAt;
  final ValueChanged<int> onDaysChanged;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final width = MediaQuery.sizeOf(context).width;
    final updatedAt = generatedAt == null
        ? null
        : DateTime.tryParse(generatedAt!);
    final relative = wsRelativeTime(
      updatedAt,
      minutes: t(WorkshopAdminKeys.dashAgoMinutes),
      hours: t(WorkshopAdminKeys.dashAgoHours),
      days: t(WorkshopAdminKeys.dashAgoDays),
    );
    final updatedText = relative.isEmpty
        ? null
        : t(WorkshopAdminKeys.dashUpdatedAgo)
              .replaceAll('{relative}', relative);

    final controls = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        WsSegmented<int>(
          value: days,
          onChanged: onDaysChanged,
          options: [
            WsSegmentOption(value: 7, label: t(WorkshopAdminKeys.dashRange7)),
            WsSegmentOption(value: 14, label: t(WorkshopAdminKeys.dashRange14)),
            WsSegmentOption(value: 30, label: t(WorkshopAdminKeys.dashRange30)),
          ],
        ),
        WsIconButton(
          key: const Key('overview-refresh'),
          icon: Icons.refresh,
          semanticLabel: t(WorkshopAdminKeys.retry),
          onPressed: onRefresh,
        ),
      ],
    );

    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t(WorkshopAdminKeys.dashboardTab),
          style: type.pageFor(width).copyWith(color: WsPalette.ink),
        ),
        if (updatedText != null) ...[
          const SizedBox(height: 2),
          Text(updatedText, style: type.meta.copyWith(color: WsPalette.muted)),
        ],
      ],
    );

    if (width < WsBreakpoints.phone) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [heading, const SizedBox(height: 12), controls],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: heading),
        const SizedBox(width: 16),
        controls,
      ],
    );
  }
}

class _OverviewGrid extends StatelessWidget {
  const _OverviewGrid({
    required this.counts,
    required this.pendingAsync,
    required this.insights,
    required this.insightsLoading,
    required this.days,
    required this.statuses,
    required this.onOpenJobs,
    required this.onOpenJobsStatus,
    required this.onOpenStaff,
    required this.onOpenTemplates,
    required this.onOpenJobDetail,
    required this.onRetryPending,
  });

  final CleanJobCounts counts;
  final AsyncValue<JobPage> pendingAsync;
  final WorkshopDashboard? insights;
  final bool insightsLoading;
  final int days;
  final List<ReferenceRecord> statuses;
  final VoidCallback onOpenJobs;
  final ValueChanged<String> onOpenJobsStatus;
  final VoidCallback onOpenStaff;
  final VoidCallback onOpenTemplates;
  final ValueChanged<String> onOpenJobDetail;
  final VoidCallback onRetryPending;

  @override
  Widget build(BuildContext context) {
    final hero = _NeedsYouHero(
      counts: counts,
      reports: insights?.reports,
      onOpenJobs: onOpenJobs,
      onOpenJobsStatus: onOpenJobsStatus,
    );
    final pendingCard = _PendingReviewsCard(
      pendingAsync: pendingAsync,
      statuses: statuses,
      onOpenJobs: onOpenJobs,
      onRetryPending: onRetryPending,
    );
    final today = _TodayStrip(counts: counts, today: insights?.today);
    final flow = _FlowSurface(
      insights: insights,
      loading: insightsLoading,
      days: days,
    );
    final quality = _QualitySurface(
      quality: insights?.quality,
      loading: insightsLoading,
    );
    final team = _TeamSurface(
      staff: insights?.staff,
      loading: insightsLoading,
      onOpenStaff: onOpenStaff,
    );
    final templates = _TemplatesSurface(
      templates: insights?.topTemplates,
      loading: insightsLoading,
      onOpenTemplates: onOpenTemplates,
    );
    final customers = _CustomersSurface(
      customers: insights?.customers,
      loading: insightsLoading,
    );
    final reports = _ReportsSurface(
      reports: insights?.reports,
      loading: insightsLoading,
    );
    final activity = _ActivitySurface(
      activity: insights?.activity,
      loading: insightsLoading,
      statuses: statuses,
      onOpenJobDetail: onOpenJobDetail,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width >= WsBreakpoints.tablet) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _GridRow(
                gap: 16,
                children: [
                  _GridSlot(
                    flex: 8,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [hero, const SizedBox(height: 16), pendingCard],
                    ),
                  ),
                  _GridSlot(flex: 4, child: today),
                ],
              ),
              const SizedBox(height: 20),
              _GridRow(
                gap: 16,
                children: [
                  _GridSlot(flex: 8, child: flow),
                  _GridSlot(flex: 4, child: quality),
                ],
              ),
              const SizedBox(height: 20),
              _GridRow(
                gap: 16,
                children: [
                  _GridSlot(flex: 4, child: team),
                  _GridSlot(flex: 4, child: templates),
                  _GridSlot(flex: 4, child: customers),
                ],
              ),
              const SizedBox(height: 20),
              _GridRow(
                gap: 16,
                children: [
                  _GridSlot(flex: 6, child: reports),
                  _GridSlot(flex: 6, child: activity),
                ],
              ),
            ],
          );
        }

        if (width >= WsBreakpoints.phone) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              hero,
              const SizedBox(height: 16),
              pendingCard,
              const SizedBox(height: 20),
              _GridRow(
                gap: 16,
                children: [
                  _GridSlot(flex: 1, child: today),
                  _GridSlot(flex: 1, child: quality),
                ],
              ),
              const SizedBox(height: 20),
              flow,
              const SizedBox(height: 20),
              _GridRow(
                gap: 16,
                children: [
                  _GridSlot(flex: 1, child: team),
                  _GridSlot(flex: 1, child: templates),
                ],
              ),
              const SizedBox(height: 20),
              _GridRow(
                gap: 16,
                children: [
                  _GridSlot(flex: 1, child: customers),
                  _GridSlot(flex: 1, child: reports),
                ],
              ),
              const SizedBox(height: 20),
              activity,
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            hero,
            const SizedBox(height: 12),
            pendingCard,
            const SizedBox(height: 20),
            today,
            const SizedBox(height: 20),
            flow,
            const SizedBox(height: 20),
            quality,
            const SizedBox(height: 20),
            team,
            const SizedBox(height: 20),
            templates,
            const SizedBox(height: 20),
            reports,
            const SizedBox(height: 20),
            customers,
            const SizedBox(height: 20),
            activity,
          ],
        );
      },
    );
  }
}

class _GridSlot {
  const _GridSlot({required this.flex, required this.child});

  final int flex;
  final Widget child;
}

class _GridRow extends StatelessWidget {
  const _GridRow({required this.children, required this.gap});

  final List<_GridSlot> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Expanded(flex: children[i].flex, child: children[i].child),
        ],
      ],
    );
  }
}

class _NeedsYouHero extends StatelessWidget {
  const _NeedsYouHero({
    required this.counts,
    required this.reports,
    required this.onOpenJobs,
    required this.onOpenJobsStatus,
  });

  final CleanJobCounts counts;
  final DashboardReports? reports;
  final VoidCallback onOpenJobs;
  final ValueChanged<String> onOpenJobsStatus;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final locale = Localizations.localeOf(context).toString();

    return WsSurface(
      tone: WsSurfaceTone.hero,
      header: WsSectionHeader(
        onHero: true,
        title: t(WorkshopAdminKeys.dashNeedsYou),
        action: WsButton(
          label: t(WorkshopAdminKeys.dashViewAll),
          onPressed: onOpenJobs,
          variant: WsButtonVariant.onHero,
        ),
      ),
      child: Row(
        key: const Key('overview-needs-you-stats'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _HeroStatLink(
              key: const Key('overview-hero-pending'),
              onTap: () => onOpenJobsStatus('PENDING_REVIEW'),
              child: WsLiveCounter(
                label: t(WorkshopAdminKeys.dashPendingReviews),
                value: wsCompactNumber(counts.pendingReview, locale: locale),
                child: WsStat(
                  onHero: true,
                  label: t(WorkshopAdminKeys.dashPendingReviews),
                  value: wsCompactNumber(counts.pendingReview, locale: locale),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _HeroStatLink(
              key: const Key('overview-hero-rejected'),
              onTap: () => onOpenJobsStatus('REJECTED'),
              child: WsLiveCounter(
                label: t(WorkshopAdminKeys.jobsStatusRejected),
                value: wsCompactNumber(counts.rejected, locale: locale),
                child: WsStat(
                  onHero: true,
                  label: t(WorkshopAdminKeys.jobsStatusRejected),
                  value: wsCompactNumber(counts.rejected, locale: locale),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: WsLiveCounter(
                label: t(WorkshopAdminKeys.dashDocumentsFailed),
                value: wsCompactNumber(
                  reports?.failedDocuments ?? 0,
                  locale: locale,
                ),
                child: WsStat(
                  onHero: true,
                  label: t(WorkshopAdminKeys.dashDocumentsFailed),
                  value: wsCompactNumber(
                    reports?.failedDocuments ?? 0,
                    locale: locale,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroStatLink extends StatelessWidget {
  const _HeroStatLink({required this.onTap, required this.child, super.key});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(WsShape.control),
        hoverColor: WsPalette.onAccent.withValues(alpha: 0.12),
        focusColor: WsPalette.onAccent.withValues(alpha: 0.16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: child,
        ),
      ),
    );
  }
}

class _PendingReviewsCard extends StatelessWidget {
  const _PendingReviewsCard({
    required this.pendingAsync,
    required this.statuses,
    required this.onOpenJobs,
    required this.onRetryPending,
  });

  final AsyncValue<JobPage> pendingAsync;
  final List<ReferenceRecord> statuses;
  final VoidCallback onOpenJobs;
  final VoidCallback onRetryPending;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final jobs = pendingAsync.value?.items ?? const <CleanJob>[];

    return WsSurface(
      header: WsSectionHeader(title: t(WorkshopAdminKeys.dashPendingReviews)),
      child: pendingAsync.isLoading && jobs.isEmpty
          ? const WsSkeleton(lines: 3, card: false)
          : pendingAsync.hasError && jobs.isEmpty
          ? WsError(
              message: t(WorkshopAdminKeys.error),
              retryLabel: t(WorkshopAdminKeys.retry),
              onRetry: onRetryPending,
            )
          : jobs.isEmpty
          ? Text(
              t(WorkshopAdminKeys.dashNothingWaiting),
              style: type.body.copyWith(color: WsPalette.muted),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < jobs.length; i++)
                  _PendingJobRow(
                    job: jobs[i],
                    statuses: statuses,
                    showDivider: i < jobs.length - 1,
                    onTap: onOpenJobs,
                  ),
              ],
            ),
    );
  }
}

class _PendingJobRow extends StatelessWidget {
  const _PendingJobRow({
    required this.job,
    required this.statuses,
    required this.showDivider,
    required this.onTap,
  });

  final CleanJob job;
  final List<ReferenceRecord> statuses;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final statusInfo = _resolveStatus(t, statuses, job.status);
    final age = wsRelativeTime(
      DateTime.tryParse(job.updatedAt ?? job.createdAt ?? ''),
      minutes: t(WorkshopAdminKeys.dashAgoMinutes),
      hours: t(WorkshopAdminKeys.dashAgoHours),
      days: t(WorkshopAdminKeys.dashAgoDays),
    );
    final vehicle = wsJobTitle(
      make: job.vehicleMake,
      model: job.vehicleModel,
      customer: job.customerName,
    );
    final pill = WsPill(label: statusInfo.label, tone: statusInfo.tone);
    final metaText = wsMetaLine([job.assignedTechnicianName, age]);

    return WsRowTile(
      leadingIcon: Icons.directions_car_outlined,
      onTap: onTap,
      showDivider: showDivider,
      title: Text(wsMetaLine([wsLtr(job.reference), vehicle])),
      subtitle: context.isPhone
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (metaText.isNotEmpty) Text(metaText),
                const SizedBox(height: 6),
                pill,
              ],
            )
          : Text(metaText),
      trailing: context.isPhone ? null : pill,
    );
  }
}

class _TodayStrip extends StatelessWidget {
  const _TodayStrip({required this.counts, required this.today});

  final CleanJobCounts counts;
  final DashboardFlow? today;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final locale = Localizations.localeOf(context).toString();
    final noData = t(WorkshopAdminKeys.dashNoData);

    return WsSurface(
      header: WsSectionHeader(title: t(WorkshopAdminKeys.dashboardToday)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MetricRow(
            label: t(WorkshopAdminKeys.dashFlowCreated),
            value: today == null
                ? noData
                : wsCompactNumber(today!.created, locale: locale),
          ),
          const SizedBox(height: 12),
          _MetricRow(
            label: t(WorkshopAdminKeys.dashFlowPublished),
            value: today == null
                ? noData
                : wsCompactNumber(today!.published, locale: locale),
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: WsPalette.border),
          const SizedBox(height: 16),
          Text(
            t(WorkshopAdminKeys.dashFloorLabel),
            style: type.meta.copyWith(color: WsPalette.muted),
          ),
          const SizedBox(height: 10),
          _MetricRow(
            label: t(WorkshopAdminKeys.statusInProgress),
            value: wsCompactNumber(counts.inProgress, locale: locale),
          ),
          const SizedBox(height: 12),
          _MetricRow(
            label: t(WorkshopAdminKeys.statusAssigned),
            value: wsCompactNumber(counts.assigned, locale: locale),
          ),
        ],
      ),
    );
  }
}

class _FlowSurface extends StatelessWidget {
  const _FlowSurface({
    required this.insights,
    required this.loading,
    required this.days,
  });

  final WorkshopDashboard? insights;
  final bool loading;
  final int days;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final locale = Localizations.localeOf(context).toString();

    if (loading) {
      return const WsSkeleton(lines: 4);
    }
    if (insights == null) {
      return WsSurface(
        header: WsSectionHeader(title: t(WorkshopAdminKeys.dashFlowTitle)),
        child: Text(
          t(WorkshopAdminKeys.dashFlowEmpty),
          style: type.body.copyWith(color: WsPalette.muted),
        ),
      );
    }

    final trend = insights!.trend;
    final totalCreated = trend.fold<int>(0, (sum, e) => sum + e.created);
    final totalPublished = trend.fold<int>(0, (sum, e) => sum + e.published);
    final turnaroundText = insights!.turnaround.sampleSize == 0
        ? t(WorkshopAdminKeys.dashNoData)
        : wsTurnaroundDuration(insights!.turnaround.averageMinutes);
    final turnaroundMeta = insights!.turnaround.sampleSize == 0
        ? null
        : t(WorkshopAdminKeys.dashScoredJobs).replaceAll(
            '{count}',
            wsCompactNumber(insights!.turnaround.sampleSize, locale: locale),
          );

    var maxDay = 1;
    for (final day in trend) {
      if (day.created > maxDay) maxDay = day.created;
      if (day.published > maxDay) maxDay = day.published;
    }

    final rangeCaption = t(WorkshopAdminKeys.dashLastDays)
        .replaceAll('{count}', wsCompactNumber(days, locale: locale));

    return WsSurface(
      header: WsSectionHeader(
        title: t(WorkshopAdminKeys.dashFlowTitle),
        subtitle: wsMetaLine([
          t(WorkshopAdminKeys.dashFlowSubtitle),
          rangeCaption,
        ]),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 24,
            runSpacing: 12,
            children: [
              _StatBlock(
                label: t(WorkshopAdminKeys.dashFlowCreated),
                value: wsCompactNumber(totalCreated, locale: locale),
                sublabel: t(WorkshopAdminKeys.dashPreviousPeriod).replaceAll(
                  '{count}',
                  wsCompactNumber(insights!.previousCreated, locale: locale),
                ),
              ),
              _StatBlock(
                label: t(WorkshopAdminKeys.dashFlowPublished),
                value: wsCompactNumber(totalPublished, locale: locale),
                sublabel: t(WorkshopAdminKeys.dashPreviousPeriod).replaceAll(
                  '{count}',
                  wsCompactNumber(insights!.previousPublished, locale: locale),
                ),
              ),
              _StatBlock(
                label: t(WorkshopAdminKeys.dashTurnaround),
                value: turnaroundText.isEmpty
                    ? t(WorkshopAdminKeys.dashNoData)
                    : turnaroundText,
                sublabel: turnaroundMeta,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            key: const Key('overview-flow-legend'),
            spacing: 16,
            runSpacing: 8,
            children: [
              _LegendDot(
                label: t(WorkshopAdminKeys.dashFlowCreated),
                color: WsPalette.accentSoft,
                borderColor: WsPalette.accent.withValues(alpha: 0.4),
              ),
              _LegendDot(
                label: t(WorkshopAdminKeys.dashFlowPublished),
                color: WsPalette.accent,
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (trend.isEmpty)
            Text(
              t(WorkshopAdminKeys.dashFlowEmpty),
              style: type.body.copyWith(color: WsPalette.muted),
            )
          else
            SizedBox(
              height: 88,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final day in trend)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Container(
                                height: 72 * (day.created / maxDay),
                                decoration: BoxDecoration(
                                  color: WsPalette.accentSoft,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Expanded(
                              child: Container(
                                height: 72 * (day.published / maxDay),
                                decoration: BoxDecoration(
                                  color: WsPalette.accent,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _QualitySurface extends StatelessWidget {
  const _QualitySurface({required this.quality, required this.loading});

  final DashboardQuality? quality;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final locale = Localizations.localeOf(context).toString();

    if (loading) {
      return const WsSkeleton(lines: 4);
    }
    if (quality == null) {
      return WsSurface(
        header: WsSectionHeader(title: t(WorkshopAdminKeys.dashQuality)),
        child: Text(
          t(WorkshopAdminKeys.dashNoData),
          style: type.body.copyWith(color: WsPalette.muted),
        ),
      );
    }

    final scoreText = quality!.averageScore == null
        ? t(WorkshopAdminKeys.dashNoData)
        : t(WorkshopAdminKeys.dashQualityValue)
              .replaceAll('{score}', wsLtr('${quality!.averageScore}'));
    final nonZeroGrades = quality!.grades
        .where((g) => g.count > 0)
        .toList(growable: false);

    return WsSurface(
      header: WsSectionHeader(title: t(WorkshopAdminKeys.dashQuality)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            scoreText,
            style: type.heroNumber.copyWith(color: WsPalette.ink),
          ),
          const SizedBox(height: 6),
          Text(
            wsMetaLine([
              t(WorkshopAdminKeys.dashScoredJobs).replaceAll(
                '{count}',
                wsCompactNumber(quality!.scoredJobs, locale: locale),
              ),
              if (quality!.safetyCappedJobs > 0)
                t(WorkshopAdminKeys.dashSafetyCapped).replaceAll(
                  '{count}',
                  wsCompactNumber(quality!.safetyCappedJobs, locale: locale),
                ),
            ]),
            style: type.meta.copyWith(color: WsPalette.muted),
          ),
          const SizedBox(height: 12),
          if (nonZeroGrades.isEmpty)
            Text(
              t(WorkshopAdminKeys.dashNoScoredJobs),
              style: type.meta.copyWith(color: WsPalette.muted),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in nonZeroGrades)
                  WsPill(
                    label:
                        '${wsLtr(g.grade)}: ${wsCompactNumber(g.count, locale: locale)}',
                    tone: g.grade == 'D' || g.grade == 'F'
                        ? WsTone.warning
                        : WsTone.neutral,
                    showDot: false,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _TeamSurface extends StatelessWidget {
  const _TeamSurface({
    required this.staff,
    required this.loading,
    required this.onOpenStaff,
  });

  final DashboardStaff? staff;
  final bool loading;
  final VoidCallback onOpenStaff;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final locale = Localizations.localeOf(context).toString();

    if (loading) {
      return const WsSkeleton(lines: 4);
    }
    final top = (staff?.top ?? const <DashboardStaffLoad>[]).take(3).toList();

    return WsSurface(
      header: WsSectionHeader(
        title: t(WorkshopAdminKeys.dashStaffTitle),
        subtitle: staff == null
            ? null
            : wsMetaLine([
                t(WorkshopAdminKeys.dashStaffTechnicians).replaceAll(
                  '{count}',
                  wsCompactNumber(staff!.technicians, locale: locale),
                ),
                t(WorkshopAdminKeys.dashWithOpenJobs).replaceAll(
                  '{count}',
                  wsCompactNumber(staff!.withOpenJobs, locale: locale),
                ),
              ]),
        action: WsButton(
          label: t(WorkshopAdminKeys.dashViewAll),
          onPressed: onOpenStaff,
          variant: WsButtonVariant.ghost,
        ),
      ),
      child: top.isEmpty
          ? Text(
              t(WorkshopAdminKeys.dashStaffEmpty),
              style: type.body.copyWith(color: WsPalette.muted),
            )
          : Column(
              children: [
                for (var i = 0; i < top.length; i++)
                  WsRowTile(
                    leadingIcon: Icons.person_outline,
                    onTap: onOpenStaff,
                    showDivider: i < top.length - 1,
                    title: Text(top[i].name),
                    subtitle: Text(
                      wsMetaLine([
                        t(WorkshopAdminKeys.dashStaffOpen).replaceAll(
                          '{count}',
                          wsCompactNumber(top[i].openJobs, locale: locale),
                        ),
                        t(WorkshopAdminKeys.dashStaffCompleted).replaceAll(
                          '{count}',
                          wsCompactNumber(top[i].completed, locale: locale),
                        ),
                      ]),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _TemplatesSurface extends StatelessWidget {
  const _TemplatesSurface({
    required this.templates,
    required this.loading,
    required this.onOpenTemplates,
  });

  final List<DashboardTemplateUsage>? templates;
  final bool loading;
  final VoidCallback onOpenTemplates;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final locale = Localizations.localeOf(context).toString();

    if (loading) {
      return const WsSkeleton(lines: 4);
    }
    final top = (templates ?? const <DashboardTemplateUsage>[])
        .take(3)
        .toList();

    return WsSurface(
      header: WsSectionHeader(
        title: t(WorkshopAdminKeys.templatesTab),
        action: WsButton(
          label: t(WorkshopAdminKeys.dashViewAll),
          onPressed: onOpenTemplates,
          variant: WsButtonVariant.ghost,
        ),
      ),
      child: top.isEmpty
          ? Text(
              t(WorkshopAdminKeys.dashNoData),
              style: type.body.copyWith(color: WsPalette.muted),
            )
          : Column(
              children: [
                for (var i = 0; i < top.length; i++)
                  WsRowTile(
                    leadingIcon: Icons.checklist_outlined,
                    onTap: onOpenTemplates,
                    showDivider: i < top.length - 1,
                    title: Text(top[i].name),
                    subtitle: Text(
                      wsMetaLine([
                        '${wsCompactNumber(top[i].jobs, locale: locale)} ${t(WorkshopAdminKeys.jobsTab).toLowerCase()}',
                        '${wsCompactNumber(top[i].published, locale: locale)} ${t(WorkshopAdminKeys.dashFlowPublished).toLowerCase()}',
                      ]),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _CustomersSurface extends StatelessWidget {
  const _CustomersSurface({required this.customers, required this.loading});

  final DashboardCustomers? customers;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final locale = Localizations.localeOf(context).toString();

    if (loading) {
      return const WsSkeleton(lines: 4);
    }
    final top = (customers?.top ?? const <DashboardCustomerLoad>[])
        .take(3)
        .toList();

    return WsSurface(
      header: WsSectionHeader(
        title: t(WorkshopAdminKeys.dashCustomersTitle),
        subtitle: customers == null
            ? null
            : wsMetaLine([
                '${t(WorkshopAdminKeys.dashCustomersServed)}: ${wsCompactNumber(customers!.served, locale: locale)}',
                '${t(WorkshopAdminKeys.dashCustomersRepeat)}: ${wsCompactNumber(customers!.repeat, locale: locale)}',
              ]),
      ),
      child: top.isEmpty
          ? Text(
              t(WorkshopAdminKeys.dashCustomersEmpty),
              style: type.body.copyWith(color: WsPalette.muted),
            )
          : Column(
              children: [
                for (var i = 0; i < top.length; i++)
                  WsRowTile(
                    leadingIcon: Icons.business_outlined,
                    showDivider: i < top.length - 1,
                    title: Text(top[i].name),
                    trailing: WsLtrText(
                      wsCompactNumber(top[i].jobs, locale: locale),
                      style: type.number.copyWith(color: WsPalette.ink),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _ReportsSurface extends StatelessWidget {
  const _ReportsSurface({required this.reports, required this.loading});

  final DashboardReports? reports;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final locale = Localizations.localeOf(context).toString();

    if (loading) {
      return const WsSkeleton(lines: 4);
    }
    if (reports == null) {
      return WsSurface(
        header: WsSectionHeader(title: t(WorkshopAdminKeys.dashReportsTitle)),
        child: Text(
          t(WorkshopAdminKeys.dashNoData),
          style: type.body.copyWith(color: WsPalette.muted),
        ),
      );
    }

    return WsSurface(
      header: WsSectionHeader(title: t(WorkshopAdminKeys.dashReportsTitle)),
      child: Column(
        children: [
          _MetricRow(
            label: t(WorkshopAdminKeys.dashReportVersions),
            value: wsCompactNumber(reports!.versions, locale: locale),
          ),
          const SizedBox(height: 10),
          _MetricRow(
            label: t(WorkshopAdminKeys.dashPublishedReports),
            value: wsCompactNumber(reports!.published, locale: locale),
          ),
          const SizedBox(height: 10),
          _MetricRow(
            label: t(WorkshopAdminKeys.dashDocumentsReady),
            value: t(WorkshopAdminKeys.dashDocumentsTotal)
                .replaceAll(
                  '{ready}',
                  wsCompactNumber(reports!.readyDocuments, locale: locale),
                )
                .replaceAll(
                  '{total}',
                  wsCompactNumber(reports!.documents, locale: locale),
                ),
          ),
          const SizedBox(height: 10),
          _MetricRow(
            label: t(WorkshopAdminKeys.dashDocumentsFailed),
            value: wsCompactNumber(reports!.failedDocuments, locale: locale),
          ),
          const SizedBox(height: 10),
          _MetricRow(
            label: t(WorkshopAdminKeys.dashActiveLinks),
            value: wsCompactNumber(reports!.activeLinks, locale: locale),
          ),
          const SizedBox(height: 10),
          _MetricRow(
            label: t(WorkshopAdminKeys.dashRevokedLinks),
            value: wsCompactNumber(reports!.revokedLinks, locale: locale),
          ),
          const SizedBox(height: 10),
          _MetricRow(
            label: t(WorkshopAdminKeys.dashExports),
            value: wsBytes(reports!.exportBytes),
          ),
        ],
      ),
    );
  }
}

class _ActivitySurface extends StatelessWidget {
  const _ActivitySurface({
    required this.activity,
    required this.loading,
    required this.statuses,
    required this.onOpenJobDetail,
  });

  final List<DashboardActivity>? activity;
  final bool loading;
  final List<ReferenceRecord> statuses;
  final ValueChanged<String> onOpenJobDetail;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;

    if (loading) {
      return const WsSkeleton(lines: 4);
    }
    final items = activity ?? const <DashboardActivity>[];

    return WsSurface(
      header: WsSectionHeader(title: t(WorkshopAdminKeys.dashActivityTitle)),
      child: items.isEmpty
          ? Text(
              t(WorkshopAdminKeys.dashActivityEmpty),
              style: type.body.copyWith(color: WsPalette.muted),
            )
          : Column(
              children: [
                for (var i = 0; i < items.length; i++)
                  _ActivityRow(
                    item: items[i],
                    statuses: statuses,
                    showDivider: i < items.length - 1,
                    onTap: () => onOpenJobDetail(items[i].jobId),
                  ),
              ],
            ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.item,
    required this.statuses,
    required this.showDivider,
    required this.onTap,
  });

  final DashboardActivity item;
  final List<ReferenceRecord> statuses;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final fromInfo = _resolveStatus(t, statuses, item.fromStatus);
    final toInfo = _resolveStatus(t, statuses, item.toStatus);
    final age = wsRelativeTime(
      item.occurredAt,
      minutes: t(WorkshopAdminKeys.dashAgoMinutes),
      hours: t(WorkshopAdminKeys.dashAgoHours),
      days: t(WorkshopAdminKeys.dashAgoDays),
    );

    return WsRowTile(
      leadingIcon: Icons.history,
      onTap: onTap,
      showDivider: showDivider,
      title: Text(
        wsMetaLine([
          wsLtr(item.reference),
          '${fromInfo.label} \u2192 ${toInfo.label}',
        ]),
      ),
      subtitle: Text(wsMetaLine([item.actor, age])),
      trailing: WsPill(label: toInfo.label, tone: toInfo.tone),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return Row(
      children: [
        Expanded(
          child: Text(label, style: type.body.copyWith(color: WsPalette.muted)),
        ),
        const SizedBox(width: 12),
        WsLiveCounter(
          label: label,
          value: value,
          child: WsLtrText(
            value,
            style: type.number.copyWith(color: WsPalette.ink),
          ),
        ),
      ],
    );
  }
}

class _StatBlock extends StatelessWidget {
  const _StatBlock({required this.label, required this.value, this.sublabel});

  final String label;
  final String value;
  final String? sublabel;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: type.meta.copyWith(color: WsPalette.muted)),
        const SizedBox(height: 4),
        WsLtrText(value, style: type.heroNumber.copyWith(color: WsPalette.ink)),
        if (sublabel != null && sublabel!.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(sublabel!, style: type.meta.copyWith(color: WsPalette.muted)),
        ],
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.label,
    required this.color,
    this.borderColor,
  });

  final String label;
  final Color color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
            border: borderColor == null
                ? null
                : Border.all(color: borderColor!),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: type.meta.copyWith(color: WsPalette.muted)),
      ],
    );
  }
}

class _OverviewSkeleton extends StatelessWidget {
  const _OverviewSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WsSkeleton(lines: 4),
        SizedBox(height: 16),
        WsSkeleton(lines: 3),
        SizedBox(height: 16),
        WsSkeleton(lines: 3),
      ],
    );
  }
}

({String label, WsTone tone}) _resolveStatus(
  UiStrings t,
  List<ReferenceRecord> statuses,
  String code,
) {
  for (final record in statuses) {
    if (record.code == code) {
      final label = record.labelKey.isNotEmpty
          ? t(UiMessageKey.workshopAdmin(record.labelKey))
          : code;
      return (label: label, tone: wsToneFromString(record.tone));
    }
  }
  return (label: t(WorkshopAdminKeys.status), tone: WsTone.neutral);
}
