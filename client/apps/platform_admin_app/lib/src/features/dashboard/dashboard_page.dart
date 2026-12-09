import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';
import 'package:platform_admin_app/src/features/dashboard/dashboard_sections.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_dashboard_models.dart';
import 'package:platform_admin_app/src/platform_providers.dart';
import 'package:platform_admin_app/src/ui/pt_palette.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';
import 'package:platform_admin_app/src/ui/pt_shell.dart';
import 'package:platform_admin_app/src/ui/pt_tokens.dart';
import 'package:reference_data/reference_data.dart';

/// Platform Admin Control Room dashboard (`/dashboard`).
class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  int _days = 14;
  PlatformDashboard? _lastDashboard;

  void _refresh() {
    ref.invalidate(overviewProvider);
    ref.invalidate(platformDashboardProvider(_days));
  }

  void _navigate(String route) {
    try {
      context.go(route);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final overviewAsync = ref.watch(overviewProvider);
    final dashboardAsync = ref.watch(platformDashboardProvider(_days));
    final jobStatuses =
        ref.watch(statusesProvider('job')).value ?? const <ReferenceRecord>[];
    final latest = dashboardAsync.value;
    if (latest != null) {
      _lastDashboard = latest;
    }

    return PtShell(
      currentRoute: '/dashboard',
      onNavigate: _navigate,
      child: overviewAsync.when(
        loading: () => const DashboardSkeleton(),
        error: (_, _) => Padding(
          padding: context.ptGutterInsets.add(
            const EdgeInsets.symmetric(vertical: 24),
          ),
          child: PtError(
            key: const Key('dash-error-card'),
            message: strings(PlatformAdminKeys.dashboardInsightsError),
            retryLabel: strings(PlatformAdminKeys.dashboardInsightsRetry),
            onRetry: _refresh,
          ),
        ),
        data: (summary) {
          if (summary.isEmpty) {
            return Padding(
              padding: context.ptGutterInsets.add(
                const EdgeInsets.symmetric(vertical: 24),
              ),
              child: PtEmpty(
                key: const Key('dash-empty-card'),
                icon: Icons.apartment_rounded,
                title: strings(PlatformAdminKeys.emptyWorkshopsTitle),
                message: strings(PlatformAdminKeys.emptyWorkshopsBody),
                action: PtButton(
                  key: const Key('dash-empty-add-workshop'),
                  label: strings(PlatformAdminKeys.pageWorkshopsAdd),
                  onPressed: () => _navigate('/workshops/new'),
                ),
              ),
            );
          }

          return _DashboardBody(
            strings: strings,
            summary: summary,
            dashboard: _lastDashboard,
            jobStatuses: jobStatuses,
            dashboardFailed: dashboardAsync.hasError,
            days: _days,
            onDaysChanged: (value) => setState(() => _days = value),
            onRefresh: _refresh,
            onRetryDashboard: () =>
                ref.invalidate(platformDashboardProvider(_days)),
            onNavigate: _navigate,
          );
        },
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({
    required this.strings,
    required this.summary,
    required this.dashboard,
    required this.jobStatuses,
    required this.dashboardFailed,
    required this.days,
    required this.onDaysChanged,
    required this.onRefresh,
    required this.onRetryDashboard,
    required this.onNavigate,
  });

  final UiStrings strings;
  final OverviewSummary summary;
  final PlatformDashboard? dashboard;
  final List<ReferenceRecord> jobStatuses;
  final bool dashboardFailed;
  final int days;
  final ValueChanged<int> onDaysChanged;
  final VoidCallback onRefresh;
  final VoidCallback onRetryDashboard;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isPhone = width < PtBreakpoints.phone;
    final hasWatchlist =
        summary.localizedAlerts.isNotEmpty || summary.checklist.issues > 0;
    final d = dashboard;

    final updatedText = d == null
        ? ''
        : strings(PlatformAdminKeys.dashUpdated, {
            'time': formatRelativeWords(
              strings,
              DateTime.tryParse(d.generatedAt),
            ),
          });
    final dateText = formatHeaderDate(context, d?.today.date ?? '');

    String rangeLabel(int v) => switch (v) {
      7 => strings(PlatformAdminKeys.dashRange7d),
      30 => strings(PlatformAdminKeys.dashRange30d),
      _ => strings(PlatformAdminKeys.dashRange14d),
    };

    final header = _DashboardHeader(
      title: strings(PlatformAdminKeys.dashControlRoom),
      subtitle: '${strings(PlatformAdminKeys.pageDashboardSubtitle)} · $dateText',
      updatedText: updatedText,
      days: days,
      daysLabelOf: rangeLabel,
      refreshLabel: strings(PlatformAdminKeys.dashboardInsightsRetry),
      onDaysChanged: onDaysChanged,
      onRefresh: onRefresh,
    );

    final ribbon = DashboardRibbon(
      strings: strings,
      dashboard: d,
      summary: summary,
    );

    final watchlist = hasWatchlist
        ? DashboardWatchlistCard(
            strings: strings,
            summary: summary,
            onNavigate: onNavigate,
          )
        : null;

    final scrollPadding = context.ptGutterInsets.add(
      EdgeInsets.only(top: 24, bottom: isPhone ? 108 : 24),
    );

    if (d == null) {
      return SingleChildScrollView(
        padding: scrollPadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            const SizedBox(height: 16),
            ribbon,
            if (dashboardFailed) ...[
              const SizedBox(height: 16),
              PtError(
                key: const Key('dash-insights-error'),
                message: strings(PlatformAdminKeys.dashboardInsightsError),
                retryLabel: strings(PlatformAdminKeys.dashboardInsightsRetry),
                onRetry: onRetryDashboard,
              ),
            ],
            if (watchlist != null) ...[
              const SizedBox(height: 16),
              watchlist,
            ],
          ],
        ),
      );
    }

    final flow = DashboardFlowCard(strings: strings, dashboard: d, days: days);
    final quality = DashboardQualityCard(strings: strings, quality: d.quality);
    final workshops = DashboardWorkshopsCard(
      strings: strings,
      workshops: d.workshops,
      onOpenWorkshop: (id) => onNavigate('/workshops/$id'),
    );
    final staff = DashboardStaffCard(strings: strings, staff: d.staff);
    final jobs = DashboardJobsCard(
      strings: strings,
      jobs: d.jobs,
      jobStatuses: jobStatuses,
    );
    final config = DashboardConfigCard(
      strings: strings,
      config: d.config,
      onOpenHealth: () => onNavigate('/checklist/health'),
    );
    final reports = DashboardReportsCard(
      strings: strings,
      reports: d.reports,
      onOpenDocumentTypes: () => onNavigate('/reports/document-types'),
    );
    final templates = DashboardTemplatesCard(
      strings: strings,
      topTemplates: d.topTemplates,
      onOpenTemplates: () => onNavigate('/checklist/templates'),
    );
    final activity = DashboardActivityCard(
      strings: strings,
      activity: d.activity,
      onOpenWorkshop: (id) => onNavigate('/workshops/$id'),
      onViewAll: () => onNavigate('/audit-log'),
    );

    final Widget body;
    if (width >= PtBreakpoints.tablet) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ribbon,
          const SizedBox(height: 16),
          if (watchlist != null)
            _WeightedRow(
              children: [
                (flex: 4, child: watchlist),
                (flex: 8, child: flow),
              ],
            )
          else
            flow,
          const SizedBox(height: 16),
          _WeightedRow(
            children: [
              (flex: 4, child: quality),
              (flex: 8, child: jobs),
            ],
          ),
          const SizedBox(height: 16),
          _WeightedRow(
            children: [
              (flex: 5, child: workshops),
              (flex: 3, child: staff),
              (flex: 4, child: config),
            ],
          ),
          const SizedBox(height: 16),
          _WeightedRow(
            children: [
              (flex: 6, child: reports),
              (flex: 3, child: templates),
              (flex: 3, child: activity),
            ],
          ),
        ],
      );
    } else if (width >= PtBreakpoints.phone) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ribbon,
          const SizedBox(height: 16),
          if (watchlist != null) ...[
            watchlist,
            const SizedBox(height: 16),
          ],
          flow,
          const SizedBox(height: 16),
          _WeightedRow(
            children: [
              (flex: 1, child: quality),
              (flex: 1, child: workshops),
            ],
          ),
          const SizedBox(height: 16),
          _WeightedRow(
            children: [
              (flex: 1, child: jobs),
              (flex: 1, child: staff),
            ],
          ),
          const SizedBox(height: 16),
          _WeightedRow(
            children: [
              (flex: 1, child: config),
              (flex: 1, child: templates),
            ],
          ),
          const SizedBox(height: 16),
          reports,
          const SizedBox(height: 16),
          activity,
        ],
      );
    } else {
      body = Column(
        key: const Key('dash-phone-stack'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ribbon,
          if (watchlist != null) ...[const SizedBox(height: 16), watchlist],
          const SizedBox(height: 16),
          flow,
          const SizedBox(height: 16),
          quality,
          const SizedBox(height: 16),
          workshops,
          const SizedBox(height: 16),
          jobs,
          const SizedBox(height: 16),
          config,
          const SizedBox(height: 16),
          reports,
          const SizedBox(height: 16),
          templates,
          const SizedBox(height: 16),
          staff,
          const SizedBox(height: 16),
          activity,
        ],
      );
    }

    return SingleChildScrollView(
      padding: scrollPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          if (dashboardFailed) ...[
            const SizedBox(height: 12),
            PtBanner(
              tone: PtTone.warning,
              message: strings(PlatformAdminKeys.dashboardInsightsError),
              action: PtButton(
                label: strings(PlatformAdminKeys.dashboardInsightsRetry),
                variant: PtButtonVariant.tonal,
                onPressed: onRetryDashboard,
              ),
            ),
          ],
          const SizedBox(height: 16),
          body,
        ],
      ),
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({
    required this.title,
    required this.subtitle,
    required this.updatedText,
    required this.days,
    required this.daysLabelOf,
    required this.refreshLabel,
    required this.onDaysChanged,
    required this.onRefresh,
  });

  final String title;
  final String subtitle;
  final String updatedText;
  final int days;
  final String Function(int) daysLabelOf;
  final String refreshLabel;
  final ValueChanged<int> onDaysChanged;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final isWide = MediaQuery.sizeOf(context).width >= PtBreakpoints.phone;

    final controls = Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 180,
          child: PtSegmented<int>(
            key: const Key('dash-range-segmented'),
            values: const <int>[7, 14, 30],
            selected: days,
            labelOf: daysLabelOf,
            onChanged: onDaysChanged,
          ),
        ),
        if (updatedText.isNotEmpty)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.schedule_rounded,
                size: 14,
                color: PtPalette.muted,
              ),
              const SizedBox(width: 4),
              Text(updatedText, style: type.micro),
            ],
          ),
        PtIconButton(
          key: const Key('dash-refresh-button'),
          icon: Icons.refresh_rounded,
          semanticLabel: refreshLabel,
          onPressed: onRefresh,
        ),
      ],
    );

    if (!isWide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: type.display),
          const SizedBox(height: 4),
          Text(subtitle, style: type.meta),
          const SizedBox(height: 12),
          Row(
            children: [
              SizedBox(
                width: 152,
                child: PtSegmented<int>(
                  key: const Key('dash-range-segmented'),
                  values: const <int>[7, 14, 30],
                  selected: days,
                  labelOf: daysLabelOf,
                  onChanged: onDaysChanged,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (updatedText.isNotEmpty) ...[
                      const Icon(
                        Icons.schedule_rounded,
                        size: 14,
                        color: PtPalette.muted,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          updatedText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.micro,
                        ),
                      ),
                    ],
                    PtIconButton(
                      key: const Key('dash-refresh-button'),
                      icon: Icons.refresh_rounded,
                      semanticLabel: refreshLabel,
                      onPressed: onRefresh,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: type.display),
              const SizedBox(height: 4),
              Text(subtitle, style: type.meta),
            ],
          ),
        ),
        const SizedBox(width: 16),
        controls,
      ],
    );
  }
}

class _WeightedRow extends StatelessWidget {
  const _WeightedRow({required this.children});

  final List<({int flex, Widget child})> children;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: 16),
          Expanded(flex: children[i].flex, child: children[i].child),
        ],
      ],
    );
  }
}
