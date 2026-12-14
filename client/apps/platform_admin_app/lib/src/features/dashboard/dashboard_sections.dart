import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:l10n/l10n.dart';
import 'package:platform_admin_app/src/platform_config_models.dart';
import 'package:platform_admin_app/src/platform_dashboard_models.dart';
import 'package:platform_admin_app/src/reference_status_lookup.dart';
import 'package:platform_admin_app/src/ui/pt_palette.dart';
import 'package:platform_admin_app/src/ui/pt_primitives.dart';
import 'package:platform_admin_app/src/ui/pt_tokens.dart';
import 'package:reference_data/reference_data.dart';

String formatBytesCompact(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = <String>['B', 'KB', 'MB', 'GB'];
  var value = bytes.toDouble();
  var idx = 0;
  while (value >= 1024 && idx < units.length - 1) {
    value /= 1024;
    idx++;
  }
  final formatted = idx == 0
      ? value.toInt().toString()
      : value.toStringAsFixed(1);
  return '$formatted ${units[idx]}';
}

String formatRelativeWords(UiStrings strings, DateTime? dt) {
  if (dt == null) return '';
  final diff = DateTime.now().toUtc().difference(dt.toUtc());
  if (diff.inMinutes < 1) {
    return strings(PlatformAdminKeys.dashJustNow);
  }
  if (diff.inMinutes < 60) {
    return strings(PlatformAdminKeys.dashMinutesAgo, {
      'count': '${diff.inMinutes}',
    });
  }
  if (diff.inHours < 24) {
    return strings(PlatformAdminKeys.dashHoursAgo, {
      'count': '${diff.inHours}',
    });
  }
  return strings(PlatformAdminKeys.dashDaysAgo, {'count': '${diff.inDays}'});
}

String formatTurnaroundDuration(int minutes) {
  if (minutes < 60) return '${minutes}m';
  final hours = minutes ~/ 60;
  final rem = minutes % 60;
  return rem == 0 ? '${hours}h' : '${hours}h ${rem}m';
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

class _HeroMetric {
  const _HeroMetric({required this.label, required this.value, this.subline});

  final String label;
  final String value;
  final String? subline;
}

/// 6-up hero command bar at `>= 1024`, 3x2 grid below `1024`.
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
    final desktop = MediaQuery.sizeOf(context).width >= PtBreakpoints.tablet;
    final d = dashboard;

    final List<_HeroMetric> items;
    if (d != null) {
      final totalLangs =
          d.config.languagesLive +
          d.config.languagesTranslating +
          d.config.languagesReview +
          d.config.languagesDraft;
      items = <_HeroMetric>[
        _HeroMetric(
          label: strings(PlatformAdminKeys.dashActiveWorkshops),
          value: '${d.workshops.active}',
          subline: strings(PlatformAdminKeys.dashActiveOfTotal, {
            'active': '${d.workshops.active}',
            'total': '${d.workshops.total}',
          }),
        ),
        _HeroMetric(
          label: strings(PlatformAdminKeys.dashActiveJobs),
          value: '${d.jobs.active}',
          subline: strings(PlatformAdminKeys.dashTotalCount, {
            'count': '${d.jobs.total}',
          }),
        ),
        _HeroMetric(
          label: strings(PlatformAdminKeys.dashPendingReviews),
          value: '${d.jobs.pendingReview}',
        ),
        _HeroMetric(
          label: strings(PlatformAdminKeys.dashPublishedReports),
          value: '${d.reports.published}',
          subline: strings(PlatformAdminKeys.dashActiveOfTotal, {
            'active': '${d.reports.activeLinks}',
            'total': '${d.reports.published}',
          }),
        ),
        _HeroMetric(
          label: strings(PlatformAdminKeys.dashLanguagesLive),
          value: '${d.config.languagesLive}',
          subline: strings(PlatformAdminKeys.dashLiveOfTotal, {
            'live': '${d.config.languagesLive}',
            'total': '$totalLangs',
          }),
        ),
        _HeroMetric(
          label: strings(PlatformAdminKeys.dashChecklistIssues),
          value: '${summary.checklist.issues}',
        ),
      ];
    } else if (summary.metricCards.isNotEmpty) {
      items = [
        for (final card in summary.metricCards)
          _HeroMetric(
            label: strings.resolveFlatKey(card.labelKey) ?? card.code,
            value: card.value,
          ),
      ];
    } else {
      items = const <_HeroMetric>[];
    }

    return PtSurface(
      key: const Key('dash-kpi-ribbon'),
      tone: PtSurfaceTone.hero,
      child: items.isEmpty
          ? Text(
              strings(PlatformAdminKeys.dashboardInsightsError),
              style: type.body.copyWith(color: PtPalette.onAccent),
            )
          : desktop
          ? IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0)
                      VerticalDivider(
                        width: 24,
                        thickness: 1,
                        color: PtPalette.onAccent.withValues(alpha: 0.12),
                      ),
                    Expanded(child: _HeroTile(item: items[i])),
                  ],
                ],
              ),
            )
          : Column(
              key: const Key('dash-hero-grid-3x2'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var row = 0; row < items.length; row += 3) ...[
                  if (row > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Divider(
                        height: 1,
                        thickness: 1,
                        color: PtPalette.onAccent.withValues(alpha: 0.12),
                      ),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var col = 0; col < 3; col++) ...[
                        if (col > 0) const SizedBox(width: 12),
                        Expanded(
                          child: row + col < items.length
                              ? _HeroTile(item: items[row + col])
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
    );
  }
}

class _HeroTile extends StatelessWidget {
  const _HeroTile({required this.item});

  final _HeroMetric item;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 30,
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: Text(
              item.label.toUpperCase(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: type.eyebrow.copyWith(
                color: PtPalette.onAccent.withValues(alpha: 0.72),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        PtLiveCounter(
          label: item.label,
          value: item.value,
          child: Text(
            item.value,
            style: type.heroStat.copyWith(color: PtPalette.onAccent),
          ),
        ),
        if (item.subline != null && item.subline!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            item.subline!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: type.eyebrow.copyWith(
              letterSpacing: 0,
              fontWeight: FontWeight.w500,
              color: PtPalette.onAccent.withValues(alpha: 0.60),
            ),
          ),
        ],
      ],
    );
  }
}

class _WatchlistEntry {
  const _WatchlistEntry({
    required this.key,
    required this.severityColor,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.actionKey,
    required this.route,
  });

  final Key key;
  final Color severityColor;
  final String title;
  final String body;
  final String actionLabel;
  final Key actionKey;
  final String route;
}

/// Flat watchlist card: 3 px severity bar, 14/600 title, 13 muted body,
/// right-aligned text action, hairline separators, max 3 rows.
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
    final type = context.ptType;
    final entries = <_WatchlistEntry>[];

    for (final alert in summary.localizedAlerts) {
      final color = switch (alert.severity.toUpperCase()) {
        'CRITICAL' || 'DANGER' || 'ERROR' => PtPalette.danger,
        'INFO' => PtPalette.accent,
        _ => PtPalette.warning,
      };
      final title = _resolveAlertKey(strings, alert.titleKey, alert.args);
      entries.add(
        _WatchlistEntry(
          key: Key('dash-alert-${alert.code}'),
          severityColor: color,
          title: title.isEmpty ? humanizePlatformCode(alert.code) : title,
          body: _resolveAlertKey(strings, alert.bodyKey, alert.args),
          actionLabel: _resolveAlertKey(
            strings,
            alert.actionLabelKey,
            alert.args,
          ),
          actionKey: Key('dash-alert-action-${alert.code}'),
          route: alert.actionRoute.trim(),
        ),
      );
    }

    if (summary.checklist.issues > 0) {
      entries.add(
        _WatchlistEntry(
          key: const Key('dash-watchlist-checklist-issues'),
          severityColor: PtPalette.warning,
          title: strings(PlatformAdminKeys.dashChecklistIssues),
          body: '${summary.checklist.issues}',
          actionLabel: strings(PlatformAdminKeys.dashboardAlertChecklistAction),
          actionKey: const Key('dash-watchlist-checklist-action'),
          route: '/checklist/health',
        ),
      );
    }

    final visible = entries.take(3).toList(growable: false);

    return PtSurface(
      key: const Key('dash-watchlist-card'),
      header: Text(
        strings(PlatformAdminKeys.dashWatchlist),
        style: type.panelTitle,
      ),
      trailing: PtPill(label: '${entries.length}', tone: PtTone.warning),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < visible.length; i++) ...[
            if (i > 0)
              const Divider(height: 20, thickness: 1, color: PtPalette.border),
            _FlatWatchlistRow(entry: visible[i], onNavigate: onNavigate),
          ],
        ],
      ),
    );
  }
}

class _FlatWatchlistRow extends StatelessWidget {
  const _FlatWatchlistRow({required this.entry, required this.onNavigate});

  final _WatchlistEntry entry;
  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return IntrinsicHeight(
      key: entry.key,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 3,
            decoration: BoxDecoration(
              color: entry.severityColor,
              borderRadius: BorderRadius.circular(PtShape.pill),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  entry.title,
                  style: type.body.copyWith(fontWeight: FontWeight.w600),
                ),
                if (entry.body.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(entry.body, style: type.meta),
                ],
                if (entry.route.isNotEmpty && entry.actionLabel.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: InkWell(
                      key: entry.actionKey,
                      borderRadius: BorderRadius.circular(PtShape.pill),
                      onTap: () => onNavigate(entry.route),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                entry.actionLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.meta.copyWith(
                                  color: PtPalette.accent,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: PtPalette.accent,
                            ),
                          ],
                        ),
                      ),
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

/// Flow chart: green tints only (`accentSoft` + `accent` border for created,
/// `accent` solid for published), 3 gridlines, first/last date labels,
/// and 3 stat blocks (Created, Published, Turnaround).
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
    final locale = Localizations.localeOf(context).toString();
    final trend = dashboard.trend;
    var maxVal = 1;
    var sumCreated = 0;
    var sumPublished = 0;
    for (final day in trend) {
      if (day.created > maxVal) maxVal = day.created;
      if (day.published > maxVal) maxVal = day.published;
      sumCreated += day.created;
      sumPublished += day.published;
    }

    final createdDelta = sumCreated - dashboard.previousCreated;
    final publishedDelta = sumPublished - dashboard.previousPublished;
    String deltaLabel(int delta) => delta >= 0 ? '+$delta' : '$delta';

    final turnaround = dashboard.turnaround;
    final turnaroundValue =
        turnaround.sampleSize == 0 || turnaround.averageMinutes == null
        ? strings(PlatformAdminKeys.dashNoData)
        : formatTurnaroundDuration(turnaround.averageMinutes!);
    final turnaroundSub = turnaround.sampleSize == 0
        ? null
        : '${turnaround.sampleSize}';

    String shortDate(String raw) {
      final dt = DateTime.tryParse(raw);
      return dt == null ? raw : DateFormat.MMMd(locale).format(dt);
    }

    return PtSurface(
      key: const Key('dash-flow-card'),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(strings(PlatformAdminKeys.dashFlow), style: type.panelTitle),
          const SizedBox(height: 2),
          Text(
            strings(PlatformAdminKeys.dashboardDays, {'count': '$days'}),
            style: type.meta,
          ),
        ],
      ),
      trailing: Wrap(
        spacing: 12,
        children: [
          _LegendDot(
            color: PtPalette.accentSoft,
            borderColor: PtPalette.accent,
            label: strings(PlatformAdminKeys.dashboardFlowCreated),
          ),
          _LegendDot(
            color: PtPalette.accent,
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
          else ...[
            SizedBox(
              height: 120,
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: PtPalette.border,
                        ),
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: PtPalette.border,
                        ),
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: PtPalette.border,
                        ),
                      ],
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final day in trend)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: FractionallySizedBox(
                                    heightFactor: (day.created / maxVal).clamp(
                                      0.06,
                                      1.0,
                                    ),
                                    alignment: Alignment.bottomCenter,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: PtPalette.accentSoft,
                                        border: Border.all(
                                          color: PtPalette.accent,
                                        ),
                                        borderRadius:
                                            const BorderRadius.vertical(
                                              top: Radius.circular(4),
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 2),
                                Expanded(
                                  child: FractionallySizedBox(
                                    heightFactor: (day.published / maxVal)
                                        .clamp(0.06, 1.0),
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
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(shortDate(trend.first.date), style: type.micro),
                Text(shortDate(trend.last.date), style: type.micro),
              ],
            ),
          ],
          const SizedBox(height: 14),
          const Divider(height: 1, color: PtPalette.border),
          const SizedBox(height: 12),
          Wrap(
            spacing: 28,
            runSpacing: 10,
            children: [
              _StatBlock(
                label: strings(PlatformAdminKeys.dashboardFlowCreated),
                value: '${dashboard.previousCreated}',
                subline: deltaLabel(createdDelta),
              ),
              _StatBlock(
                label: strings(PlatformAdminKeys.dashboardFlowPublished),
                value: '${dashboard.previousPublished}',
                subline: deltaLabel(publishedDelta),
              ),
              _StatBlock(
                label: strings(PlatformAdminKeys.dashTurnaround),
                value: turnaroundValue,
                subline: turnaroundSub,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Quality card with radial progress arc and compact grade rows.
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
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(strings(PlatformAdminKeys.dashQuality), style: type.panelTitle),
          const SizedBox(height: 2),
          Text(
            strings(PlatformAdminKeys.dashScoredSummary, {
              'scored': '${quality.scoredJobs}',
              'capped': '${quality.safetyCappedJobs}',
            }),
            style: type.meta,
          ),
        ],
      ),
      child: Row(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 88,
                height: 88,
                child: CustomPaint(
                  painter: _RadialScorePainter(
                    fraction: avg == null ? 0 : (avg / 100).clamp(0.0, 1.0),
                    trackColor: PtPalette.track,
                    arcColor: PtPalette.accent,
                  ),
                  child: Center(
                    child: avg == null
                        ? Text(
                            strings(PlatformAdminKeys.dashNoData),
                            style: type.micro,
                          )
                        : Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: '$avg', style: type.stat),
                                TextSpan(text: '/100', style: type.micro),
                              ],
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(strings(PlatformAdminKeys.dashAvgScore), style: type.micro),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: quality.grades.isEmpty
                ? Text(strings(PlatformAdminKeys.dashNoData), style: type.meta)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < quality.grades.length; i++) ...[
                        if (i > 0) const SizedBox(height: 8),
                        _BarRow(
                          label: quality.grades[i].grade,
                          value: quality.grades[i].count,
                          max: maxGrade,
                          color: PtPalette.accent,
                          labelWidth: 24,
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

class _RadialScorePainter extends CustomPainter {
  const _RadialScorePainter({
    required this.fraction,
    required this.trackColor,
    required this.arcColor,
  });

  final double fraction;
  final Color trackColor;
  final Color arcColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    final arcPaint = Paint()
      ..color = arcColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, -math.pi / 2, math.pi * 2, false, trackPaint);
    if (fraction > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * fraction,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_RadialScorePainter oldDelegate) =>
      oldDelegate.fraction != fraction ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.arcColor != arcColor;
}

/// Workshops leaderboard (top 5 rows: name + jobs + thin 6 px bar).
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
    final leaders = workshops.top.take(5).toList(growable: false);
    final maxJobs = leaders.fold<int>(
      1,
      (best, w) => w.jobs > best ? w.jobs : best,
    );

    return PtSurface(
      key: const Key('dash-workshops-card'),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            strings(PlatformAdminKeys.dashWorkshops),
            style: type.panelTitle,
          ),
          const SizedBox(height: 2),
          Text(
            strings(PlatformAdminKeys.dashActiveOfTotal, {
              'active': '${workshops.active}',
              'total': '${workshops.total}',
            }),
            style: type.meta,
          ),
        ],
      ),
      child: leaders.isEmpty
          ? Text(
              strings(PlatformAdminKeys.dashboardWorkshopsEmpty),
              style: type.meta,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < leaders.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  InkWell(
                    key: Key('dash-workshop-leader-${leaders[i].id}'),
                    borderRadius: BorderRadius.circular(PtShape.control),
                    onTap: () => onOpenWorkshop(leaders[i].id),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  leaders[i].name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: type.body.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text('${leaders[i].jobs}', style: type.number),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(PtShape.pill),
                            child: LinearProgressIndicator(
                              value: (leaders[i].jobs / maxJobs).clamp(
                                0.0,
                                1.0,
                              ),
                              minHeight: 6,
                              backgroundColor: PtPalette.track,
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                PtPalette.accent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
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
    final type = context.ptType;
    return PtSurface(
      key: const Key('dash-staff-card'),
      header: Text(
        strings(PlatformAdminKeys.dashStaff),
        style: type.panelTitle,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _StatBlock(
            label: strings(PlatformAdminKeys.dashAdmins),
            value: '${staff.admins}',
          ),
          const SizedBox(height: 12),
          _StatBlock(
            label: strings(PlatformAdminKeys.dashTechnicians),
            value: '${staff.technicians}',
          ),
          const SizedBox(height: 12),
          _StatBlock(
            label: strings(PlatformAdminKeys.dashCreatedInRange),
            value: '+${staff.createdInRange}',
          ),
        ],
      ),
    );
  }
}

/// Jobs by status: single 100% stacked bar plus rows for every entry in
/// [PlatformDashboardJobs.byStatus] (sorted by count descending) using served
/// status labels and tones, plus an "Other" muted segment if incomplete.
class DashboardJobsCard extends StatelessWidget {
  const DashboardJobsCard({
    required this.strings,
    required this.jobs,
    this.jobStatuses = const <ReferenceRecord>[],
    super.key,
  });

  final UiStrings strings;
  final PlatformDashboardJobs jobs;
  final List<ReferenceRecord> jobStatuses;

  static Color _segmentColorForTone(PtTone tone) {
    return switch (tone) {
      PtTone.success => PtPalette.accent,
      PtTone.warning => PtPalette.warning,
      PtTone.danger => PtPalette.danger,
      PtTone.info => PtPalette.accentSoft,
      PtTone.neutral => PtPalette.muted,
    };
  }

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final entries = jobs.byStatus.entries.toList(growable: false)
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.compareTo(b.key);
      });
    final sum = entries.fold<int>(0, (acc, e) => acc + e.value);
    final remainder = jobs.total > sum ? jobs.total - sum : 0;
    final denominator = (sum + remainder) > 0 ? (sum + remainder) : 1;

    final rows = <_JobStatusSegment>[
      for (final entry in entries)
        () {
          final record = referenceRecordForStatus(jobStatuses, entry.key);
          final tone = ptToneFromString(record?.tone);
          return _JobStatusSegment(
            code: entry.key,
            label: referenceCodeLabel(strings, jobStatuses, entry.key),
            tone: tone,
            color: _segmentColorForTone(tone),
            count: entry.value,
          );
        }(),
      if (remainder > 0)
        _JobStatusSegment(
          code: 'OTHER',
          label: strings(PlatformAdminKeys.dashOther),
          tone: PtTone.neutral,
          color: PtPalette.muted,
          count: remainder,
        ),
    ];

    return PtSurface(
      key: const Key('dash-jobs-card'),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            strings(PlatformAdminKeys.dashboardStatusTitle),
            style: type.panelTitle,
          ),
          const SizedBox(height: 2),
          Text(
            strings(PlatformAdminKeys.dashJobsInRange, {
              'count': '${jobs.total}',
            }),
            style: type.meta,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            key: const Key('dash-jobs-stacked-bar'),
            borderRadius: BorderRadius.circular(PtShape.pill),
            child: SizedBox(
              height: 10,
              child: rows.isEmpty || (sum + remainder) == 0
                  ? Container(color: PtPalette.track)
                  : Row(
                      children: [
                        for (final row in rows)
                          if (row.count > 0)
                            Expanded(
                              key: Key('dash-jobs-segment-${row.code}'),
                              flex: row.count,
                              child: Container(color: row.color),
                            ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              key: Key('dash-jobs-row-${rows[i].code}'),
              children: [
                PtPill(label: rows[i].label, tone: rows[i].tone),
                const Spacer(),
                Text('${rows[i].count}', style: type.number),
                const SizedBox(width: 12),
                SizedBox(
                  width: 40,
                  child: Text(
                    '${((rows[i].count / denominator) * 100).round()}%',
                    textAlign: TextAlign.end,
                    style: type.meta,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _JobStatusSegment {
  const _JobStatusSegment({
    required this.code,
    required this.label,
    required this.tone,
    required this.color,
    required this.count,
  });

  final String code;
  final String label;
  final PtTone tone;
  final Color color;
  final int count;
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
    final type = context.ptType;
    return PtSurface(
      key: const Key('dash-config-card'),
      header: Text(
        strings(PlatformAdminKeys.dashConfig),
        style: type.panelTitle,
      ),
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
            spacing: 20,
            runSpacing: 12,
            children: [
              _StatBlock(
                label: strings(PlatformAdminKeys.dashboardConfigTemplates),
                value: '${config.templates}',
              ),
              _StatBlock(
                label: strings(PlatformAdminKeys.dashboardConfigVersions),
                value: '${config.templateVersions}',
              ),
              _StatBlock(
                label: strings(PlatformAdminKeys.dashboardConfigCategories),
                value: '${config.categories}',
              ),
              _StatBlock(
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
                tone: PtTone.neutral,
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
    final type = context.ptType;
    return PtSurface(
      key: const Key('dash-reports-card'),
      header: Text(
        strings(PlatformAdminKeys.dashReports),
        style: type.panelTitle,
      ),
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
          _StatBlock(
            label: strings(PlatformAdminKeys.dashboardReportsVersions),
            value: '${reports.versions}',
          ),
          _StatBlock(
            label: strings(PlatformAdminKeys.dashboardReportsDocumentsReady),
            value: strings(PlatformAdminKeys.dashReadyOfTotal, {
              'ready': '${reports.readyDocuments}',
              'total': '${reports.documents}',
            }),
          ),
          _StatBlock(
            label: strings(PlatformAdminKeys.dashboardReportsDocumentsFailed),
            value: '${reports.failedDocuments}',
          ),
          _StatBlock(
            label: strings(PlatformAdminKeys.dashboardReportsExports),
            value: formatBytesCompact(reports.exportBytes),
          ),
          _StatBlock(
            label: strings(PlatformAdminKeys.dashboardReportsActiveLinks),
            value: '${reports.activeLinks}',
          ),
          _StatBlock(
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
      header: Text(
        strings(PlatformAdminKeys.dashTemplates),
        style: type.panelTitle,
      ),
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
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 16,
                      thickness: 1,
                      color: PtPalette.border,
                    ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        items[i].name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.body.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        strings(PlatformAdminKeys.dashTemplateUsage, {
                          'jobs': '${items[i].jobs}',
                          'published': '${items[i].published}',
                        }),
                        style: type.micro,
                      ),
                    ],
                  ),
                ],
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
    final visible = activity.take(4).toList(growable: false);
    return PtSurface(
      key: const Key('dash-activity-card'),
      header: Text(
        strings(PlatformAdminKeys.dashActivity),
        style: type.panelTitle,
      ),
      trailing: PtIconButton(
        key: const Key('dash-activity-view-all'),
        icon: Icons.arrow_outward_rounded,
        semanticLabel: strings(PlatformAdminKeys.buttonAuditViewAll),
        onPressed: onViewAll,
      ),
      child: visible.isEmpty
          ? Text(
              strings(PlatformAdminKeys.emptyActivityTitle),
              style: type.meta,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 16,
                      thickness: 1,
                      color: PtPalette.border,
                    ),
                  _ActivityRow(
                    strings: strings,
                    entry: visible[i],
                    onOpenWorkshop: onOpenWorkshop,
                  ),
                ],
              ],
            ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.strings,
    required this.entry,
    required this.onOpenWorkshop,
  });

  final UiStrings strings;
  final PlatformDashboardActivity entry;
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

    final content = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                humanizePlatformCode(entry.action),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: type.body.copyWith(fontWeight: FontWeight.w600),
              ),
              if (meta.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  meta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.micro,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(formatRelativeWords(strings, entry.occurredAt), style: type.micro),
      ],
    );

    if (!canOpenWorkshop) return content;
    return InkWell(
      borderRadius: BorderRadius.circular(PtShape.control),
      onTap: () => onOpenWorkshop(entry.entityId),
      child: content,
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
          PtSkeleton(height: 36, width: 220),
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
  const _LegendDot({
    required this.color,
    required this.label,
    this.borderColor,
  });

  final Color color;
  final Color? borderColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: borderColor == null
                ? null
                : Border.all(color: borderColor!),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: type.micro),
      ],
    );
  }
}

class _StatBlock extends StatelessWidget {
  const _StatBlock({required this.label, required this.value, this.subline});

  final String label;
  final String value;
  final String? subline;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: type.micro),
        const SizedBox(height: 2),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          runSpacing: 2,
          children: [
            Text(value, style: type.stat),
            if (subline != null && subline!.isNotEmpty)
              Text(
                subline!,
                style: type.micro.copyWith(
                  color: PtPalette.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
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
    this.labelWidth = 96,
  });

  final String label;
  final int value;
  final int max;
  final Color color;
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final ratio = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
    return Row(
      children: [
        SizedBox(
          width: labelWidth,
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
              minHeight: 6,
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
