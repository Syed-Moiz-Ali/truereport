import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:workshop_admin_app/src/features/dashboard/dashboard_tokens.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';

/// Quality & turnaround command card:
/// - Radial arc gauge for average inspection score
/// - Average turnaround time + safety-cap indicator
/// - A / B / C / D grade distribution bar chart
class DashboardQualityCard extends StatelessWidget {
  const DashboardQualityCard({
    required this.quality,
    required this.turnaround,
    required this.days,
    super.key,
  });

  final DashboardQuality quality;
  final DashboardTurnaround turnaround;
  final int days;

  @override
  Widget build(BuildContext context) {
    final ws = context.ws;
    final locale = Localizations.localeOf(context).toString();
    final number = NumberFormat.decimalPattern(locale);
    final score = quality.averageScore;
    final totalGraded = quality.grades.fold<int>(
      0,
      (sum, entry) => sum + entry.count,
    );

    final gaugeColor = score == null
        ? ws.muted
        : score >= 80
        ? ws.success
        : score >= 60
        ? ws.accent
        : ws.warning;

    return Container(
      padding: const EdgeInsetsDirectional.all(20),
      decoration: BoxDecoration(
        color: ws.surface,
        borderRadius: BorderRadius.circular(DashboardShape.card),
        border: Border.all(color: ws.border),
      ),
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
                      style: DashboardType.cardTitle(ws),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Last $days days · ${number.format(quality.scoredJobs)} scored',
                      style: ws.meta.copyWith(color: ws.muted),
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
                    color: ws.warning.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(DashboardShape.pill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 13,
                        color: ws.warning,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${number.format(quality.safetyCappedJobs)} capped',
                        style: ws.meta.copyWith(
                          color: ws.warning,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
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
              _ScoreGauge(
                score: score,
                color: gaugeColor,
                trackColor: ws.border,
                textColor: ws.ink,
                mutedColor: ws.muted,
              ),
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
                      color: ws.accent,
                    ),
                    const SizedBox(height: 10),
                    _MetricPill(
                      icon: Icons.verified_outlined,
                      label: 'Avg score',
                      value: score == null ? '—' : '${number.format(score)} / 100',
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
          Container(height: 1, color: ws.border),
          const SizedBox(height: 14),
          Text(
            'Grade distribution',
            style: ws.meta.copyWith(
              color: ws.muted,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          if (totalGraded == 0)
            Text(
              'No graded inspections in this window',
              style: ws.meta.copyWith(color: ws.muted),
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
                    color: _gradeColor(entry.grade, ws),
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

  static Color _gradeColor(String grade, WorkshopTokens ws) {
    return switch (grade.toUpperCase()) {
      'A' => ws.success,
      'B' => ws.accent,
      'C' => ws.warning,
      _ => ws.danger,
    };
  }
}

class _ScoreGauge extends StatelessWidget {
  const _ScoreGauge({
    required this.score,
    required this.color,
    required this.trackColor,
    required this.textColor,
    required this.mutedColor,
  });

  final int? score;
  final Color color;
  final Color trackColor;
  final Color textColor;
  final Color mutedColor;

  @override
  Widget build(BuildContext context) {
    final ws = context.ws;
    final fraction = score == null ? 0.0 : (score!.clamp(0, 100) / 100.0);
    return SizedBox(
      width: 104,
      height: 104,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(104, 104),
            painter: _GaugePainter(
              fraction: fraction,
              color: color,
              trackColor: trackColor,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                score == null ? '—' : '$score',
                style: ws.pageTitle.copyWith(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                  height: 1.0,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'score',
                style: ws.meta.copyWith(fontSize: 11, color: mutedColor),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter({
    required this.fraction,
    required this.color,
    required this.trackColor,
  });

  final double fraction;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 10.0;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    const startAngle = math.pi * 0.75;
    const sweepTotal = math.pi * 1.5;

    final trackPaint = Paint()
      ..color = trackColor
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
  bool shouldRepaint(covariant _GaugePainter oldDelegate) {
    return oldDelegate.fraction != fraction ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor;
  }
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
    final ws = context.ws;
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
              Text(
                label,
                style: ws.meta.copyWith(fontSize: 11, color: ws.muted),
              ),
              Text(
                value,
                style: ws.bodyStrong.copyWith(
                  fontSize: 14.5,
                  color: ws.ink,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                sub,
                style: ws.meta.copyWith(fontSize: 11, color: ws.muted),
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
    final ws = context.ws;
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
            style: ws.meta.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: ws.border.withValues(alpha: 0.55),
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
            style: ws.meta.copyWith(
              color: ws.muted,
              fontSize: 11.5,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
