import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/evidence_viewer.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Evidence total with a "View all" action (T5). The section is only
/// mounted when the served total is above zero.
class SummaryEvidenceSection extends StatelessWidget {
  const SummaryEvidenceSection({
    required this.total,
    required this.onViewAll,
    super.key,
  });

  final int total;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TorqueSectionHeader(
          title: t(TechnicianKeys.technicianEvidence),
          countText: '$total',
        ),
        const SizedBox(height: TorqueTokens.s12),
        TorqueSurface(
          key: const Key('summary-evidence-section'),
          padding: EdgeInsets.zero,
          child: Material(
            color: TorquePalette.transparent,
            child: InkWell(
              key: const Key('summary-evidence-view-all'),
              onTap: onViewAll,
              child: Container(
                constraints: const BoxConstraints(minHeight: 60),
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: TorqueTokens.s16,
                  vertical: TorqueTokens.s8,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: TorquePalette.sunken,
                        borderRadius: BorderRadius.circular(
                          TorqueTokens.radiusField,
                        ),
                      ),
                      child: const Icon(
                        Icons.photo_library_outlined,
                        size: 20,
                        color: TorquePalette.muted,
                      ),
                    ),
                    const SizedBox(width: TorqueTokens.s12),
                    Expanded(
                      child: TorqueLiveCounter(
                        label: t(TechnicianKeys.technicianEvidence),
                        value: '$total',
                        child: Text(
                          '$total',
                          style: type.stat
                              .copyWith(fontSize: 17, height: 22 / 17)
                              .tabular(),
                        ),
                      ),
                    ),
                    Text(
                      t(TechnicianKeys.dashboardViewAll),
                      style: type.body.copyWith(
                        color: TorquePalette.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: TorqueTokens.s4),
                    Icon(
                      rtl ? Icons.chevron_left : Icons.chevron_right,
                      size: 20,
                      color: TorquePalette.muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// "View all" target: the job's evidence as a Torque sheet list;
/// tapping a row opens the existing full-screen evidence viewer.
Future<void> showSummaryEvidenceList(
  BuildContext context, {
  required List<Evidence> evidence,
  required Map<String, String> itemTitles,
  required Future<Uint8List?> Function(Evidence item) loadBytes,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: TorquePalette.transparent,
    builder: (sheetContext) => FractionallySizedBox(
      heightFactor: 0.75,
      child: Container(
        key: const Key('summary-evidence-list'),
        decoration: const BoxDecoration(
          color: TorquePalette.surface,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(TorqueTokens.radiusSheet),
          ),
        ),
        child: _SummaryEvidenceList(
          evidence: evidence,
          itemTitles: itemTitles,
          loadBytes: loadBytes,
          hostContext: context,
        ),
      ),
    ),
  );
}

class _SummaryEvidenceList extends StatelessWidget {
  const _SummaryEvidenceList({
    required this.evidence,
    required this.itemTitles,
    required this.loadBytes,
    required this.hostContext,
  });

  final List<Evidence> evidence;
  final Map<String, String> itemTitles;
  final Future<Uint8List?> Function(Evidence item) loadBytes;

  /// The page context that opened the sheet; the viewer pushes from
  /// here after the sheet pops (the sheet's own context is gone).
  final BuildContext hostContext;

  String _typeLabel(UiStrings t, Evidence item) => item.isPhoto
      ? t(TechnicianKeys.technicianPhoto)
      : item.isVideo
      ? t(TechnicianKeys.technicianVideo)
      : t(TechnicianKeys.technicianDocument);

  IconData _typeIcon(Evidence item) => item.isPhoto
      ? Icons.photo_outlined
      : item.isVideo
      ? Icons.videocam_outlined
      : Icons.description_outlined;

  String _formatBytes(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).round()} KB';
    }
    return '${(bytes / (1024 * 1024) * 10).round() / 10} MB';
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Column(
      children: [
        const SizedBox(height: TorqueTokens.s12),
        Center(
          child: Container(
            width: TorqueTokens.sheetGrabberWidth,
            height: TorqueTokens.sheetGrabberHeight,
            decoration: BoxDecoration(
              color: TorquePalette.track,
              borderRadius: BorderRadius.circular(
                TorqueTokens.sheetGrabberHeight,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            TorqueTokens.s16,
            TorqueTokens.s12,
            TorqueTokens.s8,
            TorqueTokens.s8,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  t(TechnicianKeys.technicianEvidence),
                  style: type.section,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${evidence.length}',
                style: type.meta
                    .copyWith(
                      color: TorquePalette.muted,
                      fontWeight: FontWeight.w600,
                    )
                    .tabular(),
              ),
              TorqueIconButton(
                key: const Key('summary-evidence-list-close'),
                icon: Icons.close,
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 1, color: TorquePalette.border),
        Expanded(
          child: ListView.builder(
            itemCount: evidence.length,
            itemBuilder: (context, index) {
              final item = evidence[index];
              final title = (itemTitles[item.itemCode] ?? '').trim().isNotEmpty
                  ? itemTitles[item.itemCode]!.trim()
                  : _typeLabel(t, item);
              return Material(
                color: TorquePalette.transparent,
                child: InkWell(
                  key: ValueKey<String>('summary-evidence-row-${item.id}'),
                  onTap: () {
                    Navigator.of(context).pop();
                    showEvidenceViewer(hostContext, item, loadBytes: loadBytes);
                  },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 60),
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: TorqueTokens.s16,
                      vertical: TorqueTokens.s8,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: TorquePalette.sunken,
                            borderRadius: BorderRadius.circular(
                              TorqueTokens.radiusField,
                            ),
                          ),
                          child: Icon(
                            _typeIcon(item),
                            size: 20,
                            color: TorquePalette.muted,
                          ),
                        ),
                        const SizedBox(width: TorqueTokens.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(title, style: type.cardTitle, maxLines: 2),
                              const SizedBox(height: 2),
                              Text(
                                '${_typeLabel(t, item)} · '
                                '${_formatBytes(item.bytes)}',
                                style: type.meta
                                    .copyWith(color: TorquePalette.muted)
                                    .tabular(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: TorqueTokens.s8),
                        Icon(
                          rtl ? Icons.chevron_left : Icons.chevron_right,
                          size: 20,
                          color: TorquePalette.muted,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
