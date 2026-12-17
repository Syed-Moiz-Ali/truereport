/// M3-07 billing action sheets and the console's snackbar helper.
library;

import 'package:flutter/material.dart';
import 'package:l10n/l10n.dart';

import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import 'billing_format.dart';
import 'billing_models.dart';

/// One-line feedback; the console never blocks on a toast.
void billingToast(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: error ? PtPalette.danger : PtPalette.accent,
        content: Text(
          message,
          style: const TextStyle(color: PtPalette.onAccent),
        ),
      ),
    );
}

/// The values the record-payment sheet collects (M3-03 payments endpoint).
typedef PaymentDraft = ({int amountMinor, String method, String reference});

/// Opens the manual-payment sheet for [invoice]. Returns null when cancelled.
Future<PaymentDraft?> showRecordPaymentSheet({
  required BuildContext context,
  required UiStrings strings,
  required PlatformInvoice invoice,
}) {
  return showPtModal<PaymentDraft>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => _PaymentSheet(strings: strings, invoice: invoice),
  );
}

class _PaymentSheet extends StatefulWidget {
  const _PaymentSheet({required this.strings, required this.invoice});

  final UiStrings strings;
  final PlatformInvoice invoice;

  @override
  State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet> {
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _reference = TextEditingController();
  String _method = 'MANUAL_TRANSFER';

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    super.dispose();
  }

  bool get _valid =>
      (parseAedInput(_amount.text) ?? 0) > 0 &&
      _reference.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final type = context.ptType;
    final invoice = widget.invoice;
    final title =
        invoice.number ??
        billingPeriodRange(context, invoice.periodStart, invoice.periodEnd);
    return PtSheet(
      key: const Key('billing-payment-sheet'),
      title: title,
      trailing: PtIconButton(
        icon: Icons.close_rounded,
        semanticLabel: strings(CommonKeys.buttonClose),
        onPressed: () => Navigator.of(context).pop(),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                BillingLtr(
                  Text(
                    billingMoney(invoice.currency, invoice.totalMinor),
                    style: type.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            PtField(
              key: const Key('billing-payment-amount'),
              label: invoice.currency.trim().isEmpty ? 'AED' : invoice.currency,
              controller: _amount,
              hintText: '0.00',
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
            PtSegmented<String>(
              key: const Key('billing-payment-method'),
              values: const <String>['MANUAL_TRANSFER', 'CASH'],
              selected: _method,
              labelOf: (value) => value,
              onChanged: (value) => setState(() => _method = value),
            ),
            const SizedBox(height: 14),
            PtField(
              key: const Key('billing-payment-reference'),
              label: strings(CommonKeys.fieldReason),
              controller: _reference,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                PtButton(
                  key: const Key('billing-payment-cancel'),
                  label: strings(CommonKeys.buttonCancel),
                  variant: PtButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 12),
                PtButton(
                  key: const Key('billing-payment-submit'),
                  label: strings(CommonKeys.buttonSave),
                  onPressed: _valid
                      ? () => Navigator.of(context).pop((
                          amountMinor: parseAedInput(_amount.text)!,
                          method: _method,
                          reference: _reference.text.trim(),
                        ))
                      : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
