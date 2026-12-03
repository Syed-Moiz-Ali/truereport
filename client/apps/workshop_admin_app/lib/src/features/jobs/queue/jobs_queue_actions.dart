import 'package:workshop_admin_app/src/features/jobs/shared/reschedule_sheet.dart';
import 'package:workshop_admin_app/src/features/jobs/edit_job_page.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/approve_job_page.dart';
import 'package:workshop_admin_app/src/features/jobs/archive/archive_route.dart';
import 'package:workshop_admin_app/src/features/jobs/assign/assign_sheet.dart';
import 'package:workshop_admin_app/src/features/jobs/job_creation_wizard_page.dart';
import 'package:workshop_admin_app/src/features/jobs/job_detail_page.dart';
import 'package:workshop_admin_app/src/features/jobs/job_widgets.dart';
import 'package:workshop_admin_app/src/features/jobs/public_link_page.dart';
import 'package:workshop_admin_app/src/features/jobs/publish_checklist_page.dart';
import 'package:workshop_admin_app/src/features/jobs/queue/queue_theme.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_actions.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_action_set.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_error_copy.dart';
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

  void openDetail(CleanJob job) =>
      open(QueueTheme(child: JobDetailPage(jobId: job.id)));

  Future<void> openArchivePage() async {
    await openArchive(context);
    if (context.mounted) {
      onRefresh();
    }
  }

  Future<void> openCreate() async {
    final created = await Navigator.of(context).push<CleanJob>(
      MaterialPageRoute<CleanJob>(
        builder: (_) => const JobCreationWizardPage(),
      ),
    );
    if (created == null || !context.mounted) {
      return;
    }
    ref.invalidate(cleanJobsProvider);
    ref.invalidate(cleanJobCountsProvider);
    AppSnackBar.show(
      context,
      message: UiStrings.of(context)(WorkshopAdminKeys.jobsCreated),
      icon: Icons.add,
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
        open(ApproveIssuePage(jobId: job.id));
      case JobPrimaryAction.publishChecklist:
        open(PublishChecklistPage(jobId: job.id));
      case JobPrimaryAction.publicLink:
        open(PublicLinkPage(jobId: job.id));
      case JobPrimaryAction.openJob:
        open(JobDetailPage(jobId: job.id));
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
        open(EditJobPage(job: job));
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
        open(ApproveIssuePage(jobId: job.id));
      case 'PUBLISH' || 'PUBLISHCHECKLIST':
        open(PublishChecklistPage(jobId: job.id));
      case 'UNPUBLISH' || 'ROTATE_TOKEN' || 'REVOKE' || 'PUBLIC_LINK':
        open(PublicLinkPage(jobId: job.id));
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
