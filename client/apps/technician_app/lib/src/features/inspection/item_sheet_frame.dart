import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Torque sheet chrome for the item assessment (T4): scrim + bottom
/// sheet (centered card >= 600), grabber, progress strip, eyebrow,
/// title (max 2 lines) with optional safety badge, 48px close, sticky
/// footer. Mirrors the legacy decision-sheet behaviour (scrim tap
/// closes, body taps swallowed, keyboard inset resizes).
class ItemSheetFrame extends StatelessWidget {
  const ItemSheetFrame({
    required this.eyebrow,
    required this.title,
    required this.onClose,
    required this.footer,
    required this.child,
    this.safetyBadgeLabel,
    this.syncBadge,
    this.progress,
    this.scrollController,
    this.canPop = true,
    this.onPopBlocked,
    super.key,
  });

  final String eyebrow;
  final String title;
  final VoidCallback onClose;
  final Widget footer;
  final Widget child;
  final String? safetyBadgeLabel;

  /// Local outbox badge for this item (T-04), shown beside the safety chip.
  final Widget? syncBadge;

  /// 0..1 strip value (item position / total).
  final double? progress;
  final ScrollController? scrollController;

  /// When false, a hardware back / route pop is intercepted and
  /// [onPopBlocked] runs instead (T-02 exit protection).
  final bool canPop;
  final VoidCallback? onPopBlocked;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final size = MediaQuery.sizeOf(context);
    final centered = size.width >= TorqueTokens.bpMedium;
    final hPad = centered ? TorqueTokens.s24 : TorqueTokens.s20;

    final sheet = Container(
      constraints: BoxConstraints(maxWidth: 640, maxHeight: size.height * 0.90),
      decoration: BoxDecoration(
        color: TorquePalette.surface,
        borderRadius: centered
            ? BorderRadius.circular(TorqueTokens.radiusSheet)
            : const BorderRadius.vertical(
                top: Radius.circular(TorqueTokens.radiusSheet),
              ),
        border: Border.all(color: TorquePalette.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              hPad,
              TorqueTokens.s8,
              TorqueTokens.s12,
              TorqueTokens.s4,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: TorqueTokens.sheetGrabberWidth,
                    height: TorqueTokens.sheetGrabberHeight,
                    decoration: BoxDecoration(
                      color: TorquePalette.borderStrong,
                      borderRadius: BorderRadius.circular(
                        TorqueTokens.radiusPill,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: TorqueTokens.s8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        eyebrow,
                        style: type.eyebrow,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    TorqueIconButton(
                      icon: Icons.close,
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonLabel,
                      onPressed: onClose,
                    ),
                  ],
                ),
                Text(
                  title,
                  style: type.section,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if ((safetyBadgeLabel ?? '').isNotEmpty ||
                    syncBadge != null) ...[
                  const SizedBox(height: TorqueTokens.s4),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Wrap(
                      spacing: TorqueTokens.s8,
                      runSpacing: TorqueTokens.s4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if ((safetyBadgeLabel ?? '').isNotEmpty)
                          TorqueStatusChip(
                            label: safetyBadgeLabel!,
                            tone: TorqueStatusTone.blocked,
                          ),
                        ?syncBadge,
                      ],
                    ),
                  ),
                ],
                if (progress != null) ...[
                  const SizedBox(height: TorqueTokens.s12),
                  TorqueProgress(value: progress!, segments: true, done: true),
                ],
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: TorquePalette.border),
          Flexible(
            child: SingleChildScrollView(
              controller: scrollController,
              padding: EdgeInsetsDirectional.fromSTEB(
                hPad,
                TorqueTokens.s16,
                hPad,
                TorqueTokens.s20,
              ),
              child: child,
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsetsDirectional.all(TorqueTokens.s16),
            decoration: BoxDecoration(
              color: TorquePalette.surface,
              border: const Border(
                top: BorderSide(color: TorquePalette.border),
              ),
              borderRadius: centered
                  ? const BorderRadius.vertical(
                      bottom: Radius.circular(TorqueTokens.radiusSheet),
                    )
                  : null,
            ),
            child: footer,
          ),
        ],
      ),
    );

    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onPopBlocked?.call();
      },
      child: Scaffold(
        backgroundColor: TorquePalette.transparent,
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          bottom: false,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onClose,
            child: ColoredBox(
              color: TorquePalette.ink.withValues(alpha: 0.36),
              child: Align(
                alignment: centered ? Alignment.center : Alignment.bottomCenter,
                child: GestureDetector(onTap: () {}, child: sheet),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
