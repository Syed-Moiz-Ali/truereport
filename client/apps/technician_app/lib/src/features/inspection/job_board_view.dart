import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/pit.dart';

/// Immutable section summary rendered as a [PitSectionTile].
class JobBoardSection {
  const JobBoardSection({
    required this.code,
    required this.title,
    required this.done,
    required this.total,
    this.selected = false,
  });

  final String code;
  final String title;
  final int done;
  final int total;
  final bool selected;

  bool get complete => total > 0 && done >= total;
}

/// Immutable checklist item summary rendered as a [PitItemRow].
class JobBoardItem {
  const JobBoardItem({
    required this.itemCode,
    required this.index,
    required this.title,
    required this.status,
    required this.statusLabel,
    this.current = false,
    this.safetyCritical = false,
  });

  final String itemCode;
  final int index;
  final String title;
  final PitItemStatus status;
  final String statusLabel;
  final bool current;
  final bool safetyCritical;
}

/// Pure presentation view for `/jobs/:id` in the Bay Board model.
class JobBoardView extends StatelessWidget {
  const JobBoardView({
    required this.vehicle,
    required this.plate,
    required this.done,
    required this.total,
    required this.sectionsTitle,
    required this.selectedSectionTitle,
    required this.selectedSectionDone,
    required this.selectedSectionTotal,
    required this.emptySectionLabel,
    required this.sections,
    required this.items,
    required this.onSelectSection,
    required this.onTapItem,
    this.meta,
    this.compactMeta,
    this.leading,
    this.trailingAction,
    this.progressSemanticLabel,
    this.currentBadgeLabel,
    this.safetySemanticLabel,
    this.primaryLabel,
    this.onPrimary,
    this.readOnly = false,
    this.isLoading = false,
    this.loadingLabel,
    this.errorMessage,
    this.errorRetryLabel,
    this.onRetry,
    this.showOfflineBanner = false,
    this.offlineMessage,
    this.showPendingSyncBanner = false,
    this.pendingSyncMessage,
    this.showReadOnlyBanner = false,
    this.readOnlyMessage,
    this.showAllAnsweredBanner = false,
    this.allAnsweredMessage,
    this.reviewCommentsCount = 0,
    this.reviewCommentsLabel,
    this.reviewCommentsActionLabel,
    this.onOpenReviewComments,
    this.photoBanner,
    super.key,
  });

  final String vehicle;
  final String plate;
  final String? meta;
  final String? compactMeta;
  final Widget? leading;
  final Widget? trailingAction;

  final int done;
  final int total;
  final String? progressSemanticLabel;

  final String sectionsTitle;
  final String selectedSectionTitle;
  final int selectedSectionDone;
  final int selectedSectionTotal;
  final String emptySectionLabel;
  final String? currentBadgeLabel;
  final String? safetySemanticLabel;

  final List<JobBoardSection> sections;
  final List<JobBoardItem> items;
  final ValueChanged<String> onSelectSection;
  final ValueChanged<JobBoardItem> onTapItem;

  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final bool readOnly;

  final bool isLoading;
  final String? loadingLabel;
  final String? errorMessage;
  final String? errorRetryLabel;
  final VoidCallback? onRetry;

  final bool showOfflineBanner;
  final String? offlineMessage;
  final bool showPendingSyncBanner;
  final String? pendingSyncMessage;
  final bool showReadOnlyBanner;
  final String? readOnlyMessage;
  final bool showAllAnsweredBanner;
  final String? allAnsweredMessage;

  final int reviewCommentsCount;
  final String? reviewCommentsLabel;
  final String? reviewCommentsActionLabel;
  final VoidCallback? onOpenReviewComments;

  final Widget? photoBanner;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final showBottomBar =
        !isLoading &&
        errorMessage == null &&
        primaryLabel != null &&
        (highScale || screenWidth < PitTokens.bpExpanded);

    return Scaffold(
      backgroundColor: pit.colors.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            PitJobHeader(
              vehicle: vehicle,
              plate: plate,
              meta: meta,
              compactMeta: compactMeta,
              leading: leading,
              trailingAction: trailingAction,
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final compact = width < PitTokens.bpMedium;
                  final wide = !highScale && width >= PitTokens.bpExpanded;
                  final desktop = !highScale && width >= PitTokens.bpLarge;
                  final hPad = compact ? pit.space.s16 : pit.space.s24;

                  if (isLoading) {
                    return _LoadingBody(
                      horizontalPadding: hPad,
                      loadingLabel: loadingLabel,
                    );
                  }

                  if (errorMessage != null) {
                    return Center(
                      child: Padding(
                        padding: EdgeInsetsDirectional.all(pit.space.s24),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: PitTokens.widthForm,
                          ),
                          child: PitError(
                            title: errorMessage!,
                            body: errorMessage!,
                            retryLabel: errorRetryLabel ?? '',
                            onRetry: onRetry ?? () {},
                          ),
                        ),
                      ),
                    );
                  }

                  final banners = _buildBanners(context);
                  final progressWidget = PitMiniProgress(
                    done: done,
                    total: total,
                    segments: 30,
                    semanticLabel: progressSemanticLabel,
                  );

                  final sectionCols = (highScale && compact) ? 1 : 2;

                  final sectionsBlock = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(sectionsTitle, style: pit.type.eyebrow),
                      SizedBox(height: pit.space.s12),
                      _SectionGrid(
                        sections: sections,
                        columns: sectionCols,
                        onSelect: onSelectSection,
                      ),
                    ],
                  );

                  final itemsBlock = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              selectedSectionTitle,
                              style: pit.type.section,
                            ),
                          ),
                          SizedBox(width: pit.space.s8),
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              '$selectedSectionDone/$selectedSectionTotal',
                              style: pit.type.meta.copyWith(
                                color: pit.colors.ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: pit.space.s12),
                      if (items.isEmpty)
                        PitCard(
                          child: Text(
                            emptySectionLabel,
                            style: pit.type.bodySm.copyWith(
                              color: pit.colors.ink2,
                            ),
                          ),
                        )
                      else
                        PitList(
                          children: [
                            for (final item in items)
                              PitItemRow(
                                key: ValueKey<String>(
                                  'job-item-${item.itemCode}',
                                ),
                                index: item.index,
                                title: item.title,
                                status: item.status,
                                current: item.current,
                                safetyCritical: item.safetyCritical,
                                showChevron: !readOnly,
                                statusSemanticLabel: item.statusLabel,
                                safetySemanticLabel: safetySemanticLabel,
                                currentBadgeLabel: currentBadgeLabel,
                                onTap: readOnly ? null : () => onTapItem(item),
                              ),
                          ],
                        ),
                    ],
                  );

                  return SingleChildScrollView(
                    padding: EdgeInsetsDirectional.fromSTEB(
                      hPad,
                      pit.space.s16,
                      hPad,
                      pit.space.s24,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: PitTokens.widthBoard,
                        ),
                        child: wide
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: desktop ? 400 : 320,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        ...banners,
                                        progressWidget,
                                        SizedBox(height: pit.space.s20),
                                        sectionsBlock,
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    width: desktop
                                        ? pit.space.s32
                                        : pit.space.s24,
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        itemsBlock,
                                        if (primaryLabel != null) ...[
                                          SizedBox(height: pit.space.s20),
                                          PitButton(
                                            key: const Key('job-board-primary'),
                                            label: primaryLabel!,
                                            expand: true,
                                            onPressed: onPrimary,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ...banners,
                                  progressWidget,
                                  SizedBox(height: pit.space.s20),
                                  sectionsBlock,
                                  SizedBox(height: pit.space.s24),
                                  itemsBlock,
                                ],
                              ),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (showBottomBar)
              _BottomActionBar(
                label: primaryLabel!,
                onPressed: onPrimary,
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBanners(BuildContext context) {
    final pit = context.pit;
    final out = <Widget>[];
    void addGap(Widget child) {
      out
        ..add(child)
        ..add(SizedBox(height: pit.space.s12));
    }

    if (showOfflineBanner && offlineMessage != null) {
      addGap(
        PitNote(
          key: const Key('job-board-offline-banner'),
          tone: PitTone.warning,
          icon: Icons.cloud_off_outlined,
          message: offlineMessage!,
        ),
      );
    }
    if (showPendingSyncBanner && pendingSyncMessage != null) {
      addGap(
        PitNote(
          key: const Key('job-board-pending-sync-banner'),
          tone: PitTone.info,
          icon: Icons.sync_outlined,
          message: pendingSyncMessage!,
        ),
      );
    }
    if (reviewCommentsCount > 0 && reviewCommentsLabel != null) {
      addGap(
        Container(
          key: const Key('job-board-review-comments-banner'),
          padding: EdgeInsetsDirectional.all(pit.space.s12),
          decoration: BoxDecoration(
            color: pit.colors.surfaceMuted,
            borderRadius: BorderRadius.circular(pit.radius.card),
            border: Border.all(color: pit.colors.borderStrong),
          ),
          child: Row(
            children: [
              Icon(
                Icons.rate_review_outlined,
                size: pit.space.s20,
                color: pit.tones.pair(PitTone.warning).$1,
              ),
              SizedBox(width: pit.space.s12),
              Expanded(
                child: Text(
                  '$reviewCommentsLabel ($reviewCommentsCount)',
                  style: pit.type.bodySm.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              if (reviewCommentsActionLabel != null &&
                  onOpenReviewComments != null) ...[
                SizedBox(width: pit.space.s8),
                PitButton(
                  key: const Key('job-board-review-comments-open'),
                  label: reviewCommentsActionLabel!,
                  variant: PitButtonVariant.tonal,
                  onPressed: onOpenReviewComments,
                ),
              ],
            ],
          ),
        ),
      );
    }
    if (showReadOnlyBanner && readOnlyMessage != null) {
      addGap(
        PitNote(
          key: const Key('job-board-readonly-banner'),
          tone: PitTone.info,
          icon: Icons.lock_outline,
          message: readOnlyMessage!,
        ),
      );
    }
    if (showAllAnsweredBanner && allAnsweredMessage != null) {
      addGap(
        PitNote(
          key: const Key('job-board-all-answered-banner'),
          tone: PitTone.success,
          icon: Icons.check_circle_outline,
          message: allAnsweredMessage!,
        ),
      );
    }
    if (photoBanner != null) {
      addGap(photoBanner!);
    }
    return out;
  }
}

class _SectionGrid extends StatelessWidget {
  const _SectionGrid({
    required this.sections,
    required this.columns,
    required this.onSelect,
  });

  final List<JobBoardSection> sections;
  final int columns;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final gap = pit.space.s12;
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalGap = gap * (columns - 1);
        final tileWidth = (constraints.maxWidth - totalGap) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final section in sections)
              SizedBox(
                width: tileWidth,
                child: PitSectionTile(
                  key: ValueKey<String>('job-section-${section.code}'),
                  title: section.title,
                  done: section.done,
                  total: section.total,
                  selected: section.selected,
                  complete: section.complete,
                  onTap: () => onSelect(section.code),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _BottomActionBar extends StatelessWidget {
  const _BottomActionBar({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final compact = MediaQuery.sizeOf(context).width < PitTokens.bpMedium;
    final hPad = compact ? pit.space.s16 : pit.space.s24;
    return Container(
      constraints: BoxConstraints(
        minHeight: PitTokens.bottomBarHeight + bottomInset,
      ),
      padding: EdgeInsetsDirectional.fromSTEB(
        hPad,
        pit.space.s8,
        hPad,
        pit.space.s8 + bottomInset,
      ),
      decoration: BoxDecoration(
        color: pit.colors.surface,
        border: Border(top: BorderSide(color: pit.colors.border)),
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: PitTokens.widthBoard),
          child: PitButton(
            key: const Key('job-board-primary'),
            label: label,
            expand: true,
            onPressed: onPressed,
          ),
        ),
      ),
    );
  }
}

class _LoadingBody extends StatelessWidget {
  const _LoadingBody({required this.horizontalPadding, this.loadingLabel});

  final double horizontalPadding;
  final String? loadingLabel;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return SingleChildScrollView(
      padding: EdgeInsetsDirectional.fromSTEB(
        horizontalPadding,
        pit.space.s16,
        horizontalPadding,
        pit.space.s24,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: PitTokens.widthBoard),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (loadingLabel != null) ...[
                Text(loadingLabel!, style: pit.type.meta),
                SizedBox(height: pit.space.s12),
              ],
              const PitSkeleton(height: 24),
              SizedBox(height: pit.space.s16),
              const PitSkeleton(height: 96),
              SizedBox(height: pit.space.s12),
              const PitSkeleton(height: 96),
              SizedBox(height: pit.space.s16),
              const PitSkeleton(height: 220),
            ],
          ),
        ),
      ),
    );
  }
}
