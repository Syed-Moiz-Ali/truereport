import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/l10n.dart';
import 'package:reference_data/reference_data.dart';

import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../reference_status_lookup.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';

/// Evidence-type choices for the rule editor: the client 'NONE' sentinel
/// ("no evidence required" — not server taxonomy) plus the served
/// enumsProvider('evidence-type') codes.
List<String> _evidenceTypeChoices(Iterable<ReferenceRecord>? records) =>
    <String>[
      'NONE',
      for (final r in records ?? const <ReferenceRecord>[])
        if (r.selectable) r.code,
    ];

// Drafts are built before the served records load, so initial
// normalization only canonicalizes case/emptiness. Once the served
// records arrive (see the listenManual in initState), drafts are
// re-normalized against the served choices so the dropdown display
// and the saved value can never disagree.
String _normalizeEvidenceType(String raw, {Set<String>? allowed}) {
  final upper = raw.trim().toUpperCase();
  if (upper.isEmpty) return 'NONE';
  if (allowed == null) return upper;
  return allowed.contains(upper) ? upper : 'NONE';
}

/// Control Room rebuild of the Evidence Rules step (`?step=evidence`).
class EvidenceRulesSection extends ConsumerStatefulWidget {
  const EvidenceRulesSection({
    super.key,
    required this.resultOptions,
    required this.rules,
    required this.editable,
    required this.onSave,
  });

  final List<String> resultOptions;
  final List<EvidenceRule> rules;
  final bool editable;
  final Future<void> Function(List<EvidenceRule> rules) onSave;

  @override
  ConsumerState<EvidenceRulesSection> createState() =>
      EvidenceRulesSectionState();
}

class EvidenceRulesSectionState extends ConsumerState<EvidenceRulesSection> {
  late List<_RuleDraft> _drafts;
  ProviderSubscription<AsyncValue<List<ReferenceRecord>>>? _enumSub;
  ProviderSubscription<AsyncValue<List<ReferenceRecord>>>? _evidenceSub;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _drafts = _buildDrafts();
    if (widget.resultOptions.isEmpty && _drafts.isEmpty) {
      _enumSub = ref.listenManual<AsyncValue<List<ReferenceRecord>>>(
        enumsProvider('result'),
        (prev, next) {
          if (!mounted || _drafts.isNotEmpty) return;
          final codes = _codesFromRecords(next.value);
          if (codes.isEmpty) return;
          setState(() => _drafts = _buildDrafts(servedCodes: codes));
        },
      );
    }
    // Re-normalize drafts against the served evidence taxonomy once it
    // arrives, so display and saved values can never disagree.
    _evidenceSub = ref.listenManual<AsyncValue<List<ReferenceRecord>>>(
      enumsProvider('evidence-type'),
      (prev, next) {
        if (!mounted) return;
        final records = next.value;
        if (records == null) return;
        final allowed = _evidenceTypeChoices(records).toSet();
        setState(() {
          for (final draft in _drafts) {
            draft.requiredEvidenceType = _normalizeEvidenceType(
              draft.requiredEvidenceType,
              allowed: allowed,
            );
          }
        });
      },
    );
  }

  @override
  void didUpdateWidget(covariant EvidenceRulesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.rules, widget.rules) ||
        oldWidget.resultOptions.length != widget.resultOptions.length) {
      _disposeDrafts();
      _drafts = _buildDrafts();
    }
  }

  List<String> _codesFromRecords(Iterable<ReferenceRecord>? records) =>
      <String>[
        for (final r in records ?? const <ReferenceRecord>[])
          if (r.selectable) r.code,
      ];

  List<_RuleDraft> _buildDrafts({List<String>? servedCodes}) {
    final codes = widget.resultOptions.isNotEmpty
        ? widget.resultOptions
        : (servedCodes ??
              _codesFromRecords(ref.read(enumsProvider('result')).value));
    final byCode = <String, EvidenceRule>{
      for (final r in widget.rules) r.resultCode: r,
    };
    final evidenceRecords = ref.read(enumsProvider('evidence-type')).value;
    final allowedEvidence = evidenceRecords == null
        ? null
        : _evidenceTypeChoices(evidenceRecords).toSet();
    if (codes.isEmpty && widget.rules.isNotEmpty) {
      return widget.rules
          .map((r) => _RuleDraft(r, allowedEvidenceTypes: allowedEvidence))
          .toList();
    }
    return <String>{...codes, ...byCode.keys}.map((code) {
      final existing = byCode[code];
      return _RuleDraft(
        existing ??
            EvidenceRule(
              resultCode: code,
              minPhotos: code == 'DEFECT_FOUND' ? 1 : 0,
              minVideos: 0,
              minNotesChars: 0,
              requiredEvidenceType: 'NONE',
            ),
        allowedEvidenceTypes: allowedEvidence,
      );
    }).toList();
  }

  void _disposeDrafts() {
    for (final d in _drafts) {
      d.dispose();
    }
  }

  @override
  void dispose() {
    _enumSub?.close();
    _evidenceSub?.close();
    _disposeDrafts();
    super.dispose();
  }

  Future<void> save() async {
    if (_saving || !widget.editable) return;
    final strings = ref.read(uiStringsProvider);
    FocusNode? firstInvalidFocus;
    var hasInvalid = false;

    for (final draft in _drafts) {
      draft.minDurationError = null;
      draft.maxDurationError = null;
      if (!draft.isVideo) continue;

      final rawMin = draft.minDuration.text.trim();
      final rawMax = draft.maxDuration.text.trim();
      final parsedMin = rawMin.isEmpty ? null : int.tryParse(rawMin);
      final parsedMax = rawMax.isEmpty ? null : int.tryParse(rawMax);

      if (rawMin.isNotEmpty &&
          (parsedMin == null || parsedMin < 0 || parsedMin > 600)) {
        draft.minDurationError = strings(
          PlatformAdminKeys.evidenceRulesInvalidDuration,
        );
        firstInvalidFocus ??= draft.minDurationFocus;
        hasInvalid = true;
      }
      if (rawMax.isNotEmpty &&
          (parsedMax == null || parsedMax < 0 || parsedMax > 600)) {
        draft.maxDurationError = strings(
          PlatformAdminKeys.evidenceRulesInvalidDuration,
        );
        firstInvalidFocus ??= draft.maxDurationFocus;
        hasInvalid = true;
      }
      if (parsedMin != null && parsedMax != null && parsedMin > parsedMax) {
        draft.minDurationError ??= strings(
          PlatformAdminKeys.evidenceRulesInvalidDuration,
        );
        firstInvalidFocus ??= draft.minDurationFocus;
        hasInvalid = true;
      }
    }

    if (hasInvalid) {
      setState(
        () => _error = strings(PlatformAdminKeys.evidenceRulesInvalidDuration),
      );
      firstInvalidFocus?.requestFocus();
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(
        _drafts.map((d) => d.toRule()).toList(growable: false),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: PtPalette.accent,
          content: Text(
            strings(CommonKeys.buttonSave),
            style: context.ptType.body.copyWith(color: PtPalette.onAccent),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      final invalidRules =
          error is AppFailure && error.code == 'EVIDENCE_RULES_INVALID';
      setState(
        () => _error = strings(
          invalidRules
              ? PlatformAdminKeys.evidenceRulesInvalidDuration
              : PlatformAdminKeys.evidenceRulesSaveFailed,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _summaryFor(
    _RuleDraft draft,
    UiStrings strings,
    String resultLabel,
    Iterable<ReferenceRecord>? typeRecords,
  ) {
    final parts = <String>[];
    if (draft.minPhotos > 0) {
      parts.add(
        '${draft.minPhotos} ${draft.minPhotos == 1 ? 'photo' : 'photos'}',
      );
    }
    if (draft.minVideos > 0) {
      parts.add(
        '${draft.minVideos} ${draft.minVideos == 1 ? 'video' : 'videos'}',
      );
    }
    if (draft.isVideo) {
      final min = int.tryParse(draft.minDuration.text.trim());
      final max = int.tryParse(draft.maxDuration.text.trim());
      if (min != null && max != null) {
        parts.add('$min–$max s');
      } else if (min != null) {
        parts.add('≥$min s');
      } else if (max != null) {
        parts.add('≤$max s');
      }
    }
    if (parts.isEmpty) {
      final typeLabel = draft.requiredEvidenceType == 'NONE'
          ? strings(PlatformAdminKeys.labelEvidenceTypeNone)
          : referenceCodeLabel(
              strings,
              typeRecords,
              draft.requiredEvidenceType,
            );
      return '$resultLabel: $typeLabel';
    }
    return '$resultLabel: ${parts.join(' + ')}';
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final resultRecords = ref.watch(enumsProvider('result')).value;
    final typeRecords = ref.watch(enumsProvider('evidence-type')).value;
    final width = MediaQuery.sizeOf(context).width;
    final twoUp = width >= PtBreakpoints.tablet;

    final cards = <Widget>[
      for (final draft in _drafts)
        _buildRuleCard(
          context,
          strings,
          type,
          draft,
          resultRecords,
          typeRecords,
        ),
    ];

    return Column(
      key: const Key('evidence-rules-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PtSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                strings(PlatformAdminKeys.sectionItemEvidenceRules),
                style: type.panelTitle,
              ),
              const SizedBox(height: 4),
              Text(
                strings(PlatformAdminKeys.helpStepEvidence),
                style: type.meta,
              ),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          PtBanner(
            key: const Key('evidence-rules-error'),
            tone: PtTone.danger,
            message: _error!,
          ),
        ],
        const SizedBox(height: 16),
        if (twoUp)
          Column(
            children: [
              for (var i = 0; i < cards.length; i += 2) ...[
                if (i > 0) const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: cards[i]),
                    const SizedBox(width: 16),
                    Expanded(
                      child: i + 1 < cards.length
                          ? cards[i + 1]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ],
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(height: 16),
                cards[i],
              ],
            ],
          ),
        if (widget.editable) ...[
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: PtButton(
              key: const Key('evidence-rules-save'),
              label: strings(CommonKeys.buttonSave),
              variant: PtButtonVariant.tonal,
              busy: _saving,
              onPressed: _saving ? null : save,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildRuleCard(
    BuildContext context,
    UiStrings strings,
    PtType type,
    _RuleDraft draft,
    Iterable<ReferenceRecord>? resultRecords,
    Iterable<ReferenceRecord>? typeRecords,
  ) {
    final code = draft.resultCode;
    final evidenceChoices = _evidenceTypeChoices(typeRecords);
    final resultLabel = referenceCodeLabel(strings, resultRecords, code);
    final tone = ptToneFromString(
      referenceRecordForStatus(resultRecords, code)?.tone,
    );

    return PtSurface(
      key: Key('evidence-rule-card-$code'),
      header: Row(
        children: [
          Expanded(child: Text(resultLabel, style: type.cardTitle)),
          const SizedBox(width: 8),
          PtPill(label: resultLabel, tone: tone),
        ],
      ),
      child: IgnorePointer(
        ignoring: !widget.editable,
        child: Opacity(
          opacity: widget.editable ? 1.0 : 0.65,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                strings(PlatformAdminKeys.fieldEvidenceRequiredEvidenceType),
                style: type.meta.copyWith(color: PtPalette.ink),
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                key: Key('evidence-rule-type-$code'),
                initialValue:
                    evidenceChoices.contains(draft.requiredEvidenceType)
                    ? draft.requiredEvidenceType
                    : 'NONE',
                isExpanded: true,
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
                    borderSide: const BorderSide(
                      color: PtPalette.focus,
                      width: 2,
                    ),
                  ),
                ),
                items: [
                  for (final choice in evidenceChoices)
                    DropdownMenuItem<String>(
                      value: choice,
                      child: Text(
                        choice == 'NONE'
                            ? strings(PlatformAdminKeys.labelEvidenceTypeNone)
                            : referenceCodeLabel(strings, typeRecords, choice),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => draft.requiredEvidenceType = value);
                  }
                },
              ),
              const SizedBox(height: 16),
              _CountStepperRow(
                label: strings(PlatformAdminKeys.fieldEvidenceMinPhotos),
                value: draft.minPhotos,
                min: 0,
                max: 10,
                decKey: Key('evidence-photos-dec-$code'),
                incKey: Key('evidence-photos-inc-$code'),
                onChanged: (v) => setState(() => draft.minPhotos = v),
              ),
              const SizedBox(height: 12),
              _CountStepperRow(
                label: strings(PlatformAdminKeys.fieldEvidenceMinVideos),
                value: draft.minVideos,
                min: 0,
                max: 5,
                decKey: Key('evidence-videos-dec-$code'),
                incKey: Key('evidence-videos-inc-$code'),
                onChanged: (v) => setState(() => draft.minVideos = v),
              ),
              if (draft.isVideo) ...[
                const SizedBox(height: 16),
                Text(
                  strings(PlatformAdminKeys.fieldEvidenceDurationHelper),
                  style: type.micro,
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: PtField(
                          key: Key('evidence-min-duration-$code'),
                          label: strings(
                            PlatformAdminKeys.fieldEvidenceMinDuration,
                          ),
                          controller: draft.minDuration,
                          focusNode: draft.minDurationFocus,
                          errorText: draft.minDurationError,
                          onChanged: (_) => setState(() {
                            draft.minDurationError = null;
                          }),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: PtField(
                          key: Key('evidence-max-duration-$code'),
                          label: strings(
                            PlatformAdminKeys.fieldEvidenceMaxDuration,
                          ),
                          controller: draft.maxDuration,
                          focusNode: draft.maxDurationFocus,
                          errorText: draft.maxDurationError,
                          onChanged: (_) => setState(() {
                            draft.maxDurationError = null;
                          }),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              PtSurface(
                tone: PtSurfaceTone.sunken,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Text(
                  _summaryFor(draft, strings, resultLabel, typeRecords),
                  key: Key('evidence-rule-summary-$code'),
                  style: type.meta.copyWith(color: PtPalette.ink),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountStepperRow extends StatelessWidget {
  const _CountStepperRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.decKey,
    required this.incKey,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final Key decKey;
  final Key incKey;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Row(
      children: [
        Expanded(child: Text(label, style: type.body)),
        PtIconButton(
          key: decKey,
          icon: Icons.remove_rounded,
          semanticLabel: label,
          onPressed: value > min ? () => onChanged(value - 1) : null,
        ),
        SizedBox(
          width: 32,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: type.number.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        PtIconButton(
          key: incKey,
          icon: Icons.add_rounded,
          semanticLabel: label,
          onPressed: value < max ? () => onChanged(value + 1) : null,
        ),
      ],
    );
  }
}

class _RuleDraft {
  _RuleDraft(EvidenceRule rule, {Set<String>? allowedEvidenceTypes})
    : resultCode = rule.resultCode,
      requiredEvidenceType = _normalizeEvidenceType(
        rule.requiredEvidenceType,
        allowed: allowedEvidenceTypes,
      ),
      minPhotos = rule.minPhotos.clamp(0, 10),
      minVideos = rule.minVideos.clamp(0, 5),
      minDuration = TextEditingController(
        text: rule.minDurationSeconds?.toString() ?? '',
      ),
      maxDuration = TextEditingController(
        text: rule.maxDurationSeconds?.toString() ?? '',
      );

  final String resultCode;
  String requiredEvidenceType;
  int minPhotos;
  int minVideos;
  final TextEditingController minDuration;
  final TextEditingController maxDuration;
  final FocusNode minDurationFocus = FocusNode();
  final FocusNode maxDurationFocus = FocusNode();
  String? minDurationError;
  String? maxDurationError;

  bool get isVideo => requiredEvidenceType == 'VIDEO' || minVideos > 0;

  EvidenceRule toRule() => EvidenceRule(
    resultCode: resultCode,
    minPhotos: minPhotos,
    minVideos: minVideos,
    minNotesChars: 0,
    requiredEvidenceType: requiredEvidenceType,
    minDurationSeconds: isVideo ? int.tryParse(minDuration.text.trim()) : null,
    maxDurationSeconds: isVideo ? int.tryParse(maxDuration.text.trim()) : null,
  );

  void dispose() {
    minDuration.dispose();
    maxDuration.dispose();
    minDurationFocus.dispose();
    maxDurationFocus.dispose();
  }
}
