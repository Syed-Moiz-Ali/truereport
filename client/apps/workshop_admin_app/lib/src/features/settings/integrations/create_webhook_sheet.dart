import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/integration_models.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// Opens the create-subscription sheet; resolves with the created webhook
/// (secret included) or null when dismissed. The caller shows the secret-once
/// sheet.
Future<CreatedOrgWebhook?> showCreateWebhookSheet(BuildContext context) {
  return showModalBottomSheet<CreatedOrgWebhook>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _CreateWebhookSheet(),
  );
}

class _CreateWebhookSheet extends ConsumerStatefulWidget {
  const _CreateWebhookSheet();

  @override
  ConsumerState<_CreateWebhookSheet> createState() =>
      _CreateWebhookSheetState();
}

class _CreateWebhookSheetState extends ConsumerState<_CreateWebhookSheet> {
  final TextEditingController _url = TextEditingController();
  final Set<String> _events = <String>{};
  bool _submitted = false;
  bool _busy = false;
  bool _failed = false;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _submitted = true;
      _failed = false;
    });
    if (_url.text.trim().isEmpty || _events.isEmpty) return;
    setState(() => _busy = true);
    try {
      final created = await ref
          .read(adminApiProvider)
          .createWebhook(
            url: _url.text.trim(),
            events: <String>[
              for (final event in webhookEventCatalogue)
                if (_events.contains(event)) event,
            ],
          );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } on Object {
      if (!mounted) return;
      setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final urlError = _submitted && _url.text.trim().isEmpty
        ? t(CommonKeys.validationRequiredField)
        : null;

    return WsSheet(
      title: t(WorkshopAdminKeys.create),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          WsField(
            key: const Key('create-webhook-url'),
            controller: _url,
            label: t(WorkshopAdminKeys.jobsPublicUrl),
            hintText: 'https://',
            errorText: urlError,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 18),
          Text(
            t(WorkshopAdminKeys.staffAccess),
            style: type.meta.copyWith(color: WsPalette.muted),
          ),
          const SizedBox(height: 6),
          for (final event in webhookEventCatalogue)
            WsRowTile(
              key: Key('create-webhook-event-$event'),
              selected: _events.contains(event),
              showDivider: true,
              title: WsLtrText(event),
              trailing: Icon(
                _events.contains(event)
                    ? Icons.check_circle
                    : Icons.circle_outlined,
                size: 20,
                color: _events.contains(event)
                    ? WsPalette.accent
                    : WsPalette.muted,
              ),
              onTap: () => setState(() {
                _failed = false;
                if (!_events.remove(event)) _events.add(event);
              }),
            ),
          if (_submitted && _events.isEmpty) ...[
            const SizedBox(height: 8),
            Text(
              t(CommonKeys.validationRequiredField),
              style: type.micro.copyWith(color: wsToneColors(WsTone.danger).fg),
            ),
          ],
          if (_failed) ...[
            const SizedBox(height: 12),
            WsBanner(
              key: const Key('create-webhook-error'),
              message: t(WorkshopAdminKeys.actionFailed),
              tone: WsTone.danger,
            ),
          ],
        ],
      ),
      actions: Row(
        children: [
          Expanded(
            child: WsButton(
              label: t(CommonKeys.buttonCancel),
              variant: WsButtonVariant.tonal,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: WsButton(
              key: const Key('create-webhook-submit'),
              label: t(WorkshopAdminKeys.create),
              loading: _busy,
              onPressed: _submit,
            ),
          ),
        ],
      ),
    );
  }
}
