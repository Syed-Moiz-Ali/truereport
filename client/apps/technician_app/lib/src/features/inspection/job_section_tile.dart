import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'stage_blocked_line.dart';

/// Immutable section summary rendered as a [JobSectionTile].
class JobBoardSection {
  const JobBoardSection({
    required this.code,
    required this.title,
    required this.done,
    required this.total,
    this.selected = false,
    this.blocked = false,
    this.prerequisiteTitle,
  });

  final String code;
  final String title;
  final int done;
  final int total;
  final bool selected;

  /// T-10: the section is a stage whose prerequisite stage is incomplete.
  final bool blocked;
  final String? prerequisiteTitle;

  bool get complete => total > 0 && done >= total;
}

/// Section tile: name, tabular "done/total" count chip (amber while items
/// remain, emerald when complete). Selected = accent border. Whole tile
/// tappable (filters the item list to this section). A blocked stage adds
/// the blocked line with its prerequisite.
class JobSectionTile extends StatelessWidget {
  const JobSectionTile({required this.section, required this.onTap, super.key});

  final JobBoardSection section;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    return Material(
      color: section.selected
          ? TorquePalette.accentSoft
          : TorquePalette.surface,
      borderRadius: BorderRadius.circular(TorqueTokens.radiusCard),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(TorqueTokens.radiusCard),
        child: Container(
          padding: const EdgeInsetsDirectional.all(TorqueTokens.s12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(TorqueTokens.radiusCard),
            border: Border.all(
              color: section.selected
                  ? TorquePalette.accent
                  : TorquePalette.border,
              width: section.selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(section.title, style: type.cardTitle, maxLines: 2),
              const SizedBox(height: TorqueTokens.s8),
              TorqueStatusChip(
                label: '${section.done}/${section.total}',
                tone: section.blocked
                    ? TorqueStatusTone.blocked
                    : section.complete
                    ? TorqueStatusTone.done
                    : TorqueStatusTone.pending,
              ),
              if (section.blocked) ...[
                const SizedBox(height: TorqueTokens.s8),
                StageBlockedLine(
                  prerequisiteTitle: section.prerequisiteTitle,
                  maxLines: 1,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
