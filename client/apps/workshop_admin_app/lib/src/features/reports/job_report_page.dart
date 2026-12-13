import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/job_error_copy.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/features/reports/report_language_options.dart';
import 'package:workshop_admin_app/src/features/reports/report_preview.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/report_pdf_saver.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

/// Workshop Admin Report Workspace ("The Bench") — renders inside
/// [WorkshopAdminShell] at `/workshop/jobs/:id/report`.
class JobReportPage extends ConsumerStatefulWidget {
  const JobReportPage({
    required this.jobId,
    this.returnTo,
    this.onSavePdf,
    super.key,
  });

  final String jobId;
  final String? returnTo;
  final Future<String> Function(List<int> bytes)? onSavePdf;

  @override
  ConsumerState<JobReportPage> createState() => _JobReportPageState();
}

class _JobReportPageState extends ConsumerState<JobReportPage> {
  bool _busy = false;
  String? _error;

  void _back() {
    final router = GoRouter.maybeOf(context);
    if (widget.returnTo == 'publish' && router != null) {
      router.go('/workshop/jobs/${widget.jobId}/publish');
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    if (router != null) {
      router.go('/workshop/jobs/${widget.jobId}');
    }
  }

  void _goToPublish() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go('/workshop/jobs/${widget.jobId}/publish');
    }
  }

  void _reload() {
    setState(() => _error = null);
    ref.invalidate(cleanJobProvider(widget.jobId));
    ref.invalidate(reportProvider(widget.jobId));
    ref.invalidate(reportDeliveriesProvider(widget.jobId));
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

  Future<void> _downloadPdf() async {
    final t = UiStrings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final bytes = await ref.read(adminApiProvider).reportPdf(widget.jobId);
      final path = await (widget.onSavePdf ?? saveReportPdf)(bytes);
      if (!mounted) return;
      _toast('${t(WorkshopAdminKeys.pdfBytesSaved)}: $path');
    } on Object catch (error) {
      if (!mounted) return;
      final msg = jobErrorCopy(t, error);
      setState(() => _error = msg);
      _toast(msg);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _retryGeneration() async {
    final t = UiStrings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(adminApiProvider).retryReport(widget.jobId);
      if (!mounted) return;
      ref.invalidate(reportProvider(widget.jobId));
      ref.invalidate(jobDocumentsProvider(widget.jobId));
      ref.invalidate(cleanJobProvider(widget.jobId));
      _toast(t(WorkshopAdminKeys.reportStatus));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = jobErrorCopy(t, error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _openSendSheet(ReportAdmin report) async {
    final t = UiStrings.of(context);
    final serverChannels = ref.read(deliveryChannelsProvider).asData?.value;
    final channelCodes = <String>[
      for (final option in serverChannels ?? const <DeliveryChannelOption>[])
        if (option.available && option.channel.trim().isNotEmpty)
          option.channel.trim(),
    ];
    if (channelCodes.isEmpty) channelCodes.add('EMAIL');

    List<WorkshopLanguage>? registry;
    try {
      registry = await ref.read(workshopLanguagesProvider.future);
    } on Object {
      registry = null;
    }
    if (!mounted) return;

    final manifest = ref
        .read(languageSelectionProvider(adminUiMessageClient))
        .manifest;
    final preferred = (report.preferredLanguage ?? '').trim();
    final languageOptions = reportLanguageOptions(
      registry,
      preferred: preferred,
      manifest: manifest,
    );
    final initialLang = reportDeliveryLanguage(
      languageOptions,
      preferred: preferred,
    );

    DeliveryReadiness? readiness;
    try {
      readiness = await ref
          .read(deliveryJobReadinessProvider(widget.jobId).future);
    } on Object {
      readiness = null;
    }
    if (!mounted) return;

    final selection = await showModalBottomSheet<({String channel, String language})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SendDeliverySheet(
        channels: channelCodes,
        languages: languageOptions,
        initialChannel: channelCodes.first,
        initialLanguage: initialLang,
        allowlistEnforced: readiness?.allowlistEnforced ?? false,
        emailRecipientAllowed: readiness?.emailRecipientAllowed,
        phoneRecipientAllowed: readiness?.phoneRecipientAllowed,
        emailRecipientCount: readiness?.emailRecipientCount ?? 0,
        phoneRecipientCount: readiness?.phoneRecipientCount ?? 0,
      ),
    );
    if (selection == null || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(adminApiProvider).sendDelivery(
        widget.jobId,
        channel: selection.channel,
        language: selection.language,
        idempotencyKey: 'admin-send-${DateTime.now().microsecondsSinceEpoch}',
      );
      if (!mounted) return;
      ref.invalidate(reportDeliveriesProvider(widget.jobId));
      _toast(t(WorkshopAdminKeys.deliveryQueued));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = jobErrorCopy(t, error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _retryDelivery(ReportDelivery item) async {
    final t = UiStrings.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(adminApiProvider).retryDelivery(
        widget.jobId,
        item.id,
        idempotencyKey:
            'admin-retry-${item.id}-${DateTime.now().microsecondsSinceEpoch}',
      );
      if (!mounted) return;
      ref.invalidate(reportDeliveriesProvider(widget.jobId));
      _toast(t(WorkshopAdminKeys.deliveryQueued));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = jobErrorCopy(t, error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final jobAsync = ref.watch(cleanJobProvider(widget.jobId));
    final reportAsync = ref.watch(reportProvider(widget.jobId));
    final deliveriesAsync = ref.watch(reportDeliveriesProvider(widget.jobId));
    final jobStatuses =
        ref.watch(statusesProvider('job')).value ?? const <ReferenceRecord>[];
    ref.watch(deliveryChannelsProvider);

    final job = jobAsync.value;
    final report = reportAsync.value;
    final primary = _resolvePrimary(t, report);
    final wide = MediaQuery.sizeOf(context).width >= WsBreakpoints.tablet;
    final showPhoneBar = !wide && report != null && primary != null;

    final scrollBody = RefreshIndicator(
      color: WsPalette.accent,
      backgroundColor: WsPalette.card,
      onRefresh: () async {
        _reload();
        try {
          await ref.read(reportProvider(widget.jobId).future);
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
              child: reportAsync.when(
                loading: () => const _ReportSkeleton(),
                error: (error, _) {
                  final notFound =
                      error is AppFailure && error.statusCode == 404;
                  if (notFound) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ReportHeader(
                          reference: job?.reference ?? '',
                          jobStatus: job?.status ?? '',
                          jobStatuses: jobStatuses,
                          wide: wide,
                          primary: null,
                          busy: _busy,
                          onBack: _back,
                        ),
                        const SizedBox(height: 16),
                        WsEmpty(
                          key: const Key('report-not-ready-empty'),
                          title: t(WorkshopAdminKeys.reportUnavailable),
                          action: WsButton(
                            label: t(WorkshopAdminKeys.commonBack),
                            variant: WsButtonVariant.tonal,
                            onPressed: _back,
                          ),
                        ),
                      ],
                    );
                  }
                  return WsError(
                    key: const Key('report-load-error'),
                    message: jobErrorCopy(t, error),
                    retryLabel: t(WorkshopAdminKeys.retryAction),
                    onRetry: _reload,
                  );
                },
                data: (loadedReport) => _ReportBody(
                  job: job,
                  report: loadedReport,
                  deliveriesAsync: deliveriesAsync,
                  jobStatuses: jobStatuses,
                  primary: primary,
                  wide: wide,
                  busy: _busy,
                  error: _error,
                  onBack: _back,
                  onManageLink: _goToPublish,
                  onDownloadPdf: _downloadPdf,
                  onRetryGeneration: _retryGeneration,
                  onSend: () => _openSendSheet(loadedReport),
                  onRetryDelivery: _retryDelivery,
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
          key: const Key('report-phone-bar'),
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

  _ReportPrimary? _resolvePrimary(UiStrings t, ReportAdmin? report) {
    if (report == null) return null;
    if (report.pdfReady) {
      return _ReportPrimary(
        key: const Key('report-download-pdf'),
        label: t(WorkshopAdminKeys.downloadPdf),
        onPressed: _downloadPdf,
      );
    }
    if (report.generationStatus.trim().toUpperCase() == 'FAILED') {
      return _ReportPrimary(
        key: const Key('report-retry-generation'),
        label: t(WorkshopAdminKeys.jobsReportRetryGeneration),
        onPressed: _retryGeneration,
      );
    }
    return null;
  }
}

class _ReportPrimary {
  const _ReportPrimary({
    required this.key,
    required this.label,
    required this.onPressed,
  });

  final Key key;
  final String label;
  final VoidCallback onPressed;
}

class _ReportBody extends ConsumerWidget {
  const _ReportBody({
    required this.job,
    required this.report,
    required this.deliveriesAsync,
    required this.jobStatuses,
    required this.primary,
    required this.wide,
    required this.busy,
    required this.error,
    required this.onBack,
    required this.onManageLink,
    required this.onDownloadPdf,
    required this.onRetryGeneration,
    required this.onSend,
    required this.onRetryDelivery,
  });

  final CleanJob? job;
  final ReportAdmin report;
  final AsyncValue<List<ReportDelivery>> deliveriesAsync;
  final List<ReferenceRecord> jobStatuses;
  final _ReportPrimary? primary;
  final bool wide;
  final bool busy;
  final String? error;
  final VoidCallback onBack;
  final VoidCallback onManageLink;
  final VoidCallback onDownloadPdf;
  final VoidCallback onRetryGeneration;
  final VoidCallback onSend;
  final ValueChanged<ReportDelivery> onRetryDelivery;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final languages = ref.watch(workshopLanguagesProvider).asData?.value;
    final genCode = report.generationStatus.trim().toUpperCase();
    final isFailed = genCode == 'FAILED';
    final isGenerating =
        !report.pdfReady && !isFailed && (genCode == 'PENDING' || genCode == 'GENERATING' || !report.reportReady);

    final previewCard = ReportPreviewCard(
      report: report,
      languages: languages,
      busy: busy,
      onDownloadPdf: onDownloadPdf,
    );
    final statusCard = _StatusCard(
      report: report,
      busy: busy,
      onManageLink: onManageLink,
      onRetryGeneration: onRetryGeneration,
    );
    final pdfCard = _PdfCard(
      report: report,
    );
    final languageCard = _LanguageCard(
      report: report,
      languages: languages,
    );
    final deliveriesCard = _DeliveriesCard(
      jobId: report.jobId,
      deliveriesAsync: deliveriesAsync,
      languages: languages,
      busy: busy,
      onSend: onSend,
      onRetryDelivery: onRetryDelivery,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _ReportHeader(
          reference: job?.reference ?? report.reportNumber,
          jobStatus: job?.status ?? '',
          jobStatuses: jobStatuses,
          wide: wide,
          primary: primary,
          busy: busy,
          onBack: onBack,
        ),
        if (error != null) ...[
          const SizedBox(height: 16),
          WsBanner(
            key: const Key('report-error-banner'),
            message: error!,
            tone: WsTone.danger,
          ),
        ],
        if (isGenerating) ...[
          const SizedBox(height: 16),
          WsBanner(
            key: const Key('report-generating-banner'),
            message: t(WorkshopAdminKeys.jobsReportStatusPending),
            tone: WsTone.info,
          ),
        ],
        const SizedBox(height: 20),
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 8, child: previewCard),
              const SizedBox(width: 20),
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    statusCard,
                    const SizedBox(height: 16),
                    pdfCard,
                    const SizedBox(height: 16),
                    languageCard,
                    const SizedBox(height: 16),
                    deliveriesCard,
                  ],
                ),
              ),
            ],
          )
        else ...[
          previewCard,
          const SizedBox(height: 16),
          statusCard,
          const SizedBox(height: 16),
          pdfCard,
          const SizedBox(height: 16),
          languageCard,
          const SizedBox(height: 16),
          deliveriesCard,
        ],
      ],
    );
  }
}

class _ReportHeader extends StatelessWidget {
  const _ReportHeader({
    required this.reference,
    required this.jobStatus,
    required this.jobStatuses,
    required this.wide,
    required this.primary,
    required this.busy,
    required this.onBack,
  });

  final String reference;
  final String jobStatus;
  final List<ReferenceRecord> jobStatuses;
  final bool wide;
  final _ReportPrimary? primary;
  final bool busy;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final statusInfo = jobStatus.isEmpty
        ? null
        : _resolveStatus(t, jobStatuses, jobStatus);

    final identity = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        WsIconButton(
          key: const Key('report-back'),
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
                  if (reference.isNotEmpty)
                    WsLtrText(
                      reference,
                      maxLines: 1,
                      overflow: TextOverflow.visible,
                      style: type.meta.copyWith(
                        color: WsPalette.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  if (statusInfo != null)
                    WsPill(label: statusInfo.label, tone: statusInfo.tone),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                t(WorkshopAdminKeys.jobsReportTitle),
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

class _StatusCard extends ConsumerWidget {
  const _StatusCard({
    required this.report,
    required this.busy,
    required this.onManageLink,
    required this.onRetryGeneration,
  });

  final ReportAdmin report;
  final bool busy;
  final VoidCallback onManageLink;
  final VoidCallback onRetryGeneration;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final pubStatuses =
        ref.watch(statusesProvider('publication')).value ??
        const <ReferenceRecord>[];
    final linkInfo = _resolveStatus(t, pubStatuses, report.linkState);
    final genLabel = _generationStatusLabel(t, report.generationStatus);
    final genError = (report.generationError ?? '').trim();
    final hasConsent = report.consentState == 'GRANTED';

    return WsSurface(
      key: const Key('report-status-card'),
      header: WsSectionHeader(title: t(WorkshopAdminKeys.jobsReportStatus)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _FactRow(
            label: t(WorkshopAdminKeys.reportVersionLabel),
            value: wsLtr('v${report.version}'),
          ),
          _FactRow(
            label: t(WorkshopAdminKeys.status),
            value: genLabel,
          ),
          _FactRow(
            label: t(WorkshopAdminKeys.jobsReportAttempts),
            value: wsLtr('${report.attempts}'),
          ),
          _FactRow(
            label: t(WorkshopAdminKeys.consentPublicLink),
            value: hasConsent
                ? t(WorkshopAdminKeys.consentGranted)
                : t(WorkshopAdminKeys.consentNotGranted),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    t(WorkshopAdminKeys.jobsPublicationStatus),
                    style: type.meta.copyWith(color: WsPalette.muted),
                  ),
                ),
                WsPill(
                  key: const Key('report-link-pill'),
                  label: linkInfo.label,
                  tone: linkInfo.tone,
                ),
              ],
            ),
          ),
          if (genError.isNotEmpty) ...[
            WsBanner(
              key: const Key('report-generation-error-banner'),
              message: genError,
              tone: WsTone.danger,
              actionLabel: t(WorkshopAdminKeys.retryAction),
              onAction: busy ? null : onRetryGeneration,
            ),
            const SizedBox(height: 12),
          ],
          WsButton(
            key: const Key('report-manage-link'),
            label: t(WorkshopAdminKeys.jobsRecordCustomerLink),
            variant: WsButtonVariant.tonal,
            expand: true,
            onPressed: onManageLink,
          ),
        ],
      ),
    );
  }
}

class _PdfCard extends StatelessWidget {
  const _PdfCard({
    required this.report,
  });

  final ReportAdmin report;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return WsSurface(
      key: const Key('report-pdf-card'),
      header: WsSectionHeader(title: t(WorkshopAdminKeys.pdfDownload)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _FactRow(
            label: t(WorkshopAdminKeys.jobsReportStatus),
            value: report.pdfReady
                ? t(WorkshopAdminKeys.jobsReportStatusReady)
                : t(WorkshopAdminKeys.jobsReportStatusPending),
          ),
          _FactRow(
            label: t(WorkshopAdminKeys.pdfDownload),
            value: report.pdfDownloadEnabled
                ? t(WorkshopAdminKeys.commonYes)
                : t(WorkshopAdminKeys.commonNo),
          ),
        ],
      ),
    );
  }
}

class _LanguageCard extends StatelessWidget {
  const _LanguageCard({required this.report, required this.languages});

  final ReportAdmin report;
  final List<WorkshopLanguage>? languages;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final code = report.preferredLanguage ?? '';
    final label = code.isEmpty
        ? t(WorkshopAdminKeys.commonNotAvailable)
        : (resolvedLanguageLabel(languages, code) ?? code.toUpperCase());

    return WsSurface(
      key: const Key('report-language-card'),
      header: WsSectionHeader(title: t(WorkshopAdminKeys.deliveryLanguage)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _FactRow(
            label: t(WorkshopAdminKeys.jobsFieldPreferredLanguage),
            value: label,
          ),
          Text(
            t(WorkshopAdminKeys.deliveryConsentHint),
            style: context.wsType.meta.copyWith(color: WsPalette.muted),
          ),
        ],
      ),
    );
  }
}

class _DeliveriesCard extends ConsumerWidget {
  const _DeliveriesCard({
    required this.jobId,
    required this.deliveriesAsync,
    required this.languages,
    required this.busy,
    required this.onSend,
    required this.onRetryDelivery,
  });

  final String jobId;
  final AsyncValue<List<ReportDelivery>> deliveriesAsync;
  final List<WorkshopLanguage>? languages;
  final bool busy;
  final VoidCallback onSend;
  final ValueChanged<ReportDelivery> onRetryDelivery;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final deliveryStatuses =
        ref.watch(statusesProvider('delivery')).value ??
        const <ReferenceRecord>[];

    return WsSurface(
      key: const Key('report-deliveries-card'),
      header: WsSectionHeader(
        title: t(WorkshopAdminKeys.jobsReportDeliveries),
      ),
      trailing: WsButton(
        key: const Key('report-send-button'),
        label: t(WorkshopAdminKeys.jobsReportSend),
        variant: WsButtonVariant.tonal,
        onPressed: busy ? null : onSend,
      ),
      child: deliveriesAsync.when(
        loading: () => const WsSkeleton(lines: 3, card: false),
        error: (error, _) => WsError(
          key: const Key('report-deliveries-error'),
          message: jobErrorCopy(t, error),
          retryLabel: t(WorkshopAdminKeys.retryAction),
          onRetry: () => ref.invalidate(reportDeliveriesProvider(jobId)),
        ),
        data: (items) {
          if (items.isEmpty) {
            return WsEmpty(
              key: const Key('report-deliveries-empty'),
              title: t(WorkshopAdminKeys.jobsReportNoDeliveries),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < items.length; i++)
                _DeliveryRow(
                  item: items[i],
                  deliveryStatuses: deliveryStatuses,
                  languages: languages,
                  busy: busy,
                  showDivider: i < items.length - 1,
                  onRetry: () => onRetryDelivery(items[i]),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _DeliveryRow extends StatelessWidget {
  const _DeliveryRow({
    required this.item,
    required this.deliveryStatuses,
    required this.languages,
    required this.busy,
    required this.showDivider,
    required this.onRetry,
  });

  final ReportDelivery item;
  final List<ReferenceRecord> deliveryStatuses;
  final List<WorkshopLanguage>? languages;
  final bool busy;
  final bool showDivider;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final statusInfo = _resolveStatus(t, deliveryStatuses, item.status);
    final langLabel = reportLanguageLabel(languages, item.language);
    final channelLabel = _channelLabel(t, item.channel);
    final lastError = (item.lastErrorMessage ?? '').trim();
    final nextRel = item.nextAttemptAt.isEmpty
        ? null
        : wsRelativeTime(
            DateTime.tryParse(item.nextAttemptAt),
            minutes: t(WorkshopAdminKeys.dashAgoMinutes),
            hours: t(WorkshopAdminKeys.dashAgoHours),
            days: t(WorkshopAdminKeys.dashAgoDays),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: WsLtrText(
                item.recipientMasked.isEmpty
                    ? channelLabel
                    : item.recipientMasked,
                style: type.bodyStrong.copyWith(color: WsPalette.ink),
              ),
            ),
            const SizedBox(width: 8),
            WsPill(label: statusInfo.label, tone: statusInfo.tone),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              wsMetaLine([channelLabel, langLabel]),
              style: type.meta.copyWith(color: WsPalette.muted),
            ),
            WsLtrText(
              '${item.attempts}/${item.maxAttempts}',
              style: type.meta.copyWith(color: WsPalette.muted),
            ),
            if (item.pdfAttached)
              WsPill(
                label: t(WorkshopAdminKeys.deliveryPdfAttached),
                tone: WsTone.neutral,
              ),
            if (nextRel != null)
              Text(
                nextRel,
                style: type.meta.copyWith(color: WsPalette.muted),
              ),
          ],
        ),
        if (lastError.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            lastError,
            style: type.meta.copyWith(color: WsPalette.danger),
          ),
        ],
        if (item.retryable) ...[
          const SizedBox(height: 8),
          WsButton(
            key: Key('report-retry-delivery-${item.id}'),
            label: t(WorkshopAdminKeys.retryDelivery),
            variant: WsButtonVariant.tonal,
            onPressed: busy ? null : onRetry,
          ),
        ],
        if (showDivider) ...[
          const SizedBox(height: 12),
          Container(height: 1, color: WsPalette.border),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _SendDeliverySheet extends StatefulWidget {
  const _SendDeliverySheet({
    required this.channels,
    required this.languages,
    required this.initialChannel,
    required this.initialLanguage,
    this.allowlistEnforced = false,
    this.emailRecipientAllowed,
    this.phoneRecipientAllowed,
    this.emailRecipientCount = 0,
    this.phoneRecipientCount = 0,
  });

  final List<String> channels;
  final List<ReportLanguageOption> languages;
  final String initialChannel;
  final String initialLanguage;
  final bool allowlistEnforced;
  final bool? emailRecipientAllowed;
  final bool? phoneRecipientAllowed;
  final int emailRecipientCount;
  final int phoneRecipientCount;

  @override
  State<_SendDeliverySheet> createState() => _SendDeliverySheetState();
}

class _SendDeliverySheetState extends State<_SendDeliverySheet> {
  late String _channel;
  late String _language;

  @override
  void initState() {
    super.initState();
    _channel = widget.initialChannel;
    _language = widget.initialLanguage;
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final allowedForChannel = _channel == 'EMAIL'
        ? widget.emailRecipientAllowed
        : widget.phoneRecipientAllowed;
    final blocked = widget.allowlistEnforced && allowedForChannel == false;
    final restrictedCount = _channel == 'EMAIL'
        ? widget.emailRecipientCount
        : widget.phoneRecipientCount;

    return WsSheet(
      key: const Key('report-send-sheet'),
      title: t(WorkshopAdminKeys.sendReportTitle),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            t(WorkshopAdminKeys.deliveryChannel),
            style: type.meta.copyWith(color: WsPalette.muted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final code in widget.channels)
                WsButton(
                  key: Key('report-delivery-channel-${code.toLowerCase()}'),
                  label: _channelLabel(t, code),
                  variant: _channel == code
                      ? WsButtonVariant.primary
                      : WsButtonVariant.ghost,
                  onPressed: () => setState(() => _channel = code),
                ),
            ],
          ),
          if (widget.allowlistEnforced) ...[
            const SizedBox(height: 12),
            if (blocked)
              WsBanner(
                key: const Key('report-send-recipient-blocked'),
                tone: WsTone.danger,
                message: t(WorkshopAdminKeys.deliveryRecipientBlocked),
              )
            else
              Text(
                t(WorkshopAdminKeys.deliveryRestricted, <String, Object?>{
                  'count': '$restrictedCount',
                }),
                style: type.meta.copyWith(color: WsPalette.muted),
              ),
          ],
          const SizedBox(height: 16),
          Text(
            t(WorkshopAdminKeys.deliveryLanguage),
            style: type.meta.copyWith(color: WsPalette.muted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in widget.languages)
                WsButton(
                  key: Key('report-delivery-language-${option.code}'),
                  label: option.label,
                  variant: _language == option.code
                      ? WsButtonVariant.tonal
                      : WsButtonVariant.ghost,
                  onPressed: () => setState(() => _language = option.code),
                ),
            ],
          ),
        ],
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
              key: const Key('report-send-submit'),
              label: t(WorkshopAdminKeys.jobsReportSend),
              variant: WsButtonVariant.primary,
              onPressed: blocked
                  ? null
                  : () => Navigator.of(context).pop(
                      (channel: _channel, language: _language),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.label, required this.value});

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

class _ReportSkeleton extends StatelessWidget {
  const _ReportSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        WsSkeleton(lines: 2),
        SizedBox(height: 16),
        WsSkeleton(lines: 5),
        SizedBox(height: 16),
        WsSkeleton(lines: 4),
      ],
    );
  }
}

String _generationStatusLabel(UiStrings t, String code) {
  return switch (code.trim().toUpperCase()) {
    'READY' => t(WorkshopAdminKeys.jobsReportStatusReady),
    'PENDING' || 'GENERATING' => t(WorkshopAdminKeys.jobsReportStatusPending),
    'FAILED' => t(WorkshopAdminKeys.jobsReportStatusFailed),
    _ => code,
  };
}

String _channelLabel(UiStrings t, String code) {
  return switch (code.trim().toUpperCase()) {
    'EMAIL' => t(WorkshopAdminKeys.channelEmail),
    'SMS' => t(WorkshopAdminKeys.channelSms),
    'WHATSAPP' => t(WorkshopAdminKeys.channelWhatsapp),
    _ => code,
  };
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
