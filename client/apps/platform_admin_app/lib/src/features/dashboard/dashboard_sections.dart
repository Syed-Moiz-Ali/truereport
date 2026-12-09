import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:l10n/l10n.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_dashboard_models.dart';
import 'package:platform_admin_app/src/ui/pt_palette.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';
import 'package:platform_admin_app/src/ui/pt_tokens.dart';

String formatBytesCompact(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = <String>['B', 'KB', 'MB', 'GB'];
  var value = bytes.toDouble();
  var idx = 0;
  while (value >= 1024 && idx < units.length - 1) {
    value /= 1024;
    idx++;
  }
  final formatted = idx == 0 ? value.toInt().toString() : value.toStringAsFixed(1);
  return '$formatted ${units[idx]}';
}

String formatRelativeTime(DateTime? dt) {
  if (dt == null) return '';
  final diff = DateTime.now().toUtc().difference(dt.toUtc());
  if (diff.inMinutes < 1) return '<1m';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m';
  if (diff.inHours < 24) return '${diff.inHours}h';
  return '${diff.inDays}d';
}

String humanizePlatformCode(String raw) {
  final words = raw
      .trim()
      .replaceAll('_', ' ')
      .replaceAll('-', ' ')
      .toLowerCase()
      .split(' ')
      .where((w) => w.isNotEmpty)
      .toList(growable: false);
  if (words.isEmpty) return '';
  final first = words.first;
  return <String>[
    '${first[0].toUpperCase()}${first.substring(1)}',
    ...words.skip(1),
  ].join(' ');
}

String _resolveAlertKey(
  UiStrings strings,
  String key,
  Map<String, String> args,
) {
  if (key.isEmpty) return '';
  final template = strings.resolveFlatKey(key);
  if (template == null || template.trim().isEmpty) return '';
  var value = template;
  for (final entry in args.entries) {
    value = value.replaceAll('{${entry.key}}', entry.value);
  }
  return value;
}

class DashboardRibbon extends StatelessWidget {
  const DashboardRibbon({
    required this.strings,
    required this.dashboard,
    required this.summary,
    super.key,
  });

  final UiStrings strings;
  final PlatformDashboard? dashboard;
  final OverviewSummary summary;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final wide = MediaQuery.sizeOf(context).width >= PtBreakpoints.phone;
    final d = dashboard;

    final List<({String label, String value, String? meta})> items;
    if (d != null) {
      items = <({String label, String value, String? meta})>[
        (
          label: strings(PlatformAdminKeys.dashActiveWorkshops),
          value: '${d.workshops.active}',
          meta: '${d.workshops.active} / ${d.workshops.total}',
        ),
        (
          label: strings(PlatformAdminKeys.dashActiveJobs),
          value: '${d.jobs.active}',
          meta: null,
        ),
        (
          label: strings(PlatformAdminKeys.dashPendingReviews),
          value: '${d.jobs.pendingReview}',
          meta: null,
        ),
        (
          label: strings(PlatformAdminKeys.dashPublishedReports),
          value: '${d.reports.published}',
          meta: null,
        ),
        (
          label: strings(PlatformAdminKeys.dashLanguagesLive),
          value: '${d.config.languagesLive}',
          meta: null,
        ),
      ];
    } else if (summary.metricCards.isNotEmpty) {
      items = [
        for (final card in summary.metricCards)
          (
            label: strings.resolveFlatKey(card.labelKey) ?? card.code,
            value: card.value,
            meta: null,
          ),
      ];
    } else {
      items = const <({String label, String value, String? meta})>[];
    }

    return PtSurface(
      key: const Key('dash-kpi-ribbon'),
      tone: PtSurfaceTone.hero,
      child: items.isEmpty
          ? Text(
              strings(PlatformAdminKeys.dashboardInsightsError),
              style: type.body.copyWith(color: PtPalette.onAccent),
            )
          : Wrap(
              spacing: 24,
              runSpacing: 16,
              children: [
                for (final item in items)
                  SizedBox(
                    width: wide ? 190 : 140,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.meta.copyWith(
                            color: PtPalette.onAccent.withValues(alpha: 0.84),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.value,
                          style: type.hero.copyWith(color: PtPalette.onAccent),
                        ),
                        if (item.meta != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            item.meta!,
                            style: type.micro.copyWith(
                              color: PtPalette.onAccent.withValues(alpha: 0.78),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

class DashboardWatchlistCard extends StatelessWidget {
  const DashboardWatchlistCard({
    required this.strings,
    required this.summary,
    required this.onNavigate,
    super.key,
  });

  final UiStrings strings;
  final OverviewSummary summary;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    final alerts = summary.localizedAlerts;
    final checklistIssues = summary.checklist.issues;

    return PtSurface(
      key: const Key('dash-watchlist-card'),
      header: PtSectionHeader(
        title: strings(PlatformAdminKeys.dashWatchlist),
      ),
      trailing: PtPill(
        label: '${alerts.length + (checklistIssues > 0 ? 1 : 0)}',
        tone: PtTone.warning,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < alerts.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _WatchlistAlertRow(
              alert: alerts[i],
              strings: strings,
              onNavigate: onNavigate,
            ),
          ],
          if (checklistIssues > 0) ...[
            if (alerts.isNotEmpty) const SizedBox(height: 10),
            PtBanner(
              key: const Key('dash-watchlist-checklist-issues'),
              tone: PtTone.warning,
              title: strings(PlatformAdminKeys.dashChecklistHealth),
              message: '$checklistIssues',
              action: PtButton(
                key: const Key('dash-watchlist-checklist-action'),
                label: strings(PlatformAdminKeys.dashboardAlertChecklistAction),
                variant: PtButtonVariant.tonal,
                onPressed: () => onNavigate('/checklist/health'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WatchlistAlertRow extends StatelessWidget {
  const _WatchlistAlertRow({
    required this.alert,
    required this.strings,
    required this.onNavigate,
  });

  final OverviewLocalizedAlert alert;
  final UiStrings strings;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    final tone = switch (alert.severity.toUpperCase()) {
      'CRITICAL' || 'DANGER' || 'ERROR' => PtTone.danger,
      'INFO' => PtTone.info,
      _ => PtTone.warning,
    };
    final title = _resolveAlertKey(strings, alert.titleKey, alert.args);
    final body = _resolveAlertKey(strings, alert.bodyKey, alert.args);
    final actionLabel =
        _resolveAlertKey(strings, alert.actionLabelKey, alert.args);

    return PtBanner(
      key: Key('dash-alert-${alert.code}'),
      tone: tone,
      title: title.isEmpty ? humanizePlatformCode(alert.code) : title,
      message: body,
      action: alert.actionRoute.trim().isNotEmpty && actionLabel.isNotEmpty
          ? PtButton(
              key: Key('dash-alert-action-${alert.code}'),
              label: actionLabel,
              variant: tone == PtTone.danger
                  ? PtButtonVariant.danger
                  : PtButtonVariant.tonal,
              onPressed: () => onNavigate(alert.actionRoute),
            )
          : null,
    );
  }
}

class DashboardFlowCard extends StatelessWidget {
  const DashboardFlowCard({
    required this.strings,
    required this.dashboard,
    required this.days,
    super.key,
  });

  final UiStrings strings;
  final PlatformDashboard dashboard;
  final int days;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final trend = dashboard.trend;
    var maxVal = 1;
    for (final day in trend) {
      if (day.created > maxVal) maxVal = day.created;
      if (day.published > maxVal) maxVal = day.published;
    }

    final turnaround = dashboard.turnaround;
    final turnaroundText = turnaround.sampleSize == 0 ||
            turnaround.averageMinutes == null
        ? strings(PlatformAdminKeys.dashNoData)
        : '${turnaround.averageMinutes}m (${turnaround.sampleSize})';

    return PtSurface(
      key: const Key('dash-flow-card'),
      header: PtSectionHeader(
        title: strings(PlatformAdminKeys.dashFlow),
        subtitle: strings(PlatformAdminKeys.dashboardDays, {'count': '$days'}),
      ),
      trailing: Wrap(
        spacing: 12,
        children: [
          _LegendDot(
            color: PtPalette.accent,
            label: strings(PlatformAdminKeys.dashboardFlowCreated),
          ),
          _LegendDot(
            color: PtPalette.info,
            label: strings(PlatformAdminKeys.dashboardFlowPublished),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trend.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                strings(PlatformAdminKeys.dashboardFlowEmpty),
                style: type.meta,
              ),
            )
          else
            SizedBox(
              height: 112,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final day in trend)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Expanded(
                              child: FractionallySizedBox(
                                heightFactor: (day.created / maxVal).clamp(
                                  0.06,
                                  1.0,
                                ),
                                alignment: Alignment.bottomCenter,
                                child: Container(
                                  decoration: const BoxDecoration(
                                    color: PtPalette.accent,
                                    borderRadius: BorderRadius.vertical(
                                      top: Radius.circular(4),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Expanded(
                              child: FractionallySizedBox(
                                heightFactor: (day.published / maxVal).clamp(
                                  0.06,
                                  1.0,
                                ),
                                alignment: Alignment.bottomCenter,
                                child: Container(
                                  decoration: const BoxDecoration(
                                    color: PtPalette.info,
                                    borderRadius: BorderRadius.vertical(
                                      top: Radius.circular(4),
                                    ),
                                  ),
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
          const SizedBox(height: 14),
          const Divider(height: 1, color: PtPalette.border),
          const SizedBox(height: 12),
          Wrap(
            spacing: 24,
            runSpacing: 8,
            children: [
              _MiniMetric(
                label: strings(PlatformAdminKeys.dashboardFlowCreated),
                value: '${dashboard.previousCreated}',
              ),
              _MiniMetric(
                label: strings(PlatformAdminKeys.dashboardFlowPublished),
                value: '${dashboard.previousPublished}',
              ),
              _MiniMetric(
                label: strings(PlatformAdminKeys.dashFlow),
                value: turnaroundText,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class DashboardQualityCard extends StatelessWidget {
  const DashboardQualityCard({
    required this.strings,
    required this.quality,
    super.key,
  });

  final UiStrings strings;
  final PlatformQuality quality;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final avg = quality.averageScore;
    final maxGrade = quality.grades.fold<int>(
      1,
      (best, g) => g.count > best ? g.count : best,
    );

    return PtSurface(
      key: const Key('dash-quality-card'),
      header: PtSectionHeader(
        title: strings(PlatformAdminKeys.dashJobs),
        subtitle: '${quality.scoredJobs} · ${quality.safetyCappedJobs}',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: avg == null
                      ? strings(PlatformAdminKeys.dashNoData)
                      : '$avg',
                  style: type.hero,
                ),
                if (avg != null)
                  TextSpan(
                    text: ' / 100',
                    style: type.meta,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (quality.grades.isEmpty)
            Text(strings(PlatformAdminKeys.dashNoData), style: type.meta)
          else
            for (final g in quality.grades) ...[
              _BarRow(
                label: g.grade,
                value: g.count,
                max: maxGrade,
                color: PtPalette.accent,
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

class DashboardWorkshopsCard extends StatelessWidget {
  const DashboardWorkshopsCard({
    required this.strings,
    required this.workshops,
    required this.onOpenWorkshop,
    super.key,
  });

  final UiStrings strings;
  final PlatformDashboardWorkshops workshops;
  final ValueChanged<String> onOpenWorkshop;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return PtSurface(
      key: const Key('dash-workshops-card'),
      header: PtSectionHeader(
        title: strings(PlatformAdminKeys.dashWorkshops),
        subtitle:
            '${workshops.active} / ${workshops.total} · ${workshops.disabled}',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (workshops.top.isEmpty)
            Text(
              strings(PlatformAdminKeys.dashboardWorkshopsEmpty),
              style: type.meta,
            )
          else
            for (var i = 0; i < workshops.top.length; i++)
              PtRowTile(
                key: Key('dash-workshop-leader-${workshops.top[i].id}'),
                showDivider: i < workshops.top.length - 1,
                title: Text(
                  workshops.top[i].name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.body.copyWith(fontWeight: FontWeight.w600),
                ),
                trailing: Text('${workshops.top[i].jobs}', style: type.number),
                onTap: () => onOpenWorkshop(workshops.top[i].id),
              ),
        ],
      ),
    );
  }
}

class DashboardStaffCard extends StatelessWidget {
  const DashboardStaffCard({
    required this.strings,
    required this.staff,
    super.key,
  });

  final UiStrings strings;
  final PlatformDashboardStaff staff;

  @override
  Widget build(BuildContext context) {
    return PtSurface(
      key: const Key('dash-staff-card'),
      header: PtSectionHeader(title: strings(PlatformAdminKeys.dashStaff)),
      child: Wrap(
        spacing: 20,
        runSpacing: 12,
        children: [
          _MiniMetric(
            label: strings(CommonKeys.roleWorkshopAdmin),
            value: '${staff.admins}',
          ),
          _MiniMetric(
            label: strings(PlatformAdminKeys.dashTechnicians),
            value: '${staff.technicians}',
          ),
          _MiniMetric(
            label: strings(PlatformAdminKeys.dashboardFlowCreated),
            value: '+${staff.createdInRange}',
          ),
        ],
      ),
    );
  }
}

class DashboardJobsCard extends StatelessWidget {
  const DashboardJobsCard({
    required this.strings,
    required this.jobs,
    super.key,
  });

  final UiStrings strings;
  final PlatformDashboardJobs jobs;

  @override
  Widget build(BuildContext context) {
    final maxCount = jobs.byStatus.values.fold<int>(
      1,
      (best, v) => v > best ? v : best,
    );
    return PtSurface(
      key: const Key('dash-jobs-card'),
      header: PtSectionHeader(
        title: strings(PlatformAdminKeys.dashboardStatusTitle),
        subtitle:
            '${jobs.total} · ${jobs.active} · ${jobs.pendingReview} · ${jobs.published}',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final entry in jobs.byStatus.entries) ...[
            _BarRow(
              label: humanizePlatformCode(entry.key),
              value: entry.value,
              max: maxCount,
              color: PtPalette.info,
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class DashboardConfigCard extends StatelessWidget {
  const DashboardConfigCard({
    required this.strings,
    required this.config,
    required this.onOpenHealth,
    super.key,
  });

  final UiStrings strings;
  final PlatformDashboardConfig config;
  final VoidCallback onOpenHealth;

  @override
  Widget build(BuildContext context) {
    return PtSurface(
      key: const Key('dash-config-card'),
      header: PtSectionHeader(title: strings(PlatformAdminKeys.dashConfig)),
      trailing: PtIconButton(
        key: const Key('dash-config-health-action'),
        icon: Icons.arrow_outward_rounded,
        semanticLabel: strings(PlatformAdminKeys.pageHealthTitle),
        onPressed: onOpenHealth,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 12,
            children: [
              _MiniMetric(
                label: strings(PlatformAdminKeys.dashboardConfigTemplates),
                value: '${config.templates}',
              ),
              _MiniMetric(
                label: strings(PlatformAdminKeys.dashboardConfigVersions),
                value: '${config.templateVersions}',
              ),
              _MiniMetric(
                label: strings(PlatformAdminKeys.dashboardConfigCategories),
                value: '${config.categories}',
              ),
              _MiniMetric(
                label: strings(PlatformAdminKeys.dashboardConfigItems),
                value: '${config.items}',
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PtPill(
                label:
                    '${strings(PlatformAdminKeys.dashboardLanguagesLive)}: ${config.languagesLive}',
                tone: PtTone.success,
              ),
              PtPill(
                label:
                    '${strings(PlatformAdminKeys.dashboardLanguagesTranslating)}: ${config.languagesTranslating}',
                tone: PtTone.info,
              ),
              PtPill(
                label:
                    '${strings(PlatformAdminKeys.dashboardLanguagesReview)}: ${config.languagesReview}',
                tone: PtTone.warning,
              ),
              PtPill(
                label:
                    '${strings(PlatformAdminKeys.dashboardLanguagesDraft)}: ${config.languagesDraft}',
                tone: PtTone.neutral,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class DashboardReportsCard extends StatelessWidget {
  const DashboardReportsCard({
    required this.strings,
    required this.reports,
    required this.onOpenDocumentTypes,
    super.key,
  });

  final UiStrings strings;
  final PlatformDashboardReports reports;
  final VoidCallback onOpenDocumentTypes;

  @override
  Widget build(BuildContext context) {
    return PtSurface(
      key: const Key('dash-reports-card'),
      header: PtSectionHeader(title: strings(PlatformAdminKeys.dashReports)),
      trailing: PtIconButton(
        key: const Key('dash-reports-action'),
        icon: Icons.arrow_outward_rounded,
        semanticLabel: strings(PlatformAdminKeys.navReports),
        onPressed: onOpenDocumentTypes,
      ),
      child: Wrap(
        spacing: 24,
        runSpacing: 14,
        children: [
          _MiniMetric(
            label: strings(PlatformAdminKeys.dashboardReportsVersions),
            value: '${reports.versions}',
          ),
          _MiniMetric(
            label: strings(PlatformAdminKeys.dashboardFlowPublished),
            value: '${reports.published}',
          ),
          _MiniMetric(
            label: strings(PlatformAdminKeys.dashboardReportsDocumentsReady),
            value: '${reports.readyDocuments} / ${reports.documents}',
          ),
          _MiniMetric(
            label: strings(PlatformAdminKeys.dashboardReportsDocumentsFailed),
            value: '${reports.failedDocuments}',
          ),
          _MiniMetric(
            label: strings(PlatformAdminKeys.dashboardReportsExports),
            value: formatBytesCompact(reports.exportBytes),
          ),
          _MiniMetric(
            label: strings(PlatformAdminKeys.dashboardReportsActiveLinks),
            value: '${reports.activeLinks}',
          ),
          _MiniMetric(
            label: strings(PlatformAdminKeys.dashboardReportsRevokedLinks),
            value: '${reports.revokedLinks}',
          ),
        ],
      ),
    );
  }
}

class DashboardTemplatesCard extends StatelessWidget {
  const DashboardTemplatesCard({
    required this.strings,
    required this.topTemplates,
    required this.onOpenTemplates,
    super.key,
  });

  final UiStrings strings;
  final List<PlatformTemplateUsage> topTemplates;
  final VoidCallback onOpenTemplates;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final items = topTemplates.take(3).toList(growable: false);
    return PtSurface(
      key: const Key('dash-templates-card'),
      header: PtSectionHeader(title: strings(PlatformAdminKeys.dashTemplates)),
      trailing: PtIconButton(
        key: const Key('dash-templates-action'),
        icon: Icons.arrow_outward_rounded,
        semanticLabel: strings(PlatformAdminKeys.navChecklist),
        onPressed: onOpenTemplates,
      ),
      child: items.isEmpty
          ? Text(strings(PlatformAdminKeys.dashNoData), style: type.meta)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < items.length; i++)
                  PtRowTile(
                    showDivider: i < items.length - 1,
                    title: Text(
                      items[i].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: type.body.copyWith(fontWeight: FontWeight.w600),
                    ),
                    trailing: Text(
                      '${items[i].published} / ${items[i].jobs}',
                      style: type.number,
                    ),
                  ),
              ],
            ),
    );
  }
}

class DashboardActivityCard extends StatelessWidget {
  const DashboardActivityCard({
    required this.strings,
    required this.activity,
    required this.onOpenWorkshop,
    required this.onViewAll,
    super.key,
  });

  final UiStrings strings;
  final List<PlatformDashboardActivity> activity;
  final ValueChanged<String> onOpenWorkshop;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return PtSurface(
      key: const Key('dash-activity-card'),
      header: PtSectionHeader(title: strings(PlatformAdminKeys.dashActivity)),
      trailing: PtButton(
        key: const Key('dash-activity-view-all'),
        label: strings(PlatformAdminKeys.buttonAuditViewAll),
        variant: PtButtonVariant.ghost,
        onPressed: onViewAll,
      ),
      child: activity.isEmpty
          ? Text(
              strings(PlatformAdminKeys.emptyActivityTitle),
              style: type.meta,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < activity.length; i++)
                  _ActivityRow(
                    entry: activity[i],
                    showDivider: i < activity.length - 1,
                    onOpenWorkshop: onOpenWorkshop,
                  ),
              ],
            ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.entry,
    required this.showDivider,
    required this.onOpenWorkshop,
  });

  final PlatformDashboardActivity entry;
  final bool showDivider;
  final ValueChanged<String> onOpenWorkshop;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final canOpenWorkshop =
        entry.entityType.toUpperCase() == 'WORKSHOP' &&
        entry.entityId.trim().isNotEmpty;
    final actor = (entry.actor ?? '').trim();
    final entityLabel = humanizePlatformCode(entry.entityType);
    final meta = <String>[
      if (entityLabel.isNotEmpty) entityLabel,
      if (actor.isNotEmpty) actor,
    ].join(' · ');

    return PtRowTile(
      showDivider: showDivider,
      leading: const Icon(
        Icons.history_rounded,
        size: 18,
        color: PtPalette.muted,
      ),
      title: Text(
        humanizePlatformCode(entry.action),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: type.body.copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: meta.isEmpty
          ? null
          : Text(
              meta,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: type.meta,
            ),
      trailing: Text(
        formatRelativeTime(entry.occurredAt),
        style: type.micro,
      ),
      onTap: canOpenWorkshop ? () => onOpenWorkshop(entry.entityId) : null,
    );
  }
}

class DashboardSkeleton extends StatelessWidget {
  const DashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: context.ptGutterInsets.add(
        const EdgeInsets.symmetric(vertical: 24),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PtSkeleton(height: 34, width: 220),
          SizedBox(height: 16),
          PtSkeleton(height: 120, radius: PtShape.card),
          SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: PtSkeleton(height: 180, radius: PtShape.card)),
              SizedBox(width: 16),
              Expanded(
                flex: 2,
                child: PtSkeleton(height: 180, radius: PtShape.card),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: type.micro),
      ],
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: type.micro),
        const SizedBox(height: 2),
        Text(value, style: type.number),
      ],
    );
  }
}

class _BarRow extends StatelessWidget {
  const _BarRow({
    required this.label,
    required this.value,
    required this.max,
    required this.color,
  });

  final String label;
  final int value;
  final int max;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final ratio = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
    return Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: type.meta,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(PtShape.pill),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: PtPalette.track,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text('$value', style: type.number),
      ],
    );
  }
}

String formatHeaderDate(BuildContext context, String rawDate) {
  final locale = Localizations.localeOf(context).toString();
  final parsed = DateTime.tryParse(rawDate) ?? DateTime.now();
  return DateFormat.yMMMd(locale).format(parsed);
}
