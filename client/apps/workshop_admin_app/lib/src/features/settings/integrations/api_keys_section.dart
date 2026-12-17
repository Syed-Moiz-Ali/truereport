import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/api_key_secret_sheet.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/create_api_key_sheet.dart';
import 'package:workshop_admin_app/src/features/settings/integrations/integration_models.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// M5-03 API key management (M5-enterprise §F/§I/§J): list with prefix,
/// scopes, status, last used and expiry; create with a secret-once sheet;
/// revoke with confirmation. Only ORG_OWNER/ORG_ADMIN reach it - the entry is
/// gated and the server enforces API_KEYS_MANAGE.
class ApiKeysSection extends ConsumerWidget {
  const ApiKeysSection({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final created = await showCreateApiKeySheet(context);
    if (created == null) return;
    ref.invalidate(apiKeysProvider);
    if (!context.mounted) return;
    await showApiKeySecretSheet(context, created);
  }

  Future<void> _revoke(
    BuildContext context,
    WidgetRef ref,
    OrgApiKey key,
  ) async {
    final t = UiStrings.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final confirmed = await _confirmRevoke(context, key);
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(adminApiProvider).revokeApiKey(key.id);
      ref.invalidate(apiKeysProvider);
      messenger?.showSnackBar(
        SnackBar(content: Text(t(WorkshopAdminKeys.linkRevoked))),
      );
    } on Object {
      messenger?.showSnackBar(
        SnackBar(content: Text(t(WorkshopAdminKeys.actionFailed))),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final keys = ref.watch(apiKeysProvider);
    // One create CTA at a time: the empty state offers it when the list is
    // empty, the header otherwise.
    final listIsEmpty = keys.hasValue && keys.value!.isEmpty;
    final create = WsButton(
      key: const Key('integrations-keys-create'),
      label: t(WorkshopAdminKeys.create),
      icon: Icons.add,
      onPressed: () => _create(context, ref),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final header = WsSectionHeader(
              title: t(WorkshopAdminKeys.telemetryIngestionKey),
            );
            if (listIsEmpty) return header;
            if (constraints.maxWidth < 420) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [header, const SizedBox(height: 10), create],
              );
            }
            return Row(
              children: [
                Expanded(child: header),
                const SizedBox(width: 12),
                create,
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        keys.when(
          loading: () => const WsSkeleton(lines: 4),
          error: (_, _) => WsError(
            key: const Key('integrations-keys-error'),
            message: t(WorkshopAdminKeys.commonLoadFailed),
            retryLabel: t(WorkshopAdminKeys.retry),
            onRetry: () => ref.invalidate(apiKeysProvider),
          ),
          data: (items) => items.isEmpty
              ? WsEmpty(
                  key: const Key('integrations-keys-empty'),
                  title: t(CommonKeys.emptyTitle),
                  icon: Icons.vpn_key_outlined,
                  action: create,
                )
              : WsSurface(
                  key: const Key('integrations-keys-card'),
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < items.length; i++)
                        _ApiKeyRow(
                          apiKey: items[i],
                          showDivider: i < items.length - 1,
                          onRevoke: () => _revoke(context, ref, items[i]),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _ApiKeyRow extends StatelessWidget {
  const _ApiKeyRow({
    required this.apiKey,
    required this.showDivider,
    required this.onRevoke,
  });

  final OrgApiKey apiKey;
  final bool showDivider;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final (statusLabel, tone) = apiKey.isRevoked
        ? (t(WorkshopAdminKeys.linkRevoked), WsTone.neutral)
        : apiKey.isExpired
        ? (t(CommonKeys.statusDisabled), WsTone.warning)
        : (t(CommonKeys.statusActive), WsTone.success);

    return WsRowTile(
      key: Key('api-key-row-${apiKey.id}'),
      showDivider: showDivider,
      leadingIcon: apiKey.isRevoked
          ? Icons.key_off_outlined
          : Icons.vpn_key_outlined,
      title: Row(
        children: [
          Flexible(child: Text(apiKey.name)),
          const SizedBox(width: 8),
          WsPill(label: statusLabel, tone: tone, showDot: false),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 4),
          WsLtrText(apiKey.prefix),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final scope in apiKey.scopes)
                WsPill(label: scope, showDot: false),
              if (apiKey.workshopId == null)
                WsPill(
                  label: t(WorkshopAdminKeys.readOnlyVersion),
                  tone: WsTone.info,
                  showDot: false,
                ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              if (apiKey.lastUsedAt != null)
                _Meta(
                  icon: Icons.schedule,
                  text: wsRelativeTime(
                    apiKey.lastUsedAt,
                    minutes: t(WorkshopAdminKeys.dashAgoMinutes),
                    hours: t(WorkshopAdminKeys.dashAgoHours),
                    days: t(WorkshopAdminKeys.dashAgoDays),
                  ),
                ),
              if (apiKey.expiresAt != null)
                _Meta(
                  icon: Icons.event_busy_outlined,
                  text: wsYmmmDate(context, apiKey.expiresAt),
                  tone: apiKey.isExpired ? WsTone.danger : WsTone.neutral,
                ),
              if (apiKey.revokedAt != null)
                _Meta(
                  icon: Icons.block,
                  text:
                      '${t(WorkshopAdminKeys.jobsRevokedAt)} '
                      '${wsYmmmDate(context, apiKey.revokedAt)}',
                ),
            ],
          ),
        ],
      ),
      trailing: apiKey.isRevoked
          ? null
          : WsIconButton(
              key: Key('api-key-revoke-${apiKey.id}'),
              icon: Icons.block,
              semanticLabel: t(WorkshopAdminKeys.jobsRevoke),
              onPressed: onRevoke,
            ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text, this.tone});

  final IconData icon;
  final String text;
  final WsTone? tone;

  @override
  Widget build(BuildContext context) {
    final color = tone == null ? WsPalette.muted : wsToneColors(tone!).fg;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(text, style: context.wsType.micro.copyWith(color: color)),
      ],
    );
  }
}

/// Revoke confirmation: the key identity plus the two actions. The server
/// revokes immediately (per-request validation, no cache).
Future<bool?> _confirmRevoke(BuildContext context, OrgApiKey apiKey) {
  return showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final t = UiStrings.of(sheetContext);
      return WsSheet(
        title: t(WorkshopAdminKeys.jobsRevoke),
        body: WsRowTile(
          leadingIcon: Icons.vpn_key_outlined,
          title: Text(apiKey.name),
          subtitle: WsLtrText(apiKey.prefix),
        ),
        actions: Row(
          children: [
            Expanded(
              child: WsButton(
                label: t(CommonKeys.buttonCancel),
                variant: WsButtonVariant.tonal,
                onPressed: () => Navigator.of(sheetContext).pop(false),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: WsButton(
                key: const Key('api-key-revoke-confirm'),
                label: t(WorkshopAdminKeys.jobsRevoke),
                variant: WsButtonVariant.danger,
                onPressed: () => Navigator.of(sheetContext).pop(true),
              ),
            ),
          ],
        ),
      );
    },
  );
}
