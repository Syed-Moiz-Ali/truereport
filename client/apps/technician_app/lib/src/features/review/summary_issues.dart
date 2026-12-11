import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'summary_derived.dart';

/// "Issues" + served warnings (T5). Issue rows are safety-critical
/// first, then severity order (see [summaryIssuesOf]); each row shows
/// the severity chip, the served item label, and the photo count when
/// the assessment carries photos. Tapping a row opens the item (the
/// item page decides read-only from the job). Warnings stay quiet
/// rows with the served item label as subtitle — never a raw code.
class SummaryIssues extends StatelessWidget {
  const SummaryIssues({
    required this.issues,
    required this.warnings,
    required this.itemTitles,
    required this.language,
    required this.readOnly,
    required this.onOpenItem,
    super.key,
  });

  final List<SummaryIssueData> issues;
  final List<Blocker> warnings;
  final Map<String, String> itemTitles;
  final String language;
  final bool readOnly;
  final ValueChanged<ChecklistItem> onOpenItem;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    if (issues.isEmpty && warnings.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (issues.isNotEmpty) ...[
          TorqueSectionHeader(
            title: t(TechnicianKeys.technicianIssues),
            countText: '${issues.length}',
          ),
          const SizedBox(height: TorqueTokens.s12),
          TorqueSurface(
            padding: EdgeInsets.zero,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < issues.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: TorquePalette.border,
                      indent: TorqueTokens.s16,
                      endIndent: TorqueTokens.s16,
                    ),
                  _IssueRow(
                    issue: issues[i],
                    language: language,
                    readOnly: readOnly,
                    onTap: () => onOpenItem(issues[i].item),
                  ),
                ],
              ],
            ),
          ),
        ],
        if (warnings.isNotEmpty) ...[
          if (issues.isNotEmpty) const SizedBox(height: TorqueTokens.s24),
          TorqueSectionHeader(
            title:
                '${t(TechnicianKeys.technicianWarningsTitle)} · '
                '${warnings.length}',
          ),
          const SizedBox(height: TorqueTokens.s12),
          TorqueSurface(
            padding: EdgeInsets.zero,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < warnings.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: TorquePalette.border,
                      indent: TorqueTokens.s16,
                      endIndent: TorqueTokens.s16,
                    ),
                  _WarningRow(
                    key: ValueKey<String>('summary-warning-$i'),
                    warning: warnings[i],
                    subtitle: itemTitles[warnings[i].itemCode],
                    language: language,
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Localized photo-count label (One/Many split, like the bay jobs).
String photoLabel(UiStrings t, int count) => count == 1
    ? t(TechnicianKeys.technicianIssuePhotoCountOne)
    : t(TechnicianKeys.technicianIssuePhotoCountMany, {'count': count});

class _IssueRow extends StatelessWidget {
  const _IssueRow({
    required this.issue,
    required this.language,
    required this.readOnly,
    required this.onTap,
  });

  final SummaryIssueData issue;
  final String language;
  final bool readOnly;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final severityLabel = severityLabelOf(
      t,
      language,
      issue.item,
      issue.assessment,
    );
    final result = (issue.assessment.resultCode ?? '').trim().toUpperCase();
    final tone = severityIsBlocked(issue.assessment)
        ? TorqueStatusTone.blocked
        : (result == 'ATTENTION_RECOMMENDED' || result == 'ADVISORY')
        ? TorqueStatusTone.pending
        : TorqueStatusTone.neutral;
    final content = Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: TorqueTokens.s16,
        vertical: TorqueTokens.s12,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  issue.item.labelFor(language),
                  style: type.cardTitle,
                  maxLines: 2,
                ),
                const SizedBox(height: TorqueTokens.s8),
                Wrap(
                  spacing: TorqueTokens.s12,
                  runSpacing: TorqueTokens.s4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (severityLabel.isNotEmpty)
                      TorqueStatusChip(label: severityLabel, tone: tone),
                    if (issue.photoCount > 0)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.photo_outlined,
                            size: 16,
                            color: TorquePalette.muted,
                          ),
                          const SizedBox(width: TorqueTokens.s4),
                          Text(
                            photoLabel(t, issue.photoCount),
                            style: type.meta
                                .copyWith(
                                  color: TorquePalette.muted,
                                  fontWeight: FontWeight.w600,
                                )
                                .tabular(),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (!readOnly) ...[
            const SizedBox(width: TorqueTokens.s8),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                rtl ? Icons.chevron_left : Icons.chevron_right,
                size: 20,
                color: TorquePalette.muted,
              ),
            ),
          ],
        ],
      ),
    );
    return Material(
      color: TorquePalette.transparent,
      key: ValueKey<String>('summary-issue-${issue.item.itemCode}'),
      child: readOnly ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

class _WarningRow extends StatelessWidget {
  const _WarningRow({
    required this.warning,
    required this.subtitle,
    required this.language,
    super.key,
  });

  final Blocker warning;
  final String? subtitle;
  final String language;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final hasSubtitle = (subtitle ?? '').trim().isNotEmpty;
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: TorqueTokens.s16,
        vertical: TorqueTokens.s8,
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 20, color: TorquePalette.muted),
          const SizedBox(width: TorqueTokens.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  warning.messageFor(language),
                  style: type.body,
                  maxLines: 2,
                ),
                if (hasSubtitle) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!.trim(),
                    style: type.meta.copyWith(color: TorquePalette.muted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
