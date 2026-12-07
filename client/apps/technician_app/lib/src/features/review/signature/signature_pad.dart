import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/pit.dart';

/// The signing sheet: a white sheet inside the signing card, a tonal baseline
/// guide, a "Sign here" prompt that leaves on the first stroke, and Undo/Clear
/// riding inside the pad at 44 px targets.
///
/// Strokes are raw pad offsets, so RTL mirroring moves only the tools — the
/// ink itself is never transformed.
class SignaturePad extends StatelessWidget {
  const SignaturePad({
    required this.padKey,
    required this.strokes,
    required this.version,
    required this.showPrompt,
    required this.onStart,
    required this.onUpdate,
    required this.onEnd,
    required this.onUndo,
    required this.onClear,
    super.key,
  });

  final GlobalKey padKey;
  final List<List<Offset>> strokes;

  /// Bumps on every mutation: the stroke lists grow in place, so identity
  /// and length checks can never see the growth.
  final int version;
  final bool showPrompt;
  final ValueChanged<Offset> onStart;
  final ValueChanged<Offset> onUpdate;
  final VoidCallback onEnd;
  final VoidCallback? onUndo;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final pit = context.pit;
    return Container(
      decoration: BoxDecoration(
        color: pit.colors.surface,
        borderRadius: BorderRadius.circular(pit.radius.control),
        border: Border.all(color: pit.colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          GestureDetector(
            key: padKey,
            behavior: HitTestBehavior.opaque,
            // A dot is a mark too: taps register without needing a move.
            onTapDown: (details) => onStart(details.localPosition),
            onTapUp: (_) => onEnd(),
            onTapCancel: onEnd,
            onPanStart: (details) => onStart(details.localPosition),
            onPanUpdate: (details) => onUpdate(details.localPosition),
            onPanEnd: (_) => onEnd(),
            onPanCancel: onEnd,
            child: LayoutBuilder(
              builder: (context, constraints) => SizedBox(
                width: double.infinity,
                height: (constraints.maxWidth / 1.8).clamp(240.0, 280.0),
                child: Stack(
                  children: [
                    PositionedDirectional(
                      start: 24,
                      end: 24,
                      bottom: 30,
                      child: Container(
                        height: 2,
                        decoration: BoxDecoration(
                          color: pit.colors.ink.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    if (showPrompt)
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.draw_outlined,
                              size: 22,
                              color: pit.colors.ink2,
                            ),
                            SizedBox(height: pit.space.s8),
                            Text(
                              t(TechnicianKeys.technicianSignHere),
                              style: pit.type.bodySm.copyWith(
                                fontWeight: FontWeight.w600,
                                color: pit.colors.ink2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: SignaturePadPainter(
                            strokes: strokes,
                            version: version,
                            color: pit.colors.ink,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          PositionedDirectional(
            top: 10,
            end: 10,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PadTool(
                  buttonKey: const Key('signature-undo'),
                  icon: Icons.undo_rounded,
                  label: t(TechnicianKeys.technicianUndo),
                  onTap: onUndo,
                ),
                SizedBox(width: pit.space.s8),
                _PadTool(
                  buttonKey: const Key('signature-clear'),
                  icon: Icons.layers_clear_outlined,
                  label: t(TechnicianKeys.technicianClearSignature),
                  onTap: onClear,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A 44 px pill tool living on the pad.
class _PadTool extends StatelessWidget {
  const _PadTool({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: GestureDetector(
        key: buttonKey,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          padding: EdgeInsetsDirectional.symmetric(horizontal: pit.space.s12),
          decoration: BoxDecoration(
            color: pit.colors.surface.withValues(alpha: enabled ? 0.94 : 0.6),
            borderRadius: BorderRadius.circular(pit.radius.plate),
            border: Border.all(color: pit.colors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: enabled ? pit.colors.ink : pit.colors.ink3,
              ),
              SizedBox(width: pit.space.s4),
              Text(
                label,
                style: pit.type.meta.copyWith(
                  fontWeight: FontWeight.w700,
                  color: enabled ? pit.colors.ink : pit.colors.ink3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

@visibleForTesting
class SignaturePadPainter extends CustomPainter {
  const SignaturePadPainter({
    required this.strokes,
    required this.version,
    required this.color,
  });

  final List<List<Offset>> strokes;
  final int version;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final stroke in strokes) {
      if (stroke.length < 2) {
        if (stroke.length == 1) {
          canvas.drawCircle(stroke.first, 2, paint);
        }
        continue;
      }
      final path = Path()..moveTo(stroke.first.dx, stroke.first.dy);
      for (final point in stroke.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant SignaturePadPainter oldDelegate) {
    return oldDelegate.version != version || oldDelegate.color != color;
  }
}
