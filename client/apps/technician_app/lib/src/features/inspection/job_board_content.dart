import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'job_facts_card.dart';
import 'job_item_row.dart';
import 'job_photo_gate.dart';
import 'job_section_tile.dart';

/// Ordered board banners (offline, pending sync, review comments,
/// read-only, all-answered, photo-missing). Each is followed by a 12px
/// gap so the list renders identically in stacked and wide layouts.
List<Widget> buildJobBoardBanners({
  required BuildContext context,
  required UiStrings t,
  required String jobId,
  required bool online,
  required int? pendingForJob,
  required int reviewCommentsCount,
  required bool readOnly,
  required bool allAnswered,
  required bool showPhotoBanner,
  required VoidCallback? onPhotoAdd,
  required VoidCallback onReviewCommentsOpen,
}) {
  final type = context.torque.type;
  final banners = <Widget>[];
  void addBanner(Widget child) {
    banners
      ..add(child)
      ..add(const SizedBox(height: TorqueTokens.s12));
  }

  if (!online) {
    addBanner(
      TorqueBanner(
        key: const Key('job-board-offline-banner'),
        message: t(TechnicianKeys.technicianSignInOffline),
        tone: TorqueBannerTone.signal,
        icon: Icons.cloud_off_outlined,
      ),
    );
  }
  if (pendingForJob != null && pendingForJob > 0) {
    addBanner(
      TorqueBanner(
        key: const Key('job-board-pending-sync-banner'),
        message: t(TechnicianKeys.technicianSyncPendingCount, {
          'count': pendingForJob,
        }),
        tone: TorqueBannerTone.info,
        icon: Icons.sync_outlined,
      ),
    );
  }
  if (reviewCommentsCount > 0) {
    addBanner(
      Container(
        key: const Key('job-board-review-comments-banner'),
        padding: const EdgeInsetsDirectional.all(TorqueTokens.s12),
        decoration: BoxDecoration(
          color: TorquePalette.surfaceMuted,
          borderRadius: BorderRadius.circular(TorqueTokens.radiusCard),
          border: Border.all(color: TorquePalette.borderStrong),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.rate_review_outlined,
              size: 20,
              color: TorquePalette.warning,
            ),
            const SizedBox(width: TorqueTokens.s12),
            Expanded(
              child: Text(
                '${t(TechnicianKeys.technicianJobChangesRequested)} ($reviewCommentsCount)',
                style: type.bodySm.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: TorqueTokens.s8),
            TorqueButton(
              key: const Key('job-board-review-comments-open'),
              label: t(TechnicianKeys.technicianJobView),
              variant: TorqueButtonVariant.tonal,
              onPressed: onReviewCommentsOpen,
            ),
          ],
        ),
      ),
    );
  }
  if (readOnly) {
    addBanner(
      TorqueBanner(
        key: const Key('job-board-readonly-banner'),
        message: t(TechnicianKeys.technicianJobReadOnly),
        tone: TorqueBannerTone.info,
        icon: Icons.lock_outline,
      ),
    );
  }
  if (!readOnly && allAnswered) {
    addBanner(
      Container(
        key: const Key('job-board-all-answered-banner'),
        padding: const EdgeInsetsDirectional.all(TorqueTokens.s12),
        decoration: BoxDecoration(
          color: TorquePalette.successSoft,
          borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.check_circle_outline,
              size: 20,
              color: TorquePalette.done,
            ),
            const SizedBox(width: TorqueTokens.s8),
            Expanded(
              child: Text(
                t(TechnicianKeys.technicianJobAllAnswered),
                style: type.bodySm.copyWith(
                  color: TorquePalette.done,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  if (showPhotoBanner) {
    addBanner(TorqueVehiclePhotoBanner(jobId: jobId, onAdd: onPhotoAdd));
  }
  return banners;
}

/// Sections + items composition. Narrow: banners, section tiles, items
/// stacked (sections tap filters the item list). Wide (>= expanded,
/// normal scale): banners+sections left pane (320/400), items + inline
/// primary in the right pane. Empty checklist: designed empty state.
class JobBoardBody extends StatelessWidget {
  const JobBoardBody({
    required this.t,
    required this.banners,
    required this.sections,
    required this.selectedSection,
    required this.boardItems,
    required this.sectionItems,
    required this.readOnly,
    required this.highScale,
    required this.emptyChecklist,
    required this.primaryLabel,
    required this.onPrimary,
    required this.onSectionTap,
    required this.onItemTap,
    this.itemsHeader,
    this.facts,
    super.key,
  });

  final UiStrings t;
  final List<Widget> banners;
  final List<JobBoardSection> sections;
  final JobBoardSection? selectedSection;
  final List<JobBoardItem> boardItems;
  final List<ChecklistItem> sectionItems;
  final bool readOnly;
  final bool highScale;
  final bool emptyChecklist;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final ValueChanged<String> onSectionTap;
  final ValueChanged<ChecklistItem> onItemTap;

  /// T-10: replaces the items section header (stage header in stage mode).
  final Widget? itemsHeader;

  /// Tablet job-facts card data (shown under the sections grid at
  /// >= 768px only; null hides it).
  final JobFactsData? facts;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final sectionsBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TorqueSectionHeader(title: t(TechnicianKeys.technicianJobSections)),
        const SizedBox(height: TorqueTokens.s12),
        LayoutBuilder(
          builder: (context, constraints) {
            // Column count follows the container (left pane on wide
            // layouts), not the screen, so tiles never get too narrow.
            final width = constraints.maxWidth;
            final columns = highScale
                ? (width < TorqueTokens.bpMedium ? 1 : 2)
                : (width >= TorqueTokens.bpTablet ? 3 : 2);
            const gap = TorqueTokens.s12;
            final tileWidth =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final section in sections)
                  SizedBox(
                    width: tileWidth,
                    child: JobSectionTile(
                      key: ValueKey<String>('job-section-${section.code}'),
                      section: section,
                      onTap: () => onSectionTap(section.code),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );

    final itemsBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        itemsHeader ??
            TorqueSectionHeader(
              title: selectedSection?.title ?? '',
              countText:
                  '${selectedSection?.done ?? 0}/${selectedSection?.total ?? 0}',
            ),
        const SizedBox(height: TorqueTokens.s12),
        if (boardItems.isEmpty)
          TorqueSurface(
            padding: const EdgeInsetsDirectional.all(TorqueTokens.s16),
            child: Text(
              t(TechnicianKeys.technicianJobEmptySection),
              style: type.meta,
            ),
          )
        else
          TorqueSurface(
            key: const Key('job-board-items'),
            padding: EdgeInsets.zero,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < boardItems.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: TorquePalette.border,
                    ),
                  JobItemRow(
                    key: ValueKey<String>('job-item-${boardItems[i].itemCode}'),
                    item: boardItems[i],
                    nextLabel: t(TechnicianKeys.technicianBayNext),
                    onTap: readOnly
                        ? null
                        : () {
                            final match = sectionItems
                                .where(
                                  (e) => e.itemCode == boardItems[i].itemCode,
                                )
                                .firstOrNull;
                            if (match != null) onItemTap(match);
                          },
                  ),
                ],
              ],
            ),
          ),
      ],
    );

    final width = MediaQuery.sizeOf(context).width;
    final wide = !highScale && width >= TorqueTokens.bpExpanded;
    // Tablet job-facts card under the sections grid (>= 768). Collapses
    // to a single 60px row when vertical space is short so it never
    // pushes the sections past the item pane's first screen.
    final factsCard = (facts == null || width < TorqueTokens.bpTablet)
        ? null
        : JobFactsCard(
            data: facts!,
            compact: MediaQuery.sizeOf(context).height < 720,
          );

    if (emptyChecklist) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ...banners,
          TorqueEmpty(
            icon: Icons.fact_check_outlined,
            title: t(TechnicianKeys.technicianJobEmptyChecklist),
          ),
        ],
      );
    }
    if (wide) {
      final desktop = width >= TorqueTokens.bpLarge;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: desktop ? 400 : 320,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                ...banners,
                sectionsBlock,
                if (factsCard != null) ...[
                  const SizedBox(height: TorqueTokens.s16),
                  factsCard,
                ],
              ],
            ),
          ),
          SizedBox(width: desktop ? TorqueTokens.s32 : TorqueTokens.s24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                itemsBlock,
                const SizedBox(height: TorqueTokens.s20),
                // DESIGN QA #11: primary never wider than 360px.
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: TorqueButton(
                      key: const Key('job-board-primary'),
                      label: primaryLabel,
                      expand: true,
                      onPressed: onPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ...banners,
        sectionsBlock,
        if (factsCard != null) ...[
          const SizedBox(height: TorqueTokens.s16),
          factsCard,
        ],
        const SizedBox(height: TorqueTokens.s24),
        itemsBlock,
      ],
    );
  }
}
