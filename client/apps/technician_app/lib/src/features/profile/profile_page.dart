import 'package:auth/auth.dart';
import 'package:domain/domain.dart' show Membership;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/profile/language_sheet.dart';
import 'package:technician_app/src/features/profile/profile_header.dart';
import 'package:technician_app/src/features/profile/profile_rows.dart';
import 'package:technician_app/src/features/sync/sync_diff.dart';
import 'package:technician_app/src/features/sync/sync_format.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Torque technician profile tab (`/profile`, T7): served identity
/// card and settings rows (language, sync state, notifications).
/// No editable fields and no app-version row (no package-info
/// dependency is available to this app, so none is invented).
class TechnicianProfilePage extends ConsumerWidget {
  const TechnicianProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final authAsync = ref.watch(authControllerProvider);
    final session = authAsync.asData?.value;
    final sessionLoading = authAsync.isLoading && !authAsync.hasValue;
    final rawName = (session?.user.displayName ?? '').trim();
    final email = (session?.user.email ?? '').trim();
    // Never fall back to the role label ("Technician") as a name.
    final name = rawName.isNotEmpty ? rawName : email;
    final memberships = session?.memberships ?? const <Membership>[];
    final workshop = memberships.isEmpty
        ? ''
        : memberships.first.workshopName.trim();
    final roleLabel = memberships.isEmpty
        ? t(TechnicianKeys.roleTechnician)
        : humanizeServedWords(memberships.first.role.name);

    // Bundled languages (L2-03/L4-01): the row offers the organisation
    // subset (all bundled when no scope is known) and the active name comes
    // from the never-blank effective selection.
    final languageScope = ref.watch(bundledLanguageScopeProvider);
    final languageOptions = bundledLanguagesFor(languageScope.allowedCodes);
    final servedLanguageCount = languageOptions.length;
    final activeLanguageCode = bundledEffectiveCode(
      ref.watch(technicianBundledLocaleProvider),
      allowedCodes: languageScope.allowedCodes,
      defaultCode: languageScope.defaultCode,
    );
    final activeLanguage = languageOptions.where(
      (language) => language.code == activeLanguageCode,
    );
    final currentLanguage = activeLanguage.isEmpty
        ? activeLanguageCode.toUpperCase()
        : activeLanguage.first.nativeName;

    final syncAsync = ref.watch(syncQueueStatusProvider);
    final sync = syncAsync.asData?.value;
    final syncFailed = syncAsync.hasError && !syncAsync.hasValue;
    final online = ref.watch(connectivityProvider).value ?? true;
    final waiting = sync == null ? 0 : sync.pending + sync.failed;
    final conflicts = sync?.conflicts ?? 0;

    final String syncDetail;
    final bool syncDetailDanger;
    if (syncFailed) {
      syncDetail = t(TechnicianKeys.error);
      syncDetailDanger = true;
    } else if (sync == null) {
      // Still loading: say so, never claim queued as fact.
      syncDetail = t(TechnicianKeys.technicianSyncWaiting);
      syncDetailDanger = false;
    } else if (conflicts > 0) {
      syncDetail = syncConflictCountLabel(t, conflicts);
      syncDetailDanger = true;
    } else if (waiting > 0) {
      syncDetail = syncChangeCountLabel(t, waiting);
      syncDetailDanger = false;
    } else {
      syncDetail = t(TechnicianKeys.technicianAllSynced);
      syncDetailDanger = false;
    }

    final unreadCount = ref.watch(technicianUnreadNotificationsCountProvider);
    final inboxDetail = unreadCount > 0
        ? t(TechnicianKeys.technicianInboxUnread, {'count': unreadCount})
        : null;

    final width = MediaQuery.sizeOf(context).width;
    final hPad = width < TorqueTokens.bpMedium
        ? TorqueTokens.s16
        : TorqueTokens.s24;

    return Scaffold(
      backgroundColor: TorquePalette.canvas,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsetsDirectional.fromSTEB(
            hPad,
            TorqueTokens.s16,
            hPad,
            TorqueTokens.s24,
          ),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!online) ...[
                    TorqueBanner(
                      key: const Key('profile-offline-note'),
                      message: waiting > 0
                          ? t(TechnicianKeys.technicianOfflineQueued)
                          : t(TechnicianKeys.technicianSyncOffline),
                      tone: TorqueBannerTone.signal,
                    ),
                    const SizedBox(height: TorqueTokens.s12),
                  ],
                  if (sessionLoading)
                    const ProfileIdentitySkeleton()
                  else
                    ProfileIdentityCard(
                      name: name,
                      roleLabel: roleLabel,
                      workshop: workshop,
                    ),
                  const SizedBox(height: TorqueTokens.s16),
                  ProfileSettingsRows(
                    languageTitle: t(TechnicianKeys.settingsLanguage),
                    languageValue: servedLanguageCount > 1
                        ? currentLanguage
                        : null,
                    syncTitle: t(TechnicianKeys.technicianSyncTitle),
                    syncDetail: syncDetail,
                    syncDetailDanger: syncDetailDanger,
                    inboxTitle: t(TechnicianKeys.jobsNotificationsTab),
                    inboxDetail: inboxDetail,
                    unreadCount: unreadCount,
                    signOutLabel: t(TechnicianKeys.signOut),
                    onSync: () => context.push('/sync'),
                    onInbox: () => context.push('/inbox'),
                    onLanguage: servedLanguageCount > 1
                        ? () => showLanguageSheet(context, ref)
                        : null,
                    onSignOut: () => _signOut(context, ref),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showSignOutConfirmSheet(context);
    if (!confirmed || !context.mounted) {
      return;
    }
    await ref.read(authControllerProvider.notifier).signOut();
  }
}
