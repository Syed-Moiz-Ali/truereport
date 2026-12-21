import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/l10n.dart';

import '../../platform_config_models.dart';
import '../../platform_providers.dart';
import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';

/// REC-05 (MPI-01): edits the ordered measurement-point labels of a
/// multi-point item. The list is the configuration the technician sheet
/// serves; an unset list keeps [defaultMultiPointLabels].
class MultiPointLabelsSection extends ConsumerStatefulWidget {
  const MultiPointLabelsSection({
    super.key,
    required this.labels,
    required this.editable,
    required this.onSave,
  });

  /// Configured labels; empty means "not configured" (default).
  final List<String> labels;
  final bool editable;
  final Future<void> Function(List<String> labels) onSave;

  @override
  ConsumerState<MultiPointLabelsSection> createState() =>
      MultiPointLabelsSectionState();
}

class MultiPointLabelsSectionState
    extends ConsumerState<MultiPointLabelsSection> {
  static const int minPoints = 2;
  static const int maxPoints = 12;

  late List<TextEditingController> _controllers;
  List<String?> _errors = const <String?>[];
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _controllers = _initial();
  }

  List<TextEditingController> _initial() {
    final source = widget.labels.isEmpty
        ? defaultMultiPointLabels
        : widget.labels;
    return [for (final label in source) TextEditingController(text: label)];
  }

  @override
  void didUpdateWidget(covariant MultiPointLabelsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameLabels(oldWidget.labels, widget.labels)) {
      for (final controller in _controllers) {
        controller.dispose();
      }
      _controllers = _initial();
      _errors = const <String?>[];
      _error = null;
    }
  }

  static bool _sameLabels(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  List<String> get _trimmed => [
    for (final controller in _controllers) controller.text.trim(),
  ];

  void _add() {
    if (_controllers.length >= maxPoints) return;
    setState(() {
      _controllers.add(TextEditingController());
      _errors = const <String?>[];
      _error = null;
    });
  }

  void _remove(int index) {
    if (_controllers.length <= minPoints) return;
    setState(() {
      _controllers.removeAt(index).dispose();
      _errors = const <String?>[];
      _error = null;
    });
  }

  void _move(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _controllers.length) return;
    setState(() {
      final controller = _controllers.removeAt(index);
      _controllers.insert(target, controller);
      _errors = const <String?>[];
      _error = null;
    });
  }

  /// Trimmed, non-blank, case-insensitively unique and within the count range.
  bool _validate() {
    final labels = _trimmed;
    final seen = <String>{};
    final errors = List<String?>.filled(labels.length, null);
    for (var i = 0; i < labels.length; i++) {
      final normalized = labels[i].toLowerCase();
      if (labels[i].isEmpty || !seen.add(normalized)) {
        errors[i] = 'invalid';
      }
    }
    final countInvalid = labels.length < minPoints || labels.length > maxPoints;
    setState(() {
      _errors = errors;
      _error = countInvalid || errors.any((error) => error != null)
          ? ref.read(uiStringsProvider)(CommonKeys.validationRequired)
          : null;
    });
    return _error == null;
  }

  Future<void> save() async {
    if (_saving || !widget.editable || !_validate()) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(_trimmed);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: PtPalette.accent,
          content: Text(
            ref.read(uiStringsProvider)(CommonKeys.buttonSave),
            style: context.ptType.body.copyWith(color: PtPalette.onAccent),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(uiStringsProvider);
    final type = context.ptType;
    final preview = _trimmed;
    return Column(
      key: const Key('multi-point-labels-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PtSurface(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings(PlatformAdminKeys.fieldItemMultiPoint),
                      style: type.panelTitle,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_controllers.length} / $maxPoints',
                      style: type.meta,
                    ),
                  ],
                ),
              ),
              if (widget.editable)
                PtButton(
                  key: const Key('multi-point-label-add'),
                  label: strings(PlatformAdminKeys.buttonOptionValueAdd),
                  variant: PtButtonVariant.tonal,
                  onPressed: _controllers.length < maxPoints ? _add : null,
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          key: const Key('multi-point-label-preview'),
          spacing: 6,
          runSpacing: 6,
          children: [
            for (var i = 0; i < preview.length; i++)
              PtPill(
                key: Key('multi-point-label-pill-$i'),
                label: preview[i].isEmpty ? '?' : preview[i],
                tone: PtTone.info,
                showDot: false,
              ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          PtBanner(
            key: const Key('multi-point-label-error'),
            tone: PtTone.danger,
            message: _error!,
          ),
        ],
        const SizedBox(height: 12),
        for (var i = 0; i < _controllers.length; i++) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: PtField(
                  key: Key('multi-point-label-field-$i'),
                  label: '${i + 1}',
                  controller: _controllers[i],
                  errorText: _errors.length > i && _errors[i] != null
                      ? strings(CommonKeys.validationRequired)
                      : null,
                  onChanged: (_) {
                    if (_error != null ||
                        (_errors.length > i && _errors[i] != null)) {
                      setState(() {
                        _error = null;
                        _errors = const <String?>[];
                      });
                    } else {
                      setState(() {});
                    }
                  },
                ),
              ),
              if (widget.editable) ...[
                const SizedBox(width: 4),
                PtIconButton(
                  key: Key('multi-point-label-up-$i'),
                  icon: Icons.arrow_upward_rounded,
                  semanticLabel: strings(CommonKeys.buttonPrevious),
                  onPressed: i > 0 ? () => _move(i, -1) : null,
                ),
                PtIconButton(
                  key: Key('multi-point-label-down-$i'),
                  icon: Icons.arrow_downward_rounded,
                  semanticLabel: strings(CommonKeys.buttonNext),
                  onPressed: i < _controllers.length - 1
                      ? () => _move(i, 1)
                      : null,
                ),
                PtIconButton(
                  key: Key('multi-point-label-remove-$i'),
                  icon: Icons.delete_outline_rounded,
                  semanticLabel: strings(CommonKeys.buttonDelete),
                  onPressed: _controllers.length > minPoints
                      ? () => _remove(i)
                      : null,
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
        ],
        if (widget.editable) ...[
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: PtButton(
              key: const Key('multi-point-label-save'),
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
}
