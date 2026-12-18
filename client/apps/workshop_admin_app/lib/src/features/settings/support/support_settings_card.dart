import 'package:auth/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/settings/support/support_config.dart';
import 'package:workshop_admin_app/src/features/settings/support/support_diagnostics.dart';
import 'package:workshop_admin_app/src/features/settings/support/support_mail.dart';
import 'package:workshop_admin_app/src/tenant_scope.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// Settings -> Help & support (M7-07).
///
/// The contact surface is mailto and diagnostics only - there is no
/// server-backed ticket system. The mailbox and help-centre URL are
/// compile-time constants ([supportEmail], [supportHelpCentreUrl]); on web a
/// tap opens them with the platform handler, elsewhere the value is copied to
/// the clipboard. "Copy diagnostics" copies only the build stamp, the locale
/// and the active organisation/branch names, never a token or personal data.
class SupportSettingsCard extends ConsumerWidget {
  const SupportSettingsCard({super.key});

  Future<void> _copy(BuildContext context, UiStrings t, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(t(WorkshopAdminKeys.copied))));
  }

  Future<void> _openOrCopy(
    BuildContext context,
    UiStrings t,
    Uri uri,
    String fallback,
  ) async {
    if (openSupportUri(uri)) return;
    await _copy(context, t, fallback);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final session = ref.watch(authControllerProvider).value;
    // Active org and branch, never the first membership (M1-06 tenant key).
    final organisationName = activeOrganisationName(session);
    final branchName = activeWorkshopName(session);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final diagnostics = supportDiagnosticsText(
      t: t,
      locale: locale,
      organisationName: organisationName,
      branchName: branchName,
    );

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 16),
      child: WsSurface(
        key: const Key('settings-support-card'),
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 20, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  WsSectionHeader(
                    title: t(WorkshopAdminKeys.platformHelpTitle),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    t(WorkshopAdminKeys.platformHelpBody),
                    style: type.body.copyWith(color: WsPalette.muted),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: WsPalette.border),
            WsRowTile(
              key: const Key('settings-support-email'),
              showDivider: true,
              leadingIcon: Icons.mail_outline,
              title: Text(wsLtr(supportEmail)),
              trailing: const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: WsPalette.muted,
              ),
              onTap: () =>
                  _openOrCopy(context, t, supportMailtoUri(), supportEmail),
            ),
            WsRowTile(
              key: const Key('settings-support-help-centre'),
              showDivider: true,
              leadingIcon: Icons.menu_book_outlined,
              title: Text(t(WorkshopAdminKeys.platformHelpDocs)),
              subtitle: Text(wsLtr(supportHelpCentreUrl)),
              trailing: const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: WsPalette.muted,
              ),
              onTap: () => _openOrCopy(
                context,
                t,
                Uri.parse(supportHelpCentreUrl),
                supportHelpCentreUrl,
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t(
                      WorkshopAdminKeys.templatesVersionTitle,
                      <String, Object?>{'version': appVersion},
                    ),
                    key: const Key('settings-support-version'),
                    style: type.meta.copyWith(color: WsPalette.muted),
                  ),
                  const SizedBox(height: 10),
                  WsButton(
                    key: const Key('settings-support-copy'),
                    label: t(WorkshopAdminKeys.copy),
                    icon: Icons.copy_all_outlined,
                    variant: WsButtonVariant.tonal,
                    onPressed: () => _copy(context, t, diagnostics),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
