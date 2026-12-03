import 'package:workshop_admin_app/src/workshop_clock.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/review_finding_details.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:workshop_admin_app/src/features/jobs/shared/reference_status.dart';
import 'package:workshop_admin_app/src/features/jobs/job_presentation.dart';
import 'package:workshop_admin_app/src/workshop_job_models.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

/// Inspection facts and findings.
///
/// Findings show labels, stable codes and a mapped result label only. Evidence
/// and structured issue values are available for review.
class JobDetailInspection extends ConsumerWidget {
  const JobDetailInspection({required this.job, super.key});

  final CleanJob job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final spacing = context.spacing;
    final review = ref.watch(jobReviewProvider(job.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        WorkshopSectionHeader(title: t(WorkshopAdminKeys.jobDetailInspection)),
        ref
            .watch(jobSubmissionsProvider(job.id))
            .when(
              loading: () => const SizedBox.shrink(),
              error: (_, _) => WorkshopInlineNote(
                text: t(WorkshopAdminKeys.commonLoadFailed),
              ),
              data: (revisions) => revisions.isEmpty
                  ? const SizedBox.shrink()
                  : ExpansionTile(
                      title: Text(t(WorkshopAdminKeys.jobsSubmissionHistory)),
                      children: [
                        for (final revision in revisions)
                          ExpansionTile(
                            title: Text(
                              '#${revision.revision} · ${revision.grade ?? '—'} · ${revision.score ?? '—'}',
                            ),
                            subtitle: Text(
                              WorkshopClock.formatInstantWithZone(
                                context,
                                revision.submittedAt,
                              ),
                            ),
                            children: [
                              SelectableText('SHA-256: ${revision.hash}'),
                              for (final finding in revision.findings)
                                ListTile(
                                  title: Text(
                                    '${finding['itemCode']} · ${finding['resultCode']} · ${finding['score'] ?? '—'}',
                                  ),
                                  subtitle: SelectableText(
                                    [
                                          if (Localizations.localeOf(context)
                                                      .languageCode ==
                                                  'ar' &&
                                              (finding['notesAr'] as String? ??
                                                      '')
                                                  .isNotEmpty)
                                            finding['notesAr']
                                          else
                                            finding['notesEn'],
                                          for (final value in [
                                            ...(finding['issueValues']
                                                    as List? ??
                                                const []),
                                            ...(finding['measurements']
                                                    as List? ??
                                                const []),
                                          ])
                                            if (value is Map)
                                              '${value['fieldCode']}${value['valueIndex'] == null ? '' : ' (${value['valueIndex']})'}: ${value['optionValueCode'] ?? value['numericValue'] ?? value['textValue'] ?? ''} ${value['unitCode'] ?? ''}',
                                        ]
                                        .where(
                                          (value) =>
                                              value != null &&
                                              value.toString().isNotEmpty,
                                        )
                                        .join('\n'),
                                  ),
                                ),
                            ],
                          ),
                      ],
                    ),
            ),
        SizedBox(height: spacing.sm),
        WorkshopCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              JobFactGrid(
                minColumns: 2,
                facts: [
                  JobFact(
                    label: t(WorkshopAdminKeys.jobsGrade),
                    value:
                        job.gradeCode ??
                        t(WorkshopAdminKeys.commonNotAvailable),
                  ),
                  JobFact(
                    label: t(WorkshopAdminKeys.safetyCap),
                    value: job.safetyCapApplied
                        ? (job.safetyCapReason ??
                              t(WorkshopAdminKeys.jobsSafetyCapApplied))
                        : t(WorkshopAdminKeys.jobsSafetyCapNotApplied),
                  ),
                ],
              ),
              SizedBox(height: spacing.lg),
              review.when(
                loading: () => const WorkshopSkeleton(lines: 3),
                error: (error, _) => WorkshopInlineNote(
                  text: t(WorkshopAdminKeys.commonLoadFailed),
                ),
                data: (value) => _Findings(review: value),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Findings extends StatelessWidget {
  const _Findings({required this.review});

  final JobReview review;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final ws = context.ws;
    if (review.findings.isEmpty) {
      return Text(
        t(WorkshopAdminKeys.jobsNoFindings),
        style: ws.meta.copyWith(color: ws.muted),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var index = 0; index < review.findings.length; index++) ...[
          if (index > 0) const WorkshopDivider(),
          _FindingRow(finding: review.findings[index], jobId: review.jobId),
        ],
      ],
    );
  }
}

class _FindingRow extends ConsumerWidget {
  const _FindingRow({required this.finding, required this.jobId});

  final ReviewFinding finding;
  final String jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ws = context.ws;
    final spacing = context.spacing;
    final results = ref.watch(enumsProvider('result')).value;
    final label = referenceStatusText(
      results,
      finding.resultCode ?? '',
      strings: UiStrings.of(context),
    );
    final tone = referenceStatusTone(results, finding.resultCode ?? '');
    return Padding(
      padding: EdgeInsetsDirectional.symmetric(vertical: spacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  finding.label,
                  maxLines: 2,
                  style: ws.bodyStrong.copyWith(color: ws.ink),
                ),
                ReviewFindingDetails(jobId: jobId, finding: finding),
                SizedBox(height: spacing.xxs),
                Text(
                  finding.stableCode,
                  textDirection: TextDirection.ltr,
                  style: ws.meta.copyWith(color: ws.muted),
                ),
              ],
            ),
          ),
          SizedBox(width: spacing.sm),
          Flexible(
            flex: 2,
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: WorkshopStatusBadge(label: label, tone: tone),
            ),
          ),
        ],
      ),
    );
  }
}
