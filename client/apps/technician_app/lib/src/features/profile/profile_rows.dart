import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// One 60px settings row: 40px icon tile, title, muted meta, and a
/// trailing value/chevron/badge. Whole row is the tap target.
class ProfileRow extends StatelessWidget {
  const ProfileRow({
    required this.icon,
    required this.title,
    this.meta,
    this.metaDanger = false,
    this.trailing,
    this.danger = false,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? meta;
  final bool metaDanger;
  final Widget? trailing;
  final bool danger;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final foreground = danger ? TorquePalette.danger : TorquePalette.ink;
    final content = Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: TorqueTokens.s16,
        vertical: TorqueTokens.s8,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: danger ? TorquePalette.dangerSoft : TorquePalette.sunken,
              borderRadius: BorderRadius.circular(TorqueTokens.radiusField),
            ),
            child: Icon(
              icon,
              size: 20,
              color: danger ? TorquePalette.danger : TorquePalette.muted,
            ),
          ),
          const SizedBox(width: TorqueTokens.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: type.cardTitle.copyWith(color: foreground),
                  maxLines: 2,
                ),
                if ((meta ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    meta!.trim(),
                    style: type.meta.copyWith(
                      color: metaDanger
                          ? TorquePalette.danger
                          : TorquePalette.muted,
                    ),
                    maxLines: 2,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: TorqueTokens.s8),
          if (trailing != null)
            trailing!
          else if (onTap != null)
            Icon(
              rtl ? Icons.chevron_left : Icons.chevron_right,
              size: 20,
              color: TorquePalette.muted,
            ),
        ],
      ),
    );
    return Material(
      color: TorquePalette.transparent,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

/// The settings list (T7): Language (when >1 language is served),
/// Sync (real served state), Notifications (unread badge), then the
/// separated danger Sign out row.
class ProfileSettingsRows extends StatelessWidget {
  const ProfileSettingsRows({
    required this.languageTitle,
    required this.languageValue,
    required this.syncTitle,
    required this.syncDetail,
    required this.syncDetailDanger,
    required this.inboxTitle,
    required this.inboxDetail,
    required this.unreadCount,
    required this.signOutLabel,
    required this.onSync,
    required this.onInbox,
    required this.onSignOut,
    this.onLanguage,
    super.key,
  });

  final String languageTitle;
  final String? languageValue;
  final String syncTitle;
  final String syncDetail;
  final bool syncDetailDanger;
  final String inboxTitle;
  final String? inboxDetail;
  final int unreadCount;
  final String signOutLabel;
  final VoidCallback onSync;
  final VoidCallback onInbox;
  final VoidCallback onSignOut;
  final VoidCallback? onLanguage;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TorqueSurface(
          padding: EdgeInsets.zero,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (languageValue != null && onLanguage != null) ...[
                ProfileRow(
                  key: const Key('profile-language-row'),
                  icon: Icons.language_outlined,
                  title: languageTitle,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          languageValue!,
                          style: type.meta.copyWith(
                            color: TorquePalette.muted,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: TorqueTokens.s4),
                      Icon(
                        Directionality.of(context) == TextDirection.rtl
                            ? Icons.chevron_left
                            : Icons.chevron_right,
                        size: 20,
                        color: TorquePalette.muted,
                      ),
                    ],
                  ),
                  onTap: onLanguage,
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: TorquePalette.border,
                  indent: TorqueTokens.s16,
                  endIndent: TorqueTokens.s16,
                ),
              ],
              ProfileRow(
                key: const Key('profile-sync-row'),
                icon: Icons.sync_outlined,
                title: syncTitle,
                meta: syncDetail,
                metaDanger: syncDetailDanger,
                onTap: onSync,
              ),
              const Divider(
                height: 1,
                thickness: 1,
                color: TorquePalette.border,
                indent: TorqueTokens.s16,
                endIndent: TorqueTokens.s16,
              ),
              ProfileRow(
                key: const Key('profile-inbox-row'),
                icon: Icons.notifications_outlined,
                title: inboxTitle,
                meta: inboxDetail,
                trailing: unreadCount > 0
                    ? TorqueLiveCounter(
                        label: inboxTitle,
                        value: '$unreadCount',
                        child: Container(
                          key: const Key('profile-inbox-unread'),
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: TorqueTokens.s8,
                          ),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: TorquePalette.dangerSoft,
                            borderRadius: BorderRadius.circular(
                              TorqueTokens.radiusPill,
                            ),
                          ),
                          child: Text(
                            '$unreadCount',
                            style: type.meta
                                .copyWith(
                                  color: TorquePalette.danger,
                                  fontWeight: FontWeight.w700,
                                )
                                .tabular(),
                          ),
                        ),
                      )
                    : null,
                onTap: onInbox,
              ),
            ],
          ),
        ),
        const SizedBox(height: TorqueTokens.s12),
        TorqueSurface(
          padding: EdgeInsets.zero,
          child: ProfileRow(
            key: const Key('profile-sign-out'),
            icon: Icons.logout_outlined,
            title: signOutLabel,
            danger: true,
            onTap: onSignOut,
          ),
        ),
      ],
    );
  }
}

/// Sign-out confirmation sheet (T7): danger action behind an explicit
/// confirm; cancel keeps the session.
Future<bool> showSignOutConfirmSheet(BuildContext context) async {
  final t = UiStrings.of(context);
  final confirmed = await showTorqueModal<bool>(
    context: context,
    builder: (sheetContext) {
      final type = sheetContext.torque.type;
      return Padding(
        padding: const EdgeInsets.all(TorqueTokens.s20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t(TechnicianKeys.signOut), style: type.section),
            const SizedBox(height: TorqueTokens.s8),
            Text(
              t(TechnicianKeys.technicianSignOutBody),
              style: type.body.copyWith(color: TorquePalette.muted),
            ),
            const SizedBox(height: TorqueTokens.s20),
            Row(
              children: [
                Expanded(
                  child: TorqueButton(
                    key: const Key('profile-signout-cancel'),
                    label: MaterialLocalizations.of(sheetContext)
                        .cancelButtonLabel,
                    variant: TorqueButtonVariant.ghost,
                    expand: true,
                    onPressed: () => Navigator.of(sheetContext).pop(false),
                  ),
                ),
                const SizedBox(width: TorqueTokens.s12),
                Expanded(
                  child: TorqueButton(
                    key: const Key('profile-signout-confirm'),
                    label: t(TechnicianKeys.signOut),
                    variant: TorqueButtonVariant.danger,
                    expand: true,
                    onPressed: () => Navigator.of(sheetContext).pop(true),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
  return confirmed ?? false;
}
