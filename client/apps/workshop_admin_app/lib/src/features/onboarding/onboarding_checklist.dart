import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/onboarding/onboarding_checklist_store.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';

/// First-run checklist on Overview (M7-03, M7-go-to-market Â§G.4/Â§I).
///
/// Shown only for a workshop with no jobs yet and until the owner dismisses
/// it: the rows are real shortcuts, and the two completion states are
/// derived from data the page already loaded (jobs count, technician count) -
/// nothing is claimed that the server did not say.
class OnboardingChecklist extends ConsumerWidget {
  const OnboardingChecklist({
    required this.jobCount,
    required this.technicianCount,
    required this.onCreateJob,
    required this.onOpenStaff,
    required this.onOpenTemplates,
    super.key,
  });

  final int jobCount;

  /// Null while the dashboard is still loading - the team row stays open.
  final int? technicianCount;
  final VoidCallback onCreateJob;
  final VoidCallback onOpenStaff;
  final VoidCallback onOpenTemplates;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final dismissed =
        ref.watch(onboardingChecklistDismissedProvider).value ?? false;
    if (dismissed || jobCount > 0) {
      return const SizedBox.shrink();
    }
    final teamDone = (technicianCount ?? 0) > 0;

    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 20),
      child: WsSurface(
        trailing: IconButton(
          key: const Key('onboarding-checklist-dismiss'),
          onPressed: () async {
            await ref.read(onboardingChecklistStoreProvider).dismiss();
            ref.invalidate(onboardingChecklistDismissedProvider);
          },
          icon: const Icon(Icons.close, size: 18, color: WsPalette.muted),
          tooltip: t(WorkshopAdminKeys.close),
        ),
        header: WsSectionHeader(
          title: t(WorkshopAdminKeys.dashboardNextUp),
          subtitle: t(WorkshopAdminKeys.signUpSubtitle),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            WsRowTile(
              key: const Key('onboarding-checklist-job'),
              leadingIcon: Icons.add_task,
              title: Text(t(WorkshopAdminKeys.jobsCreateCta)),
              subtitle: Text(t(WorkshopAdminKeys.jobsEmptyFirstUseBody)),
              trailing: const _Trailing(done: false),
              onTap: onCreateJob,
            ),
            WsRowTile(
              key: const Key('onboarding-checklist-team'),
              leadingIcon: Icons.group_add_outlined,
              title: Text(t(WorkshopAdminKeys.invite)),
              subtitle: Text(t(WorkshopAdminKeys.staffSubtitle)),
              trailing: _Trailing(done: teamDone),
              onTap: onOpenStaff,
            ),
            WsRowTile(
              key: const Key('onboarding-checklist-templates'),
              leadingIcon: Icons.dashboard_customize_outlined,
              title: Text(t(WorkshopAdminKeys.createTemplate)),
              subtitle: Text(t(WorkshopAdminKeys.templatesSubtitle)),
              trailing: const _Trailing(done: false),
              onTap: onOpenTemplates,
            ),
          ],
        ),
      ),
    );
  }
}

/// A completion tick when the server-side data proves the step, else a
/// direction-aware chevron.
class _Trailing extends StatelessWidget {
  const _Trailing({required this.done});

  final bool done;

  @override
  Widget build(BuildContext context) {
    if (done) {
      return const Icon(Icons.check_circle, size: 18, color: WsPalette.success);
    }
    return Transform.flip(
      flipX: Directionality.of(context) == TextDirection.rtl,
      child: const Icon(Icons.chevron_right, size: 18, color: WsPalette.muted),
    );
  }
}
