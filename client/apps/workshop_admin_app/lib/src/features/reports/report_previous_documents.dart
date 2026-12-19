import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/features/reports/report_language_options.dart';
import 'package:workshop_admin_app/src/ui/ws_format.dart';
import 'package:workshop_admin_app/src/ui/ws_palette.dart';
import 'package:workshop_admin_app/src/ui/ws_primitives.dart';
import 'package:workshop_admin_app/src/ui/ws_tokens.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

/// Collapsed history of generated report documents (R3-01).
///
/// R1-01 generates one primary document per snapshot; rows written before it
/// (one per document type) stay readable here instead of cluttering the
/// primary report card. Hidden entirely while there is at most one row.
class ReportPreviousDocuments extends ConsumerWidget {
  const ReportPreviousDocuments({required this.jobId, super.key});

  final String jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final docsAsync = ref.watch(jobDocumentsProvider(jobId));
    return docsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (error, stack) => const SizedBox.shrink(),
      data: (items) {
        if (items.length < 2) {
          return const SizedBox.shrink();
        }
        final languages = ref.watch(workshopLanguagesProvider).asData?.value;
        final statuses =
            ref.watch(statusesProvider('document')).value ??
            const <ReferenceRecord>[];
        final type = context.wsType;
        return Padding(
          padding: const EdgeInsets.only(top: 16),
          child: WsSurface(
            key: const Key('report-previous-documents-surface'),
            child: ExpansionTile(
              key: const Key('report-previous-documents'),
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(top: 4),
              shape: const Border(),
              collapsedShape: const Border(),
              iconColor: WsPalette.ink,
              collapsedIconColor: WsPalette.muted,
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      t(WorkshopAdminKeys.jobsDocumentsTitle),
                      style: type.cardTitle.copyWith(color: WsPalette.ink),
                    ),
                  ),
                  WsPill(label: wsLtr('${items.length}'), tone: WsTone.neutral),
                ],
              ),
              children: [
                for (var i = 0; i < items.length; i++)
                  _DocumentHistoryRow(
                    document: items[i],
                    statuses: statuses,
                    languageLabel: reportLanguageLabel(
                      languages,
                      items[i].language,
                    ),
                    showDivider: i < items.length - 1,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DocumentHistoryRow extends StatelessWidget {
  const _DocumentHistoryRow({
    required this.document,
    required this.statuses,
    required this.languageLabel,
    required this.showDivider,
  });

  final JobDocument document;
  final List<ReferenceRecord> statuses;
  final String languageLabel;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final status = _resolveStatus(t, statuses, document.status);
    final isAr = Localizations.localeOf(context).languageCode == 'ar';
    final name = isAr && document.nameAr.trim().isNotEmpty
        ? document.nameAr
        : document.nameEn.trim().isNotEmpty
        ? document.nameEn
        : document.documentTypeCode;
    final generated = document.generatedAt == null
        ? ''
        : wsRelativeTime(
            DateTime.tryParse(document.generatedAt!),
            minutes: t(WorkshopAdminKeys.dashAgoMinutes),
            hours: t(WorkshopAdminKeys.dashAgoHours),
            days: t(WorkshopAdminKeys.dashAgoDays),
          );

    return WsRowTile(
      showDivider: showDivider,
      leadingIcon: Icons.history,
      title: Text(name),
      subtitle: Text(
        wsMetaLine([languageLabel, generated]),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: WsPill(label: status.label, tone: status.tone),
    );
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
