import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image/image.dart' as codec;
import 'package:technician_app/src/ui/torque/torque_palette.dart';

/// Which mark the technician is drawing. `circle` is retained for
/// annotation-model compatibility with saved marks (rendered exactly
/// as before); the toolbar offers pen/arrow/rectangle (T4b).
enum MarkupTool { circle, pen, arrow, rectangle }

/// Legacy stroke width formula (clamped): ~3px at phone canvas
/// sizes, proportional at photo resolution. Kept from the legacy
/// renderer so saved images do not change (T4b QA #8).
double markupStrokeWidth(double unit) => (unit * 0.009).clamp(3.0, 12.0);

/// One mark, in coordinates normalised to the photo (0..1 on both
/// axes) so a stroke survives any display size and renders at the
/// photo's resolution. Shape unchanged from the legacy model.
class MarkupStroke {
  MarkupStroke({
    required this.tool,
    required this.colour,
    required this.points,
  });

  final MarkupTool tool;
  final Color colour;

  /// Circle/rectangle/arrow: first point is the drag start, last
  /// point the drag end. Pen: the whole polyline.
  final List<Offset> points;

  Offset get start => points.first;

  Offset get end => points.last;

  Rect get bounds {
    if (tool == MarkupTool.circle ||
        tool == MarkupTool.rectangle ||
        tool == MarkupTool.arrow) {
      return Rect.fromPoints(start, end);
    }
    var minX = points.first.dx;
    var maxX = minX;
    var minY = points.first.dy;
    var maxY = minY;
    for (final point in points) {
      if (point.dx < minX) minX = point.dx;
      if (point.dx > maxX) maxX = point.dx;
      if (point.dy < minY) minY = point.dy;
      if (point.dy > maxY) maxY = point.dy;
    }
    return Rect.fromLTRB(minX, minY, maxX, maxY);
  }

  @override
  bool operator ==(Object other) =>
      other is MarkupStroke &&
      other.tool == tool &&
      other.colour == colour &&
      _pointsEqual(other.points, points);

  @override
  int get hashCode => Object.hash(tool, colour, Object.hashAll(points));

  static bool _pointsEqual(List<Offset> a, List<Offset> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// The marked photo, ready to be uploaded as ordinary photo evidence.
class MarkedPhoto {
  const MarkedPhoto({
    required this.bytes,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final int width;
  final int height;
}

/// Paints normalised strokes onto a canvas of [size]: halo pass then
/// colour pass at the legacy clamped width (≈3px at phone sizes),
/// byte-identical to the legacy renderer.
void paintMarkup(
  Canvas canvas,
  List<MarkupStroke> strokes,
  Size size, {
  Color halo = TorquePalette.surface,
}) {
  if (strokes.isEmpty || size.isEmpty) {
    return;
  }
  final width = markupStrokeWidth(size.shortestSide);
  for (final stroke in strokes) {
    _paintStroke(
      canvas,
      stroke,
      size,
      width + 2.5,
      halo.withValues(alpha: 0.85),
    );
    _paintStroke(canvas, stroke, size, width, stroke.colour);
  }
}

void _paintStroke(
  Canvas canvas,
  MarkupStroke stroke,
  Size size,
  double width,
  Color colour,
) {
  final paint = Paint()
    ..color = colour
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..isAntiAlias = true;

  Offset toPixels(Offset point) =>
      Offset(point.dx * size.width, point.dy * size.height);

  switch (stroke.tool) {
    case MarkupTool.circle:
      final rect = Rect.fromPoints(
        toPixels(stroke.start),
        toPixels(stroke.end),
      );
      canvas.drawOval(rect, paint);
    case MarkupTool.rectangle:
      final rect = Rect.fromPoints(
        toPixels(stroke.start),
        toPixels(stroke.end),
      );
      canvas.drawRect(rect, paint);
    case MarkupTool.arrow:
      final start = toPixels(stroke.start);
      final end = toPixels(stroke.end);
      canvas.drawLine(start, end, paint);
      final delta = end - start;
      final length = delta.distance;
      if (length > 0) {
        final headLength = (length * 0.22).clamp(width * 3, length);
        final angle = math.atan2(delta.dy, delta.dx);
        for (final turn in const [2.618, -2.618]) {
          final headAngle = angle + turn;
          final headEnd =
              end +
              Offset(
                -headLength * math.cos(headAngle),
                -headLength * math.sin(headAngle),
              );
          canvas.drawLine(end, headEnd, paint);
        }
      }
    case MarkupTool.pen:
      final path = Path()
        ..moveTo(
          stroke.points.first.dx * size.width,
          stroke.points.first.dy * size.height,
        );
      for (final point in stroke.points.skip(1)) {
        path.lineTo(point.dx * size.width, point.dy * size.height);
      }
      canvas.drawPath(path, paint);
  }
}

/// Renders the decoded photo with [strokes] at the photo's own
/// resolution (capped at 2000px, JPEG quality 88 — unchanged).
Future<MarkedPhoto> renderMarkedPhoto(
  ui.Image image,
  List<MarkupStroke> strokes,
) async {
  const maxDimension = 2000;
  final scale = image.width > maxDimension || image.height > maxDimension
      ? maxDimension / (image.width > image.height ? image.width : image.height)
      : 1.0;
  final width = (image.width * scale).round().clamp(1, maxDimension);
  final height = (image.height * scale).round().clamp(1, maxDimension);
  final size = Size(width.toDouble(), height.toDouble());

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Offset.zero & size);
  canvas.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    Offset.zero & size,
    Paint()..filterQuality = FilterQuality.high,
  );
  paintMarkup(canvas, strokes, size);

  final picture = recorder.endRecording();
  final rendered = await picture.toImage(width, height);
  picture.dispose();
  final byteData = await rendered.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  );
  rendered.dispose();
  if (byteData == null) {
    throw StateError('Unable to read marked pixels');
  }
  final rgba = byteData.buffer.asUint8List(
    byteData.offsetInBytes,
    byteData.lengthInBytes,
  );
  final frame = codec.Image.fromBytes(
    width: width,
    height: height,
    bytes: rgba.buffer,
    numChannels: 4,
  );
  final jpeg = codec.encodeJpg(frame, quality: 88);
  return MarkedPhoto(
    bytes: Uint8List.fromList(jpeg),
    width: width,
    height: height,
  );
}

/// Canvas painter: photo + normalised strokes at display size.
class MarkupPainter extends CustomPainter {
  const MarkupPainter({required this.image, required this.strokes});

  final ui.Image image;
  final List<MarkupStroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
    paintMarkup(canvas, strokes, size);
  }

  @override
  bool shouldRepaint(covariant MarkupPainter oldDelegate) =>
      oldDelegate.strokes != strokes || oldDelegate.image != image;
}
