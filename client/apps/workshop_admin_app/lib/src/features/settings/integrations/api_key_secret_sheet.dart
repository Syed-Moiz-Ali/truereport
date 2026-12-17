import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/integration_models.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// Shows the raw secret exactly once, right after creation.
///
/// The server never returns it again (reads are prefix-only), so the sheet is
/// the only chance to copy it: deliberate close, copy action, warning tone.
Future<void> showApiKeySecretSheet(
  BuildContext context,
  CreatedOrgApiKey created,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ApiKeySecretSheet(created: created),
  );
}

class _ApiKeySecretSheet extends StatelessWidget {
  const _ApiKeySecretSheet({required this.created});

  final CreatedOrgApiKey created;

  Future<void> _copy(BuildContext context) async {
    final t = UiStrings.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    await Clipboard.setData(ClipboardData(text: created.secret));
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
          Text(
            created.apiKey.name,
            style: type.cardTitle.copyWith(color: WsPalette.ink),
          ),
          const SizedBox(height: 12),
          WsBanner(
            key: const Key('api-key-secret-warning'),
            message: t(WorkshopAdminKeys.technicianWarnings),
            tone: WsTone.warning,
          ),
          const SizedBox(height: 16),
          Text(
            t(WorkshopAdminKeys.temporaryPassword),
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
              created.secret,
              key: const Key('api-key-secret-value'),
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
              key: const Key('api-key-secret-close'),
              label: t(CommonKeys.buttonClose),
              variant: WsButtonVariant.tonal,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: WsButton(
              key: const Key('api-key-secret-copy'),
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
