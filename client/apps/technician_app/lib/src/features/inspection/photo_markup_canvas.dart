import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'photo_markup_painter.dart';

/// Photo viewport for markup (T4b): the photo sits on a dark viewport
/// (contrast for red strokes on bright paintwork — see DESIGN.md);
/// all chrome around it stays light Torque. Gesture coordinates are
/// normalised to the photo rect exactly as the legacy canvas did.
class MarkupCanvas extends StatelessWidget {
  const MarkupCanvas({
    required this.image,
    required this.loadingLabel,
    required this.strokes,
    required this.active,
    required this.onStart,
    required this.onUpdate,
    required this.onEnd,
    super.key,
  });

  final ui.Image? image;
  final String loadingLabel;
  final List<MarkupStroke> strokes;
  final MarkupStroke? active;
  final ValueChanged<Offset> onStart;
  final ValueChanged<Offset> onUpdate;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final type = context.torque.type;
    final image = this.image;
    if (image == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const TorqueSkeleton(width: 24, height: 24),
            const SizedBox(height: TorqueTokens.s12),
            Text(
              loadingLabel,
              style: type.bodySm.copyWith(color: TorquePalette.muted),
            ),
          ],
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final fitted = applyBoxFit(
          BoxFit.contain,
          Size(image.width.toDouble(), image.height.toDouble()),
          constraints.biggest,
        ).destination;
        final rect = Alignment.center.inscribe(
          fitted,
          Offset.zero & constraints.biggest,
        );
        // Dark only inside the viewport (letterbox around the photo):
        // red strokes + white halo need contrast on bright paintwork.
        // All surrounding chrome stays light (DESIGN.md item 12).
        return ColoredBox(
          color: TorquePalette.ink,
          child: Stack(
            children: [
              Positioned.fromRect(
                rect: rect,
                child: GestureDetector(
                  key: const Key('markup-canvas-gesture'),
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (details) =>
                      onStart(_normalise(details.localPosition, rect.size)),
                  onPanUpdate: (details) =>
                      onUpdate(_normalise(details.localPosition, rect.size)),
                  onPanEnd: (_) => onEnd(),
                  onPanCancel: onEnd,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      TorqueTokens.radiusControl,
                    ),
                    child: CustomPaint(
                      painter: MarkupPainter(
                        image: image,
                        strokes: [...strokes, ?active],
                      ),
                      size: rect.size,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Offset _normalise(Offset local, Size size) => Offset(
    (local.dx / size.width).clamp(0.0, 1.0),
    (local.dy / size.height).clamp(0.0, 1.0),
  );
}
