/// M3-07 invoice archive inside the platform billing record: list rows with
/// status, money and the role-gated issue / record-payment / void / PDF
/// actions. Invoice lifecycle writes are exactly the M3-03 endpoints; this
/// widget only decides what to show.
library;

import 'package:flutter/material.dart';
import 'package:l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import 'billing_cards.dart';
import 'billing_format.dart';
import 'billing_models.dart';

class BillingInvoicesCard extends StatelessWidget {
  const BillingInvoicesCard({
    required this.invoices,
    required this.canBill,
    required this.busyInvoiceId,
    required this.onIssue,
    required this.onPay,
    required this.onVoid,
    required this.onDownload,
    required this.onRetry,
    super.key,
  });

  final AsyncValue<PlatformInvoicePage> invoices;
  final bool canBill;
  final String? busyInvoiceId;
  final ValueChanged<PlatformInvoice> onIssue;
  final ValueChanged<PlatformInvoice> onPay;
  final ValueChanged<PlatformInvoice> onVoid;
  final ValueChanged<PlatformInvoice> onDownload;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    final type = context.ptType;
    return PtSurface(
      key: const Key('billing-invoices-card'),
      tone: PtSurfaceTone.table,
      padding: EdgeInsets.zero,
      header: Text(
        strings(PlatformAdminKeys.sectionReportsDocuments),
        style: type.panelTitle,
      ),
      trailing: invoices.maybeWhen(
        data: (page) => PtPill(label: '${page.total}', showDot: false),
        orElse: () => null,
      ),
      child: invoices.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PtSkeleton(height: 20),
              SizedBox(height: 12),
              PtSkeleton(height: 20),
              SizedBox(height: 12),
              PtSkeleton(height: 20),
            ],
          ),
        ),
        error: (_, _) => Padding(
          padding: const EdgeInsets.all(16),
          child: PtError(
            key: const Key('billing-invoices-error'),
            message: strings(CommonKeys.stateError),
            retryLabel: strings(PlatformAdminKeys.taxonomyRetry),
            onRetry: onRetry,
          ),
        ),
        data: (page) {
          if (page.items.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                strings(CommonKeys.emptyTitle),
                textAlign: TextAlign.center,
                style: type.body.copyWith(color: PtPalette.muted),
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < page.items.length; i++)
                _InvoiceRow(
                  invoice: page.items[i],
                  showDivider: i > 0,
                  canBill: canBill,
                  busy: busyInvoiceId == page.items[i].id,
                  onIssue: () => onIssue(page.items[i]),
                  onPay: () => onPay(page.items[i]),
                  onVoid: () => onVoid(page.items[i]),
                  onDownload: () => onDownload(page.items[i]),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _InvoiceRow extends StatelessWidget {
  const _InvoiceRow({
    required this.invoice,
    required this.showDivider,
    required this.canBill,
    required this.busy,
    required this.onIssue,
    required this.onPay,
    required this.onVoid,
    required this.onDownload,
  });

  final PlatformInvoice invoice;
  final bool showDivider;
  final bool canBill;
  final bool busy;
  final VoidCallback onIssue;
  final VoidCallback onPay;
  final VoidCallback onVoid;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    final type = context.ptType;
    final title =
        invoice.number ??
        billingPeriodRange(context, invoice.periodStart, invoice.periodEnd);
    final meta = <String?>[
      if (invoice.number != null)
        billingPeriodRange(context, invoice.periodStart, invoice.periodEnd),
      billingMoney(invoice.currency, invoice.totalMinor),
      if (invoice.dueAt != null) billingDate(context, invoice.dueAt),
    ].whereType<String>().where((part) => part.isNotEmpty).join(' · ');

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Flexible(
              child: BillingLtr(
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.cardTitle,
                ),
              ),
            ),
            const SizedBox(width: 8),
            BillingStatusPill(status: invoice.status),
          ],
        ),
        if (meta.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(meta, style: type.meta),
        ],
      ],
    );

    final actions = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        PtIconButton(
          key: Key('invoice-pdf-${invoice.id}'),
          icon: Icons.download_outlined,
          semanticLabel: strings(PlatformAdminKeys.auditExportButton),
          onPressed: busy ? null : onDownload,
        ),
        if (canBill && invoice.isDraft)
          PtButton(
            key: Key('invoice-issue-${invoice.id}'),
            label: strings(PlatformAdminKeys.referencePublish),
            variant: PtButtonVariant.tonal,
            busy: busy,
            onPressed: busy ? null : onIssue,
          ),
        if (canBill && invoice.isIssued)
          PtButton(
            key: Key('invoice-pay-${invoice.id}'),
            label: strings(CommonKeys.buttonSave),
            variant: PtButtonVariant.tonal,
            busy: busy,
            onPressed: busy ? null : onPay,
          ),
        if (canBill && invoice.isIssued)
          PtButton(
            key: Key('invoice-void-${invoice.id}'),
            label: strings(CommonKeys.buttonDiscard),
            variant: PtButtonVariant.danger,
            onPressed: busy ? null : onVoid,
          ),
      ],
    );

    final isWide = MediaQuery.sizeOf(context).width >= PtBreakpoints.phone;
    final content = isWide
        ? Row(
            children: [
              Expanded(child: info),
              const SizedBox(width: 8),
              actions,
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              info,
              const SizedBox(height: 8),
              Align(alignment: AlignmentDirectional.centerEnd, child: actions),
            ],
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showDivider)
          const Divider(height: 1, thickness: 1, color: PtPalette.border),
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
          child: content,
        ),
      ],
    );
  }
}
