import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/features/reports/report_language_options.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';

/// The single primary report card (R3-01).
///
/// One generation, one status, one language control and one retry - the old
/// status + PDF + language cards are folded in here so the page never shows
/// per-document-type progress. Document history lives, collapsed, in
/// `ReportPreviousDocuments`.
class ReportSummaryCard extends StatelessWidget {
  const ReportSummaryCard({
    required this.report,
    required this.languages,
    required this.busy,
    required this.languageCode,
    required this.onLanguageChanged,
    required this.onRetryGeneration,
    super.key,
  });

  final ReportAdmin report;
  final List<WorkshopLanguage>? languages;
  final bool busy;
  final String languageCode;
  final ValueChanged<String> onLanguageChanged;
  final VoidCallback onRetryGeneration;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final status = reportGenerationStatus(t, report.generationStatus);
    final isFailed = report.generationStatus.trim().toUpperCase() == 'FAILED';
    final isGenerating =
        !report.pdfReady &&
        !isFailed &&
        (report.generationStatus.trim().toUpperCase() == 'PENDING' ||
            report.generationStatus.trim().toUpperCase() == 'GENERATING' ||
            !report.reportReady);
    final error = (report.generationError ?? '').trim();
    final generated = DateTime.tryParse(report.finalizedAt);
    final generatedRelative = wsRelativeTime(
      generated,
      minutes: t(WorkshopAdminKeys.dashAgoMinutes),
      hours: t(WorkshopAdminKeys.dashAgoHours),
      days: t(WorkshopAdminKeys.dashAgoDays),
    );

    final options = _languageOptions();
    final canRetry = isFailed && !busy;

    return WsSurface(
      key: const Key('report-card'),
      header: WsSectionHeader(title: t(WorkshopAdminKeys.jobsReportTitle)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              WsPill(
                key: const Key('report-generation-pill'),
                label: status.label,
                tone: status.tone,
              ),
              if (generated != null)
                Tooltip(
                  message: report.finalizedAt,
                  child: Text(
                    generatedRelative,
                    style: type.meta.copyWith(color: WsPalette.muted),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          ReportFactRow(
            label: t(WorkshopAdminKeys.reportVersionLabel),
            value: wsLtr('v${report.version}'),
          ),
          ReportFactRow(
            label: t(WorkshopAdminKeys.jobsDocumentGeneratedAt),
            value: generated == null
                ? t(WorkshopAdminKeys.commonNotAvailable)
                : wsYmmmDate(context, generated.toLocal()),
          ),
          ReportFactRow(
            label: t(WorkshopAdminKeys.jobsReportAttempts),
            value: wsLtr('${report.attempts}'),
          ),
          const SizedBox(height: 4),
          Text(
            t(WorkshopAdminKeys.jobsDocumentLanguage),
            style: type.meta.copyWith(color: WsPalette.muted),
          ),
          const SizedBox(height: 8),
          if (options.length > 1)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in options)
                  WsButton(
                    key: Key('report-language-${option.code}'),
                    label: option.label,
                    variant: option.code == languageCode
                        ? WsButtonVariant.tonal
                        : WsButtonVariant.ghost,
                    onPressed: busy
                        ? null
                        : () => onLanguageChanged(option.code),
                  ),
              ],
            )
          else
            Text(
              options.isEmpty
                  ? t(WorkshopAdminKeys.commonNotAvailable)
                  : options.first.label,
              style: type.bodyStrong.copyWith(color: WsPalette.ink),
            ),
          if (error.isNotEmpty) ...[
            const SizedBox(height: 12),
            WsBanner(
              key: const Key('report-generation-error-banner'),
              message: error,
              tone: WsTone.danger,
            ),
          ],
          if (!report.pdfReady) ...[
            const SizedBox(height: 12),
            WsButton(
              key: const Key('report-retry-generation'),
              label: t(WorkshopAdminKeys.jobsReportRetryGeneration),
              variant: WsButtonVariant.tonal,
              loading: busy,
              expand: true,
              onPressed: canRetry ? onRetryGeneration : null,
            ),
          ],
          if (isGenerating) ...[
            const SizedBox(height: 12),
            WsBanner(
              key: const Key('report-generating-banner'),
              message: t(WorkshopAdminKeys.jobsReportStatusPending),
              tone: WsTone.info,
            ),
          ],
        ],
      ),
    );
  }

  /// Live catalog languages, with the report's own language kept selectable
  /// even when the registry no longer lists it.
  List<ReportLanguageOption> _languageOptions() {
    final current = languageCode.trim();
    final options = reportLanguageOptions(languages, preferred: current);
    if (current.isEmpty || options.any((option) => option.code == current)) {
      return options;
    }
    return <ReportLanguageOption>[
      ReportLanguageOption(
        code: current,
        label:
            resolvedLanguageLabel(languages, current) ?? current.toUpperCase(),
      ),
      ...options,
    ];
  }
}

/// Label/value line shared by the report cards (moved from the old page cards).
class ReportFactRow extends StatelessWidget {
  const ReportFactRow({
    required this.label,
    required this.value,
    this.trailing,
    super.key,
  });

  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: type.meta.copyWith(color: WsPalette.muted),
            ),
          ),
          const SizedBox(width: 8),
          if (trailing != null)
            trailing!
          else
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: type.bodyStrong.copyWith(color: WsPalette.ink),
              ),
            ),
        ],
      ),
    );
  }
}

/// Generation badge from the single document set (READY/GENERATING/FAILED).
({String label, WsTone tone}) reportGenerationStatus(UiStrings t, String raw) {
  return switch (raw.trim().toUpperCase()) {
    'READY' => (
      label: t(WorkshopAdminKeys.jobsReportStatusReady),
      tone: WsTone.success,
    ),
    'FAILED' => (
      label: t(WorkshopAdminKeys.jobsReportStatusFailed),
      tone: WsTone.danger,
    ),
    'PENDING' || 'GENERATING' => (
      label: t(WorkshopAdminKeys.jobsReportStatusPending),
      tone: WsTone.info,
    ),
    _ => (
      label: raw.trim().isEmpty
          ? t(WorkshopAdminKeys.commonNotAvailable)
          : raw.trim(),
      tone: WsTone.neutral,
    ),
  };
}
