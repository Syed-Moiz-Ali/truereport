import 'package:flutter/material.dart';
import 'package:l10n/l10n.dart';
import 'package:template_editor/template_editor.dart';

import '../../ui/pt_palette.dart';
import '../../ui/pt_primitives.dart';
import '../../ui/pt_tokens.dart';

/// TPL4-01: optional stage configuration of one template version.
///
/// Stages are an ordered grouping of the version's items. The section edits
/// the shared [TemplateEditorController] in place (add / rename / reorder /
/// remove stages, assign items) and hands persistence to [onSave]; it renders
/// nothing when stages are disabled and the version has none yet (Q141 keeps
/// the feature OFF in the pilot by default).
class TemplateStageSection extends StatefulWidget {
  const TemplateStageSection({
    super.key,
    required this.controller,
    required this.editable,
    required this.saving,
    required this.onSave,
  });

  final TemplateEditorController controller;
  final bool editable;
  final bool saving;
  final Future<void> Function() onSave;

  @override
  State<TemplateStageSection> createState() => _TemplateStageSectionState();
}

class _TemplateStageSectionState extends State<TemplateStageSection> {
  final TextEditingController _newStage = TextEditingController();

  @override
  void dispose() {
    _newStage.dispose();
    super.dispose();
  }

  TemplateEditorController get _editor => widget.controller;

  /// Applies one editor mutation and rebuilds this section. The section does
  /// not listen to the controller: hydration happens during the parent's
  /// build, so a listener would setState mid-build.
  void _mutate(void Function() mutation) {
    setState(mutation);
  }

  String _itemLabel(String itemVersionId) {
    for (final item in _editor.items) {
      if (item.itemVersionId == itemVersionId) return item.label;
    }
    return itemVersionId;
  }

  Future<void> _addStage() async {
    final name = _newStage.text;
    _mutate(() {
      if (_editor.addStage(name)) _newStage.clear();
    });
  }

  Future<void> _editStage(int index) async {
    final edited = await showPtModal<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _StageNameDialog(
        key: const Key('template-stage-name-dialog'),
        initial: _editor.stages[index].name,
      ),
    );
    if (edited != null && mounted) {
      _mutate(() => _editor.renameStage(index, edited));
    }
  }

  Future<void> _assignItem(int stageIndex) async {
    final candidates = _editor.unassignedItems;
    if (candidates.isEmpty) return;
    final picked = await showPtModal<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (dialogContext) => PtDialog(
        key: const Key('template-stage-item-picker'),
        title: UiStrings.of(dialogContext)(CommonKeys.labelItems),
        child: Flexible(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in candidates)
                  ListTile(
                    key: Key('template-stage-item-${item.itemVersionId}'),
                    title: Text(item.label, style: dialogContext.ptType.body),
                    subtitle: Text(
                      item.code,
                      style: dialogContext.ptType.micro,
                    ),
                    onTap: () =>
                        Navigator.of(dialogContext).pop(item.itemVersionId),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (picked != null && mounted) {
      _mutate(() => _editor.assignItemToStage(stageIndex, picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    final type = context.ptType;
    final stages = _editor.stages;

    return PtSurface(
      key: const Key('template-builder-stages'),
      header: Row(
        children: [
          Expanded(
            child: Text(
              strings(PlatformAdminKeys.checklistEditorStepRailTitle),
              style: type.panelTitle,
            ),
          ),
          if (widget.editable)
            PtButton(
              key: const Key('template-builder-save-stages'),
              label: strings(CommonKeys.buttonSave),
              variant: PtButtonVariant.tonal,
              busy: widget.saving,
              onPressed: widget.saving ? null : widget.onSave,
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < stages.length; i++) ...[
            if (i > 0) const Divider(height: 24),
            _stageRow(strings, type, i),
          ],
          if (widget.editable) ...[
            if (stages.isNotEmpty) const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: PtField(
                    key: const Key('template-stage-new-name'),
                    label: strings(
                      PlatformAdminKeys.checklistEditorStepRailTitle,
                    ),
                    hintText: strings(CommonKeys.fieldDisplayName),
                    controller: _newStage,
                  ),
                ),
                const SizedBox(width: 8),
                PtButton(
                  key: const Key('template-stage-add'),
                  label: strings(CommonKeys.buttonSave),
                  variant: PtButtonVariant.ghost,
                  icon: Icons.add_rounded,
                  onPressed: _addStage,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _stageRow(UiStrings strings, PtType type, int index) {
    final stage = _editor.stages[index];
    final total = _editor.stages.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(stage.name, style: type.body),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      stage.code.isEmpty
                          ? '${index + 1}'
                          : '${stage.code} · ${stage.itemVersionIds.length}',
                      style: type.micro.copyWith(color: PtPalette.muted),
                    ),
                  ),
                ],
              ),
            ),
            if (widget.editable) ...[
              PtIconButton(
                key: Key('template-stage-edit-$index'),
                icon: Icons.edit_outlined,
                semanticLabel: strings(CommonKeys.buttonEdit),
                onPressed: () => _editStage(index),
              ),
              PtIconButton(
                key: Key('template-stage-up-$index'),
                icon: Icons.arrow_upward_rounded,
                semanticLabel: strings(CommonKeys.buttonMoveUp),
                onPressed: index > 0
                    ? () => _mutate(() => _editor.moveStage(index, -1))
                    : null,
              ),
              PtIconButton(
                key: Key('template-stage-down-$index'),
                icon: Icons.arrow_downward_rounded,
                semanticLabel: strings(CommonKeys.buttonMoveDown),
                onPressed: index < total - 1
                    ? () => _mutate(() => _editor.moveStage(index, 1))
                    : null,
              ),
              PtIconButton(
                key: Key('template-stage-remove-$index'),
                icon: Icons.delete_outline_rounded,
                semanticLabel: strings(CommonKeys.buttonDelete),
                onPressed: () => _mutate(() => _editor.removeStage(index)),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final itemVersionId in stage.itemVersionIds)
              _AssignedItemChip(
                key: Key('template-stage-item-chip-$itemVersionId'),
                label: _itemLabel(itemVersionId),
                onRemove: widget.editable
                    ? () => _mutate(() => _editor.unassignItem(itemVersionId))
                    : null,
              ),
            if (widget.editable && _editor.unassignedItems.isNotEmpty)
              PtButton(
                key: Key('template-stage-assign-$index'),
                label: strings(PlatformAdminKeys.buttonTemplateAddItem),
                variant: PtButtonVariant.ghost,
                icon: Icons.add_rounded,
                onPressed: () => _assignItem(index),
              ),
          ],
        ),
        if (widget.editable && total > 1) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.link_rounded, size: 16, color: PtPalette.muted),
              const SizedBox(width: 6),
              DropdownButton<String>(
                key: Key('template-stage-prerequisite-$index'),
                value: _prerequisiteValue(stage, index),
                hint: Text(
                  strings(PlatformAdminKeys.fieldIssueDependsOn),
                  style: type.micro,
                ),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Icon(
                      Icons.clear_rounded,
                      size: 16,
                      color: PtPalette.muted,
                    ),
                  ),
                  for (var j = 0; j < total; j++)
                    if (j != index && _editor.stages[j].code.isNotEmpty)
                      DropdownMenuItem(
                        value: _editor.stages[j].code,
                        child: Text(_editor.stages[j].name, style: type.micro),
                      ),
                ],
                onChanged: (value) =>
                    _mutate(() => _editor.setStagePrerequisite(index, value)),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// Current prerequisite when it still names a listed stage, else null (the
  /// dropdown asserts its value exists among its items).
  String? _prerequisiteValue(TemplateEditorStage stage, int index) {
    final code = stage.prerequisiteStageCode;
    if (code == null) return null;
    for (var j = 0; j < _editor.stages.length; j++) {
      if (j != index && _editor.stages[j].code == code) return code;
    }
    return null;
  }
}

class _AssignedItemChip extends StatelessWidget {
  const _AssignedItemChip({super.key, required this.label, this.onRemove});

  final String label;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final type = context.ptType;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(10, 4, 4, 4),
      decoration: BoxDecoration(
        color: PtPalette.sunken,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: PtPalette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: type.micro,
            ),
          ),
          if (onRemove != null)
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 16),
              visualDensity: VisualDensity.compact,
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}

class _StageNameDialog extends StatefulWidget {
  const _StageNameDialog({super.key, required this.initial});

  final String initial;

  @override
  State<_StageNameDialog> createState() => _StageNameDialogState();
}

class _StageNameDialogState extends State<_StageNameDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = UiStrings.of(context);
    return PtDialog(
      title: strings(PlatformAdminKeys.checklistEditorStepRailTitle),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PtField(
            key: const Key('template-stage-name-field'),
            label: strings(CommonKeys.fieldDisplayName),
            controller: _name,
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              PtButton(
                label: strings(CommonKeys.buttonCancel),
                variant: PtButtonVariant.ghost,
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 8),
              PtButton(
                key: const Key('template-stage-name-save'),
                label: strings(CommonKeys.buttonSave),
                onPressed: () => Navigator.of(context).pop(_name.text.trim()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
