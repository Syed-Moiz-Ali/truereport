/// M3-07 platform billing record for one organisation (`/billing/:id`):
/// subscription detail, usage meters and the invoice archive with the
/// role-gated M3-03 actions. §J: OWNER and BILLING both hold BILLING_WRITE;
/// SUPPORT_RO cannot reach the billing sub-path at all (server matcher), so
/// the console itself is hidden from that sub-role.
library;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/l10n.dart';

import '../../download_file_stub.dart'
    if (dart.library.html) '../../download_file_web.dart';
import '../../platform_providers.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import '../workshops/workshop_record_sheets.dart';
import 'billing_cards.dart';
import 'billing_invoice_card.dart';
import 'billing_models.dart';
import 'billing_providers.dart';
import 'billing_sheets.dart';

class BillingRecordPage extends ConsumerStatefulWidget {
  const BillingRecordPage({
    required this.organisationId,
    this.onDownload,
    super.key,
  });

  final String organisationId;

  /// Test seam for the PDF download; the default writes the file.
  final void Function(String filename, List<int> bytes)? onDownload;

  @override
  ConsumerState<BillingRecordPage> createState() => _BillingRecordPageState();
}

class _BillingRecordPageState extends ConsumerState<BillingRecordPage> {
  String? _busyInvoiceId;

  void _navigate(String route) {
    try {
      context.go(route);
    } catch (_) {}
  }

  /// §F: an unknown organisation id is a neutral 404, shown as "not found"
  /// rather than a generic load failure (workshop record precedent).
  bool _isNotFoundError(Object? error) {
    if (error is DioException && error.response?.statusCode == 404) {
      return true;
    }
    final text = error?.toString().toLowerCase() ?? '';
    return text.contains('not found') || text.contains('404');
  }

  void _invalidate(String invoiceId) {
    ref.invalidate(billingInvoicesProvider(widget.organisationId));
    ref.invalidate(billingInvoiceDetailProvider(invoiceId));
    ref.invalidate(billingSubscriptionProvider(widget.organisationId));
    ref.invalidate(billingSubscriptionsProvider);
  }

  void _toast(UiMessageKey key, {bool error = false}) {
    billingToast(context, ref.read(uiStringsProvider)(key), error: error);
  }

  Future<void> _run(String invoiceId, Future<void> Function() action) async {
    setState(() => _busyInvoiceId = invoiceId);
    try {
      await action();
      _invalidate(invoiceId);
      if (mounted) _toast(PlatformAdminKeys.referenceSaved);
    } on Object {
      if (mounted) _toast(CommonKeys.errorGeneric, error: true);
    } finally {
      if (mounted) setState(() => _busyInvoiceId = null);
    }
  }

  Future<void> _issue(PlatformInvoice invoice) {
    final api = ref.read(platformApiProvider);
    return _run(invoice.id, () => api.issueInvoice(invoice.id));
  }

  Future<void> _pay(PlatformInvoice invoice) async {
    final draft = await showRecordPaymentSheet(
      context: context,
      strings: ref.read(uiStringsProvider),
      invoice: invoice,
    );
    if (draft == null || !mounted) return;
    final api = ref.read(platformApiProvider);
    await _run(
      invoice.id,
      () => api.recordInvoicePayment(
        invoice.id,
        amountMinor: draft.amountMinor,
        method: draft.method,
        reference: draft.reference,
      ),
    );
  }

  Future<void> _void(PlatformInvoice invoice) async {
    final strings = ref.read(uiStringsProvider);
    final reason = await showWorkshopReasonSheet(
      context: context,
      strings: strings,
      title: strings(CommonKeys.buttonDiscard),
      confirmLabel: strings(CommonKeys.buttonDiscard),
      destructive: true,
      body: invoice.number ?? '',
    );
    if (reason == null || !mounted) return;
    final api = ref.read(platformApiProvider);
    await _run(invoice.id, () => api.voidInvoice(invoice.id, reason));
  }

  Future<void> _download(PlatformInvoice invoice) async {
    try {
      final bytes = await ref
          .read(platformApiProvider)
          .billingInvoicePdf(invoice.id);
      final filename = invoice.number == null
          ? 'invoice-${invoice.id}.pdf'
          : '${invoice.number}.pdf';
      final save = widget.onDownload;
      if (save != null) {
        save(filename, bytes);
      } else {
        downloadBytes(filename, bytes, mimeType: 'application/pdf');
      }
      if (mounted) _toast(PlatformAdminKeys.referenceSaved);
    } on Object {
      if (mounted) _toast(CommonKeys.errorGeneric, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final subRole = ref.watch(platformSubRoleProvider);
    final canBill = subRole?.canSuspendOrganisation ?? false;
    final summary = ref.watch(
      billingSubscriptionProvider(widget.organisationId),
    );
    final name = summary.asData?.value.organisationName ?? '';

    return SingleChildScrollView(
      key: const Key('billing-record'),
      padding: context.ptGutterInsets.add(
        const EdgeInsetsDirectional.only(top: 24, bottom: 96),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PtIconButton(
                key: const Key('billing-record-back'),
                icon: Icons.arrow_back_rounded,
                semanticLabel: strings(CommonKeys.buttonBack),
                onPressed: () => _navigate('/billing'),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.display,
                ),
              ),
              PtIconButton(
                key: const Key('billing-record-refresh'),
                icon: Icons.refresh_rounded,
                semanticLabel: strings(CommonKeys.buttonRefresh),
                onPressed: () {
                  ref.invalidate(
                    billingSubscriptionProvider(widget.organisationId),
                  );
                  ref.invalidate(
                    billingInvoicesProvider(widget.organisationId),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          summary.when(
            loading: () => const _RecordSkeleton(),
            error: (error, _) => _isNotFoundError(error)
                ? PtEmpty(
                    key: const Key('billing-record-not-found'),
                    icon: Icons.receipt_long_outlined,
                    title: strings(PlatformAdminKeys.workshopRecordNotFound),
                    message: strings(PlatformAdminKeys.emptyWorkshopsBody),
                    action: PtButton(
                      label: strings(CommonKeys.buttonBack),
                      variant: PtButtonVariant.tonal,
                      onPressed: () => _navigate('/billing'),
                    ),
                  )
                : PtError(
                    key: const Key('billing-record-error'),
                    message: strings(CommonKeys.stateError),
                    retryLabel: strings(PlatformAdminKeys.taxonomyRetry),
                    onRetry: () => ref.invalidate(
                      billingSubscriptionProvider(widget.organisationId),
                    ),
                  ),
            data: (value) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                BillingPlanHero(summary: value),
                const SizedBox(height: 16),
                BillingUsageCard(summary: value),
              ],
            ),
          ),
          const SizedBox(height: 16),
          BillingInvoicesCard(
            invoices: ref.watch(billingInvoicesProvider(widget.organisationId)),
            canBill: canBill,
            busyInvoiceId: _busyInvoiceId,
            onIssue: _issue,
            onPay: _pay,
            onVoid: _void,
            onDownload: _download,
            onRetry: () =>
                ref.invalidate(billingInvoicesProvider(widget.organisationId)),
          ),
        ],
      ),
    );
  }
}

class _RecordSkeleton extends StatelessWidget {
  const _RecordSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      key: Key('billing-record-loading'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PtSkeleton(height: 140, radius: PtShape.card),
        SizedBox(height: 16),
        PtSurface(
          padding: EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PtSkeleton(height: 20),
              SizedBox(height: 14),
              PtSkeleton(height: 20),
              SizedBox(height: 14),
              PtSkeleton(height: 20),
            ],
          ),
        ),
      ],
    );
  }
}
