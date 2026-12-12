import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'summary_header.dart';

/// Pinned summary footer (T5): the 56px "Sign off" primary in the
/// thumb zone, disabled with the served blocker reason shown above
/// it while the review is not ready; the ghost "Open board" sits
/// underneath. The reason line itself is the deep link to whatever
/// resolves it (item, signature, or sync conflict). Page-level
/// actions stay capped at 360px wide (DESIGN QA item 11).
class SummaryFooter extends StatelessWidget {
  const SummaryFooter({
    required this.primaryLabel,
    required this.onPrimary,
    required this.completing,
    required this.openBoardLabel,
    required this.onOpenBoard,
    this.actionError,
    this.blockerReason,
    this.onBlockerReasonTap,
    super.key,
  });

  final String primaryLabel;
  final VoidCallback? onPrimary;
  final bool completing;
  final String openBoardLabel;
  final VoidCallback onOpenBoard;
  final String? actionError;

  /// Served blocker message (or the served conflict note) — null when
  /// the review is ready or no reason is served.
  final String? blockerReason;
  final VoidCallback? onBlockerReasonTap;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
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
        TorqueTokens.s8,
        hPad,
        TorqueTokens.s8,
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: SummaryHeader.maxWidth),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (actionError != null) ...[
                  TorqueBanner(
                    key: const Key('summary-error-note'),
                    message: actionError!,
                    tone: TorqueBannerTone.danger,
                  ),
                  const SizedBox(height: TorqueTokens.s8),
                ],
                if (blockerReason != null) ...[
                  Semantics(
                    button: onBlockerReasonTap != null,
                    label: blockerReason,
                    child: InkWell(
                      key: const Key('summary-blocker-reason'),
                      onTap: onBlockerReasonTap,
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        alignment: Alignment.centerLeft,
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline,
                              size: 20,
                              color: TorquePalette.danger,
                            ),
                            const SizedBox(width: TorqueTokens.s8),
                            Expanded(
                              child: Text(
                                blockerReason!,
                                style: type.bodySm.copyWith(
                                  color: TorquePalette.danger,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: TorqueTokens.s8),
                ],
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: TorqueButton(
                      key: const Key('summary-primary'),
                      label: primaryLabel,
                      expand: true,
                      loading: completing,
                      onPressed: completing ? null : onPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: TorqueTokens.s8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: TorqueButton(
                      key: const Key('summary-open-board'),
                      label: openBoardLabel,
                      variant: TorqueButtonVariant.ghost,
                      expand: true,
                      onPressed: onOpenBoard,
                    ),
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
