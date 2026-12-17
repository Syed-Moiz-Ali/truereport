/// M3-07 billing console building blocks, all on the Control Room kit.
///
/// Copy policy (frozen l10n universe, M3-06 precedent): plan names, org
/// names, status codes, money and dates are server data; labels reuse the
/// closest existing platform/common keys. The exact billing keys needed at
/// the next re-freeze are listed in the card report.
library;

import 'package:flutter/material.dart';
import 'package:l10n/l10n.dart';

import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import 'billing_format.dart';
import 'billing_models.dart';

/// Raw lifecycle code as served (TRIALING/ACTIVE/... or DRAFT/ISSUED/...).
///
/// The code is data, not copy: it is never remapped to a local label table
/// (the M2 status vocabulary rule). Tone carries severity.
class BillingStatusPill extends StatelessWidget {
  const BillingStatusPill({required this.status, this.tone, super.key});

  final String status;
  final PtTone? tone;

  @override
  Widget build(BuildContext context) {
    return PtPill(
      label: status.trim().isEmpty ? '—' : status.trim().toUpperCase(),
      tone: tone ?? PtTone.neutral,
      showDot: false,
    );
  }
}

/// One `label / value` line; the value wraps and LTR-able values stay LTR.
class BillingFact extends StatelessWidget {
  const BillingFact({
    required this.label,
    required this.value,
    this.ltr = false,
    super.key,
  });

  final String label;
  final String value;
  final bool ltr;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final text = Text(
      value,
      style: type.body.copyWith(fontWeight: FontWeight.w600),
    );
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 2, child: Text(label, style: type.meta)),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: ltr ? BillingLtr(text) : text,
            ),
          ),
        ],
      ),
    );
  }
}

/// One meter with a progress bar; [limit] <= 0 renders the used value only.
class BillingMeter extends StatelessWidget {
  const BillingMeter({
    required this.icon,
    required this.label,
    required this.used,
    required this.limit,
    this.valueText,
    super.key,
  });

  final IconData icon;
  final String label;
  final int used;
  final int limit;
  final String? valueText;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final tone = billingMeterTone(used, limit);
    final colors = ptToneColors(tone);
    final ratio = limit > 0 ? (used / limit).clamp(0.0, 1.0) : 0.0;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: PtPalette.muted),
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: type.body)),
              BillingLtr(
                Text(
                  valueText ?? (limit > 0 ? '$used / $limit' : '$used'),
                  style: type.number,
                ),
              ),
            ],
          ),
          if (limit > 0) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(PtShape.pill),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 6,
                backgroundColor: PtPalette.sunken,
                color: colors.fg,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Plan hero for one organisation: plan, price, lifecycle and period.
class BillingPlanHero extends StatelessWidget {
  const BillingPlanHero({required this.summary, super.key});

  final PlatformBillingSummary summary;

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    final type = context.ptType;
    final deadline = summary.graceEndsAt ?? summary.trialEndsAt;
    return PtSurface(
      key: const Key('billing-plan-hero'),
      tone: PtSurfaceTone.hero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      summary.plan.name,
                      style: type.page.copyWith(color: PtPalette.onAccent),
                    ),
                    const SizedBox(height: 4),
                    BillingLtr(
                      Text(
                        billingMoney(
                          summary.plan.currency,
                          summary.plan.priceMinor,
                        ),
                        style: type.cardTitle.copyWith(
                          color: PtPalette.onAccent.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              BillingStatusPill(
                status: summary.status,
                tone: summary.blocked ? PtTone.danger : PtTone.neutral,
              ),
              if (summary.blocked) ...[
                const SizedBox(width: 6),
                PtPill(
                  label: strings(CommonKeys.statusBlocked),
                  tone: PtTone.danger,
                  showDot: false,
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Container(
            height: 1,
            color: PtPalette.onAccent.withValues(alpha: 0.18),
          ),
          const SizedBox(height: 10),
          _HeroLine(
            icon: Icons.event_outlined,
            text: billingPeriodRange(
              context,
              summary.currentPeriodStart,
              summary.currentPeriodEnd,
            ),
          ),
          if (deadline != null) ...[
            const SizedBox(height: 6),
            _HeroLine(
              icon: Icons.hourglass_bottom,
              text: billingDate(context, deadline),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeroLine extends StatelessWidget {
  const _HeroLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox.shrink();
    return Row(
      children: [
        Icon(icon, size: 15, color: PtPalette.onAccent.withValues(alpha: 0.72)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: context.ptType.meta.copyWith(
              color: PtPalette.onAccent.withValues(alpha: 0.85),
            ),
          ),
        ),
      ],
    );
  }
}

/// The four meters against the plan allowances.
class BillingUsageCard extends StatelessWidget {
  const BillingUsageCard({required this.summary, super.key});

  final PlatformBillingSummary summary;

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    final usage = summary.usage;
    final plan = summary.plan;
    return PtSurface(
      key: const Key('billing-usage-card'),
      header: Text(
        strings(PlatformAdminKeys.sectionDashboardKpis),
        style: context.ptType.panelTitle,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          BillingMeter(
            key: const Key('billing-meter-seats'),
            icon: Icons.badge_outlined,
            label: strings(PlatformAdminKeys.dashStaff),
            used: usage.seatsUsed,
            limit: plan.includedSeats,
          ),
          BillingMeter(
            key: const Key('billing-meter-jobs'),
            icon: Icons.build_outlined,
            label: strings(PlatformAdminKeys.dashJobs),
            used: usage.jobsUsed,
            limit: plan.includedJobsMonthly,
          ),
          BillingMeter(
            key: const Key('billing-meter-deliveries'),
            icon: Icons.send_outlined,
            label: strings(PlatformAdminKeys.dashReports),
            used: usage.deliveriesSent,
            limit: plan.deliveriesSoftMonthly,
          ),
          BillingMeter(
            key: const Key('billing-meter-storage'),
            icon: Icons.cloud_outlined,
            label: strings(PlatformAdminKeys.pageLanguagesCardContent),
            used: usage.storageBytes,
            limit: plan.storageSoftBytes,
            valueText: billingBytes(usage.storageBytes),
          ),
        ],
      ),
    );
  }
}

/// One plan tier (read-only): name + code, price, allowances.
class BillingPlanCard extends StatelessWidget {
  const BillingPlanCard({required this.plan, super.key});

  final PlatformBillingPlan plan;

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    final type = context.ptType;
    return PtSurface(
      key: Key('billing-plan-${plan.code}'),
      header: Row(
        children: [
          Expanded(child: Text(plan.name, style: type.panelTitle)),
          PtPill(label: plan.code, showDot: false),
        ],
      ),
      trailing: BillingLtr(
        Text(billingMoney(plan.currency, plan.priceMinor), style: type.number),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          BillingFact(
            label: strings(PlatformAdminKeys.dashStaff),
            value: '${plan.includedSeats}',
          ),
          BillingFact(
            label: strings(PlatformAdminKeys.dashJobs),
            value: '${plan.includedJobsMonthly}',
          ),
          BillingFact(
            label: strings(PlatformAdminKeys.fieldWorkshopBranch),
            value: '${plan.includedBranches}',
          ),
          BillingFact(
            label: strings(PlatformAdminKeys.dashReports),
            value: '${plan.deliveriesSoftMonthly}',
          ),
          BillingFact(
            label: strings(PlatformAdminKeys.pageLanguagesCardContent),
            value: billingBytes(plan.storageSoftBytes),
          ),
        ],
      ),
    );
  }
}
