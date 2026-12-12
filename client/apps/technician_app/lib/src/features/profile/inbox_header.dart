import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Inbox header (T7): 48px back, "Notifications" title, and the
/// "Mark all read" text action (disabled at zero unread).
class InboxHeader extends StatelessWidget {
  const InboxHeader({
    required this.title,
    required this.backTooltip,
    required this.onBack,
    required this.markAllLabel,
    required this.markAllEnabled,
    required this.onMarkAll,
    super.key,
  });

  final String title;
  final String backTooltip;
  final VoidCallback onBack;
  final String markAllLabel;
  final bool markAllEnabled;
  final VoidCallback onMarkAll;

  /// At >130% scale the mark-all action drops to its own end-aligned
  /// row so the title always gets the full width (never mid-word).
  Widget _headerRow(BuildContext context, TorqueType type, bool rtl) {
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final markAll = Semantics(
      button: true,
      enabled: markAllEnabled,
      label: markAllLabel,
      child: InkWell(
        key: const Key('inbox-mark-all-read'),
        onTap: markAllEnabled ? onMarkAll : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: TorqueTokens.s12,
          ),
          child: Text(
            markAllLabel,
            style: type.body.copyWith(
              color: markAllEnabled
                  ? TorquePalette.accent
                  : TorquePalette.muted,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
          ),
        ),
      ),
    );
    final titleRow = Row(
      children: [
        TorqueIconButton(
          key: const Key('inbox-back'),
          icon: rtl ? Icons.arrow_forward : Icons.arrow_back,
          tooltip: backTooltip,
          onPressed: onBack,
        ),
        const SizedBox(width: TorqueTokens.s8),
        Expanded(
          child: Text(
            title,
            style: type.section.copyWith(fontSize: 17, height: 22 / 17),
            maxLines: 2,
          ),
        ),
        if (!highScale) markAll,
      ],
    );
    if (!highScale) {
      return titleRow;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        titleRow,
        Align(alignment: AlignmentDirectional.centerEnd, child: markAll),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Container(
      decoration: const BoxDecoration(
        color: TorquePalette.surface,
        border: Border(bottom: BorderSide(color: TorquePalette.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            TorqueTokens.s16,
            TorqueTokens.s12,
            TorqueTokens.s8,
            TorqueTokens.s12,
          ),
          child: _headerRow(context, type, rtl),
        ),
      ),
    );
  }
}
