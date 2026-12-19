import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/review_finding_details.dart';
import 'package:workshop_admin_app/src/features/reports/report_summary_card.dart';
import 'package:workshop_admin_app/src/models.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

/// Public-link + per-document sharing summary (R3-01, R2-02 entry points).
///
/// The link lifecycle itself stays on the publish page (one owner); this card
/// shows the live state, toggles the PDF download, and lists the DOCUMENT
/// evidence whose customer visibility can be flipped here or in the review
/// sheet - the same [EvidenceVisibilityToggle] widget in both places.
class ReportSharingCard extends ConsumerWidget {
  const ReportSharingCard({
    required this.jobId,
    required this.report,
    required this.busy,
    required this.onManageLink,
    required this.onCopyLink,
    required this.onTogglePdf,
    super.key,
  });

  final String jobId;
  final ReportAdmin report;
  final bool busy;
  final VoidCallback onManageLink;
  final VoidCallback onCopyLink;
  final ValueChanged<bool> onTogglePdf;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final type = context.wsType;
    final pubStatuses =
        ref.watch(statusesProvider('publication')).value ??
        const <ReferenceRecord>[];
    // `ReportAdmin.publicUrl` is not populated by the platform report DTO;
    // the public-link endpoint is the live source for the URL and the flags.
    final link = ref.watch(publicLinkProvider(jobId)).value;
    final linkState = (link?.status ?? report.linkState).trim();
    final linkInfo = _resolveStatus(t, pubStatuses, linkState);
    final linkActive = linkState.toUpperCase() == 'ACTIVE';
    final publicUrl = (link?.publicUrl ?? report.publicUrl ?? '').trim();
    final pdfEnabled = link?.pdfDownloadEnabled ?? report.pdfDownloadEnabled;
    final reviewAsync = ref.watch(jobReviewProvider(jobId));

    return WsSurface(
      key: const Key('report-sharing-card'),
      header: WsSectionHeader(title: t(WorkshopAdminKeys.jobsShare)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ReportFactRow(
            label: t(WorkshopAdminKeys.jobsPublicationStatus),
            value: linkInfo.label,
            trailing: WsPill(
              key: const Key('report-link-pill'),
              label: linkInfo.label,
              tone: linkInfo.tone,
            ),
          ),
          if (publicUrl.isNotEmpty) ...[
            const SizedBox(height: 2),
            Row(
              children: [
                Expanded(
                  child: SelectableText(
                    publicUrl,
                    style: type.meta.copyWith(color: WsPalette.ink),
                  ),
                ),
                const SizedBox(width: 8),
                WsButton(
                  key: const Key('report-share-copy'),
                  label: t(WorkshopAdminKeys.jobsShare),
                  variant: WsButtonVariant.ghost,
                  onPressed: onCopyLink,
                ),
              ],
            ),
          ],
          const SizedBox(height: 4),
          Material(
            type: MaterialType.transparency,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    t(WorkshopAdminKeys.pdfDownload),
                    style: type.body.copyWith(color: WsPalette.ink),
                  ),
                ),
                Switch.adaptive(
                  key: const Key('report-pdf-download-toggle'),
                  value: pdfEnabled,
                  activeThumbColor: WsPalette.accent,
                  onChanged: busy || !linkActive ? null : onTogglePdf,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          WsButton(
            key: const Key('report-manage-link'),
            label: t(WorkshopAdminKeys.jobsRecordCustomerLink),
            variant: WsButtonVariant.tonal,
            expand: true,
            onPressed: onManageLink,
          ),
          ..._documentsSection(context, ref, t, reviewAsync),
        ],
      ),
    );
  }

  List<Widget> _documentsSection(
    BuildContext context,
    WidgetRef ref,
    UiStrings t,
    AsyncValue<JobReview> reviewAsync,
  ) {
    return reviewAsync.when(
      loading: () => const <Widget>[],
      error: (error, stack) => const <Widget>[],
      data: (review) {
        final documents = <({String label, Map evidence})>[];
        for (final finding in review.findings) {
          for (final raw in finding.evidenceDocuments) {
            if (raw is Map && raw['id'] is String) {
              documents.add((label: finding.label, evidence: raw));
            }
          }
        }
        if (documents.isEmpty) {
          return const <Widget>[];
        }
        final shared = documents
            .where((document) => document.evidence['customerVisible'] == true)
            .length;
        return <Widget>[
          const SizedBox(height: 12),
          const Divider(height: 1, color: WsPalette.border),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  t(WorkshopAdminKeys.jobsRecordDocuments),
                  style: context.wsType.cardTitle.copyWith(
                    color: WsPalette.ink,
                  ),
                ),
              ),
              WsPill(
                key: const Key('report-shared-documents-count'),
                label: wsLtr('$shared/${documents.length}'),
                tone: shared > 0 ? WsTone.success : WsTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final document in documents)
            WsRowTile(
              leadingIcon: Icons.description_outlined,
              title: Text(document.label),
              subtitle: Text(
                _documentId(document.evidence),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: EvidenceVisibilityToggle(
                jobId: jobId,
                evidence: document.evidence,
              ),
            ),
        ];
      },
    );
  }

  String _documentId(Map evidence) {
    final id = '${evidence['id'] ?? ''}';
    return id.length > 8 ? id.substring(0, 8) : id;
  }

  ({String label, WsTone tone}) _resolveStatus(
    UiStrings t,
    List<ReferenceRecord> statuses,
    String code,
  ) {
    final record = referenceRecordFor(statuses, code);
    if (record != null) {
      final label =
          referenceLabelFor(record, strings: t) ??
          humanizeReferenceCode(record.code);
      return (label: label, tone: wsToneFromString(record.tone));
    }
    return (label: humanizeReferenceCode(code), tone: WsTone.neutral);
  }
}
