import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/vehicle_photo_gate.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'job_format.dart';
import 'job_header.dart';

/// Frame scaffold shared by every job-board state (loading / error /
/// photo-loading / live): canvas background, [JobHeader], expanded body,
/// optional pinned bottom bar. No Material AppBar.
class JobBoardFrameScaffold extends StatelessWidget {
  const JobBoardFrameScaffold({
    required this.vehicle,
    required this.plate,
    required this.done,
    required this.total,
    required this.progressSemanticLabel,
    required this.leading,
    required this.body,
    this.meta = '',
    this.trailingAction,
    this.bottomBar,
    super.key,
  });

  final String vehicle;
  final String plate;
  final String meta;
  final int done;
  final int total;
  final String progressSemanticLabel;
  final Widget leading;
  final Widget? trailingAction;
  final Widget body;
  final Widget? bottomBar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TorquePalette.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            JobHeader(
              vehicle: vehicle,
              plate: plate,
              meta: meta,
              done: done,
              total: total,
              progressSemanticLabel: progressSemanticLabel,
              leading: leading,
              trailingAction: trailingAction,
            ),
            Expanded(child: body),
            ?bottomBar,
          ],
        ),
      ),
    );
  }
}

/// Back action shared by every job-board state. Lives here so the page
/// stays under the 400-line cap.
Widget jobBoardBackButton(BuildContext context) {
  return TorqueIconButton(
    key: const Key('job-board-back'),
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
}

/// Loading frame shared by the initial checklist load and the photo load:
/// identical header chrome around the skeleton body.
Widget jobBoardLoadingFrame({
  required String vehicle,
  required String plate,
  required String meta,
  required Widget leading,
  required String loadingLabel,
  required String progressSemanticLabel,
}) {
  return JobBoardFrameScaffold(
    vehicle: vehicle,
    plate: plate,
    meta: meta,
    done: 0,
    total: 0,
    progressSemanticLabel: progressSemanticLabel,
    leading: leading,
    body: JobSkeletonBody(loadingLabel: loadingLabel),
  );
}

/// Error frame shared by the checklist load failure: header chrome around
/// the designed retry panel.
Widget jobBoardErrorFrame({
  required String vehicle,
  required Widget leading,
  required String message,
  required String retryLabel,
  required VoidCallback onRetry,
  required String progressSemanticLabel,
}) {
  return JobBoardFrameScaffold(
    vehicle: vehicle,
    plate: '---',
    done: 0,
    total: 0,
    progressSemanticLabel: progressSemanticLabel,
    leading: leading,
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(TorqueTokens.s24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: TorqueError(
            message: message,
            retryLabel: retryLabel,
            onRetry: onRetry,
          ),
        ),
      ),
    ),
  );
}

/// Loading skeleton board: label line, section tiles, item rows.
class JobSkeletonBody extends StatelessWidget {
  const JobSkeletonBody({this.loadingLabel, super.key});

  final String? loadingLabel;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        TorqueTokens.s16,
        TorqueTokens.s16,
        TorqueTokens.s16,
        TorqueTokens.s24,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (loadingLabel != null) ...[
                Text(loadingLabel!, style: type.meta),
                const SizedBox(height: TorqueTokens.s12),
              ],
              Row(
                children: [
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(width: TorqueTokens.s12),
                    const Expanded(child: TorqueSkeleton(height: 88)),
                  ],
                ],
              ),
              const SizedBox(height: TorqueTokens.s16),
              for (var i = 0; i < 5; i++) ...[
                if (i > 0) const SizedBox(height: TorqueTokens.s12),
                const TorqueSkeleton(height: 88),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-screen capture flow shown only when the user opts in (banner Add
/// or header thumb Retake). The missing-photo case on the board itself is
/// a non-blocking banner, never a modal on entry.
class JobPhotoGateScaffold extends ConsumerWidget {
  const JobPhotoGateScaffold({
    required this.vehicle,
    required this.reference,
    required this.jobId,
    required this.onClose,
    super.key,
  });

  final String vehicle;
  final String reference;
  final String jobId;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = context.torque.type;
    return Scaffold(
      backgroundColor: TorquePalette.canvas,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              decoration: const BoxDecoration(
                color: TorquePalette.surface,
                border: Border(bottom: BorderSide(color: TorquePalette.border)),
              ),
              padding: const EdgeInsetsDirectional.fromSTEB(
                TorqueTokens.s8,
                TorqueTokens.s8,
                TorqueTokens.s16,
                TorqueTokens.s8,
              ),
              child: Row(
                children: [
                  TorqueIconButton(
                    icon: Icons.arrow_back,
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                    onPressed: onClose,
                  ),
                  const SizedBox(width: TorqueTokens.s8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(vehicle, style: type.section, maxLines: 1),
                        Text(reference, style: type.meta, maxLines: 1),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: VehiclePhotoGate(
                jobId: jobId,
                evidenceTypes:
                    ref.watch(enumsProvider('evidence-type')).asData?.value ??
                    const [],
                onDone: onClose,
                onContinueWithoutPhoto: onClose,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Review-comments modal (Torque): comment bodies with author/time
/// subtitles and a Close action.
void showJobReviewCommentsSheet(
  BuildContext context,
  Checklist checklist,
  UiStrings t,
) {
  final comments = checklist.reviewComments;
  showTorqueModal<void>(
    context: context,
    builder: (sheetContext) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          t(TechnicianKeys.technicianJobChangesRequested),
          style: context.torque.type.section,
        ),
        const SizedBox(height: TorqueTokens.s16),
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final comment in comments)
                  TorqueRow(
                    title: (comment['body'] ?? comment['comment'] ?? '')
                        .toString(),
                    subtitle: _commentSubtitle(comment),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: TorqueTokens.s16),
        TorqueButton(
          label: MaterialLocalizations.of(sheetContext).closeButtonLabel,
          variant: TorqueButtonVariant.tonal,
          expand: true,
          onPressed: () => Navigator.of(sheetContext).pop(),
        ),
      ],
    ),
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

/// Header Summary action (T3.1): 48px icon button with tooltip semantics
/// below tablet / at high scale; text button at >= 768 otherwise.
Widget jobSummaryAction({
  required UiStrings t,
  required bool iconOnly,
  required VoidCallback onPressed,
}) {
  final label = t(TechnicianKeys.technicianJobSummary);
  return iconOnly
      ? TorqueIconButton(
          key: const Key('job-board-summary-action'),
          icon: Icons.summarize_outlined,
          tooltip: label,
          onPressed: onPressed,
        )
      : TorqueButton(
          key: const Key('job-board-summary-action'),
          label: label,
          variant: TorqueButtonVariant.text,
          onPressed: onPressed,
        );
}

/// Primary action resolution (single source for the pinned bar and the
/// wide inline button): read-only/all-answered -> summary; else open
/// the section's next unanswered; else jump to the global first
/// unanswered (selecting its section via [onJumpNext]).
({String label, VoidCallback onPressed}) resolveJobPrimary({
  required UiStrings t,
  required bool isAr,
  required bool readOnly,
  required bool allAnswered,
  required ChecklistItem? sectionNextUnanswered,
  required ChecklistItem? firstUnanswered,
  required VoidCallback onOpenSummary,
  required ValueChanged<ChecklistItem> onOpenItem,
  required VoidCallback onJumpNext,
}) {
  if (readOnly) {
    return (
      label: t(TechnicianKeys.technicianJobViewSummary),
      onPressed: onOpenSummary,
    );
  }
  if (allAnswered) {
    return (
      label: t(TechnicianKeys.technicianJobReviewSignOff),
      onPressed: onOpenSummary,
    );
  }
  if (sectionNextUnanswered != null) {
    return (
      label: t(TechnicianKeys.technicianJobOpenNextItem, {
        'item': jobItemTitle(sectionNextUnanswered, isAr),
      }),
      onPressed: () => onOpenItem(sectionNextUnanswered),
    );
  }
  if (firstUnanswered != null) {
    return (
      label: t(TechnicianKeys.technicianJobJumpNext),
      onPressed: () {
        onJumpNext();
        onOpenItem(firstUnanswered);
      },
    );
  }
  return (
    label: t(TechnicianKeys.technicianJobViewSummary),
    onPressed: onOpenSummary,
  );
}
