import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/review_finding_details.dart';
import 'package:workshop_admin_app/src/features/reports/report_data.dart';
import 'package:workshop_admin_app/src/features/reports/report_language_options.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';

/// In-app Bench summary of a generated [ReportAdmin] snapshot.
class ReportPreviewCard extends ConsumerStatefulWidget {
  const ReportPreviewCard({
    required this.report,
    required this.languages,
    this.busy = false,
    this.onDownloadPdf,
    this.languageCode,
    super.key,
  });

  final ReportAdmin report;
  final List<WorkshopLanguage>? languages;
  final bool busy;
  final VoidCallback? onDownloadPdf;

  /// Report view language (R3-01). Independent of the app UI locale; when
  /// null the locale keeps deciding, so existing callers are unchanged.
  final String? languageCode;

  @override
  ConsumerState<ReportPreviewCard> createState() => _ReportPreviewCardState();
}

class _ReportPreviewCardState extends ConsumerState<ReportPreviewCard> {
  bool _showAllFindings = false;

  /// The report content language: the explicit view language when the page
  /// provides one, otherwise the app locale (unchanged for old callers).
  String _contentLanguage(BuildContext context) {
    final explicit = (widget.languageCode ?? '').trim();
    if (explicit.isNotEmpty) return explicit;
    return Localizations.localeOf(context).languageCode;
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final report = widget.report;
    final content = report.content;
    final hasContent = content != null && content.isNotEmpty;

    final langCode =
        (report.preferredLanguage ?? ReportData.text(content?['language']))
            .trim();
    final langLabel = langCode.isEmpty
        ? null
        : resolvedLanguageLabel(widget.languages, langCode);
    final finalizedAt = report.finalizedAt.trim();
    final finalizedRel = finalizedAt.isEmpty
        ? ''
        : wsRelativeTime(
            DateTime.tryParse(finalizedAt),
            minutes: t(WorkshopAdminKeys.dashAgoMinutes),
            hours: t(WorkshopAdminKeys.dashAgoHours),
            days: t(WorkshopAdminKeys.dashAgoDays),
          );
    final genBadge = _generationBadge(t, report.generationStatus);

    final header = Column(
      key: const Key('report-preview-header'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            WsLtrText(
              report.reportNumber.isEmpty
                  ? t(WorkshopAdminKeys.jobsReportTitle)
                  : report.reportNumber,
              maxLines: 2,
              overflow: TextOverflow.visible,
              style: type.section.copyWith(color: WsPalette.ink),
            ),
            WsLtrText(
              'v${report.version}',
              maxLines: 1,
              overflow: TextOverflow.visible,
              style: type.meta.copyWith(
                color: WsPalette.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (langLabel != null && langLabel.isNotEmpty)
              WsPill(label: langLabel, tone: WsTone.neutral),
            WsPill(label: genBadge.label, tone: genBadge.tone),
          ],
        ),
        if (finalizedRel.isNotEmpty) ...[
          const SizedBox(height: 6),
          Tooltip(
            message: finalizedAt,
            child: Text(
              finalizedRel,
              style: type.meta.copyWith(color: WsPalette.muted),
            ),
          ),
        ],
      ],
    );

    if (!hasContent) {
      return WsSurface(
        key: const Key('report-preview-surface'),
        header: header,
        child: WsEmpty(
          key: const Key('report-preview-empty'),
          title: t(WorkshopAdminKeys.jobsReportContentUnavailable),
          action: report.pdfReady && widget.onDownloadPdf != null
              ? WsButton(
                  key: const Key('report-preview-empty-download'),
                  label: t(WorkshopAdminKeys.downloadPdf),
                  variant: WsButtonVariant.tonal,
                  loading: widget.busy,
                  onPressed: widget.busy ? null : widget.onDownloadPdf,
                )
              : null,
        ),
      );
    }

    final summary = ReportData.summarize(report);
    final results = ref.watch(enumsProvider('result')).value;
    final severities = ref.watch(enumsProvider('severity')).value;

    final findings = summary.keyFindings;
    final visibleFindings = _showAllFindings || findings.length <= 5
        ? findings
        : findings.take(5).toList(growable: false);
    final contentLanguage = _contentLanguage(context);

    final facts = <_FactItem>[
      if (summary.vehicleLine.isNotEmpty)
        _FactItem(
          label: t(WorkshopAdminKeys.jobsVehicle),
          value: summary.vehicleLine,
        ),
      if (summary.plate != null)
        _FactItem(
          label: t(WorkshopAdminKeys.vehiclePlate),
          value: summary.plate!,
          ltr: true,
        ),
      if (summary.vin != null)
        _FactItem(
          label: t(WorkshopAdminKeys.vehicleVin),
          value: summary.vin!,
          ltr: true,
        ),
      if (summary.odometer != null)
        _FactItem(
          label: t(WorkshopAdminKeys.odometer),
          value: summary.odometer!,
          ltr: true,
        ),
      if (summary.customerName != null)
        _FactItem(
          label: t(WorkshopAdminKeys.jobsCustomer),
          value: summary.customerName!,
        ),
      if (summary.technicianName != null)
        _FactItem(
          label: t(WorkshopAdminKeys.jobsTechnician),
          value: summary.technicianName!,
        ),
      if (summary.workshopName != null)
        _FactItem(
          label: t(WorkshopAdminKeys.workshop),
          value: summary.workshopName!,
        ),
      if (summary.scope != null)
        _FactItem(label: t(WorkshopAdminKeys.scope), value: summary.scope!),
    ];

    final hash = (summary.verificationHash ?? '').trim();
    final shortHash = hash.length > 14 ? '${hash.substring(0, 12)}…' : hash;

    return WsSurface(
      key: const Key('report-preview-surface'),
      header: header,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _HeroSummary(summary: summary),
          if (summary.safetyCapApplied) ...[
            const SizedBox(height: 16),
            WsBanner(
              key: const Key('report-preview-safety-cap'),
              message:
                  summary.safetyCapReason ??
                  t(WorkshopAdminKeys.reportSafetyCapApplied),
              tone: WsTone.danger,
            ),
          ],
          if (facts.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Divider(height: 1, color: WsPalette.border),
            const SizedBox(height: 16),
            _FactsGrid(facts: facts),
          ],
          if (findings.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Divider(height: 1, color: WsPalette.border),
            const SizedBox(height: 16),
            Text(
              t(WorkshopAdminKeys.keyFindings),
              style: type.cardTitle.copyWith(color: WsPalette.ink),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < visibleFindings.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _FindingRow(
                jobId: report.jobId,
                item: visibleFindings[i],
                results: results,
                severities: severities,
                languageCode: contentLanguage,
              ),
            ],
            if (findings.length > 5 && !_showAllFindings) ...[
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: WsButton(
                  key: const Key('report-preview-show-all-findings'),
                  label: t(WorkshopAdminKeys.jobsReportShowAllFindings)
                      .replaceAll('{count}', wsLtr('${findings.length}')),
                  variant: WsButtonVariant.ghost,
                  onPressed: () => setState(() => _showAllFindings = true),
                ),
              ),
            ],
          ],
          if (summary.categories.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Divider(height: 1, color: WsPalette.border),
            const SizedBox(height: 16),
            Text(
              t(WorkshopAdminKeys.categories),
              style: type.cardTitle.copyWith(color: WsPalette.ink),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < summary.categories.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _CategoryRow(
                category: summary.categories[i],
                languageCode: contentLanguage,
              ),
            ],
          ],
          const SizedBox(height: 20),
          const Divider(height: 1, color: WsPalette.border),
          const SizedBox(height: 14),
          Column(
            key: const Key('report-preview-footer'),
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (shortHash.isNotEmpty)
                    Wrap(
                      spacing: 4,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${t(WorkshopAdminKeys.jobsReportVerification)}:',
                          style: type.meta.copyWith(color: WsPalette.muted),
                        ),
                        WsLtrText(
                          shortHash,
                          style: type.meta.copyWith(
                            color: WsPalette.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  if (finalizedRel.isNotEmpty)
                    Tooltip(
                      message: finalizedAt,
                      child: Text(
                        finalizedRel,
                        style: type.meta.copyWith(color: WsPalette.muted),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                t(WorkshopAdminKeys.jobsReportSummaryNote),
                style: type.meta.copyWith(color: WsPalette.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroSummary extends StatelessWidget {
  const _HeroSummary({required this.summary});

  final ReportSummary summary;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;

    return Wrap(
      key: const Key('report-preview-hero'),
      spacing: 24,
      runSpacing: 14,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (summary.hasScore)
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              WsLtrText(
                '${summary.score!.round()}',
                style: type.heroNumber.copyWith(color: WsPalette.ink),
              ),
              const SizedBox(width: 4),
              WsLtrText(
                '/ 100',
                style: type.meta.copyWith(color: WsPalette.muted),
              ),
            ],
          ),
        if (summary.grade != null)
          WsPill(
            key: const Key('report-preview-grade'),
            label: summary.grade!,
            tone: WsTone.info,
          ),
        if (summary.coveragePercent != null || summary.coverageText != null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t(WorkshopAdminKeys.coverage),
                style: type.meta.copyWith(color: WsPalette.muted),
              ),
              const SizedBox(height: 2),
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (summary.coveragePercent != null)
                    WsLtrText(
                      '${summary.coveragePercent}%',
                      style: type.cardTitle.copyWith(
                        color: WsPalette.ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  if (summary.coverageText != null)
                    WsLtrText(
                      summary.coverageText!,
                      style: type.meta.copyWith(color: WsPalette.muted),
                    ),
                ],
              ),
            ],
          ),
      ],
    );
  }
}

class _FactItem {
  const _FactItem({required this.label, required this.value, this.ltr = false});

  final String label;
  final String value;
  final bool ltr;
}

class _FactsGrid extends StatelessWidget {
  const _FactsGrid({required this.facts});

  final List<_FactItem> facts;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoCol = constraints.maxWidth >= WsBreakpoints.phone;
        if (!twoCol) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < facts.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _FactTile(item: facts[i]),
              ],
            ],
          );
        }
        final rows = <Widget>[];
        for (var i = 0; i < facts.length; i += 2) {
          final first = facts[i];
          final second = i + 1 < facts.length ? facts[i + 1] : null;
          if (i > 0) rows.add(const SizedBox(height: 12));
          rows.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _FactTile(item: first)),
                const SizedBox(width: 16),
                Expanded(
                  child: second == null
                      ? const SizedBox.shrink()
                      : _FactTile(item: second),
                ),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: rows,
        );
      },
    );
  }
}

class _FactTile extends StatelessWidget {
  const _FactTile({required this.item});

  final _FactItem item;

  @override
  Widget build(BuildContext context) {
    final type = context.wsType;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(item.label, style: type.meta.copyWith(color: WsPalette.muted)),
        const SizedBox(height: 2),
        if (item.ltr)
          WsLtrText(
            item.value,
            maxLines: 2,
            overflow: TextOverflow.visible,
            style: type.body.copyWith(
              color: WsPalette.ink,
              fontWeight: FontWeight.w500,
            ),
          )
        else
          Text(
            item.value,
            style: type.body.copyWith(
              color: WsPalette.ink,
              fontWeight: FontWeight.w500,
            ),
          ),
      ],
    );
  }
}

class _FindingRow extends StatelessWidget {
  const _FindingRow({
    required this.jobId,
    required this.item,
    required this.results,
    required this.severities,
    required this.languageCode,
  });

  final String jobId;
  final Map<String, dynamic> item;
  final List<ReferenceRecord>? results;
  final List<ReferenceRecord>? severities;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;

    final isAr = languageCode.toLowerCase().startsWith('ar');
    final labelEn = ReportData.localized(item, 'label');
    final labelAr = ReportData.text(item['labelAr']);
    final fallbackLabel = ReportData.text(item['label']);
    final label = isAr && labelAr.isNotEmpty
        ? labelAr
        : labelEn.isNotEmpty
        ? labelEn
        : fallbackLabel;

    final resultCode = ReportData.text(item['resultCode']).toUpperCase();
    final resultLocalized = isAr
        ? ReportData.text(item['resultAr'])
        : ReportData.localized(item, 'result');
    final resultLabel = resultLocalized.isNotEmpty
        ? resultLocalized
        : resultCode.isEmpty
        ? ''
        : referenceStatusText(results, resultCode, strings: t);
    final resultTone = resultCode.isEmpty
        ? WsTone.neutral
        : _toneFromReference(referenceStatusTone(results, resultCode));

    final severityCode = ReportData.text(item['severityCode']).toUpperCase();
    final severityLocalized = isAr
        ? ReportData.text(item['severityAr'])
        : ReportData.localized(item, 'severity');
    final severityLabel = severityLocalized.isNotEmpty
        ? severityLocalized
        : severityCode.isEmpty
        ? ''
        : referenceStatusText(severities, severityCode, strings: t);
    final severityTone = severityCode.isEmpty
        ? WsTone.neutral
        : _toneFromReference(referenceStatusTone(severities, severityCode));

    final note = ReportData.text(item['note']).isNotEmpty
        ? ReportData.text(item['note'])
        : isAr && ReportData.text(item['notesAr']).isNotEmpty
        ? ReportData.text(item['notesAr'])
        : ReportData.text(item['notesEn']);

    final photos = _rawList(item['evidencePhotos']);
    final videos = _rawList(item['evidenceVideos']);
    final rawCount = ReportData.integer(item['evidenceCount']);
    final evidenceCount = rawCount ?? (photos.length + videos.length);
    final hasEvidence =
        evidenceCount > 0 || photos.isNotEmpty || videos.isNotEmpty;

    final content = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: WsPalette.sunken,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: WsPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                label.isEmpty ? '—' : label,
                style: type.body.copyWith(
                  color: WsPalette.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (resultLabel.isNotEmpty)
                WsPill(label: resultLabel, tone: resultTone),
              if (severityLabel.isNotEmpty)
                WsPill(label: severityLabel, tone: severityTone),
              if (hasEvidence)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.photo_library_outlined,
                      size: 14,
                      color: WsPalette.muted,
                    ),
                    const SizedBox(width: 4),
                    WsLtrText(
                      '$evidenceCount',
                      style: type.meta.copyWith(color: WsPalette.muted),
                    ),
                  ],
                ),
            ],
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(note, style: type.meta.copyWith(color: WsPalette.muted)),
          ],
        ],
      ),
    );

    if (!hasEvidence) {
      return content;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _openEvidenceSheet(
          context,
          label: label.isEmpty ? '—' : label,
          note: note,
          photos: photos,
          videos: videos,
          resultCode: resultCode,
          severityCode: severityCode,
        ),
        child: content,
      ),
    );
  }

  void _openEvidenceSheet(
    BuildContext context, {
    required String label,
    required String note,
    required List<dynamic> photos,
    required List<dynamic> videos,
    required String resultCode,
    required String severityCode,
  }) {
    final finding = ReviewFinding(
      itemVersionId: ReportData.text(item['itemVersionId']).isNotEmpty
          ? ReportData.text(item['itemVersionId'])
          : ReportData.text(item['jobItemId']),
      stableCode: ReportData.text(item['stableCode']).isNotEmpty
          ? ReportData.text(item['stableCode'])
          : ReportData.text(item['itemCode']),
      label: label,
      resultCode: resultCode.isEmpty ? null : resultCode,
      score: ReportData.integer(item['score']),
      notesEn: note.isEmpty ? null : note,
      notesAr: ReportData.text(item['notesAr']).isEmpty
          ? null
          : ReportData.text(item['notesAr']),
      issueValues: ReportData.map(item['issueValues']),
      evidencePhotos: photos,
      evidenceVideos: videos,
      signaturePresent: item['signaturePresent'] == true,
      completedAt: ReportData.text(item['completedAt']).isEmpty
          ? null
          : ReportData.text(item['completedAt']),
    );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => WsSheet(
        title: label,
        body: ReviewFindingDetails(jobId: jobId, finding: finding),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.category, required this.languageCode});

  final Map<String, dynamic> category;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final isAr = languageCode.toLowerCase().startsWith('ar');
    final labelEn = ReportData.localized(category, 'label');
    final labelAr = ReportData.text(category['labelAr']);
    final fallbackLabel = ReportData.text(category['label']);
    final label = isAr && labelAr.isNotEmpty
        ? labelAr
        : labelEn.isNotEmpty
        ? labelEn
        : fallbackLabel;

    final counts = ReportData.map(category['counts']);
    final passed = ReportData.integer(
      category['passedCount'] ?? category['passed'] ?? counts['passed'],
    );
    final attention = ReportData.integer(
      category['attentionCount'] ??
          category['attention'] ??
          counts['attention'],
    );
    final defect = ReportData.integer(
      category['defectCount'] ?? category['defect'] ?? counts['defect'],
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: WsPalette.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: WsPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label.isEmpty ? '—' : label,
            style: type.body.copyWith(
              color: WsPalette.ink,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (passed != null || attention != null || defect != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (passed != null)
                  WsPill(
                    label:
                        '${t(WorkshopAdminKeys.jobsChecklistPassed)} ${wsLtr('$passed')}',
                    tone: WsTone.success,
                  ),
                if (attention != null)
                  WsPill(
                    label:
                        '${t(WorkshopAdminKeys.technicianResultAttention)} ${wsLtr('$attention')}',
                    tone: WsTone.warning,
                  ),
                if (defect != null)
                  WsPill(
                    label:
                        '${t(WorkshopAdminKeys.technicianResultDefect)} ${wsLtr('$defect')}',
                    tone: WsTone.danger,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

List<dynamic> _rawList(dynamic value) =>
    value is List ? List<dynamic>.from(value) : const <dynamic>[];

({String label, WsTone tone}) _generationBadge(UiStrings t, String raw) {
  switch (raw.trim().toUpperCase()) {
    case 'READY':
      return (
        label: t(WorkshopAdminKeys.jobsReportStatusReady),
        tone: WsTone.success,
      );
    case 'FAILED':
      return (
        label: t(WorkshopAdminKeys.jobsReportStatusFailed),
        tone: WsTone.danger,
      );
    case 'PENDING':
    case 'GENERATING':
      return (
        label: t(WorkshopAdminKeys.jobsReportStatusPending),
        tone: WsTone.info,
      );
    default:
      return (
        label: raw.trim().isEmpty ? '—' : raw.trim(),
        tone: WsTone.neutral,
      );
  }
}

WsTone _toneFromReference(dynamic tone) {
  final name = '$tone'.split('.').last;
  return switch (name) {
    'accent' || 'info' => WsTone.info,
    'success' => WsTone.success,
    'warning' => WsTone.warning,
    'danger' => WsTone.danger,
    _ => WsTone.neutral,
  };
}
