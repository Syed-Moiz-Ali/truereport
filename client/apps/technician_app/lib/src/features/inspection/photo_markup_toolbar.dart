import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'photo_markup_painter.dart';

/// Top bar for the markup page (T4b, light Torque chrome): back,
/// title, undo and clear icon actions (48px, legacy keys preserved).
class MarkupBar extends StatelessWidget {
  const MarkupBar({
    required this.title,
    required this.canUndo,
    required this.onClose,
    required this.onUndo,
    required this.onClear,
    super.key,
  });

  final String title;
  final bool canUndo;
  final VoidCallback onClose;
  final VoidCallback onUndo;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      decoration: const BoxDecoration(
        color: TorquePalette.surface,
        border: Border(bottom: BorderSide(color: TorquePalette.border)),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(
        TorqueTokens.s12,
        TorqueTokens.s8,
        TorqueTokens.s12,
        TorqueTokens.s8,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          TorqueIconButton(
            key: const Key('markup-close'),
            icon: rtl ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded,
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: onClose,
          ),
          const SizedBox(width: TorqueTokens.s12),
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              style: type.section.copyWith(fontSize: 16, height: 22 / 16),
            ),
          ),
          const SizedBox(width: TorqueTokens.s8),
          TorqueIconButton(
            key: const Key('markup-undo'),
            icon: Icons.undo_rounded,
            tooltip: t(TechnicianKeys.technicianUndo),
            onPressed: canUndo ? onUndo : null,
          ),
          const SizedBox(width: TorqueTokens.s8),
          TorqueIconButton(
            key: const Key('markup-clear'),
            icon: Icons.layers_clear_outlined,
            tooltip: t(TechnicianKeys.technicianClear),
            onPressed: canUndo ? onClear : null,
          ),
        ],
      ),
    );
  }
}

/// Bottom dock for the markup page (T4b): tool chips (pen / arrow /
/// rectangle), the single signal-red colour, Cancel + Save.
class MarkupDock extends StatelessWidget {
  const MarkupDock({
    required this.tool,
    required this.canUndo,
    required this.saving,
    required this.onTool,
    required this.onCancel,
    required this.onSave,
    super.key,
  });

  final MarkupTool tool;
  final bool canUndo;
  final bool saving;
  final ValueChanged<MarkupTool> onTool;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;

    final saveButton = TorqueButton(
      key: const Key('markup-save'),
      label: canUndo
          ? t(TechnicianKeys.technicianMarkupSave)
          : t(TechnicianKeys.technicianMarkupEmpty),
      icon: canUndo ? Icons.check_rounded : null,
      loading: saving,
      expand: true,
      onPressed: canUndo && !saving ? onSave : null,
    );
    final cancelButton = TorqueButton(
      key: const Key('markup-cancel'),
      label: t(TechnicianKeys.cancel),
      variant: TorqueButtonVariant.ghost,
      expand: true,
      onPressed: saving ? null : onCancel,
    );

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: TorquePalette.surface,
        border: Border(top: BorderSide(color: TorquePalette.border)),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                TorqueTokens.s16,
                TorqueTokens.s12,
                TorqueTokens.s16,
                TorqueTokens.s12,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: TorqueTokens.s8,
                    runSpacing: TorqueTokens.s8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Wrap(
                        spacing: TorqueTokens.s8,
                        runSpacing: TorqueTokens.s8,
                        children: [
                          _ToolChip(
                            key: const Key('markup-tool-pen'),
                            label: t(TechnicianKeys.technicianMarkupPen),
                            icon: Icons.gesture_rounded,
                            selected: tool == MarkupTool.pen,
                            onTap: () => onTool(MarkupTool.pen),
                          ),
                          _ToolChip(
                            key: const Key('markup-tool-arrow'),
                            label: t(TechnicianKeys.technicianMarkupArrow),
                            icon: Icons.north_east_outlined,
                            selected: tool == MarkupTool.arrow,
                            onTap: () => onTool(MarkupTool.arrow),
                          ),
                          _ToolChip(
                            key: const Key('markup-tool-rectangle'),
                            label: t(TechnicianKeys.technicianMarkupRectangle),
                            icon: Icons.rectangle_outlined,
                            selected: tool == MarkupTool.rectangle,
                            onTap: () => onTool(MarkupTool.rectangle),
                          ),
                        ],
                      ),
                      // Single colour: static signal-red indicator (T4b A1).
                      Container(
                        key: const Key('markup-colour-red'),
                        height: 44,
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: const BoxDecoration(
                                color: TorquePalette.danger,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: TorqueTokens.s8),
                            Text(
                              t(TechnicianKeys.technicianMarkupColorRed),
                              style: type.meta.copyWith(
                                color: TorquePalette.ink2,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: TorqueTokens.s12),
                  if (highScale) ...[
                    saveButton,
                    const SizedBox(height: TorqueTokens.s8),
                    cancelButton,
                  ] else
                    Row(
                      children: [
                        Expanded(child: cancelButton),
                        const SizedBox(width: TorqueTokens.s12),
                        Expanded(flex: 2, child: saveButton),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolChip extends StatelessWidget {
  const _ToolChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? TorquePalette.accentSoft : TorquePalette.surface,
        borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: TorqueTokens.s12,
              vertical: TorqueTokens.s8,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(TorqueTokens.radiusControl),
              border: Border.all(
                color: selected
                    ? TorquePalette.accent
                    : TorquePalette.borderStrong,
                width: selected ? 2 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: selected ? TorquePalette.accent : TorquePalette.ink2,
                ),
                const SizedBox(width: TorqueTokens.s8),
                Text(
                  label,
                  style: type.bodySm.copyWith(
                    color: TorquePalette.ink,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
