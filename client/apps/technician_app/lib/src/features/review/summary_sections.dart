import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'summary_derived.dart';

/// "Results" (T5): served sections grouped under one header. Each
/// section row shows the served category name, its answered/total
/// count (derived from the same items the expanded rows render), and
/// a status chip — complete only when every item in the section is
/// answered. Tapping a section expands its items; tapping an item
/// opens it (the item page itself decides read-only from the job).
/// On read-only boards the rows are inert.
class SummarySections extends StatefulWidget {
  const SummarySections({
    required this.sections,
    required this.language,
    required this.readOnly,
    required this.resultLabels,
    required this.onOpenItem,
    super.key,
  });

  final List<SummarySectionData> sections;
  final String language;
  final bool readOnly;

  /// Served result code -> localized label ('' entries never shown).
  final Map<String, String> resultLabels;
  final ValueChanged<ChecklistItem> onOpenItem;

  @override
  State<SummarySections> createState() => _SummarySectionsState();
}

class _SummarySectionsState extends State<SummarySections> {
  final Set<String> _expanded = <String>{};

  void _toggle(String code) {
    setState(() {
      if (!_expanded.remove(code)) {
        _expanded.add(code);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    if (widget.sections.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TorqueSectionHeader(title: t(TechnicianKeys.technicianResults)),
        const SizedBox(height: TorqueTokens.s12),
        for (final section in widget.sections) ...[
          _SectionCard(
            section: section,
            expanded: _expanded.contains(section.category.code),
            language: widget.language,
            readOnly: widget.readOnly,
            resultLabels: widget.resultLabels,
            onToggle: () => _toggle(section.category.code),
            onOpenItem: widget.onOpenItem,
          ),
          const SizedBox(height: TorqueTokens.s12),
        ],
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.section,
    required this.expanded,
    required this.language,
    required this.readOnly,
    required this.resultLabels,
    required this.onToggle,
    required this.onOpenItem,
  });

  final SummarySectionData section;
  final bool expanded;
  final String language;
  final bool readOnly;
  final Map<String, String> resultLabels;
  final VoidCallback onToggle;
  final ValueChanged<ChecklistItem> onOpenItem;

  /// Section row: name + count + status chip + chevron on one line;
  /// at >130% text scale the cluster stacks under the name so the
  /// served category name is never squeezed mid-word.
  Widget _sectionHeaderRow(BuildContext context, UiStrings t, TorqueType type) {
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final name = Text(
      section.category.nameFor(language),
      style: type.panelTitle,
      maxLines: 2,
    );
    final cluster = Wrap(
      spacing: TorqueTokens.s8,
      runSpacing: TorqueTokens.s4,
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: highScale ? WrapAlignment.start : WrapAlignment.end,
      children: [
        Text(
          '${section.done}/${section.total}',
          style: type.meta
              .copyWith(color: TorquePalette.ink2, fontWeight: FontWeight.w600)
              .tabular(),
        ),
        TorqueStatusChip(
          label: section.complete
              ? t(TechnicianKeys.technicianSectionComplete)
              : t(TechnicianKeys.technicianSectionIncomplete),
          tone: section.complete
              ? TorqueStatusTone.done
              : TorqueStatusTone.pending,
        ),
        Icon(
          expanded ? Icons.expand_less : Icons.expand_more,
          size: 20,
          color: TorquePalette.muted,
        ),
      ],
    );
    if (highScale) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          name,
          const SizedBox(height: TorqueTokens.s4),
          cluster,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: name),
        const SizedBox(width: TorqueTokens.s8),
        cluster,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final code = section.category.code;
    return TorqueSurface(
      key: ValueKey<String>('summary-section-$code'),
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            key: ValueKey<String>('summary-section-toggle-$code'),
            onTap: onToggle,
            child: Container(
              constraints: const BoxConstraints(minHeight: 60),
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: TorqueTokens.s16,
                vertical: TorqueTokens.s8,
              ),
              child: _sectionHeaderRow(context, t, type),
            ),
          ),
          if (expanded)
            for (var i = 0; i < section.items.length; i++) ...[
              if (i > 0)
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: TorquePalette.border,
                  indent: TorqueTokens.s16,
                  endIndent: TorqueTokens.s16,
                ),
              _SectionItemRow(
                item: section.items[i],
                readOnly: readOnly,
                resultLabel:
                    resultLabels[section.items[i].assessment?.resultCode] ?? '',
                onTap: () => onOpenItem(section.items[i]),
              ),
            ],
        ],
      ),
    );
  }
}

class _SectionItemRow extends StatelessWidget {
  const _SectionItemRow({
    required this.item,
    required this.readOnly,
    required this.resultLabel,
    required this.onTap,
  });

  final ChecklistItem item;
  final bool readOnly;
  final String resultLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final language = Localizations.localeOf(context).languageCode;
    final label = item.labelFor(language);
    final content = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: TorqueTokens.s16,
        vertical: TorqueTokens.s8,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: type.cardTitle, maxLines: 2),
                if (resultLabel.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    resultLabel.trim(),
                    style: type.meta.copyWith(color: TorquePalette.muted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          if (!readOnly) ...[
            const SizedBox(width: TorqueTokens.s8),
            Icon(
              rtl ? Icons.chevron_left : Icons.chevron_right,
              size: 20,
              color: TorquePalette.muted,
            ),
          ],
        ],
      ),
    );
    return Material(
      color: TorquePalette.transparent,
      key: ValueKey<String>('summary-item-${item.itemCode}'),
      child: readOnly ? content : InkWell(onTap: onTap, child: content),
    );
  }
}
