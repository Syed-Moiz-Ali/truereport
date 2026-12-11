import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// View model for one verdict row (served code + label + tone).
class ItemResultOptionData {
  const ItemResultOptionData({
    required this.code,
    required this.label,
    required this.tone,
  });

  final String code;
  final String label;
  final StatusTone tone;
}

/// Result section (T4): 64px option rows (tone icon + label + selected
/// check, single-select) with the legacy primary-3 + "More options"
/// expander. Amber only for warning/issue tones, emerald for pass.
class ItemResultSection extends StatefulWidget {
  const ItemResultSection({
    required this.primary,
    required this.rest,
    required this.selected,
    required this.moreOptionsLabel,
    required this.onSelect,
    this.trailingPillLabel,
    this.error,
    super.key,
  });

  final List<ItemResultOptionData> primary;
  final List<ItemResultOptionData> rest;
  final String? selected;
  final String moreOptionsLabel;
  final ValueChanged<String> onSelect;
  final String? trailingPillLabel;
  final String? error;

  @override
  State<ItemResultSection> createState() => _ItemResultSectionState();
}

class _ItemResultSectionState extends State<ItemResultSection> {
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _expanded = widget.rest.any((o) => o.code == widget.selected);
  }

  @override
  void didUpdateWidget(covariant ItemResultSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.rest.any((o) => o.code == widget.selected)) {
      _expanded = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TorqueSectionHeader(title: t(TechnicianKeys.technicianResult)),
        const SizedBox(height: TorqueTokens.s12),
        TorqueSurface(
          padding: EdgeInsets.zero,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < widget.primary.length; i++) ...[
                if (i > 0)
                  const Divider(
                    height: 1,
                    thickness: 1,
                    color: TorquePalette.border,
                  ),
                _row(widget.primary[i]),
              ],
              if (widget.rest.isNotEmpty) ...[
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: TorquePalette.border,
                ),
                Material(
                  color: TorquePalette.surface,
                  child: InkWell(
                    key: const Key('item-result-more-options'),
                    onTap: () => setState(() => _expanded = !_expanded),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 56),
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: TorqueTokens.s16,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              widget.moreOptionsLabel,
                              style: type.body.copyWith(
                                color: TorquePalette.ink2,
                              ),
                            ),
                          ),
                          Icon(
                            _expanded ? Icons.expand_less : Icons.expand_more,
                            size: 20,
                            color: TorquePalette.muted,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_expanded)
                  for (var i = 0; i < widget.rest.length; i++) ...[
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: TorquePalette.border,
                    ),
                    _row(widget.rest[i]),
                  ],
              ],
            ],
          ),
        ),
        if (widget.error != null && widget.error!.isNotEmpty) ...[
          const SizedBox(height: TorqueTokens.s8),
          TorqueBanner(
            message: widget.error!,
            tone: TorqueBannerTone.danger,
            icon: Icons.error_outline,
          ),
        ],
      ],
    );
  }

  ({IconData icon, Color color}) _toneIcon(StatusTone tone) {
    return switch (tone) {
      StatusTone.success => (
        icon: Icons.check_circle_outline,
        color: TorquePalette.done,
      ),
      StatusTone.warning => (
        icon: Icons.warning_amber_outlined,
        color: TorquePalette.warning,
      ),
      StatusTone.danger || StatusTone.critical => (
        icon: Icons.error_outline,
        color: TorquePalette.danger,
      ),
      StatusTone.neutral ||
      StatusTone.info => (icon: Icons.info_outline, color: TorquePalette.muted),
    };
  }

  Widget _row(ItemResultOptionData option) {
    final type = context.torque.type;
    final selected = option.code == widget.selected;
    final showPill =
        selected &&
        widget.trailingPillLabel != null &&
        widget.trailingPillLabel!.isNotEmpty;
    final toneIcon = _toneIcon(option.tone);
    return Semantics(
      button: true,
      selected: selected,
      label: option.label,
      child: Material(
        color: selected ? TorquePalette.accentSoft : TorquePalette.surface,
        child: InkWell(
          key: ValueKey<String>('item-result-${option.code}'),
          onTap: () => widget.onSelect(option.code),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: TorqueTokens.s16,
              vertical: TorqueTokens.s8,
            ),
            decoration: BoxDecoration(
              border: Border.all(
                color: selected ? TorquePalette.accent : TorquePalette.border,
                width: selected ? 2 : 1,
              ),
              borderRadius: BorderRadius.circular(TorqueTokens.radiusCard),
            ),
            child: Row(
              children: [
                Icon(toneIcon.icon, size: 22, color: toneIcon.color),
                const SizedBox(width: TorqueTokens.s12),
                Expanded(
                  child: Text(
                    option.label,
                    style: type.body.copyWith(fontWeight: FontWeight.w600),
                    maxLines: 2,
                  ),
                ),
                if (showPill) ...[
                  const SizedBox(width: TorqueTokens.s8),
                  TorqueStatusChip(
                    label: widget.trailingPillLabel!,
                    tone: TorqueStatusTone.blocked,
                  ),
                ],
                if (selected) ...[
                  const SizedBox(width: TorqueTokens.s8),
                  const Icon(
                    Icons.check,
                    size: 20,
                    color: TorquePalette.accent,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
