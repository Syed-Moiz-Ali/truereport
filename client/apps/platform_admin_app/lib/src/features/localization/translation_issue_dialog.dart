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
import '../languages/manual_translation_models.dart';
import 'translation_review_providers.dart';

/// Per-string machine generation for one blocker row (FIX.4/IMP-03).
typedef TranslationIssueGenerate = Future<ManualTranslationUnit> Function(
  TranslationIssue issue,
);

/// Manual authoring write for one blocker row (FIX.4/IMP-03).
typedef TranslationIssueWrite = Future<ManualTranslationUnit> Function(
  TranslationIssue issue,
  String text,
);

/// Shows the aggregated 409 publish-gate issue list (FIX.3/D-FF-04): every
/// blocker group renders its own row with its own action into the review
/// queue (filtered by that issue's language/entity/state), while the
/// footer keeps the single primary action for the first blocker.
///
/// FIX.4/IMP-03: each row also carries per-string Generate (machine draft
/// into PENDING_REVIEW) and Write (manual authoring) actions with
/// busy/result/error states. Row actions stay tonal/ghost so the footer
/// primary remains the only primary button in the dialog.
///
/// Returns true when the operator opened the queue.
Future<bool> showTranslationIssuesDialog(
  BuildContext context,
  AppFailure failure,
) async {
  final issues = TranslationIssue.from(failure);
  final container = ProviderScope.containerOf(context, listen: false);
  final strings = container.read(uiStringsProvider);

  Future<ManualTranslationUnit> generate(TranslationIssue issue) async {
    final unit = await container
        .read(platformConfigApiProvider)
        .generateContentTranslation(
          entityType: issue.entityType,
          entityId: issue.entityId,
          field: issue.field,
          lang: issue.lang,
        );
    container.invalidate(translationReviewQueueProvider);
    container.invalidate(translationReviewSummaryProvider);
    container.invalidate(readinessProvider(issue.lang));
    return unit;
  }

  Future<ManualTranslationUnit> write(
    TranslationIssue issue,
    String text,
  ) async {
    final unit = await container
        .read(platformConfigApiProvider)
        .writeContentTranslation(
          entityType: issue.entityType,
          entityId: issue.entityId,
          field: issue.field,
          lang: issue.lang,
          text: text,
        );
    container.invalidate(translationReviewQueueProvider);
    container.invalidate(translationReviewSummaryProvider);
    container.invalidate(readinessProvider(issue.lang));
    return unit;
  }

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
                            generateKey: ValueKey<String>(
                              'translation-issue-generate-$i',
                            ),
                            writeKey: ValueKey<String>(
                              'translation-issue-write-$i',
                            ),
                            onOpen: () =>
                                Navigator.of(sheetContext).pop(issues[i]),
                            onGenerate: _canGenerate(issues[i])
                                ? generate
                                : null,
                            onWrite: _canAct(issues[i]) ? write : null,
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

/// A row can be acted on in place only when the server gave exact
/// coordinates for the string.
bool _canAct(TranslationIssue issue) =>
    issue.lang.isNotEmpty &&
    issue.entityId.isNotEmpty &&
    issue.field.isNotEmpty;

/// Approved strings are never regenerated (the server answers 409 as well).
bool _canGenerate(TranslationIssue issue) =>
    _canAct(issue) && issue.reason != 'REVIEWED';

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

/// One issue line: entity, field, language and reason, with per-string
/// Generate/Write actions and its own action into the review queue
/// (FIX.3/D-FF-04 one action per group; FIX.4/IMP-03 in-place fixes).
class TranslationIssueRow extends StatefulWidget {
  const TranslationIssueRow({
    required this.issue,
    required this.strings,
    this.onOpen,
    this.onGenerate,
    this.onWrite,
    this.openKey,
    this.generateKey,
    this.writeKey,
    super.key,
  });

  final TranslationIssue issue;
  final UiStrings strings;
  final VoidCallback? onOpen;
  final TranslationIssueGenerate? onGenerate;
  final TranslationIssueWrite? onWrite;
  final Key? openKey;
  final Key? generateKey;
  final Key? writeKey;

  @override
  State<TranslationIssueRow> createState() => _TranslationIssueRowState();
}

class _TranslationIssueRowState extends State<TranslationIssueRow> {
  final TextEditingController _controller = TextEditingController();
  bool _busyGenerate = false;
  bool _busyWrite = false;
  bool _writing = false;
  bool _written = false;
  String? _generatedBody;
  String? _resultText;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  bool get _writeTextEmpty => _controller.text.trim().isEmpty;

  Future<void> _runGenerate() async {
    final generate = widget.onGenerate;
    if (generate == null || _busyGenerate || _busyWrite) return;
    setState(() {
      _busyGenerate = true;
      _errorText = null;
    });
    try {
      final unit = await generate(widget.issue);
      if (!mounted) return;
      setState(() {
        _generatedBody = unit.trimmedText;
        _resultText = widget.strings(
          PlatformAdminKeys.pageTranslationReviewBlockedGeneratedPending,
        );
        if (_writing) _controller.text = unit.trimmedText;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _errorText = _actionError(widget.strings, error));
    } finally {
      if (mounted) setState(() => _busyGenerate = false);
    }
  }

  void _openWrite() {
    if (widget.onWrite == null || _busyGenerate || _busyWrite) return;
    setState(() {
      _writing = true;
      _errorText = null;
      _controller.text = _generatedBody ?? _controller.text;
    });
  }

  Future<void> _runWrite() async {
    final write = widget.onWrite;
    if (write == null || _busyWrite || _busyGenerate || _writeTextEmpty) return;
    setState(() {
      _busyWrite = true;
      _errorText = null;
    });
    try {
      final unit = await write(widget.issue, _controller.text.trim());
      if (!mounted) return;
      setState(() {
        _written = true;
        _writing = false;
        _generatedBody = unit.trimmedText;
        _resultText = widget.strings(
          PlatformAdminKeys.pageTranslationReviewBlockedWritten,
        );
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _errorText = _actionError(widget.strings, error));
    } finally {
      if (mounted) setState(() => _busyWrite = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final issue = widget.issue;
    final strings = widget.strings;
    final hasActions =
        (widget.onGenerate != null && !_written) ||
        (widget.onWrite != null && !_written) ||
        widget.onOpen != null;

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
          if (_generatedBody != null && _generatedBody!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              _generatedBody!,
              key: const Key('translation-issue-generated-body'),
              style: context.ptType.body,
            ),
          ],
          if (_resultText != null) ...[
            const SizedBox(height: 4),
            Text(
              _resultText!,
              key: const Key('translation-issue-result'),
              style: context.ptType.meta.copyWith(
                color: PtPalette.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (_errorText != null) ...[
            const SizedBox(height: 4),
            Text(
              _errorText!,
              key: const Key('translation-issue-error'),
              style: context.ptType.meta.copyWith(color: PtPalette.danger),
            ),
          ],
          if (_writing && !_written) ...[
            const SizedBox(height: 8),
            PtField(
              key: const Key('translation-issue-write-field'),
              label: strings(
                PlatformAdminKeys.pageTranslationReviewBlockedWriteLabel,
              ),
              controller: _controller,
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PtButton(
                    label: strings(CommonKeys.buttonCancel),
                    variant: PtButtonVariant.ghost,
                    onPressed: _busyWrite
                        ? null
                        : () => setState(() => _writing = false),
                  ),
                  PtButton(
                    key: const Key('translation-issue-write-save'),
                    label: strings(CommonKeys.buttonSave),
                    variant: PtButtonVariant.tonal,
                    busy: _busyWrite,
                    onPressed: _writeTextEmpty ? null : _runWrite,
                  ),
                ],
              ),
            ),
          ],
          if (!_writing && hasActions) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  if (widget.onGenerate != null && !_written)
                    PtButton(
                      key: widget.generateKey,
                      label: strings(
                        PlatformAdminKeys.pageTranslationReviewBlockedGenerate,
                      ),
                      variant: PtButtonVariant.tonal,
                      busy: _busyGenerate,
                      onPressed: _runGenerate,
                    ),
                  if (widget.onWrite != null && !_written)
                    PtButton(
                      key: widget.writeKey,
                      label: strings(
                        PlatformAdminKeys.pageTranslationReviewBlockedWrite,
                      ),
                      variant: PtButtonVariant.tonal,
                      onPressed: _openWrite,
                    ),
                  if (widget.onOpen != null)
                    PtButton(
                      key: widget.openKey,
                      label: strings(
                        PlatformAdminKeys.pageTranslationReviewBlockedOpen,
                      ),
                      variant: PtButtonVariant.tonal,
                      onPressed: widget.onOpen,
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Maps a failed in-place action to the row's inline copy: the already
/// approved and provider-down states get their served reason, everything
/// else falls back to the generic state error.
String _actionError(UiStrings strings, Object error) {
  if (error is ApiFailure) {
    if (error.code == 'TRANSLATION_ALREADY_REVIEWED' ||
        error.statusCode == 409) {
      return strings(
        PlatformAdminKeys.pageTranslationReviewBlockedAlreadyApproved,
      );
    }
    if (error.code == 'TRANSLATION_PROVIDER_UNAVAILABLE' ||
        error.code == 'TRANSLATION_PROVIDER_OUTPUT_INVALID' ||
        error.statusCode == 503) {
      return strings(
        PlatformAdminKeys.pageTranslationReviewBlockedProviderDown,
      );
    }
  }
  return strings(CommonKeys.stateError);
}
