import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/settings/billing/billing_cards.dart';
import 'package:workshop_admin_app/src/features/settings/billing/billing_models.dart';
import 'package:workshop_admin_app/src/report_pdf_saver.dart';
import 'package:workshop_admin_app/src/tenant_scope.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// Saves an invoice PDF through the existing platform saver (web download /
/// io file / unsupported stub).
Future<String> _defaultSavePdf(List<int> bytes, String filename) =>
    saveReviewMedia(bytes, filename, 'application/pdf');

/// M3-06 customer billing console (spec M3-billing §I, view-only): plan card,
/// usage meters and the invoice archive with PDF download. Reachable from
/// Settings only for ORG_OWNER/ORG_ADMIN (M2-02 BILLING_VIEW); there is no
/// pay/upgrade action anywhere - the platform console owns every write.
class WorkshopBillingPage extends ConsumerWidget {
  const WorkshopBillingPage({this.onBack, this.onSavePdf, super.key});

  /// Router-provided back navigation; null hides the back affordance (direct
  /// widget tests).
  final VoidCallback? onBack;

  /// Test seam for the PDF download; the default writes the file.
  final Future<String> Function(List<int> bytes, String filename)? onSavePdf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final width = MediaQuery.sizeOf(context).width;
    final session = ref.watch(authControllerProvider).value;
    final organisationName = activeOrganisationName(session);
    final summary = ref.watch(billingSummaryProvider);
    final invoices = ref.watch(billingInvoicesProvider);

    return Material(
      type: MaterialType.transparency,
      child: CustomScrollView(
        key: const Key('billing-screen'),
        slivers: [
          SliverPadding(
            padding: context.gutter.add(
              const EdgeInsetsDirectional.symmetric(vertical: 24),
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (onBack != null) ...[
                        WsIconButton(
                          key: const Key('billing-back'),
                          icon: Icons.arrow_back,
                          semanticLabel: t(WorkshopAdminKeys.commonBack),
                          onPressed: onBack,
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                t(WorkshopAdminKeys.wsCapacity),
                                style: type
                                    .pageFor(width)
                                    .copyWith(color: WsPalette.ink),
                              ),
                            ),
                            if (organisationName.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                organisationName,
                                style: type.body.copyWith(
                                  color: WsPalette.muted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  summary.when(
                    loading: () => const WsSkeleton(lines: 4),
                    error: (_, _) => WsError(
                      key: const Key('billing-summary-error'),
                      message: t(WorkshopAdminKeys.commonLoadFailed),
                      retryLabel: t(WorkshopAdminKeys.retry),
                      onRetry: () => ref.invalidate(billingSummaryProvider),
                    ),
                    data: (value) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        BillingPlanCard(summary: value),
                        if (value.blocked) ...[
                          const SizedBox(height: 16),
                          WsBanner(
                            key: const Key('billing-suspended-banner'),
                            message: t(WorkshopAdminKeys.lockedByPlatform),
                            tone: WsTone.danger,
                          ),
                        ],
                        const SizedBox(height: 16),
                        BillingUsageCard(summary: value),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  invoices.when(
                    loading: () => const WsSkeleton(lines: 3),
                    error: (_, _) => WsError(
                      key: const Key('billing-invoices-error'),
                      message: t(WorkshopAdminKeys.commonLoadFailed),
                      retryLabel: t(WorkshopAdminKeys.retry),
                      onRetry: () => ref.invalidate(billingInvoicesProvider),
                    ),
                    data: (value) => BillingInvoicesCard(
                      invoices: value,
                      onDownload: (invoice) => _download(context, ref, invoice),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _download(
    BuildContext context,
    WidgetRef ref,
    BillingInvoice invoice,
  ) async {
    final t = UiStrings.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final bytes = await ref
          .read(adminApiProvider)
          .billingInvoicePdf(invoice.id);
      final filename = invoice.number == null
          ? 'invoice-${invoice.id}.pdf'
          : '${invoice.number}.pdf';
      final path = await (onSavePdf ?? _defaultSavePdf)(bytes, filename);
      messenger?.showSnackBar(
        SnackBar(content: Text('${t(WorkshopAdminKeys.pdfBytesSaved)}: $path')),
      );
    } on Object {
      messenger?.showSnackBar(
        SnackBar(content: Text(t(WorkshopAdminKeys.actionFailed))),
      );
    }
  }
}
