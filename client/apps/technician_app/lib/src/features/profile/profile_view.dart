import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/pit.dart';

class ProfilePassData {
  const ProfilePassData({
    required this.name,
    required this.email,
    required this.role,
    required this.workshop,
  });

  final String name;
  final String email;
  final String role;
  final String workshop;
}

class ProfileSyncSummary {
  const ProfileSyncSummary({
    required this.title,
    required this.detail,
    required this.tone,
    this.statusLabel,
  });

  final String title;
  final String detail;
  final PitTone tone;
  final String? statusLabel;
}

class ProfileLanguageSummary {
  const ProfileLanguageSummary({required this.title, required this.detail});

  final String title;
  final String detail;
}

/// Presentational Pit Lane profile tab.
class ProfileView extends StatelessWidget {
  const ProfileView({
    required this.title,
    required this.pass,
    required this.sync,
    required this.inboxTitle,
    required this.inboxDetail,
    required this.unreadCount,
    required this.signOutLabel,
    required this.footerLabel,
    required this.onSync,
    required this.onInbox,
    required this.onSignOut,
    this.offlineStatusLabel,
    this.offlineNote,
    this.language,
    this.onLanguage,
    super.key,
  });

  static const double maxWidth = 620;

  final String title;
  final String? offlineStatusLabel;
  final ProfilePassData pass;
  final ProfileSyncSummary sync;
  final String inboxTitle;
  final String inboxDetail;
  final int unreadCount;
  final ProfileLanguageSummary? language;
  final String? offlineNote;
  final String signOutLabel;
  final String footerLabel;

  final VoidCallback onSync;
  final VoidCallback onInbox;
  final VoidCallback? onLanguage;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final chevron = rtl ? Icons.chevron_left : Icons.chevron_right;

    return Column(
      children: [
        PitTopBar(
          title: title,
          actions: [
            if (offlineStatusLabel != null)
              PitStatus(
                key: const Key('profile-offline-status'),
                label: offlineStatusLabel!,
                tone: PitTone.warning,
              ),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsetsDirectional.fromSTEB(
              pit.space.s16,
              pit.space.s16,
              pit.space.s16,
              pit.space.s24,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: maxWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _IdentityPassCard(pass: pass),
                    SizedBox(height: pit.space.s16),
                    PitList(
                      children: [
                        PitRow(
                          key: const Key('profile-sync-row'),
                          minHeight: 64,
                          leading: Icon(
                            Icons.sync_rounded,
                            color: pit.colors.ink,
                          ),
                          title: Text(
                            sync.title,
                            style: pit.type.body.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            sync.detail,
                            style: pit.type.bodySm.copyWith(
                              color: pit.colors.ink2,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (sync.statusLabel != null) ...[
                                PitStatus(
                                  label: sync.statusLabel!,
                                  tone: sync.tone,
                                ),
                                SizedBox(width: pit.space.s8),
                              ],
                              Icon(chevron, color: pit.colors.ink3),
                            ],
                          ),
                          onTap: onSync,
                        ),
                        PitRow(
                          key: const Key('profile-inbox-row'),
                          minHeight: 64,
                          leading: Icon(
                            Icons.notifications_outlined,
                            color: pit.colors.ink,
                          ),
                          title: Text(
                            inboxTitle,
                            style: pit.type.body.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            inboxDetail,
                            style: pit.type.bodySm.copyWith(
                              color: pit.colors.ink2,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (unreadCount > 0) ...[
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: PitStatus(
                                    key: const Key('profile-inbox-unread'),
                                    label: '$unreadCount',
                                    tone: PitTone.warning,
                                  ),
                                ),
                                SizedBox(width: pit.space.s8),
                              ],
                              Icon(chevron, color: pit.colors.ink3),
                            ],
                          ),
                          onTap: onInbox,
                        ),
                        if (language != null)
                          PitRow(
                            key: const Key('profile-language-row'),
                            minHeight: 64,
                            leading: Icon(
                              Icons.translate_rounded,
                              color: pit.colors.ink,
                            ),
                            title: Text(
                              language!.title,
                              style: pit.type.body.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              language!.detail,
                              style: pit.type.bodySm.copyWith(
                                color: pit.colors.ink2,
                              ),
                            ),
                            trailing: Icon(chevron, color: pit.colors.ink3),
                            onTap: onLanguage,
                          ),
                      ],
                    ),
                    if (offlineNote != null) ...[
                      SizedBox(height: pit.space.s12),
                      PitNote(
                        key: const Key('profile-offline-note'),
                        tone: PitTone.warning,
                        icon: Icons.cloud_off_rounded,
                        message: offlineNote!,
                      ),
                    ],
                    SizedBox(height: pit.space.s24),
                    const PitDivider(),
                    SizedBox(height: pit.space.s8),
                    PitButton(
                      key: const Key('profile-sign-out'),
                      label: signOutLabel,
                      variant: PitButtonVariant.dangerText,
                      expand: true,
                      onPressed: onSignOut,
                    ),
                    SizedBox(height: pit.space.s16),
                    Text(
                      footerLabel,
                      textAlign: TextAlign.center,
                      style: pit.type.meta.copyWith(color: pit.colors.ink3),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _IdentityPassCard extends StatelessWidget {
  const _IdentityPassCard({required this.pass});

  final ProfilePassData pass;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final initials = _initials(pass.name);
    final showEmail =
        pass.email.isNotEmpty &&
        pass.email.toLowerCase() != pass.name.toLowerCase();
    final meta = [
      if (pass.role.isNotEmpty) pass.role,
      if (pass.workshop.isNotEmpty) pass.workshop,
    ].join(' · ');

    return ClipRRect(
      borderRadius: BorderRadius.circular(pit.radius.card),
      child: Container(
        key: const Key('profile-pass-card'),
        decoration: BoxDecoration(
          color: pit.colors.inverse,
          borderRadius: BorderRadius.circular(pit.radius.card),
        ),
        child: Stack(
          children: [
            PositionedDirectional(
              end: -36,
              top: -36,
              child: IgnorePointer(
                child: Container(
                  width: 148,
                  height: 148,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: pit.colors.onInverse.withValues(alpha: 0.07),
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              end: -14,
              top: -14,
              child: IgnorePointer(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: pit.colors.onInverse.withValues(alpha: 0.05),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsetsDirectional.all(pit.space.s20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 62,
                    height: 62,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: pit.colors.onInverse.withValues(alpha: 0.12),
                      border: Border.all(
                        color: pit.colors.onInverse.withValues(alpha: 0.2),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initials,
                      style: pit.type.title.copyWith(
                        color: pit.colors.onInverse,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  SizedBox(width: pit.space.s16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          pass.name,
                          style: const TextStyle(
                            fontSize: 27,
                            height: 32 / 27,
                            fontWeight: FontWeight.w800,
                          ).copyWith(color: pit.colors.onInverse),
                        ),
                        if (showEmail) ...[
                          SizedBox(height: pit.space.s4),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              pass.email,
                              style: TextStyle(
                                fontSize: 13,
                                height: 18 / 13,
                                color: pit.colors.onInverse.withValues(
                                  alpha: 0.78,
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (meta.isNotEmpty) ...[
                          SizedBox(height: pit.space.s8),
                          Text(
                            meta,
                            style: pit.type.bodySm.copyWith(
                              color: pit.colors.onInverse.withValues(
                                alpha: 0.72,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _initials(String source) {
    final parts = source
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'T';
    if (parts.length == 1) {
      final first = parts.first;
      return first.substring(0, first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}
