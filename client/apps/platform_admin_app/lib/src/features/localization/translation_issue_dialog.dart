import 'package:api_client/api_client.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:l10n/ui_strings.dart';

import '../../platform_providers.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';

/// Shows the 409 publish-gate issue list with a link to the review queue.
///
/// Returns true when the operator opened the queue.
Future<bool> showTranslationIssuesDialog(
  BuildContext context,
  AppFailure failure,
) async {
  final issues = TranslationIssue.from(failure);
  final strings = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(uiStringsProvider);
  final lang = issues.isEmpty ? '' : issues.first.lang;
  final opened = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.8,
        ),
        child: PtSheet(
          title: strings(PlatformAdminKeys.pageTranslationReviewBlockedTitle),
          trailing: PtIconButton(
            icon: Icons.close_rounded,
            semanticLabel: strings(CommonKeys.buttonClose),
            onPressed: () => Navigator.of(sheetContext).pop(false),
          ),
          child: Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings(PlatformAdminKeys.pageTranslationReviewBlockedBody),
                  style: sheetContext.ptType.body.copyWith(
                    color: PtPalette.muted,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final issue in issues.take(8)) ...[
                          TranslationIssueRow(issue: issue, strings: strings),
                          const SizedBox(height: 8),
                        ],
                        if (issues.length > 8)
                          Text(
                            strings(
                              PlatformAdminKeys.pageTranslationReviewIssueMore,
                              {'count': issues.length - 8},
                            ),
                            style: sheetContext.ptType.meta,
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    PtButton(
                      label: strings(CommonKeys.buttonClose),
                      variant: PtButtonVariant.ghost,
                      onPressed: () => Navigator.of(sheetContext).pop(false),
                    ),
                    PtButton(
                      key: const Key('translation-issues-open-review'),
                      label: strings(
                        PlatformAdminKeys.pageTranslationReviewBlockedOpen,
                      ),
                      onPressed: () => Navigator.of(sheetContext).pop(true),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  if (opened != true || !context.mounted) return false;
  final query = lang.isEmpty ? '' : '?lang=$lang';
  context.go('/configuration/translations$query');
  return true;
}

/// One issue line: entity, field, language and reason.
class TranslationIssueRow extends StatelessWidget {
  const TranslationIssueRow({
    required this.issue,
    required this.strings,
    super.key,
  });

  final TranslationIssue issue;
  final UiStrings strings;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.all(12),
      decoration: BoxDecoration(
        color: PtPalette.sunken,
        borderRadius: BorderRadius.circular(PtShape.control),
        border: Border.all(color: PtPalette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${issue.entityType} · ${issue.entityId} · ${issue.field} · '
            '${issue.lang}',
            style: context.ptType.body.copyWith(fontWeight: FontWeight.w600),
          ),
          if (issue.reason.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(issue.reason, style: context.ptType.body),
          ],
        ],
      ),
    );
  }
}
