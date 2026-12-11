import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Pinned thumb-zone primary bar for the job board: hairline top border on
/// surface, 56px primary, safe-area inset. Shown below the expanded
/// breakpoint (wide layouts place the primary in the right pane instead).
class JobNextActionBar extends StatelessWidget {
  const JobNextActionBar({
    required this.label,
    required this.onPressed,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final hPad = width < TorqueTokens.bpMedium
        ? TorqueTokens.s16
        : TorqueTokens.s24;
    return Container(
      decoration: const BoxDecoration(
        color: TorquePalette.surface,
        border: Border(top: BorderSide(color: TorquePalette.border)),
      ),
      padding: EdgeInsetsDirectional.fromSTEB(
        hPad,
        TorqueTokens.s12,
        hPad,
        TorqueTokens.s16 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: TorqueButton(
            key: const Key('job-board-primary'),
            label: label,
            expand: true,
            onPressed: onPressed,
          ),
        ),
      ),
    );
  }
}
