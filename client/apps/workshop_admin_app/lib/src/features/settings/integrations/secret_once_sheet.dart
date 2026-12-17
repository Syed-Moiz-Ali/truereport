import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// Shows a raw secret exactly once (API key, webhook signing secret).
///
/// The server never returns it again, so the sheet is the only chance to
/// copy it: deliberate close, copy action, warning tone. [keyPrefix] keeps
/// the widget keys stable per caller (`api-key-secret`, `webhook-secret`).
Future<void> showSecretOnceSheet(
  BuildContext context, {
  required String keyPrefix,
  required String name,
  required String secret,
  required UiMessageKey valueLabel,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _SecretOnceSheet(
      keyPrefix: keyPrefix,
      name: name,
      secret: secret,
      valueLabel: valueLabel,
    ),
  );
}

class _SecretOnceSheet extends StatelessWidget {
  const _SecretOnceSheet({
    required this.keyPrefix,
    required this.name,
    required this.secret,
    required this.valueLabel,
  });

  final String keyPrefix;
  final String name;
  final String secret;
  final UiMessageKey valueLabel;

  Future<void> _copy(BuildContext context) async {
    final t = UiStrings.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    await Clipboard.setData(ClipboardData(text: secret));
    messenger?.showSnackBar(
      SnackBar(content: Text(t(WorkshopAdminKeys.copied))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    return WsSheet(
      title: t(WorkshopAdminKeys.staffCredentials),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(name, style: type.cardTitle.copyWith(color: WsPalette.ink)),
          const SizedBox(height: 12),
          WsBanner(
            key: Key('$keyPrefix-warning'),
            message: t(WorkshopAdminKeys.technicianWarnings),
            tone: WsTone.warning,
          ),
          const SizedBox(height: 16),
          Text(
            t(valueLabel),
            style: type.meta.copyWith(color: WsPalette.muted),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsetsDirectional.all(14),
            decoration: BoxDecoration(
              color: WsPalette.sunken,
              borderRadius: BorderRadius.circular(WsShape.control),
              border: Border.all(color: WsPalette.border),
            ),
            child: SelectableText(
              secret,
              key: Key('$keyPrefix-value'),
              textDirection: TextDirection.ltr,
              style: type.bodyStrong.copyWith(color: WsPalette.ink),
            ),
          ),
        ],
      ),
      actions: Row(
        children: [
          Expanded(
            child: WsButton(
              key: Key('$keyPrefix-close'),
              label: t(CommonKeys.buttonClose),
              variant: WsButtonVariant.tonal,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: WsButton(
              key: Key('$keyPrefix-copy'),
              label: t(CommonKeys.buttonCopy),
              icon: Icons.copy_all_outlined,
              onPressed: () => _copy(context),
            ),
          ),
        ],
      ),
    );
  }
}
