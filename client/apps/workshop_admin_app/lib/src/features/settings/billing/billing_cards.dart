import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/settings/billing/billing_format.dart';
import 'package:workshop_admin_app/src/features/settings/billing/billing_models.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// M3-06 plan + status hero: plan name, monthly price excl. VAT, lifecycle
/// pill, billing period, and the trial/grace deadline when one applies.
class BillingPlanCard extends StatelessWidget {
  const BillingPlanCard({required this.summary, super.key});

  final BillingSummary summary;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final (statusLabel, tone) = wsSubscriptionStatus(t, summary);
    final deadline = switch (summary.status) {
      'TRIALING' => summary.trialEndsAt,
      'PAST_DUE' => summary.graceEndsAt,
      _ => null,
    };
    final soft = WsPalette.card.withValues(alpha: 0.85);
    return WsSurface(
      key: const Key('billing-plan-card'),
      tone: WsSurfaceTone.hero,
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
                      style: type.recordTitle.copyWith(color: WsPalette.card),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      wsMoney(summary.plan.currency, summary.plan.priceMinor),
                      style: type.cardTitle.copyWith(color: soft),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _HeroPill(label: statusLabel, tone: tone),
            ],
          ),
          const SizedBox(height: 18),
          Container(height: 1, color: WsPalette.card.withValues(alpha: 0.18)),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                Icons.event_outlined,
                size: 16,
                color: WsPalette.card.withValues(alpha: 0.72),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  wsPeriodRange(
                    context,
                    summary.currentPeriodStart,
                    summary.currentPeriodEnd,
                  ),
                  style: type.meta.copyWith(color: soft),
                ),
              ),
            ],
          ),
          if (deadline != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.hourglass_bottom,
                  size: 16,
                  color: WsPalette.card.withValues(alpha: 0.72),
                ),
                const SizedBox(width: 8),
                Text(
                  wsYmmmDate(context, deadline),
                  style: type.meta.copyWith(color: soft),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Status pill that stays legible on the hero gradient.
class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.label, required this.tone});

  final String label;
  final WsTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = wsToneColors(tone);
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: WsPalette.card.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(WsShape.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: colors.bg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: context.wsType.meta.copyWith(
              color: WsPalette.card,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// M3-06 usage meters: seats and jobs against the plan allowances.
class BillingUsageCard extends StatelessWidget {
  const BillingUsageCard({required this.summary, super.key});

  final BillingSummary summary;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return WsSurface(
      key: const Key('billing-usage-card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          WsSectionHeader(title: t(WorkshopAdminKeys.progress)),
          const SizedBox(height: 16),
          _MeterRow(
            key: const Key('billing-meter-seats'),
            label: t(WorkshopAdminKeys.wsStaff),
            used: summary.usage.seatsUsed,
            limit: summary.plan.includedSeats,
          ),
          const SizedBox(height: 16),
          _MeterRow(
            key: const Key('billing-meter-jobs'),
            label: t(WorkshopAdminKeys.jobsTab),
            used: summary.usage.jobsUsed,
            limit: summary.plan.includedJobsMonthly,
          ),
        ],
      ),
    );
  }
}

class _MeterRow extends StatelessWidget {
  const _MeterRow({
    required this.label,
    required this.used,
    required this.limit,
    super.key,
  });

  final String label;
  final int used;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    final tone = wsMeterTone(used, limit);
    final value = limit > 0 ? (used / limit).clamp(0.0, 1.0) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: type.body.copyWith(color: WsPalette.ink),
              ),
            ),
            WsLtrText(
              '$used / $limit',
              style: type.meta.copyWith(color: WsPalette.muted),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(WsShape.pill),
          child: LinearProgressIndicator(
            value: value,
            minHeight: 8,
            backgroundColor: WsPalette.track,
            color: wsToneColors(tone).fg,
          ),
        ),
      ],
    );
  }
}

/// M3-06 invoice archive: one row per invoice, status pill, PDF download.
class BillingInvoicesCard extends StatelessWidget {
  const BillingInvoicesCard({
    required this.invoices,
    required this.onDownload,
    super.key,
  });

  final BillingInvoicePage invoices;
  final Future<void> Function(BillingInvoice) onDownload;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    return WsSurface(
      key: const Key('billing-invoices-card'),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 20, 14),
            child: WsSectionHeader(
              title: t(WorkshopAdminKeys.jobsDocumentsTitle),
            ),
          ),
          const Divider(height: 1, color: WsPalette.border),
          if (invoices.items.isEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.all(20),
              child: Text(
                t(WorkshopAdminKeys.jobsDocumentsEmpty),
                textAlign: TextAlign.center,
                style: type.body.copyWith(color: WsPalette.muted),
              ),
            )
          else
            for (var i = 0; i < invoices.items.length; i++)
              _InvoiceRow(
                invoice: invoices.items[i],
                showDivider: i > 0,
                onDownload: onDownload,
              ),
        ],
      ),
    );
  }
}

class _InvoiceRow extends StatelessWidget {
  const _InvoiceRow({
    required this.invoice,
    required this.showDivider,
    required this.onDownload,
  });

  final BillingInvoice invoice;
  final bool showDivider;
  final Future<void> Function(BillingInvoice) onDownload;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final (statusLabel, tone) = wsInvoiceStatus(t, invoice.status);
    // A DRAFT has no number: the period identifies it and the pill says
    // Draft, so the label never repeats.
    final titled = invoice.number != null;
    final title =
        invoice.number ??
        wsPeriodRange(context, invoice.periodStart, invoice.periodEnd);
    final meta = wsMetaLine(<String?>[
      if (titled)
        wsPeriodRange(context, invoice.periodStart, invoice.periodEnd),
      wsMoney(invoice.currency, invoice.totalMinor),
    ]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showDivider) const Divider(height: 1, color: WsPalette.border),
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: WsPalette.accentSoft,
                  borderRadius: BorderRadius.circular(WsShape.control),
                ),
                child: const Icon(
                  Icons.receipt_long_outlined,
                  size: 20,
                  color: WsPalette.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: WsLtrText(
                            title,
                            style: type.cardTitle.copyWith(
                              color: WsPalette.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        WsPill(label: statusLabel, tone: tone, showDot: false),
                      ],
                    ),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        meta,
                        style: type.meta.copyWith(color: WsPalette.muted),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 4),
              WsIconButton(
                key: Key('billing-invoice-download-${invoice.id}'),
                icon: Icons.download_outlined,
                semanticLabel: t(WorkshopAdminKeys.downloadPdf),
                onPressed: () => onDownload(invoice),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
