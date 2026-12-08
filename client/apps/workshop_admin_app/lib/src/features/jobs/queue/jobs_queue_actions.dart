import 'package:workshop_admin_app/src/features/jobs/shared/reschedule_sheet.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/archive/archive_route.dart';
import 'package:workshop_admin_app/src/features/jobs/assign/assign_sheet.dart';
import 'package:workshop_admin_app/src/features/jobs/job_widgets.dart';
import 'package:workshop_admin_app/src/features/jobs/publish/job_publish_page.dart';
import 'package:workshop_admin_app/src/features/jobs/record/job_record_page.dart';
import 'package:workshop_admin_app/src/features/jobs/review/job_review_page.dart';
import 'package:workshop_admin_app/src/features/jobs/setup/job_setup_page.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_actions.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_action_set.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_error_copy.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

/// Navigation and mutations for the queue. Keeping them out of the page keeps
/// the composition within the region budget.
class JobsQueueActions {
  const JobsQueueActions({
    required this.context,
    required this.ref,
    required this.onRefresh,
    required this.onConflict,
  });

  final BuildContext context;
  final WidgetRef ref;
  final VoidCallback onRefresh;
  final ValueChanged<String> onConflict;

  Future<void> open(Widget page) async {
    await Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => page));
    if (context.mounted) {
      onRefresh();
    }
  }

  void openDetail(CleanJob job) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/workshop/jobs/${job.id}');
      return;
    }
    open(
      Scaffold(
        backgroundColor: WsPalette.page,
        body: JobRecordPage(jobId: job.id),
      ),
    );
  }

  void openReview(CleanJob job) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/workshop/jobs/${job.id}/review');
      return;
    }
    open(
      Scaffold(
        backgroundColor: WsPalette.page,
        body: JobReviewPage(jobId: job.id),
      ),
    );
  }

  void openPublish(CleanJob job) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/workshop/jobs/${job.id}/publish');
      return;
    }
    open(
      Scaffold(
        backgroundColor: WsPalette.page,
        body: JobPublishPage(jobId: job.id),
      ),
    );
  }

  Future<void> openArchivePage() async {
    await openArchive(context);
    if (context.mounted) {
      onRefresh();
    }
  }

  Future<void> openCreate() async {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/workshop/jobs/new');
      return;
    }
    await open(
      const Scaffold(
        backgroundColor: WsPalette.page,
        body: JobSetupPage(),
      ),
    );
  }

  void openEdit(CleanJob job) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/workshop/jobs/${job.id}/edit');
      return;
    }
    open(
      Scaffold(
        backgroundColor: WsPalette.page,
        body: JobSetupPage(jobId: job.id),
      ),
    );
  }

  Future<void> assign(CleanJob job) async {
    final t = UiStrings.of(context);
    if (job.version == null) {
      AppSnackBar.show(context, message: t(WorkshopAdminKeys.jobsNoVersion));
      return;
    }
    final assigned = await showAssignSheet(context, job: job);
    if (!context.mounted || assigned != true) {
      return;
    }
    _invalidate(job);
    AppSnackBar.show(
      context,
      message: t(WorkshopAdminKeys.jobAssigned),
      icon: Icons.person_add_alt_1_outlined,
    );
  }

  Future<void> cancel(CleanJob job) async {
    final t = UiStrings.of(context);
    if (job.version == null) {
      AppSnackBar.show(context, message: t(WorkshopAdminKeys.jobsNoVersion));
      return;
    }
    final reason = await showJobReasonSheet(
      context,
      title: t(WorkshopAdminKeys.cancelJob),
      label: t(WorkshopAdminKeys.jobsCancelReason),
      confirmLabel: t(WorkshopAdminKeys.cancelJob),
    );
    if (reason == null || !context.mounted) {
      return;
    }
    try {
      await ref
          .read(adminApiProvider)
          .cancelCleanJob(job.id, reason, version: job.version);
      if (!context.mounted) {
        return;
      }
      _invalidate(job);
      AppSnackBar.show(
        context,
        message: t(WorkshopAdminKeys.jobCancelled),
        icon: Icons.cancel_outlined,
      );
    } on Object catch (error) {
      if (context.mounted) {
        onConflict(jobErrorCopy(t, error));
      }
    }
  }

  void onAction(CleanJob job, JobPrimaryAction action) {
    switch (action) {
      case JobPrimaryAction.assign:
        assign(job);
      case JobPrimaryAction.reviewApprove:
        openReview(job);
      case JobPrimaryAction.publishChecklist:
      case JobPrimaryAction.publicLink:
        openPublish(job);
      case JobPrimaryAction.openJob:
        openDetail(job);
      case JobPrimaryAction.none:
        break;
    }
  }

  /// Runs a served action by code. Unknown codes are disabled by the renderer
  /// and never reach this method.
  void onServerAction(CleanJob job, JobAction action) {
    switch (normalizedJobActionCode(action.code)) {
      case 'ACKNOWLEDGE':
        completeJob(job, close: false);
      case 'CLOSE':
        completeJob(job, close: true);
      case 'EDIT':
        openEdit(job);
      case 'RESCHEDULE':
        reschedule(job);
      case 'UNASSIGN':
        unassign(job);
      case 'REOPEN':
        reopen(job);
      case 'ASSIGN':
        assign(job);
      case 'CONSENT':
        grantConsent(job);
      case 'CANCEL':
        cancel(job);
      case 'APPROVE' || 'REJECT' || 'REVIEW':
        openReview(job);
      case 'PUBLISH' || 'PUBLISHCHECKLIST' || 'UNPUBLISH' || 'ROTATE_TOKEN' || 'REVOKE' || 'PUBLIC_LINK':
        openPublish(job);
      case 'OPEN_JOB' || 'VIEW':
        openDetail(job);
      default:
        break;
    }
  }

  Future<void> completeJob(CleanJob job, {required bool close}) async {
    if (job.version == null) return;
    final t = UiStrings.of(context);
    final title = t(
      close ? WorkshopAdminKeys.jobsClose : WorkshopAdminKeys.jobsAcknowledge,
    );
    final reason = await showJobReasonSheet(
      context,
      title: title,
      label: t(
        close
            ? WorkshopAdminKeys.jobsChangeReason
            : WorkshopAdminKeys.jobsReceiptReason,
      ),
      confirmLabel: title,
    );
    if (reason == null || !context.mounted) return;
    try {
      final api = ref.read(adminApiProvider);
      if (close) {
        await api.closeJob(job.id, reason, job.version!);
      } else {
        await api.recordJobReceipt(job.id, reason, job.version!);
      }
      if (!context.mounted) return;
      _invalidate(job);
      onRefresh();
    } on Object catch (error) {
      if (context.mounted) onConflict(jobErrorCopy(t, error));
    }
  }

  Future<void> unassign(CleanJob job) async {
    if (job.version == null) return;
    final t = UiStrings.of(context);
    final reason = await showJobReasonSheet(
      context,
      title: t(WorkshopAdminKeys.jobsUnassign),
      label: t(WorkshopAdminKeys.jobsChangeReason),
      confirmLabel: t(WorkshopAdminKeys.jobsUnassign),
    );
    if (reason == null || !context.mounted) return;
    try {
      await ref
          .read(adminApiProvider)
          .unassignCleanJob(job.id, reason, job.version!);
      if (!context.mounted) return;
      _invalidate(job);
      ref.invalidate(jobAssignmentsProvider(job.id));
      onRefresh();
    } on Object catch (error) {
      if (context.mounted) onConflict(jobErrorCopy(t, error));
    }
  }

  Future<void> reschedule(CleanJob job) async {
    if (job.version == null) return;
    final t = UiStrings.of(context);
    final change = await showRescheduleSheet(context, job);
    if (change == null || !context.mounted) return;
    try {
      await ref
          .read(adminApiProvider)
          .rescheduleCleanJob(
            job.id,
            change.start.toUtc().toIso8601String(),
            change.reason,
            job.version!,
            change.duration,
          );
      if (!context.mounted) return;
      _invalidate(job);
      onRefresh();
    } on Object catch (error) {
      if (context.mounted) onConflict(jobErrorCopy(t, error));
    }
  }

  Future<void> reopen(CleanJob job) async {
    final t = UiStrings.of(context);
    if (job.version == null) return;
    final reason = await showJobReasonSheet(
      context,
      title: jobActionLabel(const JobAction(code: 'REOPEN'), strings: t),
      label: t(WorkshopAdminKeys.jobsChangeReason),
      confirmLabel: jobActionLabel(const JobAction(code: 'REOPEN'), strings: t),
    );
    if (reason == null || !context.mounted) return;
    try {
      await ref
          .read(adminApiProvider)
          .reopenJob(job.id, reason, version: job.version);
      if (!context.mounted) return;
      _invalidate(job);
      onRefresh();
    } on Object catch (error) {
      if (context.mounted) onConflict(jobErrorCopy(t, error));
    }
  }

  Future<void> grantConsent(CleanJob job) async {
    final t = UiStrings.of(context);
    if (job.version == null) {
      AppSnackBar.show(context, message: t(WorkshopAdminKeys.jobsNoVersion));
      return;
    }
    try {
      await ref
          .read(adminApiProvider)
          .updateJobConsent(job.id, consentGranted: true, version: job.version);
      if (!context.mounted) return;
      _invalidate(job);
      AppSnackBar.show(
        context,
        message: t(WorkshopAdminKeys.jobsConsentGranted),
        icon: Icons.verified_user_outlined,
      );
    } on Object catch (error) {
      if (context.mounted) {
        onConflict(jobErrorCopy(t, error));
      }
    }
  }

  void _invalidate(CleanJob job) {
    ref.invalidate(jobHistoryPageProvider);
    ref.invalidate(cleanJobsProvider);
    ref.invalidate(cleanJobCountsProvider);
    ref.invalidate(cleanJobProvider(job.id));
  }
}
