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

/// Shows the aggregated 409 publish-gate issue list (FIX.3/D-FF-04): every
/// blocker group renders its own row with its own action into the review
/// queue (filtered by that issue's language/entity/state), while the
/// footer keeps the single primary action for the first blocker.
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
  final selected = await showPtModal<TranslationIssue>(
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
            onPressed: () => Navigator.of(sheetContext).pop(),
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
                        for (var i = 0; i < issues.length; i++) ...[
                          TranslationIssueRow(
                            issue: issues[i],
                            strings: strings,
                            openKey: ValueKey<String>(
                              'translation-issue-open-$i',
                            ),
                            onOpen: () =>
                                Navigator.of(sheetContext).pop(issues[i]),
                          ),
                          const SizedBox(height: 8),
                        ],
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
                      onPressed: () => Navigator.of(sheetContext).pop(),
                    ),
                    PtButton(
                      key: const Key('translation-issues-open-review'),
                      label: strings(
                        PlatformAdminKeys.pageTranslationReviewBlockedOpen,
                      ),
                      onPressed: issues.isEmpty
                          ? null
                          : () => Navigator.of(sheetContext).pop(issues.first),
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
  if (selected == null || !context.mounted) return false;
  context.go(_reviewRoute(selected));
  return true;
}

/// Deep link into the review desk filtered to one blocker group.
String _reviewRoute(TranslationIssue issue) {
  final params = <String, String>{
    if (issue.lang.isNotEmpty) 'lang': issue.lang,
    if (issue.entityType.isNotEmpty) 'entity': issue.entityType,
    if (issue.reason == 'STALE') 'state': 'STALE',
    if (issue.reason == 'PENDING_REVIEW') 'state': 'PENDING_REVIEW',
  };
  final uri = Uri(
    path: '/configuration/translations',
    queryParameters: params.isEmpty ? null : params,
  );
  return uri.toString();
}

/// One issue line: entity, field, language and reason, with its own
/// action into the review queue (FIX.3/D-FF-04 one action per group).
class TranslationIssueRow extends StatelessWidget {
  const TranslationIssueRow({
    required this.issue,
    required this.strings,
    this.onOpen,
    this.openKey,
    super.key,
  });

  final TranslationIssue issue;
  final UiStrings strings;
  final VoidCallback? onOpen;
  final Key? openKey;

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
          if (onOpen != null) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: PtButton(
                key: openKey,
                label: strings(
                  PlatformAdminKeys.pageTranslationReviewBlockedOpen,
                ),
                variant: PtButtonVariant.tonal,
                onPressed: onOpen,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
