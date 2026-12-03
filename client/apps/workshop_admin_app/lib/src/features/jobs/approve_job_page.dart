import 'dart:typed_data';

import 'package:core/core.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/approve/approve_decision.dart';
import 'package:workshop_admin_app/src/features/jobs/approve/approve_score.dart';
import 'package:workshop_admin_app/src/features/jobs/approve/approve_states.dart';
import 'package:workshop_admin_app/src/features/jobs/approve/approve_summary.dart';
import 'package:workshop_admin_app/src/features/jobs/dispatch/dispatch_chrome.dart';
import 'package:workshop_admin_app/src/features/jobs/dispatch/dispatch_pills.dart';
import 'package:workshop_admin_app/src/features/jobs/publish_checklist_page.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_action_set.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_error_copy.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

/// Review and decide. Approve/reject exist only here; each call sends the
/// job's version and maps guard failures to distinct copy (F15).
///
/// The page is the dispatch document: a bar with the reference and status, the
/// customer identity, the lifecycle rail, one pill per allowed outcome, then
/// the facts and the decision note in a 5/4 grid. The calls, the version guard,
/// the reason validation and the conflict copy are untouched.
class ApproveIssuePage extends ConsumerStatefulWidget {
  const ApproveIssuePage({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<ApproveIssuePage> createState() => _ApproveIssuePageState();
}

class _ApproveIssuePageState extends ConsumerState<ApproveIssuePage> {
  final _reason = TextEditingController();
  final _itemComments = <String, String>{};
  final _decisionKey = GlobalKey();
  bool _busy = false;
  bool _busyIsReject = false;
  bool _consentBusy = false;
  bool _reasonMissing = false;
  String? _error;
  bool _errorIsConflict = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final ws = context.ws;
    final width = MediaQuery.sizeOf(context).width;
    final jobAsync = ref.watch(cleanJobProvider(widget.jobId));
    final job = jobAsync.value;

    final Widget body;
    if (jobAsync.hasError && !jobAsync.hasValue) {
      body = SingleChildScrollView(
        padding: ws.pagePadding(width),
        child: ApproveLoadError(
          message: jobErrorCopy(t, jobAsync.error!),
          onRetry: _reload,
        ),
      );
    } else {
      body = jobAsync.when(
        loading: () => Padding(
          padding: ws.pagePadding(width),
          child: const WorkshopSkeleton(card: true, lines: 6),
        ),
        error: (error, _) => SingleChildScrollView(
          padding: ws.pagePadding(width),
          child: ApproveLoadError(
            message: jobErrorCopy(t, error),
            onRetry: _reload,
          ),
        ),
        data: (value) => _content(context, value),
      );
    }

    return Scaffold(
      backgroundColor: ws.canvas,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            JobPageBar(
              reference:
                  job?.reference ?? t(WorkshopAdminKeys.jobsApproveTitle),
              status: job?.status,
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, CleanJob job) {
    final t = UiStrings.of(context);
    final ws = context.ws;
    final spacing = context.spacing;
    final width = MediaQuery.sizeOf(context).width;
    return SingleChildScrollView(
      padding: ws.pagePadding(width),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: spacing.md),
              JobIdentityBlock(
                eyebrow: t(WorkshopAdminKeys.jobsApproveTitle),
                title: job.customerName,
                meta: _meta(context, job),
              ),
              SizedBox(height: spacing.lg),
              JobStageRail(status: job.status),
              if (_hasNotices(job)) ...[
                SizedBox(height: spacing.md),
                _notices(context, job),
              ],
              SizedBox(height: spacing.md),
              _consentBar(context, job),
              SizedBox(height: spacing.md),
              _actionPills(context, job),
              if (job.signaturePresent)
                TextButton.icon(
                  onPressed: () => _viewSignature(job),
                  icon: const Icon(Icons.draw_outlined),
                  label: Text(t(WorkshopAdminKeys.technicianSignature)),
                ),
              _approvalReadiness(context, job),
              SizedBox(height: spacing.lg),
              JobSplitColumns(
                leading: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ApproveSummary(job: job),
                    SizedBox(height: spacing.lg),
                    ApproveScore(
                      jobId: job.id,
                      itemComments: _itemComments,
                      onCommentChanged: (code, text) =>
                          _itemComments[code] = text,
                    ),
                  ],
                ),
                trailing: ApproveDecision(
                  key: _decisionKey,
                  reason: _reason,
                  reasonMissing: _reasonMissing,
                  onReasonChanged: (_) {
                    if (_reasonMissing) {
                      setState(() => _reasonMissing = false);
                    }
                  },
                ),
              ),
              SizedBox(height: spacing.xl),
            ],
          ),
        ),
      ),
    );
  }

  List<String> _meta(BuildContext context, CleanJob job) {
    final t = UiStrings.of(context);
    final vehicle = [
      job.vehicleMake,
      job.vehicleModel,
      if (job.vehicleYear != null) '${job.vehicleYear}',
    ].join(' ').trim();
    return [
      if (vehicle.isNotEmpty) vehicle,
      if ((job.vehiclePlate ?? '').isNotEmpty) job.vehiclePlate!,
      job.assignedTechnicianName ?? t(WorkshopAdminKeys.unassigned),
    ];
  }

  bool _hasNotices(CleanJob job) =>
      _error != null || job.version == null || job.status != 'PENDING_REVIEW';

  Widget _notices(BuildContext context, CleanJob job) {
    final t = UiStrings.of(context);
    final spacing = context.spacing;
    final notices = <Widget>[
      if (_error != null)
        ApproveNotice(
          message: _error!,
          onReload: _errorIsConflict ? _reload : null,
        ),
      if (job.version == null)
        ApproveNotice(
          message: t(WorkshopAdminKeys.jobsNoVersion),
          tone: ApproveNoticeTone.warning,
          onReload: _reload,
        ),
      if (job.status != 'PENDING_REVIEW')
        ApproveNotice(
          message: t(WorkshopAdminKeys.jobsNotEditable),
          tone: ApproveNoticeTone.warning,
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var index = 0; index < notices.length; index++) ...[
          if (index > 0) SizedBox(height: spacing.sm),
          notices[index],
        ],
      ],
    );
  }

  Widget _consentBar(BuildContext context, CleanJob job) {
    final t = UiStrings.of(context);
    final ws = context.ws;
    final spacing = context.spacing;
    final consentStatuses = ref.watch(statusesProvider('consent')).value;
    final consentCode = consentStatusCode(job.consentGranted);
    final consentLabel = referenceStatusText(
      consentStatuses,
      consentCode,
      strings: UiStrings.of(context),
    );
    final consentTone = referenceStatusTone(consentStatuses, consentCode);
    final (consentFg, consentBg) = workshopPillColors(consentTone, ws);
    final editable =
        job.version != null &&
        job.status != 'PUBLISHED' &&
        job.status != 'CANCELLED';
    if (!editable) return const SizedBox.shrink();
    return Container(
      key: const Key('jobs-consent-bar'),
      padding: EdgeInsetsDirectional.all(spacing.md),
      decoration: BoxDecoration(
        color: consentBg,
        borderRadius: BorderRadius.circular(ws.cardRadius),
        border: Border.all(color: consentFg.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.verified_user_outlined, size: 18, color: consentFg),
          SizedBox(width: spacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  t(WorkshopAdminKeys.consentPublicLink),
                  style: ws.bodyStrong.copyWith(color: ws.ink),
                ),
                const SizedBox(height: 2),
                Text(consentLabel, style: ws.meta.copyWith(color: ws.muted)),
              ],
            ),
          ),
          SizedBox(width: spacing.sm),
          JobPillButton(
            key: const Key('jobs-consent-toggle'),
            label: job.consentGranted
                ? t(WorkshopAdminKeys.jobsConsentRevoke)
                : t(WorkshopAdminKeys.jobsConsentGrant),
            icon: job.consentGranted
                ? Icons.undo_outlined
                : Icons.check_circle_outline,
            variant: JobPillVariant.outline,
            loading: _consentBusy,
            onPressed: _consentBusy || _busy
                ? null
                : () => _setConsent(job, !job.consentGranted),
          ),
        ],
      ),
    );
  }

  Future<void> _setConsent(CleanJob job, bool granted) async {
    final t = UiStrings.of(context);
    if (job.version == null) {
      setState(() => _error = t(WorkshopAdminKeys.jobsNoVersion));
      return;
    }
    setState(() {
      _consentBusy = true;
      _error = null;
      _errorIsConflict = false;
    });
    try {
      await ref
          .read(adminApiProvider)
          .updateJobConsent(
            job.id,
            consentGranted: granted,
            version: job.version,
          );
      _invalidate();
      _toast(t(WorkshopAdminKeys.consentRecorded));
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _error = jobErrorCopy(t, error);
          _errorIsConflict = _isConflict(error);
        });
        if (_isConflict(error)) _reload();
      }
    } finally {
      if (mounted) {
        setState(() => _consentBusy = false);
      }
    }
  }

  Future<void> _viewSignature(CleanJob job) async {
    final t = UiStrings.of(context);
    try {
      final bytes = await ref.read(adminApiProvider).jobSignatureBytes(job.id);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(t(WorkshopAdminKeys.technicianSignature)),
          content: Image.memory(Uint8List.fromList(bytes)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(t(WorkshopAdminKeys.commonBack)),
            ),
          ],
        ),
      );
    } on Object {
      if (mounted) {
        setState(() => _error = t(WorkshopAdminKeys.commonLoadFailed));
      }
    }
  }

  Widget _approvalReadiness(BuildContext context, CleanJob job) {
    if (job.status != 'PENDING_REVIEW') return const SizedBox.shrink();
    final t = UiStrings.of(context);
    return ref
        .watch(publishChecklistProvider(job.id))
        .when(
          loading: () => const LinearProgressIndicator(),
          error: (error, _) => TextButton(
            onPressed: () => ref.invalidate(publishChecklistProvider(job.id)),
            child: Text(t(WorkshopAdminKeys.commonLoadFailed)),
          ),
          data: (value) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final item in value.items.where(
                (item) =>
                    !item.passed &&
                    !const {
                      'CONSENT_GRANTED',
                      'DOCUMENTS_QUEUED',
                      'TRANSLATIONS_REVIEWED',
                    }.contains(item.code),
              ))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    Localizations.localeOf(context).languageCode == 'ar' &&
                            item.messageAr.isNotEmpty
                        ? item.messageAr
                        : item.messageEn,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        );
  }

  Widget _actionPills(BuildContext context, CleanJob job) {
    final t = UiStrings.of(context);
    final review = ref.watch(jobReviewProvider(job.id)).value;
    final actions = effectiveReviewActions(job, review: review);
    final approve = jobActionFor(actions, const <String>[
      'approve',
      'reviewApprove',
      'review',
    ]);
    final reject = jobActionFor(actions, const <String>['reject']);
    final publish = jobActionFor(actions, const <String>[
      'publishChecklist',
      'publish',
      'publishJob',
    ]);
    final readiness = ref.watch(publishChecklistProvider(job.id)).value;
    final approvalReady =
        readiness != null &&
        readiness.items
            .where(
              (item) => !const {
                'CONSENT_GRANTED',
                'DOCUMENTS_QUEUED',
                'TRANSLATIONS_REVIEWED',
              }.contains(item.code),
            )
            .every((item) => item.passed);
    final canAct = job.version != null;
    return Wrap(
      spacing: context.spacing.sm,
      runSpacing: context.spacing.sm,
      children: [
        if (approve != null)
          JobPillButton(
            key: const Key('jobs-approve-button'),
            label: jobActionLabel(approve, strings: t),
            icon: Icons.verified_outlined,
            loading: _busy && !_busyIsReject,
            onPressed: canAct && !_busy && approvalReady
                ? () => _approve(job)
                : null,
          ),
        if (reject != null)
          JobPillButton(
            key: const Key('jobs-reject-button'),
            label: jobActionLabel(reject, strings: t),
            icon: Icons.block_outlined,
            variant: JobPillVariant.danger,
            loading: _busy && _busyIsReject,
            onPressed: canAct && !_busy ? () => _reject(job) : null,
          ),
        if (publish != null)
          JobPillButton(
            key: const Key('jobs-checklist-link'),
            label: jobActionLabel(publish, strings: t),
            icon: Icons.playlist_add_check_outlined,
            variant: JobPillVariant.outline,
            onPressed: _busy ? null : () => _openChecklist(context),
          ),
      ],
    );
  }

  void _openChecklist(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PublishChecklistPage(jobId: widget.jobId),
      ),
    );
  }

  Future<void> _approve(CleanJob job) async {
    final t = UiStrings.of(context);
    if (job.version == null) {
      setState(() => _error = t(WorkshopAdminKeys.jobsNoVersion));
      return;
    }
    setState(() {
      _busy = true;
      _busyIsReject = false;
      _error = null;
      _errorIsConflict = false;
      _reasonMissing = false;
    });
    try {
      await ref
          .read(adminApiProvider)
          .approveJob(
            widget.jobId,
            reason: _nullIfEmpty(_reason.text),
            version: job.version,
          );
      _invalidate();
      _toast(t(WorkshopAdminKeys.jobsApproved));
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _error = jobErrorCopy(t, error);
          _errorIsConflict = _isConflict(error);
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _reject(CleanJob job) async {
    final t = UiStrings.of(context);
    if (_reason.text.trim().isEmpty) {
      setState(() {
        _reasonMissing = true;
        _error = null;
        _errorIsConflict = false;
      });
      _revealDecision();
      return;
    }
    if (job.version == null) {
      setState(() => _error = t(WorkshopAdminKeys.jobsNoVersion));
      return;
    }
    setState(() {
      _busy = true;
      _busyIsReject = true;
      _reasonMissing = false;
      _error = null;
      _errorIsConflict = false;
    });
    try {
      await ref
          .read(adminApiProvider)
          .rejectJob(
            widget.jobId,
            _reason.text.trim(),
            version: job.version,
            itemComments: _itemComments,
          );
      _invalidate();
      _toast(t(WorkshopAdminKeys.jobsRejected));
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _error = jobErrorCopy(t, error);
          _errorIsConflict = _isConflict(error);
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  /// On a stacked layout the decision note sits below the facts, so a reject
  /// that needs a note brings the note into view instead of failing off-screen.
  void _revealDecision() {
    if (MediaQuery.sizeOf(context).width >= 900) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _decisionKey.currentContext;
      if (target == null) {
        return;
      }
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _reload() {
    setState(() {
      _error = null;
      _errorIsConflict = false;
      _reasonMissing = false;
    });
    ref.invalidate(cleanJobProvider(widget.jobId));
    ref.invalidate(jobReviewProvider(widget.jobId));
    ref.invalidate(publishChecklistProvider(widget.jobId));
  }

  void _invalidate() {
    ref.invalidate(cleanJobProvider(widget.jobId));
    ref.invalidate(jobReviewProvider(widget.jobId));
    ref.invalidate(publishChecklistProvider(widget.jobId));
    ref.invalidate(cleanJobsProvider);
    ref.invalidate(cleanJobCountsProvider);
  }

  void _toast(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: context.ws.ink,
      ),
    );
  }

  bool _isConflict(Object error) {
    final code = error is AppFailure ? error.code : error.toString();
    return code.contains('JOB_VERSION_CONFLICT') ||
        code.contains('VERSION_CONFLICT');
  }

  String? _nullIfEmpty(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
