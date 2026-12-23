import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/assignment_invitation.dart';
import 'package:technician_app/src/features/jobs/bay_format.dart';
import 'package:technician_app/src/features/jobs/queue/queue_model.dart';
import 'package:technician_app/src/features/sync/sync_providers.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'job_board_body.dart';
import 'job_board_content.dart';
import 'job_facts_card.dart';
import 'job_format.dart';
import 'job_item_row.dart';
import 'job_next_action.dart';
import 'job_photo_gate.dart';
import 'job_section_tile.dart';
import 'job_stage_view.dart';
import 'job_start_panel.dart';
import 'stage_block_rules.dart';

/// `/jobs/:id` board wired to the checklist and vehicle-photo providers.
class TechnicianJobBoardPage extends ConsumerStatefulWidget {
  const TechnicianJobBoardPage({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<TechnicianJobBoardPage> createState() =>
      _TechnicianJobBoardPageState();
}

class _TechnicianJobBoardPageState
    extends ConsumerState<TechnicianJobBoardPage> {
  String? _selectedSectionCode;
  bool _photoPromptOpen = false;

  /// Explicit Start gate: a ready job stays locked until the technician
  /// starts it on the server (REC-10, [JobStartPanel]). Set after a
  /// successful start so the board unlocks immediately while the pinned
  /// checklist refreshes to the server truth (IN_PROGRESS, startedAt).
  bool _started = false;

  /// Measured pinned-footer height (T3.1): the scroll list keeps
  /// footer-height + 16 bottom padding so the last row is never covered.
  final GlobalKey _footerKey = GlobalKey();
  double _footerHeight = 0;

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

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final isAr = language == 'ar';
    final checklistAsync = ref.watch(technicianChecklistProvider(widget.jobId));
    final photoAsync = ref.watch(vehiclePhotoProvider(widget.jobId));
    final pendingOpsAsync = ref.watch(pendingOperationsProvider);
    final itemSyncStates = ref.watch(itemSyncStatesProvider(widget.jobId));
    final online = ref.watch(connectivityProvider).value ?? true;
    final results = ref.watch(enumsProvider('result')).asData?.value;
    final backButton = jobBoardBackButton(context);
    final zeroProgressLabel = t(TechnicianKeys.technicianBayItemsOf, {
      'done': '0',
      'total': '0',
    });

    if (checklistAsync.isLoading && !checklistAsync.hasError ||
        checklistAsync.value == null && !checklistAsync.hasError) {
      return jobBoardLoadingFrame(
        vehicle: t(TechnicianKeys.technicianJobLoading),
        plate: '---',
        meta: '',
        leading: backButton,
        loadingLabel: t(TechnicianKeys.technicianJobLoading),
        progressSemanticLabel: zeroProgressLabel,
      );
    }

    if (checklistAsync.hasError || checklistAsync.value == null) {
      return jobBoardErrorFrame(
        vehicle: widget.jobId,
        leading: backButton,
        message: t(TechnicianKeys.genericError),
        retryLabel: t(TechnicianKeys.retry),
        onRetry: () =>
            ref.invalidate(technicianChecklistProvider(widget.jobId)),
        progressSemanticLabel: zeroProgressLabel,
      );
    }

    final checklist = checklistAsync.value!;
    final job = checklist.job;
    if (job.assignmentStatus == 'INVITED') {
      return AssignmentInvitation(job: job);
    }

    final vehicle = bayVehicleLabel(job);
    final completedCount = checklist.progress.completed;
    final totalCount = checklist.progress.total;
    final plate = (job.vehiclePlate ?? '').trim();
    final fullMeta = [
      if (job.customerName.trim().isNotEmpty) job.customerName.trim(),
      job.reference,
    ].join(' · ');

    // Explicit Start: a ready job renders only the start hero - no section,
    // item or summary is reachable - until the technician starts it.
    // Opening the job never starts it; already-started or already-answered
    // work (offline saves keep the cached status) is never re-gated.
    final needsStart =
        jobStartRequired(job) &&
        !_started &&
        job.startedAt == null &&
        completedCount == 0;
    if (needsStart) {
      return JobBoardFrameScaffold(
        vehicle: vehicle,
        plate: plate.isEmpty ? '---' : plate,
        meta: fullMeta,
        done: completedCount,
        total: totalCount,
        progressSemanticLabel: t(TechnicianKeys.technicianBayItemsOf, {
          'done': '$completedCount',
          'total': '$totalCount',
        }),
        leading: backButton,
        body: JobStartPanel(
          job: job,
          onStarted: () => setState(() => _started = true),
        ),
      );
    }

    // Photo-gate capture flow (user-initiated only; missing photo is a
    // non-blocking banner on the board, never a modal on entry).
    if (_photoPromptOpen) {
      return JobPhotoGateScaffold(
        vehicle: vehicle,
        reference: job.reference,
        jobId: widget.jobId,
        onClose: () => setState(() => _photoPromptOpen = false),
      );
    }

    // Photo still loading with nothing answered yet: skeleton board.
    if (photoAsync.isLoading && !photoAsync.hasError && completedCount == 0) {
      return jobBoardLoadingFrame(
        vehicle: vehicle,
        plate: plate.isEmpty ? '---' : plate,
        meta: fullMeta,
        leading: backButton,
        loadingLabel: t(TechnicianKeys.technicianJobLoading),
        progressSemanticLabel: zeroProgressLabel,
      );
    }

    final categories = [...checklist.categories]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final allItems = [...checklist.items]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final firstUnanswered = firstUnansweredIn(allItems);

    // T-10: staged checklists group the board by stage in served order;
    // un-staged ones keep the category sections exactly as before.
    final stageBoard = buildJobStageBoard(
      checklist: checklist,
      language: language,
      selectedCode: _selectedSectionCode,
      t: t,
      results: results,
      syncStates: itemSyncStates,
    );

    final validCodes = {for (final c in categories) c.code};
    final selectedCode =
        stageBoard?.selected.stage!.code ??
        ((_selectedSectionCode != null &&
                validCodes.contains(_selectedSectionCode))
            ? _selectedSectionCode!
            : (firstUnanswered != null &&
                      validCodes.contains(firstUnanswered.categoryCode)
                  ? firstUnanswered.categoryCode
                  : (categories.isNotEmpty ? categories.first.code : '')));

    final sections =
        stageBoard?.sections ??
        <JobBoardSection>[
          for (final cat in categories)
            () {
              final catItems = allItems.where(
                (i) => i.categoryCode == cat.code,
              );
              return JobBoardSection(
                code: cat.code,
                title: jobSectionTitle(cat, isAr),
                done: catItems
                    .where((i) => i.assessment?.resultCode != null)
                    .length,
                total: catItems.length,
                selected: cat.code == selectedCode,
              );
            }(),
        ];

    final sectionItems =
        stageBoard?.items ??
        allItems.where((i) => i.categoryCode == selectedCode).toList();
    final selectedSection = sections
        .where((s) => s.code == selectedCode)
        .firstOrNull;

    final sectionNextUnanswered = firstUnansweredIn(sectionItems);
    final currentHighlightCode =
        sectionNextUnanswered?.itemCode ?? firstUnanswered?.itemCode;

    final boardItems =
        stageBoard?.boardItems ??
        <JobBoardItem>[
          for (var i = 0; i < sectionItems.length; i++)
            jobBoardItem(
              item: sectionItems[i],
              index: i + 1,
              highlightCode: currentHighlightCode,
              isAr: isAr,
              t: t,
              results: results,
              syncState: itemSyncStates[sectionItems[i].itemCode],
            ),
        ];

    final readOnly = verbFor(job) == QueueVerb.view;
    final allAnswered =
        allItems.isNotEmpty &&
        allItems.every((item) => item.assessment?.resultCode != null);

    final pendingForJob = pendingOpsAsync.asData?.value
        .where((op) => op.jobId == widget.jobId && op.isPending)
        .length;

    final primary = resolveJobPrimary(
      t: t,
      isAr: isAr,
      readOnly: readOnly,
      allAnswered: allAnswered,
      sectionNextUnanswered: sectionNextUnanswered,
      firstUnanswered: firstUnanswered,
      onOpenSummary: _openSummary,
      onOpenItem: _openItem,
      onJumpNext: () => setState(
        () => _selectedSectionCode = stageBoard != null
            ? stageForItem(checklist, firstUnanswered!)?.code
            : firstUnanswered!.categoryCode,
      ),
    );
    final primaryLabel = primary.label;
    final onPrimary = primary.onPressed;

    final photo = photoAsync.asData?.value;
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final screenWidth = MediaQuery.sizeOf(context).width;
    // T3.1: icon-only Summary below tablet / at high scale; text at >= 768.
    final summaryAction = jobSummaryAction(
      t: t,
      iconOnly: highScale || screenWidth < TorqueTokens.bpTablet,
      onPressed: _openSummary,
    );

    final banners = buildJobBoardBanners(
      context: context,
      t: t,
      jobId: widget.jobId,
      online: online,
      pendingForJob: pendingForJob,
      reviewCommentsCount: checklist.reviewComments.length,
      readOnly: readOnly,
      allAnswered: allAnswered,
      showPhotoBanner: photo == null && !photoAsync.isLoading,
      onPhotoAdd: readOnly
          ? null
          : () => setState(() => _photoPromptOpen = true),
      onReviewCommentsOpen: () =>
          showJobReviewCommentsSheet(context, checklist, t),
    );

    final width = MediaQuery.sizeOf(context).width;
    final wide = !highScale && width >= TorqueTokens.bpExpanded;
    final showBottomBar =
        !wide && (highScale || width < TorqueTokens.bpExpanded);
    final hPad = width < TorqueTokens.bpMedium
        ? TorqueTokens.s16
        : TorqueTokens.s24;

    // Tablet job-facts card (T3.1): served fields only.
    final facts = buildJobFactsData(
      t: t,
      job: job,
      jobId: widget.jobId,
      done: completedCount,
      total: totalCount,
      hasPhoto: photo != null,
      readOnly: readOnly,
      onOpenPhoto: () => setState(() => _photoPromptOpen = true),
    );

    // Measure the pinned footer so the list can reserve its height + 16.
    if (showBottomBar) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final h = _footerKey.currentContext?.size?.height;
        if (h != null && mounted && (h - _footerHeight).abs() > 0.5) {
          setState(() => _footerHeight = h);
        }
      });
    }

    return JobBoardFrameScaffold(
      vehicle: vehicle,
      plate: plate.isEmpty ? '---' : plate,
      meta: fullMeta,
      done: completedCount,
      total: totalCount,
      progressSemanticLabel: t(TechnicianKeys.technicianBayItemsOf, {
        'done': '$completedCount',
        'total': '$totalCount',
      }),
      leading: backButton,
      trailingAction: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Retake mutates the photo: never offered on read-only boards.
          if (!readOnly)
            VehicleCoverThumbSlot(
              jobId: widget.jobId,
              onRetake: () => setState(() => _photoPromptOpen = true),
            ),
          summaryAction,
        ],
      ),
      bottomBar: showBottomBar
          ? JobNextActionBar(
              key: _footerKey,
              label: primaryLabel,
              onPressed: onPrimary,
            )
          : null,
      body: SingleChildScrollView(
        padding: EdgeInsetsDirectional.fromSTEB(
          hPad,
          TorqueTokens.s16,
          hPad,
          showBottomBar ? _footerHeight + TorqueTokens.s16 : TorqueTokens.s24,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: JobBoardBody(
              t: t,
              banners: banners,
              sections: sections,
              selectedSection: selectedSection,
              boardItems: boardItems,
              sectionItems: sectionItems,
              readOnly: readOnly,
              highScale: highScale,
              emptyChecklist: categories.isEmpty,
              primaryLabel: primaryLabel,
              onPrimary: onPrimary,
              onSectionTap: (code) =>
                  setState(() => _selectedSectionCode = code),
              onItemTap: (item) => _openItem(item),
              itemsHeader: stageBoard?.header,
              facts: facts,
            ),
          ),
        ),
      ),
    );
  }
}
