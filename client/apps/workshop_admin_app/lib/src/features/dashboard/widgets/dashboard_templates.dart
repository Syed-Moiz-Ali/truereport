import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:workshop_admin_app/src/features/dashboard/dashboard_tokens.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';

/// Top inspection templates used in the selected window, rendered as a
/// dual-layer horizontal bar chart (total jobs vs published).
class DashboardTemplatesCard extends StatelessWidget {
  const DashboardTemplatesCard({
    required this.templates,
    required this.days,
    super.key,
  });

  final List<DashboardTemplateUsage> templates;
  final int days;

  @override
  Widget build(BuildContext context) {
    final ws = context.ws;
    final locale = Localizations.localeOf(context).toString();
    final number = NumberFormat.decimalPattern(locale);
    final maxJobs = templates.fold<int>(
      1,
      (best, item) => math.max(best, item.jobs),
    );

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
                      'Top Templates',
                      style: DashboardType.cardTitle(ws),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Volume & published share · last $days days',
                      style: ws.meta.copyWith(color: ws.muted),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _LegendDot(color: ws.accent.withValues(alpha: 0.25), label: 'Total'),
                  const SizedBox(width: 10),
                  _LegendDot(color: ws.success, label: 'Published'),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (templates.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No template activity in this window',
                style: ws.meta.copyWith(color: ws.muted),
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

class _TemplateBarRow extends StatelessWidget {
  const _TemplateBarRow({
    required this.item,
    required this.maxJobs,
    required this.number,
  });

  final DashboardTemplateUsage item;
  final int maxJobs;
  final NumberFormat number;

  @override
  Widget build(BuildContext context) {
    final ws = context.ws;
    final totalFraction = maxJobs == 0 ? 0.0 : (item.jobs / maxJobs).clamp(0.0, 1.0);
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
                style: ws.bodyStrong.copyWith(fontSize: 13, color: ws.ink),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${number.format(item.published)} / ${number.format(item.jobs)}',
              style: ws.meta.copyWith(
                color: ws.muted,
                fontSize: 12,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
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
                    color: ws.border.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Container(
                  height: 8,
                  width: width * totalFraction,
                  decoration: BoxDecoration(
                    color: ws.accent.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Container(
                  height: 8,
                  width: width * publishedFraction,
                  decoration: BoxDecoration(
                    color: ws.success,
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
    final ws = context.ws;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: ws.meta.copyWith(fontSize: 11, color: ws.muted),
        ),
      ],
    );
  }
}
