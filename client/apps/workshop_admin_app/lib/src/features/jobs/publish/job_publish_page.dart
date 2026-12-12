import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_action_set.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_error_copy.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/features/reports/report_language_options.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/shared/translation_issue_dialog.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

/// Workshop Admin Publish & Link ("The Bench") — unifies checklist readiness,
/// public link / QR / PDF / rotate / revoke / unpublish, generated documents,
/// and report summary at `/workshop/jobs/:id/publish`.
class JobPublishPage extends ConsumerStatefulWidget {
  const JobPublishPage({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<JobPublishPage> createState() => _JobPublishPageState();
}

class _JobPublishPageState extends ConsumerState<JobPublishPage> {
  bool _busy = false;
  bool _consentBusy = false;
  bool _pdfDownload = true;
  String? _error;

  void _backToRecord() {
    final router = GoRouter.maybeOf(context);
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    if (router != null) {
      router.go('/workshop/jobs/${widget.jobId}');
    }
  }

  void _reload() {
    setState(() => _error = null);
    ref.invalidate(cleanJobProvider(widget.jobId));
    ref.invalidate(publishChecklistProvider(widget.jobId));
    ref.invalidate(publicLinkProvider(widget.jobId));
    ref.invalidate(jobQrProvider(widget.jobId));
    ref.invalidate(jobDocumentsProvider(widget.jobId));
    ref.invalidate(reportProvider(widget.jobId));
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: WsPalette.ink,
      ),
    );
  }

  Future<void> _grantConsent(CleanJob job) async {
    final t = UiStrings.of(context);
    if (job.version == null) {
      setState(() => _error = t(WorkshopAdminKeys.jobsNoVersion));
      return;
    }
    setState(() {
      _consentBusy = true;
      _error = null;
    });
    try {
      await ref
          .read(adminApiProvider)
          .updateJobConsent(job.id, consentGranted: true, version: job.version);
      if (!mounted) return;
      ref.invalidate(publishChecklistProvider(widget.jobId));
      ref.invalidate(cleanJobProvider(widget.jobId));
      _toast(t(WorkshopAdminKeys.consentRecorded));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = jobErrorCopy(t, error));
    } finally {
      if (mounted) {
        setState(() => _consentBusy = false);
      }
    }
  }

  Future<void> _publish() async {
    final t = UiStrings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(adminApiProvider)
          .publishJob(widget.jobId, pdfDownloadEnabled: _pdfDownload);
      if (!mounted) return;
      ref.invalidate(publicLinkProvider(widget.jobId));
      ref.invalidate(jobQrProvider(widget.jobId));
      ref.invalidate(jobDocumentsProvider(widget.jobId));
      ref.invalidate(reportProvider(widget.jobId));
      ref.invalidate(cleanJobProvider(widget.jobId));
      ref.invalidate(cleanJobsProvider);
      ref.invalidate(cleanJobCountsProvider);
      ref.invalidate(publishChecklistProvider(widget.jobId));
      _toast(t(WorkshopAdminKeys.jobsPublished));
    } on Object catch (error) {
      ref.invalidate(publishChecklistProvider(widget.jobId));
      if (!mounted) return;
      if (error is AppFailure && error.code == 'TRANSLATION_REVIEW_REQUIRED') {
        await showTranslationIssuesDialog(context, error);
        return;
      }
      setState(() => _error = jobErrorCopy(t, error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _copyText(String text) async {
    final t = UiStrings.of(context);
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    _toast(t(WorkshopAdminKeys.linkCopied));
  }

  Future<void> _togglePdfDownload(bool enabled) async {
    final t = UiStrings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(adminApiProvider)
          .setPdfDownload(widget.jobId, enabled);
      if (!mounted) return;
      ref.invalidate(publicLinkProvider(widget.jobId));
      ref.invalidate(reportProvider(widget.jobId));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = jobErrorCopy(t, error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _rotateToken() async {
    final t = UiStrings.of(context);
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => WsSheet(
        title: t(WorkshopAdminKeys.jobsRotateToken),
        body: Text(
          t(WorkshopAdminKeys.jobsPublicLinkTitle),
          style: sheetContext.wsType.body.copyWith(color: WsPalette.ink),
        ),
        actions: Row(
          children: [
            Expanded(
              child: WsButton(
                label: t(WorkshopAdminKeys.cancel),
                variant: WsButtonVariant.ghost,
                onPressed: () => Navigator.of(sheetContext).pop(false),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: WsButton(
                key: const Key('publish-rotate-confirm'),
                label: t(WorkshopAdminKeys.jobsRotateToken),
                variant: WsButtonVariant.primary,
                onPressed: () => Navigator.of(sheetContext).pop(true),
              ),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(adminApiProvider).rotateJobToken(widget.jobId);
      if (!mounted) return;
      ref.invalidate(publicLinkProvider(widget.jobId));
      ref.invalidate(jobQrProvider(widget.jobId));
      _toast(t(WorkshopAdminKeys.jobsTokenRotated));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = jobErrorCopy(t, error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _unpublish() async {
    final t = UiStrings.of(context);
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ReasonSheet(
        title: t(WorkshopAdminKeys.jobsUnpublish),
        label: t(WorkshopAdminKeys.jobsUnpublishReason),
        confirmLabel: t(WorkshopAdminKeys.jobsUnpublish),
        fieldKey: const Key('publish-unpublish-reason-field'),
        submitKey: const Key('publish-unpublish-submit'),
      ),
    );
    if (reason == null || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(adminApiProvider).unpublishJob(widget.jobId, reason);
      if (!mounted) return;
      ref.invalidate(publicLinkProvider(widget.jobId));
      ref.invalidate(cleanJobProvider(widget.jobId));
      _toast(t(WorkshopAdminKeys.jobsLinkUnpublished));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = jobErrorCopy(t, error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _revoke() async {
    final t = UiStrings.of(context);
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ReasonSheet(
        title: t(WorkshopAdminKeys.jobsRevoke),
        label: t(WorkshopAdminKeys.jobsRevokeReason),
        confirmLabel: t(WorkshopAdminKeys.jobsRevoke),
        fieldKey: const Key('publish-revoke-reason-field'),
        submitKey: const Key('publish-revoke-submit'),
      ),
    );
    if (reason == null || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(adminApiProvider).revokeJob(widget.jobId, reason);
      if (!mounted) return;
      ref.invalidate(publicLinkProvider(widget.jobId));
      ref.invalidate(jobQrProvider(widget.jobId));
      ref.invalidate(cleanJobProvider(widget.jobId));
      _toast(t(WorkshopAdminKeys.linkRevoked));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = jobErrorCopy(t, error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _retryDocument(JobDocument document) async {
    final t = UiStrings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(adminApiProvider)
          .retryJobDocument(widget.jobId, document.documentTypeCode);
      if (!mounted) return;
      ref.invalidate(jobDocumentsProvider(widget.jobId));
      _toast(t(WorkshopAdminKeys.jobsDocumentRetried));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = jobErrorCopy(t, error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _openQrSheet() {
    final t = UiStrings.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => WsSheet(
        key: const Key('publish-qr-sheet'),
        title: t(WorkshopAdminKeys.jobsQrTitle),
        body: Consumer(
          builder: (sheetContext, sheetRef, _) {
            final sheetQr = sheetRef.watch(jobQrProvider(widget.jobId));
            return Center(
              child: _QrBox(
                qrAsync: sheetQr,
                size: 240,
                onRetry: () => sheetRef.invalidate(jobQrProvider(widget.jobId)),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final jobAsync = ref.watch(cleanJobProvider(widget.jobId));
    final checklistAsync = ref.watch(publishChecklistProvider(widget.jobId));
    final linkAsync = ref.watch(publicLinkProvider(widget.jobId));
    final qrAsync = ref.watch(jobQrProvider(widget.jobId));
    final docsAsync = ref.watch(jobDocumentsProvider(widget.jobId));
    final reportAsync = ref.watch(reportProvider(widget.jobId));
    final jobStatuses =
        ref.watch(statusesProvider('job')).value ?? const <ReferenceRecord>[];

    final job = jobAsync.value;
    final checklist = checklistAsync.value;
    final link = linkAsync.value;

    final primary = _resolvePrimary(t, job, checklist, link);
    final wide = MediaQuery.sizeOf(context).width >= WsBreakpoints.tablet;
    final showPhoneBar = !wide && job != null && primary != null;

    final scrollBody = RefreshIndicator(
      color: WsPalette.accent,
      backgroundColor: WsPalette.card,
      onRefresh: () async {
        _reload();
        try {
          await ref.read(cleanJobProvider(widget.jobId).future);
        } catch (_) {
          // Error renders inline.
        }
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: context.gutter.add(
              const EdgeInsetsDirectional.symmetric(vertical: 24),
            ),
            sliver: SliverToBoxAdapter(
              child: jobAsync.when(
                loading: () => const _PublishSkeleton(),
                error: (error, _) => WsError(
                  key: const Key('publish-load-error'),
                  message: jobErrorCopy(t, error),
                  retryLabel: t(WorkshopAdminKeys.retryAction),
                  onRetry: _reload,
                ),
                data: (loadedJob) => _PublishBody(
                  job: loadedJob,
                  checklistAsync: checklistAsync,
                  linkAsync: linkAsync,
                  qrAsync: qrAsync,
                  docsAsync: docsAsync,
                  reportAsync: reportAsync,
                  jobStatuses: jobStatuses,
                  primary: primary,
                  wide: wide,
                  busy: _busy,
                  consentBusy: _consentBusy,
                  pdfDownload: _pdfDownload,
                  error: _error,
                  onBack: _backToRecord,
                  onReload: _reload,
                  onGrantConsent: () => _grantConsent(loadedJob),
                  onPdfDownloadChanged: (v) => setState(() => _pdfDownload = v),
                  onCopyUrl: _copyText,
                  onToggleLinkPdf: _togglePdfDownload,
                  onOpenQr: _openQrSheet,
                  onRotate: _rotateToken,
                  onUnpublish: _unpublish,
                  onRevoke: _revoke,
                  onRetryDocument: _retryDocument,
                  onOpenReport: () => GoRouter.maybeOf(
                    context,
                  )?.go('/workshop/jobs/${widget.jobId}/report?from=publish'),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (!showPhoneBar) {
      return scrollBody;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: scrollBody),
        Container(
          key: const Key('publish-phone-bar'),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: 16,
            vertical: 10,
          ),
          decoration: const BoxDecoration(
            color: WsPalette.card,
            border: Border(top: BorderSide(color: WsPalette.border)),
            boxShadow: WsPalette.lift1,
          ),
          child: SizedBox(
            height: 52,
            child: WsButton(
              key: primary.key,
              label: primary.label,
              variant: WsButtonVariant.primary,
              loading: _busy,
              expand: true,
              onPressed: _busy ? null : primary.onPressed,
            ),
          ),
        ),
      ],
    );
  }

  _PublishPrimary? _resolvePrimary(
    UiStrings t,
    CleanJob? job,
    PublishChecklist? checklist,
    PublicLink? link,
  ) {
    if (job == null) return null;
    if (job.status == 'APPROVED') {
      final actions = checklist == null
          ? const <JobAction>[]
          : effectivePublishActions(job, checklist);
      final publishAction = jobActionFor(actions, const <String>[
        'publishChecklist',
        'publish',
        'publishJob',
      ]);
      final ready = checklist != null &&
          checklist.ready &&
          (publishAction == null ||
              !publishAction.requiresConsent ||
              checklist.consentGranted);
      return _PublishPrimary(
        key: const Key('jobs-publish-button'),
        label: t(WorkshopAdminKeys.jobsPublishTitle),
        onPressed: ready ? _publish : null,
      );
    }
    if (job.status == 'PUBLISHED' && (link?.publicUrl ?? '').isNotEmpty) {
      return _PublishPrimary(
        key: const Key('publish-copy-link-button'),
        label: t(WorkshopAdminKeys.jobsPublishCopyLink),
        onPressed: () => _copyText(link!.publicUrl!),
      );
    }
    return null;
  }
}

class _PublishPrimary {
  const _PublishPrimary({
    required this.key,
    required this.label,
    required this.onPressed,
  });

  final Key key;
  final String label;
  final VoidCallback? onPressed;
}

class _PublishBody extends ConsumerWidget {
  const _PublishBody({
    required this.job,
    required this.checklistAsync,
    required this.linkAsync,
    required this.qrAsync,
    required this.docsAsync,
    required this.reportAsync,
    required this.jobStatuses,
    required this.primary,
    required this.wide,
    required this.busy,
    required this.consentBusy,
    required this.pdfDownload,
    required this.error,
    required this.onBack,
    required this.onReload,
    required this.onGrantConsent,
    required this.onPdfDownloadChanged,
    required this.onCopyUrl,
    required this.onToggleLinkPdf,
    required this.onOpenQr,
    required this.onRotate,
    required this.onUnpublish,
    required this.onRevoke,
    required this.onRetryDocument,
    required this.onOpenReport,
  });

  final CleanJob job;
  final AsyncValue<PublishChecklist> checklistAsync;
  final AsyncValue<PublicLink> linkAsync;
  final AsyncValue<List<int>> qrAsync;
  final AsyncValue<List<JobDocument>> docsAsync;
  final AsyncValue<ReportAdmin> reportAsync;
  final List<ReferenceRecord> jobStatuses;
  final _PublishPrimary? primary;
  final bool wide;
  final bool busy;
  final bool consentBusy;
  final bool pdfDownload;
  final String? error;
  final VoidCallback onBack;
  final VoidCallback onReload;
  final VoidCallback onGrantConsent;
  final ValueChanged<bool> onPdfDownloadChanged;
  final ValueChanged<String> onCopyUrl;
  final ValueChanged<bool> onToggleLinkPdf;
  final VoidCallback onOpenQr;
  final VoidCallback onRotate;
  final VoidCallback onUnpublish;
  final VoidCallback onRevoke;
  final ValueChanged<JobDocument> onRetryDocument;
  final VoidCallback onOpenReport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final statusInfo = _resolveStatus(t, jobStatuses, job.status);
    final checklist = checklistAsync.value;
    final notApprovedOrPublished =
        job.status != 'APPROVED' && job.status != 'PUBLISHED';

    final mainColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _ReadinessSection(
          job: job,
          checklistAsync: checklistAsync,
          busy: busy,
          consentBusy: consentBusy,
          pdfDownload: pdfDownload,
          showPdfToggle: job.status == 'APPROVED',
          onGrantConsent: onGrantConsent,
          onPdfDownloadChanged: onPdfDownloadChanged,
        ),
        const SizedBox(height: 16),
        _PublicLinkSection(
          job: job,
          linkAsync: linkAsync,
          qrAsync: qrAsync,
          wide: wide,
          busy: busy,
          onCopyUrl: onCopyUrl,
          onTogglePdf: onToggleLinkPdf,
          onOpenQr: onOpenQr,
          onRotate: onRotate,
          onUnpublish: onUnpublish,
          onRevoke: onRevoke,
        ),
      ],
    );

    final sideColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _DocumentsSection(
          jobId: job.id,
          docsAsync: docsAsync,
          busy: busy,
          onRetry: onRetryDocument,
          onCopyUrl: onCopyUrl,
        ),
        const SizedBox(height: 16),
        _ReportSummarySection(
          jobId: job.id,
          reportAsync: reportAsync,
          onOpenReport: onOpenReport,
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _PublishHeader(
          job: job,
          statusLabel: statusInfo.label,
          statusTone: statusInfo.tone,
          wide: wide,
          primary: primary,
          busy: busy,
          onBack: onBack,
        ),
        if (error != null) ...[
          const SizedBox(height: 16),
          WsBanner(
            key: const Key('publish-error-banner'),
            message: error!,
            tone: WsTone.danger,
          ),
        ],
        if (notApprovedOrPublished) ...[
          const SizedBox(height: 16),
          WsBanner(
            key: const Key('publish-status-banner'),
            message: t(WorkshopAdminKeys.jobsNotEditable),
            tone: WsTone.warning,
          ),
        ] else if (job.status == 'APPROVED' &&
            checklist != null &&
            (!checklist.ready || !checklist.consentGranted)) ...[
          const SizedBox(height: 16),
          _BlockedBanner(
            checklist: checklist,
            consentBusy: consentBusy || busy || job.version == null,
            onGrantConsent: onGrantConsent,
          ),
        ],
        const SizedBox(height: 20),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 8, child: mainColumn),
              const SizedBox(width: 20),
              Expanded(flex: 4, child: sideColumn),
            ],
          )
        else ...[
          mainColumn,
          const SizedBox(height: 16),
          sideColumn,
        ],
      ],
    );
  }
}

class _PublishHeader extends StatelessWidget {
  const _PublishHeader({
    required this.job,
    required this.statusLabel,
    required this.statusTone,
    required this.wide,
    required this.primary,
    required this.busy,
    required this.onBack,
  });

  final CleanJob job;
  final String statusLabel;
  final WsTone statusTone;
  final bool wide;
  final _PublishPrimary? primary;
  final bool busy;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    final identity = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WsIconButton(
          key: const Key('publish-back'),
          icon: isRtl ? Icons.arrow_forward : Icons.arrow_back,
          semanticLabel: t(WorkshopAdminKeys.commonBack),
          onPressed: onBack,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  WsLtrText(
                    job.reference,
                    maxLines: 1,
                    overflow: TextOverflow.visible,
                    style: type.meta.copyWith(
                      color: WsPalette.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  WsPill(label: statusLabel, tone: statusTone),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                t(WorkshopAdminKeys.jobsPublishTitle),
                style: type.page.copyWith(color: WsPalette.ink),
              ),
            ],
          ),
        ),
      ],
    );

    if (!wide || primary == null) {
      return identity;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: identity),
        const SizedBox(width: 16),
        WsButton(
          key: primary!.key,
          label: primary!.label,
          variant: WsButtonVariant.primary,
          loading: busy,
          onPressed: busy ? null : primary!.onPressed,
        ),
      ],
    );
  }
}

class _BlockedBanner extends StatelessWidget {
  const _BlockedBanner({
    required this.checklist,
    required this.consentBusy,
    required this.onGrantConsent,
  });

  final PublishChecklist checklist;
  final bool consentBusy;
  final VoidCallback onGrantConsent;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final failed = checklist.items
        .where((item) => !item.passed)
        .map((item) => _localizedText(context, en: item.messageEn, ar: item.messageAr))
        .where((msg) => msg.trim().isNotEmpty)
        .toList(growable: false);
    final reasons = <String>[
      if (!checklist.consentGranted) t(WorkshopAdminKeys.consentNotGranted),
      ...failed,
    ];
    final body = reasons.isEmpty
        ? t(WorkshopAdminKeys.jobsPublishBlocked)
        : '${t(WorkshopAdminKeys.jobsPublishBlocked)} ${reasons.join(' · ')}';

    return WsBanner(
      key: const Key('publish-blocked-banner'),
      message: body,
      tone: WsTone.danger,
      actionLabel: !checklist.consentGranted
          ? t(WorkshopAdminKeys.jobsConsentGrant)
          : null,
      onAction: !checklist.consentGranted && !consentBusy
          ? onGrantConsent
          : null,
    );
  }
}

class _ReadinessSection extends ConsumerWidget {
  const _ReadinessSection({
    required this.job,
    required this.checklistAsync,
    required this.busy,
    required this.consentBusy,
    required this.pdfDownload,
    required this.showPdfToggle,
    required this.onGrantConsent,
    required this.onPdfDownloadChanged,
  });

  final CleanJob job;
  final AsyncValue<PublishChecklist> checklistAsync;
  final bool busy;
  final bool consentBusy;
  final bool pdfDownload;
  final bool showPdfToggle;
  final VoidCallback onGrantConsent;
  final ValueChanged<bool> onPdfDownloadChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final locale = Localizations.localeOf(context).toString();
    final type = context.wsType;

    return checklistAsync.when(
      loading: () => const WsSkeleton(lines: 4),
      error: (error, _) => WsError(
        message: jobErrorCopy(t, error),
        retryLabel: t(WorkshopAdminKeys.retryAction),
        onRetry: () => ref.invalidate(publishChecklistProvider(job.id)),
      ),
      data: (checklist) {
        final assessed = t(WorkshopAdminKeys.jobsRecordAssessed)
            .replaceAll(
              '{assessed}',
              wsCompactNumber(checklist.itemsAssessed, locale: locale),
            )
            .replaceAll(
              '{total}',
              wsCompactNumber(checklist.itemsTotal, locale: locale),
            );
        return WsSurface(
          key: const Key('publish-checklist-surface'),
          header: WsSectionHeader(
            title: t(WorkshopAdminKeys.checklist),
            subtitle: assessed,
          ),
          trailing: WsPill(
            key: const Key('publish-ready-pill'),
            label: checklist.ready
                ? t(WorkshopAdminKeys.jobsPublishReady)
                : t(WorkshopAdminKeys.jobsChecklistNotReady),
            tone: checklist.ready ? WsTone.success : WsTone.danger,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (checklist.score != null)
                    WsPill(
                      label: t(WorkshopAdminKeys.jobsRecordScore).replaceAll(
                        '{score}',
                        '${checklist.score!.round()}',
                      ),
                      tone: WsTone.neutral,
                    ),
                  if ((checklist.gradeCode ?? '').trim().isNotEmpty)
                    WsPill(
                      label: wsLtr(checklist.gradeCode!),
                      tone: WsTone.info,
                    ),
                  WsPill(
                    label: checklist.consentGranted
                        ? t(WorkshopAdminKeys.consentGranted)
                        : t(WorkshopAdminKeys.consentNotGranted),
                    tone: checklist.consentGranted
                        ? WsTone.success
                        : WsTone.warning,
                  ),
                  if (checklist.safetyCapApplied)
                    WsPill(
                      label: checklist.safetyCapReason ??
                          t(WorkshopAdminKeys.jobsSafetyCapApplied),
                      tone: WsTone.warning,
                    ),
                ],
              ),
              if (showPdfToggle) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t(WorkshopAdminKeys.pdfDownload),
                        style: type.body.copyWith(color: WsPalette.ink),
                      ),
                    ),
                    Switch.adaptive(
                      key: const Key('publish-pdf-switch'),
                      value: pdfDownload,
                      activeThumbColor: WsPalette.accent,
                      onChanged: busy ? null : onPdfDownloadChanged,
                    ),
                  ],
                ),
              ],
              if (checklist.items.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(height: 1, color: WsPalette.border),
                for (var i = 0; i < checklist.items.length; i++)
                  _ChecklistItemRow(
                    item: checklist.items[i],
                    showDivider: i < checklist.items.length - 1,
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ChecklistItemRow extends StatelessWidget {
  const _ChecklistItemRow({required this.item, required this.showDivider});

  final ChecklistEntry item;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final text = _localizedText(
      context,
      en: item.messageEn,
      ar: item.messageAr,
    );
    return WsRowTile(
      key: Key('jobs-checklist-${item.code}'),
      showDivider: showDivider,
      leading: Icon(
        item.passed ? Icons.check_circle_outline : Icons.cancel_outlined,
        size: 20,
        color: item.passed ? WsPalette.success : WsPalette.danger,
      ),
      title: Text(text),
    );
  }
}

class _PublicLinkSection extends ConsumerWidget {
  const _PublicLinkSection({
    required this.job,
    required this.linkAsync,
    required this.qrAsync,
    required this.wide,
    required this.busy,
    required this.onCopyUrl,
    required this.onTogglePdf,
    required this.onOpenQr,
    required this.onRotate,
    required this.onUnpublish,
    required this.onRevoke,
  });

  final CleanJob job;
  final AsyncValue<PublicLink> linkAsync;
  final AsyncValue<List<int>> qrAsync;
  final bool wide;
  final bool busy;
  final ValueChanged<String> onCopyUrl;
  final ValueChanged<bool> onTogglePdf;
  final VoidCallback onOpenQr;
  final VoidCallback onRotate;
  final VoidCallback onUnpublish;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final pubStatuses =
        ref.watch(statusesProvider('publication')).value ??
        const <ReferenceRecord>[];

    if (job.status == 'APPROVED' && !linkAsync.hasValue) {
      return WsSurface(
        key: const Key('publish-link-surface'),
        header: WsSectionHeader(title: t(WorkshopAdminKeys.jobsPublicLinkTitle)),
        child: Text(
          t(WorkshopAdminKeys.jobsDocsGeneratedAfterPublish),
          style: type.body.copyWith(color: WsPalette.muted),
        ),
      );
    }

    return linkAsync.when(
      loading: () => const WsSkeleton(lines: 4),
      error: (error, _) => WsError(
        message: jobErrorCopy(t, error),
        retryLabel: t(WorkshopAdminKeys.retryAction),
        onRetry: () => ref.invalidate(publicLinkProvider(job.id)),
      ),
      data: (link) {
        final active = link.status == 'ACTIVE';
        final revoked = link.status == 'REVOKED';
        final statusInfo = _resolveStatus(t, pubStatuses, link.status);
        final qrSize = wide ? 200.0 : 160.0;
        final qrBytes = qrAsync.value;
        final url = link.publicUrl;

        return WsSurface(
          key: const Key('publish-link-surface'),
          header: WsSectionHeader(
            title: t(WorkshopAdminKeys.jobsPublicLinkTitle),
          ),
          trailing: WsPill(
            key: const Key('publish-link-status-pill'),
            label: statusInfo.label,
            tone: statusInfo.tone,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if ((url ?? '').isNotEmpty) ...[
                Container(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 8, 10),
                  decoration: BoxDecoration(
                    color: WsPalette.sunken,
                    borderRadius: BorderRadius.circular(WsShape.control),
                    border: Border.all(color: WsPalette.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: SelectableText(
                          url!,
                          textDirection: TextDirection.ltr,
                          style: type.bodyStrong.copyWith(color: WsPalette.ink),
                        ),
                      ),
                      WsIconButton(
                        key: const Key('publish-url-copy'),
                        icon: Icons.copy_outlined,
                        semanticLabel: t(WorkshopAdminKeys.copyLink),
                        onPressed: busy ? null : () => onCopyUrl(url),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              if (revoked || link.status == 'EXPIRED') ...[
                if ((link.revocationReason ?? '').trim().isNotEmpty)
                  _FactLine(
                    label: t(WorkshopAdminKeys.jobsRevocationReason),
                    value: link.revocationReason!,
                  ),
                if (link.revokedAt != null)
                  _FactLine(
                    label: t(WorkshopAdminKeys.jobsRevokedAt),
                    value: wsRelativeTime(
                      DateTime.tryParse(link.revokedAt!),
                      minutes: t(WorkshopAdminKeys.dashAgoMinutes),
                      hours: t(WorkshopAdminKeys.dashAgoHours),
                      days: t(WorkshopAdminKeys.dashAgoDays),
                    ),
                  ),
                const SizedBox(height: 8),
              ],
              Center(
                child: _QrBox(
                  qrAsync: qrAsync,
                  size: qrSize,
                  onTap: qrBytes != null && qrBytes.isNotEmpty ? onOpenQr : null,
                  onRetry: () => ref.invalidate(jobQrProvider(job.id)),
                ),
              ),
              if (qrBytes != null && qrBytes.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    Text(
                      t(WorkshopAdminKeys.jobsPublishScanHint),
                      style: type.meta.copyWith(color: WsPalette.muted),
                    ),
                    WsButton(
                      key: const Key('publish-open-qr-button'),
                      label: t(WorkshopAdminKeys.jobsPublishOpenQr),
                      variant: WsButtonVariant.ghost,
                      onPressed: onOpenQr,
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              if (active) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t(WorkshopAdminKeys.pdfDownload),
                        style: type.body.copyWith(color: WsPalette.ink),
                      ),
                    ),
                    Switch.adaptive(
                      key: const Key('publish-link-pdf-switch'),
                      value: link.pdfDownloadEnabled,
                      activeThumbColor: WsPalette.accent,
                      onChanged: busy ? null : onTogglePdf,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (active || revoked || link.status == 'EXPIRED')
                    WsButton(
                      key: const Key('publish-rotate-button'),
                      label: t(WorkshopAdminKeys.jobsRotateToken),
                      variant: WsButtonVariant.tonal,
                      onPressed: busy ? null : onRotate,
                    ),
                  if (active)
                    WsButton(
                      key: const Key('publish-unpublish-button'),
                      label: t(WorkshopAdminKeys.jobsUnpublish),
                      variant: WsButtonVariant.ghost,
                      onPressed: busy ? null : onUnpublish,
                    ),
                  if (!revoked)
                    WsButton(
                      key: const Key('publish-revoke-button'),
                      label: t(WorkshopAdminKeys.jobsRevoke),
                      variant: WsButtonVariant.dangerTonal,
                      onPressed: busy ? null : onRevoke,
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DocumentsSection extends ConsumerWidget {
  const _DocumentsSection({
    required this.jobId,
    required this.docsAsync,
    required this.busy,
    required this.onRetry,
    required this.onCopyUrl,
  });

  final String jobId;
  final AsyncValue<List<JobDocument>> docsAsync;
  final bool busy;
  final ValueChanged<JobDocument> onRetry;
  final ValueChanged<String> onCopyUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final docStatuses =
        ref.watch(statusesProvider('document')).value ??
        const <ReferenceRecord>[];
    final languages = ref.watch(workshopLanguagesProvider).asData?.value;

    return WsSurface(
      key: const Key('publish-documents-surface'),
      header: WsSectionHeader(title: t(WorkshopAdminKeys.jobsPublishDocuments)),
      child: docsAsync.when(
        loading: () => const WsSkeleton(lines: 3, card: false),
        error: (error, _) => WsError(
          message: jobErrorCopy(t, error),
          retryLabel: t(WorkshopAdminKeys.retryAction),
          onRetry: () => ref.invalidate(jobDocumentsProvider(jobId)),
        ),
        data: (items) {
          if (items.isEmpty) {
            return WsEmpty(
              title: t(WorkshopAdminKeys.jobsDocumentsEmpty),
              body: t(WorkshopAdminKeys.jobsDocsGeneratedAfterPublish),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < items.length; i++)
                _PublishDocumentRow(
                  document: items[i],
                  docStatuses: docStatuses,
                  languageLabel:
                      resolvedLanguageLabel(languages, items[i].language) ??
                      items[i].language.toUpperCase(),
                  busy: busy,
                  showDivider: i < items.length - 1,
                  onRetry: () => onRetry(items[i]),
                  onCopyUrl: items[i].downloadUrl == null
                      ? null
                      : () => onCopyUrl(items[i].downloadUrl!),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _PublishDocumentRow extends StatelessWidget {
  const _PublishDocumentRow({
    required this.document,
    required this.docStatuses,
    required this.languageLabel,
    required this.busy,
    required this.showDivider,
    required this.onRetry,
    this.onCopyUrl,
  });

  final JobDocument document;
  final List<ReferenceRecord> docStatuses;
  final String languageLabel;
  final bool busy;
  final bool showDivider;
  final VoidCallback onRetry;
  final VoidCallback? onCopyUrl;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final statusInfo = _resolveStatus(t, docStatuses, document.status);
    final name = _localizedText(
      context,
      en: document.nameEn,
      ar: document.nameAr,
    );
    final sizeText = document.bytes == null
        ? t(WorkshopAdminKeys.commonNotAvailable)
        : wsBytes(document.bytes!);
    final relTime = document.generatedAt == null
        ? null
        : wsRelativeTime(
            DateTime.tryParse(document.generatedAt!),
            minutes: t(WorkshopAdminKeys.dashAgoMinutes),
            hours: t(WorkshopAdminKeys.dashAgoHours),
            days: t(WorkshopAdminKeys.dashAgoDays),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        WsRowTile(
          showDivider: false,
          title: Text(
            name.isEmpty ? t(WorkshopAdminKeys.commonNotAvailable) : name,
          ),
          subtitle: Text(
            wsMetaLine([languageLabel, sizeText, relTime]),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: WsPill(
            key: Key('jobs-document-status-${document.id}'),
            label: statusInfo.label,
            tone: statusInfo.tone,
          ),
        ),
        if (document.status == 'GENERATING') ...[
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(WsShape.pill),
            child: const LinearProgressIndicator(
              minHeight: 4,
              color: WsPalette.accent,
              backgroundColor: WsPalette.track,
            ),
          ),
        ],
        if ((document.error ?? '').trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            document.error!,
            style: type.meta.copyWith(color: WsPalette.danger),
          ),
        ],
        if (document.status == 'FAILED' || onCopyUrl != null) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (document.status == 'FAILED')
                WsButton(
                  key: Key('jobs-retry-document-${document.id}'),
                  label: t(WorkshopAdminKeys.jobsPublishRetryDocument),
                  variant: WsButtonVariant.tonal,
                  onPressed: busy ? null : onRetry,
                ),
              if (onCopyUrl != null)
                WsButton(
                  key: Key('jobs-copy-document-${document.id}'),
                  label: t(WorkshopAdminKeys.copyLink),
                  variant: WsButtonVariant.ghost,
                  onPressed: busy ? null : onCopyUrl,
                ),
            ],
          ),
        ],
        if (showDivider) ...[
          const SizedBox(height: 12),
          Container(height: 1, color: WsPalette.border),
        ],
      ],
    );
  }
}

class _ReportSummarySection extends ConsumerWidget {
  const _ReportSummarySection({
    required this.jobId,
    required this.reportAsync,
    required this.onOpenReport,
  });

  final String jobId;
  final AsyncValue<ReportAdmin> reportAsync;
  final VoidCallback onOpenReport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final pubStatuses =
        ref.watch(statusesProvider('publication')).value ??
        const <ReferenceRecord>[];

    return WsSurface(
      key: const Key('publish-report-surface'),
      header: WsSectionHeader(title: t(WorkshopAdminKeys.reportTitle)),
      child: reportAsync.when(
        loading: () => const WsSkeleton(lines: 3, card: false),
        error: (_, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              t(WorkshopAdminKeys.commonNotAvailable),
              style: type.body.copyWith(color: WsPalette.muted),
            ),
            const SizedBox(height: 12),
            WsButton(
              key: const Key('publish-open-report'),
              label: t(WorkshopAdminKeys.jobsPublishOpenReport),
              variant: WsButtonVariant.tonal,
              expand: true,
              onPressed: onOpenReport,
            ),
          ],
        ),
        data: (report) {
          final linkInfo = _resolveStatus(t, pubStatuses, report.linkState);
          final genLabel = _generationStatusLabel(t, report.generationStatus);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _FactLine(
                label: t(WorkshopAdminKeys.reportVersionLabel),
                value: wsLtr('v${report.version}'),
              ),
              _FactLine(
                label: t(WorkshopAdminKeys.status),
                value: genLabel,
              ),
              _FactLine(
                label: t(WorkshopAdminKeys.pdfDownload),
                value: report.pdfReady
                    ? t(WorkshopAdminKeys.commonYes)
                    : t(WorkshopAdminKeys.commonNo),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        t(WorkshopAdminKeys.jobsPublicationStatus),
                        style: type.meta.copyWith(color: WsPalette.muted),
                      ),
                    ),
                    const SizedBox(width: 8),
                    WsPill(
                      key: const Key('publish-report-link-pill'),
                      label: linkInfo.label,
                      tone: linkInfo.tone,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              WsButton(
                key: const Key('publish-open-report'),
                label: t(WorkshopAdminKeys.jobsPublishOpenReport),
                variant: WsButtonVariant.tonal,
                expand: true,
                onPressed: onOpenReport,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FactLine extends StatelessWidget {
  const _FactLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: type.meta.copyWith(color: WsPalette.muted)),
          ),
          const SizedBox(width: 8),
          Text(value, style: type.bodyStrong.copyWith(color: WsPalette.ink)),
        ],
      ),
    );
  }
}

class _PublishSkeleton extends StatelessWidget {
  const _PublishSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        WsSkeleton(lines: 2),
        SizedBox(height: 16),
        WsSkeleton(lines: 4),
        SizedBox(height: 16),
        WsSkeleton(lines: 4),
      ],
    );
  }
}

class _ReasonSheet extends StatefulWidget {
  const _ReasonSheet({
    required this.title,
    required this.label,
    required this.confirmLabel,
    required this.fieldKey,
    required this.submitKey,
  });

  final String title;
  final String label;
  final String confirmLabel;
  final Key fieldKey;
  final Key submitKey;

  @override
  State<_ReasonSheet> createState() => _ReasonSheetState();
}

class _ReasonSheetState extends State<_ReasonSheet> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _missing = false;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: WsSheet(
        title: widget.title,
        body: WsField(
          key: widget.fieldKey,
          controller: _controller,
          focusNode: _focusNode,
          label: widget.label,
          errorText: _missing ? t(WorkshopAdminKeys.commonReasonRequired) : null,
          onChanged: (_) {
            if (_missing) {
              setState(() => _missing = false);
            }
          },
        ),
        actions: Row(
          children: [
            Expanded(
              child: WsButton(
                label: t(WorkshopAdminKeys.cancel),
                variant: WsButtonVariant.ghost,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: WsButton(
                key: widget.submitKey,
                label: widget.confirmLabel,
                variant: WsButtonVariant.danger,
                onPressed: () {
                  final text = _controller.text.trim();
                  if (text.isEmpty) {
                    setState(() => _missing = true);
                    _focusNode.requestFocus();
                    return;
                  }
                  Navigator.of(context).pop(text);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

({String label, WsTone tone}) _resolveStatus(
  UiStrings t,
  List<ReferenceRecord> statuses,
  String code,
) {
  final record = referenceRecordFor(statuses, code);
  if (record != null) {
    final label = referenceLabelFor(record, strings: t) ??
        humanizeReferenceCode(record.code);
    return (label: label, tone: wsToneFromString(record.tone));
  }
  return (label: humanizeReferenceCode(code), tone: WsTone.neutral);
}

String _generationStatusLabel(UiStrings t, String code) {
  return switch (code.trim().toUpperCase()) {
    'READY' => t(WorkshopAdminKeys.jobsReportStatusReady),
    'PENDING' || 'GENERATING' => t(WorkshopAdminKeys.jobsReportStatusPending),
    'FAILED' => t(WorkshopAdminKeys.jobsReportStatusFailed),
    _ => code,
  };
}

class _QrBox extends StatelessWidget {
  const _QrBox({
    required this.qrAsync,
    required this.size,
    required this.onRetry,
    this.onTap,
  });

  final AsyncValue<List<int>> qrAsync;
  final double size;
  final VoidCallback onRetry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return qrAsync.when(
      loading: () => SizedBox(
        width: size,
        height: size,
        child: const WsSkeleton(lines: 3),
      ),
      error: (_, _) => _QrPlaceholder(size: size, onRetry: onRetry),
      data: (bytes) {
        if (bytes.isEmpty) {
          return _QrPlaceholder(size: size, onRetry: onRetry);
        }
        return InkWell(
          borderRadius: BorderRadius.circular(WsShape.control),
          onTap: onTap,
          child: Container(
            width: size,
            height: size,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: WsPalette.card,
              borderRadius: BorderRadius.circular(WsShape.control),
              border: Border.all(color: WsPalette.border),
            ),
            child: Image.memory(
              bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
              fit: BoxFit.contain,
              semanticLabel: t(WorkshopAdminKeys.jobsQrTitle),
              frameBuilder: (context, child, frame, _) {
                if (frame == null) return child;
                return KeyedSubtree(
                  key: const Key('publish-qr-preview'),
                  child: child,
                );
              },
              errorBuilder: (_, _, _) => KeyedSubtree(
                key: const Key('publish-qr-placeholder'),
                child: _QrPlaceholderContent(onRetry: onRetry),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _QrPlaceholder extends StatelessWidget {
  const _QrPlaceholder({required this.size, required this.onRetry});

  final double size;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('publish-qr-placeholder'),
      width: size,
      height: size,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: WsPalette.sunken,
        borderRadius: BorderRadius.circular(WsShape.control),
        border: Border.all(color: WsPalette.border),
      ),
      child: _QrPlaceholderContent(onRetry: onRetry),
    );
  }
}

class _QrPlaceholderContent extends StatelessWidget {
  const _QrPlaceholderContent({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.qr_code_2_outlined, size: 36, color: WsPalette.muted),
        const SizedBox(height: 8),
        Text(
          t(WorkshopAdminKeys.jobsQrUnavailable),
          textAlign: TextAlign.center,
          style: context.wsType.meta.copyWith(color: WsPalette.muted),
        ),
        const SizedBox(height: 8),
        WsButton(
          key: const Key('publish-qr-retry'),
          label: t(WorkshopAdminKeys.retryAction),
          variant: WsButtonVariant.tonal,
          onPressed: onRetry,
        ),
      ],
    );
  }
}

String _localizedText(
  BuildContext context, {
  required String en,
  required String ar,
}) {
  final isAr = Localizations.localeOf(context).languageCode == 'ar';
  if (isAr && ar.trim().isNotEmpty) return ar;
  return en.trim().isNotEmpty ? en : ar;
}
