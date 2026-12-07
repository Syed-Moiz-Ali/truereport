import 'package:auth/auth.dart';
import 'package:design_system/design_system.dart';
import 'package:domain/domain.dart' show Membership;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/profile/profile_view.dart';
import 'package:technician_app/src/features/sync/sync_format.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';

/// Pit Lane technician profile pass and settings tab (`/profile`).
class TechnicianProfilePage extends ConsumerWidget {
  const TechnicianProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final pit = context.pit;
    final session = ref.watch(authControllerProvider).value;
    final role = t(TechnicianKeys.roleTechnician);
    final rawName = (session?.user.displayName ?? '').trim();
    final email = (session?.user.email ?? '').trim();
    // Never fall back to the role label ("Technician") as a person's name.
    final name = rawName.isNotEmpty ? rawName : email;
    final memberships = session?.memberships ?? const <Membership>[];
    final workshop = memberships.isEmpty
        ? ''
        : memberships.first.workshopName.trim();

    final languages = ref.watch(
      supportedLocalesProvider(technicianUiMessageClient),
    );
    final languageSelection = ref.watch(
      languageSelectionProvider(technicianUiMessageClient),
    );
    final activeLanguageName =
        languageSelection.manifest
            ?.languageFor(languageSelection.activeLanguage)
            ?.displayName ??
        '';
    final currentLanguage = activeLanguageName.isNotEmpty
        ? activeLanguageName
        : Localizations.localeOf(context).languageCode.toUpperCase();

    final sync = ref.watch(syncQueueStatusProvider).asData?.value;
    final online = ref.watch(connectivityProvider).value ?? true;
    final waiting = sync == null ? 0 : sync.pending + sync.failed;
    final conflicts = sync?.conflicts ?? 0;

    final PitTone syncTone;
    final String syncDetail;
    final String? syncStatus;
    if (sync == null) {
      syncTone = PitTone.neutral;
      syncDetail = t(TechnicianKeys.technicianSyncQueuedChanges);
      syncStatus = null;
    } else if (conflicts > 0) {
      syncTone = PitTone.danger;
      syncDetail = t(TechnicianKeys.technicianSyncConflictsCount, {
        'count': conflicts,
      });
      syncStatus = t(TechnicianKeys.technicianSyncStateConflict);
    } else if (waiting > 0) {
      syncTone = PitTone.warning;
      syncDetail = syncChangeCountLabel(t, waiting);
      syncStatus = t(TechnicianKeys.technicianSessionSyncPending);
    } else {
      syncTone = PitTone.success;
      syncDetail = t(TechnicianKeys.technicianAllSynced);
      syncStatus = t(TechnicianKeys.successSynced);
    }

    final unreadCount = ref.watch(technicianUnreadNotificationsCountProvider);
    final inboxDetail = unreadCount > 0
        ? t(TechnicianKeys.technicianInboxUnread, {'count': unreadCount})
        : t(TechnicianKeys.technicianInboxTitle);

    final language = languages.length > 1
        ? ProfileLanguageSummary(
            title: t(TechnicianKeys.settingsLanguage),
            detail: currentLanguage,
          )
        : null;
    final offlineNote = !online && waiting > 0
        ? t(TechnicianKeys.technicianOfflineQueued)
        : null;

    return Scaffold(
      backgroundColor: pit.colors.canvas,
      body: SafeArea(
        bottom: false,
        child: ProfileView(
          title: t(TechnicianKeys.technicianProfileTitle),
          offlineStatusLabel: online
              ? null
              : t(TechnicianKeys.technicianSyncOffline),
          pass: ProfilePassData(
            name: name,
            email: email,
            role: role,
            workshop: workshop,
          ),
          sync: ProfileSyncSummary(
            title: t(TechnicianKeys.technicianSyncTitle),
            detail: syncDetail,
            statusLabel: syncStatus,
            tone: syncTone,
          ),
          inboxTitle: t(TechnicianKeys.jobsNotificationsTab),
          inboxDetail: inboxDetail,
          unreadCount: unreadCount,
          language: language,
          offlineNote: offlineNote,
          signOutLabel: t(TechnicianKeys.signOut),
          footerLabel: '${t(TechnicianKeys.appTitle)} · $role',
          onSync: () => context.push('/sync'),
          onInbox: () => context.push('/inbox'),
          onLanguage: language == null ? null : () => _openLanguage(context),
          onSignOut: () => _signOut(context, ref),
        ),
      ),
    );
  }

  Future<void> _openLanguage(BuildContext context) async {
    final t = UiStrings.of(context);
    final pit = context.pit;
    await showAppBottomSheet<void>(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t(TechnicianKeys.settingsLanguage), style: pit.type.title),
          SizedBox(height: pit.space.s12),
          Builder(
            builder: (sheetContext) => BackendLanguageSelector(
              client: technicianUiMessageClient,
              keyPrefix: 'profile-language',
              onChanged: (_) {
                if (sheetContext.mounted) {
                  Navigator.of(sheetContext).pop();
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final t = UiStrings.of(context);
    final confirmed = await showAppConfirmDialog(
      context,
      title: t(TechnicianKeys.signOut),
      message: t(TechnicianKeys.technicianSignOutBody),
      confirmLabel: t(TechnicianKeys.signOut),
      cancelLabel: MaterialLocalizations.of(context).cancelButtonLabel,
      destructive: true,
    );
    if (!confirmed) {
      return;
    }
    await ref.read(authControllerProvider.notifier).signOut();
  }
}
