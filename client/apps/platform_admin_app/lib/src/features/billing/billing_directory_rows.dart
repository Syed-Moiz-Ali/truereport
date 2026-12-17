/// M3-07 directory rows of the platform billing console: status filters, one
/// organisation subscription row with its quick meters, and the pager.
library;

import 'package:flutter/material.dart';
import 'package:l10n/l10n.dart';

import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import 'billing_cards.dart';
import 'billing_format.dart';
import 'billing_models.dart';

class BillingStatusFilters extends StatelessWidget {
  const BillingStatusFilters({
    required this.statuses,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  /// Lifecycle codes served by the billing API; shown as data, not copy.
  final List<String> statuses;
  final String selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    final type = context.ptType;
    Widget chip(String value, String label) {
      final isSelected = selected == value;
      return Material(
        color: isSelected ? PtPalette.accentSoft : PtPalette.card,
        borderRadius: BorderRadius.circular(PtShape.pill),
        child: InkWell(
          key: Key('billing-filter-${value.isEmpty ? 'ALL' : value}'),
          borderRadius: BorderRadius.circular(PtShape.pill),
          onTap: () => onChanged(value),
          child: Container(
            constraints: const BoxConstraints(minHeight: 36),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(PtShape.pill),
              border: Border.all(
                color: isSelected ? PtPalette.accent : PtPalette.border,
              ),
            ),
            child: Text(
              label,
              style: type.meta.copyWith(
                color: isSelected ? PtPalette.accent : PtPalette.ink,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        chip('', strings(PlatformAdminKeys.filterContentAll)),
        for (final status in statuses) chip(status, status),
      ],
    );
  }
}

class BillingSubscriptionRow extends StatelessWidget {
  const BillingSubscriptionRow({
    required this.summary,
    required this.onTap,
    super.key,
  });

  final PlatformBillingSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    final usage = summary.usage;
    final plan = summary.plan;
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          summary.organisationName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: type.cardTitle,
        ),
        const SizedBox(height: 2),
        Text(
          [
            plan.name,
            billingPeriodRange(
              context,
              summary.currentPeriodStart,
              summary.currentPeriodEnd,
            ),
          ].where((part) => part.isNotEmpty).join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: type.micro,
        ),
      ],
    );

    final trailing = Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        BillingStatusPill(
          status: summary.status,
          tone: summary.blocked ? PtTone.danger : PtTone.neutral,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 10,
          children: [
            _QuickMeter(
              icon: Icons.build_outlined,
              value: '${usage.jobsUsed}/${plan.includedJobsMonthly}',
            ),
            _QuickMeter(
              icon: Icons.badge_outlined,
              value: '${usage.seatsUsed}/${plan.includedSeats}',
            ),
          ],
        ),
      ],
    );

    final isWide = MediaQuery.sizeOf(context).width >= PtBreakpoints.phone;
    return InkWell(
      key: Key('billing-sub-row-${summary.organisationId}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        child: isWide
            ? Row(
                children: [
                  const _RowGlyph(icon: Icons.receipt_long_outlined),
                  const SizedBox(width: 12),
                  Expanded(child: info),
                  const SizedBox(width: 12),
                  trailing,
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: PtPalette.muted,
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const _RowGlyph(icon: Icons.receipt_long_outlined),
                      const SizedBox(width: 12),
                      Expanded(child: info),
                    ],
                  ),
                  const SizedBox(height: 8),
                  trailing,
                ],
              ),
      ),
    );
  }
}

class _RowGlyph extends StatelessWidget {
  const _RowGlyph({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: PtPalette.accentSoft,
        borderRadius: BorderRadius.circular(PtShape.control),
      ),
      child: Icon(icon, size: 20, color: PtPalette.accent),
    );
  }
}

class _QuickMeter extends StatelessWidget {
  const _QuickMeter({required this.icon, required this.value});

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: PtPalette.muted),
        const SizedBox(width: 4),
        BillingLtr(Text(value, style: context.ptType.micro)),
      ],
    );
  }
}

class BillingPager extends StatelessWidget {
  const BillingPager({
    required this.page,
    required this.pages,
    required this.onPrevious,
    required this.onNext,
    super.key,
  });

  final int page;
  final int pages;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    final type = context.ptType;
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        PtIconButton(
          key: const Key('billing-prev'),
          icon: Icons.chevron_left_rounded,
          semanticLabel: strings(CommonKeys.buttonPrevious),
          onPressed: onPrevious,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: BillingLtr(Text('${page + 1} / $pages', style: type.meta)),
        ),
        PtIconButton(
          key: const Key('billing-next'),
          icon: Icons.chevron_right_rounded,
          semanticLabel: strings(CommonKeys.buttonNext),
          onPressed: onNext,
        ),
      ],
    );
  }
}
