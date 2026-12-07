import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/pit.dart';

/// Generated bay-door slat motif: 14 subtle horizontal hairlines with one
/// restrained accent slat.
class PitSignInBackdrop extends StatelessWidget {
  const PitSignInBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return ExcludeSemantics(
      child: CustomPaint(
        painter: _BayDoorPainter(
          borderColor: pit.colors.border.withValues(alpha: 0.60),
          accentColor: pit.colors.accent.withValues(alpha: 0.12),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _BayDoorPainter extends CustomPainter {
  const _BayDoorPainter({
    required this.borderColor,
    required this.accentColor,
  });

  final Color borderColor;
  final Color accentColor;

  static const int _slatCount = 14;
  static const double _slatGap = 28;
  static const int _accentIndex = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final hairline = Paint()
      ..color = borderColor
      ..strokeWidth = 1;
    final accent = Paint()
      ..color = accentColor
      ..strokeWidth = 2;

    for (var i = 1; i <= _slatCount; i++) {
      final y = i * _slatGap;
      if (y > size.height) break;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        i == _accentIndex ? accent : hairline,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BayDoorPainter oldDelegate) =>
      oldDelegate.borderColor != borderColor ||
      oldDelegate.accentColor != accentColor;
}
