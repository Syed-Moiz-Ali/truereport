import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../platform_dashboard_models.dart';
import '../../platform_theme.dart';
import 'trellis/trellis_ui.dart';

/// Platform-wide Quality & Turnaround command card:
/// - Radial arc gauge for average inspection score
/// - Average turnaround time + safety-capped count
/// - A / B / C / D grade distribution bar chart
class PlatformQualityCard extends StatelessWidget {
  const PlatformQualityCard({
    super.key,
    required this.quality,
    required this.turnaround,
    required this.days,
  });

  final PlatformQuality quality;
  final PlatformTurnaround turnaround;
  final int days;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    final number = NumberFormat.decimalPattern(locale);
    final score = quality.averageScore;
    final totalGraded = quality.grades.fold<int>(
      0,
      (sum, entry) => sum + entry.count,
    );

    final gaugeColor = score == null
        ? PtTheme.muted
        : score >= 80
        ? PtTheme.deepGreen
        : score >= 60
        ? Trellis.blue
        : PtTheme.amber;

    return TrellisSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Quality & Turnaround',
                      style: Trellis.sectionTitle,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Last $days days · ${number.format(quality.scoredJobs)} scored',
                      style: Trellis.body,
                    ),
                  ],
                ),
              ),
              if (quality.safetyCappedJobs > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: PtTheme.amber.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.shield_outlined,
                        size: 13,
                        color: PtTheme.amber,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${number.format(quality.safetyCappedJobs)} capped',
                        style: Trellis.text(
                          11,
                          weight: FontWeight.w700,
                          color: const Color(0xFF7C4A05),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _ScoreGauge(score: score, color: gaugeColor),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MetricPill(
                      icon: Icons.schedule_rounded,
                      label: 'Avg turnaround',
                      value: _formatDuration(turnaround.averageMinutes),
                      sub: '${number.format(turnaround.sampleSize)} completed',
                      color: Trellis.blue,
                    ),
                    const SizedBox(height: 10),
                    _MetricPill(
                      icon: Icons.verified_outlined,
                      label: 'Platform avg score',
                      value: score == null
                          ? '—'
                          : '${number.format(score)} / 100',
                      sub: score == null
                          ? 'No scored jobs yet'
                          : score >= 80
                          ? 'Strong inspection health'
                          : score >= 60
                          ? 'Moderate findings'
                          : 'High defect rate',
                      color: gaugeColor,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(height: 1, color: PtTheme.border),
          const SizedBox(height: 14),
          Text(
            'Grade distribution',
            style: Trellis.text(
              12,
              weight: FontWeight.w600,
              color: PtTheme.muted,
            ),
          ),
          const SizedBox(height: 10),
          if (totalGraded == 0)
            Text(
              'No graded inspections in this window',
              style: Trellis.text(12, color: PtTheme.muted),
            )
          else
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final entry in quality.grades) ...[
                  _GradeBarRow(
                    grade: entry.grade,
                    count: entry.count,
                    total: totalGraded,
                    color: _gradeColor(entry.grade),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
        ],
      ),
    );
  }

  static String _formatDuration(int? minutes) {
    if (minutes == null) return '—';
    if (minutes < 60) return '${minutes}m';
    final hours = minutes ~/ 60;
    final rem = minutes % 60;
    return rem == 0 ? '${hours}h' : '${hours}h ${rem}m';
  }

  static Color _gradeColor(String grade) {
    return switch (grade.toUpperCase()) {
      'A' => PtTheme.deepGreen,
      'B' => Trellis.blue,
      'C' => PtTheme.amber,
      _ => PtTheme.rose,
    };
  }
}

/// Top templates across all workshops in the selected window, rendered as a
/// dual-layer horizontal bar chart (total jobs vs published).
class PlatformTopTemplatesCard extends StatelessWidget {
  const PlatformTopTemplatesCard({
    super.key,
    required this.templates,
    required this.days,
    this.onOpenTemplates,
  });

  final List<PlatformTemplateUsage> templates;
  final int days;
  final VoidCallback? onOpenTemplates;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    final number = NumberFormat.decimalPattern(locale);
    final maxJobs = templates.fold<int>(
      1,
      (best, item) => math.max(best, item.jobs),
    );

    return TrellisSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Top Templates', style: Trellis.sectionTitle),
                    const SizedBox(height: 3),
                    Text(
                      'Platform volume & published share · last $days days',
                      style: Trellis.body,
                    ),
                  ],
                ),
              ),
              if (onOpenTemplates != null)
                TextButton.icon(
                  onPressed: onOpenTemplates,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 15),
                  label: const Text('Templates'),
                  style: TextButton.styleFrom(
                    foregroundColor: PtTheme.deepGreen,
                    textStyle: Trellis.text(12, weight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _LegendDot(
                color: Trellis.blue.withValues(alpha: 0.28),
                label: 'Total jobs',
              ),
              const SizedBox(width: 12),
              const _LegendDot(color: PtTheme.deepGreen, label: 'Published'),
            ],
          ),
          const SizedBox(height: 14),
          if (templates.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No template usage in this window',
                style: Trellis.text(12, color: PtTheme.muted),
              ),
            )
          else
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < templates.length; i++) ...[
                  if (i > 0) const SizedBox(height: 14),
                  _TemplateBarRow(
                    item: templates[i],
                    maxJobs: maxJobs,
                    number: number,
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _ScoreGauge extends StatelessWidget {
  const _ScoreGauge({required this.score, required this.color});

  final int? score;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final fraction = score == null ? 0.0 : (score!.clamp(0, 100) / 100.0);
    return SizedBox(
      width: 102,
      height: 102,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(102, 102),
            painter: _GaugePainter(fraction: fraction, color: color),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                score == null ? '—' : '$score',
                style: Trellis.text(
                  24,
                  weight: FontWeight.w800,
                  color: PtTheme.ink,
                  tabular: true,
                ),
              ),
              Text(
                'score',
                style: Trellis.text(11, color: PtTheme.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter({required this.fraction, required this.color});

  final double fraction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 10.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    const startAngle = math.pi * 0.75;
    const sweepTotal = math.pi * 1.5;

    final trackPaint = Paint()
      ..color = PtTheme.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, startAngle, sweepTotal, false, trackPaint);

    if (fraction > 0) {
      final valuePaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, startAngle, sweepTotal * fraction, false, valuePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _GaugePainter oldDelegate) =>
      oldDelegate.fraction != fraction || oldDelegate.color != color;
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final String sub;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 15, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: Trellis.text(11, color: PtTheme.muted)),
              Text(
                value,
                style: Trellis.text(
                  14.5,
                  weight: FontWeight.w700,
                  color: PtTheme.ink,
                  tabular: true,
                ),
              ),
              Text(
                sub,
                style: Trellis.text(11, color: PtTheme.muted),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GradeBarRow extends StatelessWidget {
  const _GradeBarRow({
    required this.grade,
    required this.count,
    required this.total,
    required this.color,
  });

  final String grade;
  final int count;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ratio = total == 0 ? 0.0 : (count / total).clamp(0.0, 1.0);
    final pct = (ratio * 100).round();
    return Row(
      children: [
        Container(
          width: 24,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            grade,
            style: Trellis.text(12, weight: FontWeight.w700, color: color),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: PtTheme.border.withValues(alpha: 0.55),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 56,
          child: Text(
            '$count ($pct%)',
            textAlign: TextAlign.end,
            style: Trellis.text(11.5, color: PtTheme.muted, tabular: true),
          ),
        ),
      ],
    );
  }
}

class _TemplateBarRow extends StatelessWidget {
  const _TemplateBarRow({
    required this.item,
    required this.maxJobs,
    required this.number,
  });

  final PlatformTemplateUsage item;
  final int maxJobs;
  final NumberFormat number;

  @override
  Widget build(BuildContext context) {
    final totalFraction = maxJobs == 0
        ? 0.0
        : (item.jobs / maxJobs).clamp(0.0, 1.0);
    final publishedFraction = item.jobs == 0
        ? 0.0
        : (item.published / item.jobs).clamp(0.0, 1.0) * totalFraction;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                item.name.isEmpty ? 'Template' : item.name,
                style: Trellis.text(
                  13,
                  weight: FontWeight.w600,
                  color: PtTheme.ink,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${number.format(item.published)} / ${number.format(item.jobs)}',
              style: Trellis.text(12, color: PtTheme.muted, tabular: true),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return Stack(
              children: [
                Container(
                  height: 8,
                  width: width,
                  decoration: BoxDecoration(
                    color: PtTheme.border.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Container(
                  height: 8,
                  width: width * totalFraction,
                  decoration: BoxDecoration(
                    color: Trellis.blue.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Container(
                  height: 8,
                  width: width * publishedFraction,
                  decoration: BoxDecoration(
                    color: PtTheme.deepGreen,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: Trellis.text(11, color: PtTheme.muted)),
      ],
    );
  }
}
