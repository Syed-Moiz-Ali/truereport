import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';

import '../../platform_providers.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';
import 'inline_translation_models.dart';
import 'inline_translation_providers.dart';
import 'translation_review_models.dart';

/// One field's translation editor inside a language tab: the stored state
/// badge, the editable text, and the per-field server actions.
///
/// Actions reuse the existing content translation API (generate / write /
/// review); the server stays the permission gate. [onServerRow] reports the
/// text the server now stores so the parent can keep its dirty tracking exact.
class TranslationFieldEditor extends ConsumerStatefulWidget {
  const TranslationFieldEditor({
    super.key,
    required this.entityType,
    required this.entityId,
    required this.lang,
    required this.spec,
    required this.controller,
    required this.onServerRow,
  });

  final String entityType;
  final String entityId;
  final String lang;
  final TranslationFieldSpec spec;
  final TextEditingController controller;
  final void Function(String text) onServerRow;

  @override
  ConsumerState<TranslationFieldEditor> createState() =>
      _TranslationFieldEditorState();
}

class _TranslationFieldEditorState
    extends ConsumerState<TranslationFieldEditor> {
  String? _statusOverride;
  bool _busy = false;

  ContentUnitQuery get _query => ContentUnitQuery(
    entityType: widget.entityType,
    entityId: widget.entityId,
    field: widget.spec.field,
    lang: widget.lang,
    sourceText: widget.spec.sourceText,
  );

  @override
  void didUpdateWidget(covariant TranslationFieldEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entityId != widget.entityId ||
        oldWidget.lang != widget.lang ||
        oldWidget.spec.field != widget.spec.field ||
        oldWidget.spec.sourceText != widget.spec.sourceText) {
      _statusOverride = null;
    }
  }

  void _applyServerRow(String? status, String text) {
    if (text.isNotEmpty) widget.controller.text = text;
    _statusOverride = status;
    ref.invalidate(contentUnitProvider(_query));
    widget.onServerRow(widget.controller.text.trim());
    if (mounted) setState(() {});
  }

  Future<void> _generate() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final unit = await ref
          .read(platformConfigApiProvider)
          .generateContentTranslation(
            entityType: widget.entityType,
            entityId: widget.entityId,
            field: widget.spec.field,
            lang: widget.lang,
          );
      _applyServerRow(unit.status, unit.trimmedText);
      _toast(PlatformAdminKeys.pageTranslationReviewBlockedGeneratedPending);
    } catch (error) {
      _toast(_actionError(error), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final text = widget.controller.text.trim();
    if (_busy || text.isEmpty) return;
    setState(() => _busy = true);
    try {
      final unit = await ref
          .read(platformConfigApiProvider)
          .writeContentTranslation(
            entityType: widget.entityType,
            entityId: widget.entityId,
            field: widget.spec.field,
            lang: widget.lang,
            text: text,
          );
      _applyServerRow(unit.status, unit.trimmedText);
      _toast(PlatformAdminKeys.manualTranslationsToastSaved);
    } catch (error) {
      _toast(_actionError(error), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _review(String action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final item = await ref
          .read(platformConfigApiProvider)
          .reviewContent(
            entityType: widget.entityType,
            entityId: widget.entityId,
            field: widget.spec.field,
            lang: widget.lang,
            action: action,
          );
      _applyServerRow(item.status, '');
    } catch (error) {
      _toast(_actionError(error), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(UiMessageKey key, {bool isError = false}) {
    if (!mounted) return;
    final strings = ref.read(uiStringsProvider);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: isError ? PtPalette.danger : PtPalette.accent,
          content: Text(
            strings(key),
            style: context.ptType.body.copyWith(color: PtPalette.onAccent),
          ),
        ),
      );
  }

  /// Provider/approval failures get their served copy; everything else the
  /// generic state error. Codes are compared, never mapped to UI labels here.
  UiMessageKey _actionError(Object error) {
    var code = '';
    var status = 0;
    if (error is AppFailure) {
      code = error.code;
      status = error.statusCode ?? 0;
    }
    if (code == 'TRANSLATION_ALREADY_REVIEWED' || status == 409) {
      return PlatformAdminKeys.pageTranslationReviewBlockedAlreadyApproved;
    }
    if (code == 'TRANSLATION_PROVIDER_UNAVAILABLE' ||
        code == 'TRANSLATION_PROVIDER_OUTPUT_INVALID' ||
        status == 503) {
      return PlatformAdminKeys.pageTranslationReviewBlockedProviderDown;
    }
    return CommonKeys.stateError;
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final spec = widget.spec;
    final unitAsync = ref.watch(contentUnitProvider(_query));
    final fetched = unitAsync.asData?.value;
    if (fetched != null &&
        fetched.trimmedText.isNotEmpty &&
        widget.controller.text.trim().isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || widget.controller.text.trim().isNotEmpty) return;
        widget.controller.text = fetched.trimmedText;
      });
    }
    final status = _statusOverride ?? fetched?.status;
    final canReview =
        status == ContentTranslationState.pendingReview ||
        status == ContentTranslationState.stale;
    final canGenerate = status != ContentTranslationState.reviewed;
    final rtl = bundledIsRtlCode(widget.lang);

    return Column(
      key: Key('inline-translation-field-${widget.lang}-${widget.spec.field}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                spec.label,
                style: type.body.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            TranslationStateBadge(
              key: Key(
                'inline-translation-badge-${widget.lang}-${widget.spec.field}',
              ),
              strings: strings,
              status: status,
              hasText: widget.controller.text.trim().isNotEmpty,
            ),
          ],
        ),
        if (spec.sourceText.trim().isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            spec.sourceText,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: type.meta.copyWith(color: PtPalette.muted),
          ),
        ],
        const SizedBox(height: 8),
        Directionality(
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: spec.multiline
              ? MultilineTranslationField(
                  key: Key(
                    'inline-translation-input-${widget.lang}-${widget.spec.field}',
                  ),
                  controller: widget.controller,
                )
              : PtField(
                  key: Key(
                    'inline-translation-input-${widget.lang}-${widget.spec.field}',
                  ),
                  label: strings(
                    PlatformAdminKeys.manualTranslationsTranslation,
                  ),
                  controller: widget.controller,
                ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.end,
          children: [
            if (canGenerate)
              PtButton(
                key: Key(
                  'inline-translation-generate-${widget.lang}-${widget.spec.field}',
                ),
                label: strings(
                  PlatformAdminKeys.pageTranslationReviewBlockedGenerate,
                ),
                variant: PtButtonVariant.tonal,
                busy: _busy,
                onPressed: _generate,
              ),
            PtButton(
              key: Key(
                'inline-translation-save-${widget.lang}-${widget.spec.field}',
              ),
              label: strings(CommonKeys.buttonSave),
              variant: PtButtonVariant.tonal,
              busy: _busy,
              onPressed: widget.controller.text.trim().isEmpty ? null : _save,
            ),
            if (canReview) ...[
              PtButton(
                key: Key(
                  'inline-translation-approve-${widget.lang}-${widget.spec.field}',
                ),
                label: strings(
                  PlatformAdminKeys.pageTranslationReviewActionApprove,
                ),
                variant: PtButtonVariant.tonal,
                busy: _busy,
                onPressed: () => _review(TranslationReviewAction.approve),
              ),
              PtButton(
                key: Key(
                  'inline-translation-reject-${widget.lang}-${widget.spec.field}',
                ),
                label: strings(
                  PlatformAdminKeys.pageTranslationReviewActionReject,
                ),
                variant: PtButtonVariant.ghost,
                busy: _busy,
                onPressed: () => _review(TranslationReviewAction.reject),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// Inline state pill: reviewed / pending review / stale / draft / missing.
class TranslationStateBadge extends StatelessWidget {
  const TranslationStateBadge({
    super.key,
    required this.strings,
    required this.status,
    required this.hasText,
  });

  final UiStrings strings;
  final String? status;
  final bool hasText;

  @override
  Widget build(BuildContext context) {
    final effective =
        status ?? (hasText ? ContentTranslationState.draft : null);
    return PtPill(
      label: switch (effective) {
        ContentTranslationState.reviewed => strings(
          PlatformAdminKeys.pageTranslationReviewFilterReviewed,
        ),
        ContentTranslationState.pendingReview => strings(
          PlatformAdminKeys.pageTranslationReviewFilterPending,
        ),
        ContentTranslationState.stale => strings(
          PlatformAdminKeys.pageTranslationReviewFilterStale,
        ),
        ContentTranslationState.draft => strings(
          PlatformAdminKeys.manualTranslationsStatusDraft,
        ),
        _ => strings(PlatformAdminKeys.manualTranslationsHintMissing),
      },
      tone: switch (effective) {
        ContentTranslationState.reviewed => PtTone.success,
        ContentTranslationState.pendingReview => PtTone.warning,
        ContentTranslationState.stale => PtTone.danger,
        _ => PtTone.neutral,
      },
      showDot: false,
    );
  }
}

/// Multi-line translation input matching [PtField]'s frame.
class MultilineTranslationField extends StatelessWidget {
  const MultilineTranslationField({super.key, required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return TextField(
      controller: controller,
      minLines: 2,
      maxLines: 5,
      style: type.body,
      decoration: InputDecoration(
        filled: true,
        fillColor: PtPalette.card,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(PtShape.field),
          borderSide: const BorderSide(color: PtPalette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(PtShape.field),
          borderSide: const BorderSide(color: PtPalette.focus, width: 2),
        ),
      ),
    );
  }
}
