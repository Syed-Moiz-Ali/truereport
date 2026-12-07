import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/assignment_invitation.dart';
import 'package:technician_app/src/features/inspection/job_board_view.dart';
import 'package:technician_app/src/features/inspection/vehicle_photo_gate.dart';
import 'package:technician_app/src/features/jobs/queue/jobs_queue_format.dart';
import 'package:technician_app/src/features/jobs/queue/queue_model.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/pit.dart';
import 'package:technician_app/src/ui_helpers.dart';

/// Live `/jobs/:id` page wired to [technicianChecklistProvider] and
/// [vehiclePhotoProvider].
class TechnicianJobBoardPage extends ConsumerStatefulWidget {
  const TechnicianJobBoardPage({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<TechnicianJobBoardPage> createState() =>
      _TechnicianJobBoardPageState();
}

class _TechnicianJobBoardPageState
    extends ConsumerState<TechnicianJobBoardPage> {
  String? _selectedCategoryCode;
  bool _continuedWithoutPhoto = false;
  bool _photoPromptOpen = false;

  Future<void> _openItem(ChecklistItem item) async {
    await context.push(
      '/jobs/${widget.jobId}/items/${Uri.encodeComponent(item.itemCode)}',
    );
    if (!mounted) return;
    ref.invalidate(technicianChecklistProvider(widget.jobId));
  }

  Future<void> _openSummary() async {
    await context.push('/jobs/${widget.jobId}/summary');
    if (!mounted) return;
    ref.invalidate(technicianChecklistProvider(widget.jobId));
  }

  Future<void> _retakePhoto() async {
    try {
      await ref.read(technicianApiProvider).deleteVehiclePhoto(widget.jobId);
    } on Object {
      // Allow re-opening the capture gate even if delete fails offline.
    }
    if (!mounted) return;
    ref
      ..invalidate(vehiclePhotoProvider(widget.jobId))
      ..invalidate(vehiclePhotoContentProvider(widget.jobId));
    setState(() {
      _photoPromptOpen = true;
    });
  }

  void _openReviewCommentsSheet(
    BuildContext context,
    Checklist checklist,
    UiStrings t,
  ) {
    final comments = checklist.reviewComments;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final pit = sheetContext.pit;
        return PitDecisionSheet(
          eyebrow: checklist.job.reference,
          title: t(TechnicianKeys.technicianJobChangesRequested),
          onClose: () => Navigator.of(sheetContext).pop(),
          footer: PitButton(
            label: MaterialLocalizations.of(sheetContext).closeButtonLabel,
            variant: PitButtonVariant.tonal,
            expand: true,
            onPressed: () => Navigator.of(sheetContext).pop(),
          ),
          child: PitList(
            children: [
              for (final comment in comments)
                PitRow(
                  title: Text(
                    (comment['body'] ?? comment['comment'] ?? '').toString(),
                    style: pit.type.body,
                  ),
                  subtitle: _commentSubtitle(comment) == null
                      ? null
                      : Text(
                          _commentSubtitle(comment)!,
                          style: pit.type.meta,
                        ),
                ),
            ],
          ),
        );
      },
    );
  }

  String? _commentSubtitle(Map<String, dynamic> comment) {
    final author = comment['authorName'] ?? comment['author'];
    final created = comment['createdAt'];
    final parts = [
      if (author != null && author.toString().trim().isNotEmpty)
        author.toString().trim(),
      if (created != null && created.toString().trim().isNotEmpty)
        created.toString().trim(),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  PitItemStatus _mapItemStatus(
    ChecklistItem item,
    List<ReferenceRecord>? results, {
    required bool isCurrent,
  }) {
    final code = item.assessment?.resultCode;
    if (code == null) {
      return isCurrent ? PitItemStatus.current : PitItemStatus.pending;
    }
    final tone = resultTone(results, code);
    return switch (tone) {
      StatusTone.success => PitItemStatus.done,
      StatusTone.warning => PitItemStatus.attention,
      StatusTone.danger || StatusTone.critical => PitItemStatus.defect,
      StatusTone.neutral || StatusTone.info => PitItemStatus.skipped,
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final checklistAsync = ref.watch(technicianChecklistProvider(widget.jobId));
    final photoAsync = ref.watch(vehiclePhotoProvider(widget.jobId));
    final pendingOpsAsync = ref.watch(pendingOperationsProvider);
    final online = ref.watch(connectivityProvider).value ?? true;
    final results = ref.watch(enumsProvider('result')).asData?.value;

    final backButton = PitIconButton(
      icon: Icons.arrow_back,
      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onPressed: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/jobs');
        }
      },
    );

    if (checklistAsync.isLoading && !checklistAsync.hasError) {
      return JobBoardView(
        vehicle: t(TechnicianKeys.technicianJobLoading),
        plate: '---',
        done: 0,
        total: 0,
        sectionsTitle: t(TechnicianKeys.technicianJobSections),
        selectedSectionTitle: '',
        selectedSectionDone: 0,
        selectedSectionTotal: 0,
        emptySectionLabel: t(TechnicianKeys.technicianJobEmptySection),
        sections: const [],
        items: const [],
        onSelectSection: (_) {},
        onTapItem: (_) {},
        leading: backButton,
        isLoading: true,
        loadingLabel: t(TechnicianKeys.technicianJobLoading),
      );
    }

    if (checklistAsync.hasError && !checklistAsync.hasValue) {
      return JobBoardView(
        vehicle: widget.jobId,
        plate: '---',
        done: 0,
        total: 0,
        sectionsTitle: t(TechnicianKeys.technicianJobSections),
        selectedSectionTitle: '',
        selectedSectionDone: 0,
        selectedSectionTotal: 0,
        emptySectionLabel: t(TechnicianKeys.technicianJobEmptySection),
        sections: const [],
        items: const [],
        onSelectSection: (_) {},
        onTapItem: (_) {},
        leading: backButton,
        errorMessage: t(TechnicianKeys.genericError),
        errorRetryLabel: t(TechnicianKeys.retry),
        onRetry: () => ref.invalidate(technicianChecklistProvider(widget.jobId)),
      );
    }

    final checklist = checklistAsync.value;
    if (checklist == null) {
      return JobBoardView(
        vehicle: widget.jobId,
        plate: '---',
        done: 0,
        total: 0,
        sectionsTitle: t(TechnicianKeys.technicianJobSections),
        selectedSectionTitle: '',
        selectedSectionDone: 0,
        selectedSectionTotal: 0,
        emptySectionLabel: t(TechnicianKeys.technicianJobEmptySection),
        sections: const [],
        items: const [],
        onSelectSection: (_) {},
        onTapItem: (_) {},
        leading: backButton,
        errorMessage: t(TechnicianKeys.genericError),
        errorRetryLabel: t(TechnicianKeys.retry),
        onRetry: () => ref.invalidate(technicianChecklistProvider(widget.jobId)),
      );
    }

    final job = checklist.job;
    if (job.assignmentStatus == 'INVITED') {
      return AssignmentInvitation(job: job);
    }

    final vehicle = queueVehicleLabel(job);
    final completedCount = checklist.progress.completed;
    final totalCount = checklist.progress.total;

    if (photoAsync.isLoading && !photoAsync.hasError && completedCount == 0) {
      return JobBoardView(
        vehicle: vehicle,
        plate: (job.vehiclePlate ?? '').trim(),
        meta: job.reference,
        done: completedCount,
        total: totalCount,
        sectionsTitle: t(TechnicianKeys.technicianJobSections),
        selectedSectionTitle: '',
        selectedSectionDone: 0,
        selectedSectionTotal: 0,
        emptySectionLabel: t(TechnicianKeys.technicianJobEmptySection),
        sections: const [],
        items: const [],
        onSelectSection: (_) {},
        onTapItem: (_) {},
        leading: backButton,
        isLoading: true,
        loadingLabel: t(TechnicianKeys.technicianJobLoading),
      );
    }

    final photo = photoAsync.asData?.value;
    final shouldShowGate =
        _photoPromptOpen ||
        (!photoAsync.hasError &&
            photo == null &&
            completedCount == 0 &&
            !_continuedWithoutPhoto);

    if (shouldShowGate) {
      final pit = context.pit;
      return Scaffold(
        backgroundColor: pit.colors.canvas,
        body: SafeArea(
          child: Column(
            children: [
              PitTopBar(
                title: vehicle,
                subtitle: job.reference,
                leading: backButton,
              ),
              Expanded(
                child: VehiclePhotoGate(
                  jobId: widget.jobId,
                  onDone: () {
                    if (!mounted) return;
                    setState(() {
                      _photoPromptOpen = false;
                      _continuedWithoutPhoto = false;
                    });
                  },
                  onContinueWithoutPhoto: () {
                    if (!mounted) return;
                    setState(() {
                      _photoPromptOpen = false;
                      _continuedWithoutPhoto = true;
                    });
                  },
                ),
              ),
            ],
          ),
        ),
      );
    }

    final categories = [...checklist.categories]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final allItems = [...checklist.items]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    ChecklistItem? firstUnanswered;
    for (final item in allItems) {
      if (item.assessment?.resultCode == null) {
        firstUnanswered = item;
        break;
      }
    }

    final validCodes = {for (final c in categories) c.code};
    final selectedCode =
        (_selectedCategoryCode != null &&
            validCodes.contains(_selectedCategoryCode))
        ? _selectedCategoryCode!
        : (firstUnanswered != null &&
                  validCodes.contains(firstUnanswered.categoryCode)
              ? firstUnanswered.categoryCode
              : (categories.isNotEmpty ? categories.first.code : ''));

    final sections = <JobBoardSection>[
      for (final cat in categories)
        () {
          final catItems = allItems.where((i) => i.categoryCode == cat.code);
          final catTotal = catItems.length;
          final catDone = catItems
              .where((i) => i.assessment?.resultCode != null)
              .length;
          return JobBoardSection(
            code: cat.code,
            title: isAr && cat.nameAr.trim().isNotEmpty
                ? cat.nameAr
                : cat.nameEn,
            done: catDone,
            total: catTotal,
            selected: cat.code == selectedCode,
          );
        }(),
    ];

    final sectionItems = allItems
        .where((i) => i.categoryCode == selectedCode)
        .toList();
    final selectedSection =
        sections.where((s) => s.code == selectedCode).firstOrNull;

    ChecklistItem? sectionNextUnanswered;
    for (final item in sectionItems) {
      if (item.assessment?.resultCode == null) {
        sectionNextUnanswered = item;
        break;
      }
    }
    final currentHighlightCode =
        sectionNextUnanswered?.itemCode ?? firstUnanswered?.itemCode;

    final boardItems = <JobBoardItem>[
      for (var i = 0; i < sectionItems.length; i++)
        () {
          final item = sectionItems[i];
          final code = item.assessment?.resultCode;
          final isCurrent = item.itemCode == currentHighlightCode;
          return JobBoardItem(
            itemCode: item.itemCode,
            index: i + 1,
            title: isAr && item.labelAr.trim().isNotEmpty
                ? item.labelAr
                : item.labelEn,
            status: _mapItemStatus(item, results, isCurrent: isCurrent),
            statusLabel: code == null ? '' : resultLabel(results, code),
            current: isCurrent,
            safetyCritical: item.safetyCritical,
          );
        }(),
    ];

    final readOnly = verbFor(job) == QueueVerb.view;
    final allAnswered =
        allItems.isNotEmpty &&
        allItems.every((item) => item.assessment?.resultCode != null);

    final pendingSync =
        pendingOpsAsync.asData?.value.any(
          (op) => op.jobId == widget.jobId && op.isPending,
        ) ??
        false;

    final plate = (job.vehiclePlate ?? '').trim();
    final fullMeta = [
      if (job.customerName.trim().isNotEmpty) job.customerName.trim(),
      job.reference,
    ].join(' · ');

    late final String primaryLabel;
    late final VoidCallback onPrimary;
    if (readOnly) {
      primaryLabel = t(TechnicianKeys.technicianJobViewSummary);
      onPrimary = _openSummary;
    } else if (allAnswered) {
      primaryLabel = t(TechnicianKeys.technicianJobReviewSignOff);
      onPrimary = _openSummary;
    } else if (sectionNextUnanswered != null) {
      final nextTitle =
          isAr && sectionNextUnanswered.labelAr.trim().isNotEmpty
          ? sectionNextUnanswered.labelAr
          : sectionNextUnanswered.labelEn;
      primaryLabel = t(
        TechnicianKeys.technicianJobOpenNextItem,
        {'item': nextTitle},
      );
      onPrimary = () => _openItem(sectionNextUnanswered!);
    } else if (firstUnanswered != null) {
      primaryLabel = t(TechnicianKeys.technicianJobJumpNext);
      onPrimary = () {
        setState(() {
          _selectedCategoryCode = firstUnanswered!.categoryCode;
        });
        _openItem(firstUnanswered!);
      };
    } else if (sectionItems.isNotEmpty) {
      final firstTitle =
          isAr && sectionItems.first.labelAr.trim().isNotEmpty
          ? sectionItems.first.labelAr
          : sectionItems.first.labelEn;
      primaryLabel = t(
        TechnicianKeys.technicianJobOpenNextItem,
        {'item': firstTitle},
      );
      onPrimary = () => _openItem(sectionItems.first);
    } else {
      primaryLabel = t(TechnicianKeys.technicianJobViewSummary);
      onPrimary = _openSummary;
    }

    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final summaryLabel = t(TechnicianKeys.technicianJobSummary);
    final summaryAction = highScale
        ? PitIconButton(
            key: const Key('job-board-summary-action'),
            icon: Icons.summarize_outlined,
            tooltip: summaryLabel,
            onPressed: _openSummary,
          )
        : PitButton(
            key: const Key('job-board-summary-action'),
            label: summaryLabel,
            variant: PitButtonVariant.text,
            onPressed: _openSummary,
          );

    return JobBoardView(
      vehicle: vehicle,
      plate: plate.isEmpty ? '---' : plate,
      meta: fullMeta,
      compactMeta: job.reference,
      leading: backButton,
      trailingAction: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (photo != null) ...[
            VehiclePhotoThumb(
              jobId: widget.jobId,
              onRetake: _retakePhoto,
            ),
            SizedBox(width: context.pit.space.s8),
          ],
          summaryAction,
        ],
      ),
      readOnly: readOnly,
      done: completedCount,
      total: totalCount,
      progressSemanticLabel: t(
        TechnicianKeys.technicianBayItemsOf,
        {'done': '$completedCount', 'total': '$totalCount'},
      ),
      sectionsTitle: t(TechnicianKeys.technicianJobSections),
      selectedSectionTitle: selectedSection?.title ?? '',
      selectedSectionDone: selectedSection?.done ?? 0,
      selectedSectionTotal: selectedSection?.total ?? 0,
      emptySectionLabel: t(TechnicianKeys.technicianJobEmptySection),
      currentBadgeLabel: t(TechnicianKeys.technicianBayNext),
      sections: sections,
      items: boardItems,
      onSelectSection: (code) => setState(() => _selectedCategoryCode = code),
      onTapItem: (item) {
        final match = sectionItems
            .where((e) => e.itemCode == item.itemCode)
            .firstOrNull;
        if (match != null) {
          _openItem(match);
        }
      },
      primaryLabel: primaryLabel,
      onPrimary: onPrimary,
      showOfflineBanner: !online,
      offlineMessage: t(TechnicianKeys.technicianSignInOffline),
      showPendingSyncBanner: pendingSync,
      pendingSyncMessage: t(TechnicianKeys.technicianJobPendingSync),
      showReadOnlyBanner: readOnly,
      readOnlyMessage: t(TechnicianKeys.technicianJobReadOnly),
      showAllAnsweredBanner: !readOnly && allAnswered,
      allAnsweredMessage: t(TechnicianKeys.technicianJobAllAnswered),
      reviewCommentsCount: checklist.reviewComments.length,
      reviewCommentsLabel: t(TechnicianKeys.technicianJobChangesRequested),
      reviewCommentsActionLabel: t(TechnicianKeys.technicianJobView),
      onOpenReviewComments: () =>
          _openReviewCommentsSheet(context, checklist, t),
      photoBanner: photo == null && !photoAsync.isLoading
          ? VehiclePhotoBanner(
              onAdd: () => setState(() => _photoPromptOpen = true),
            )
          : null,
    );
  }
}
