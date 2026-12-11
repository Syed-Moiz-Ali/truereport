import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image/image.dart' as codec;
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/pit.dart';
import 'package:technician_app/src/ui/torque/torque_palette.dart';

/// Which mark the technician is drawing.
enum MarkupTool { circle, pen }

/// One mark, in coordinates normalised to the photo (0..1 on both axes) so a
/// stroke survives any display size and renders at the photo's resolution.
class MarkupStroke {
  MarkupStroke({
    required this.tool,
    required this.colour,
    required this.points,
  });

  final MarkupTool tool;
  final Color colour;

  /// Circle: first point is the drag start, last point the drag end.
  /// Pen: the whole polyline.
  final List<Offset> points;

  Offset get start => points.first;

  Offset get end => points.last;

  Rect get bounds {
    if (tool == MarkupTool.circle) {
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

/// Paints normalised strokes onto a canvas of [size].
void paintMarkup(
  Canvas canvas,
  List<MarkupStroke> strokes,
  Size size, {
  Color halo = TorquePalette.fieldworkDarkText,
}) {
  if (strokes.isEmpty || size.isEmpty) {
    return;
  }
  final unit = size.shortestSide;
  final width = (unit * 0.009).clamp(3.0, 12.0);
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

  if (stroke.tool == MarkupTool.circle) {
    final rect = Rect.fromPoints(toPixels(stroke.start), toPixels(stroke.end));
    canvas.drawOval(rect, paint);
    return;
  }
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

/// Marks damage on a photo and returns the marked image as JPEG.
///
/// The photo is shown on the dark lightbox (TorquePalette fieldworkDark*);
/// strokes are
/// circle (drag an oval around the damage) or freehand, drawn in a colour with
/// a white halo so they read on any paintwork. The saved image is rendered at
/// the photo's own resolution (capped), so it behaves like any other capture.
class PhotoMarkupPage extends StatefulWidget {
  const PhotoMarkupPage({
    required this.photoBytes,
    required this.title,
    super.key,
  });

  final Uint8List photoBytes;
  final String title;

  @override
  State<PhotoMarkupPage> createState() => _PhotoMarkupPageState();
}

class _PhotoMarkupPageState extends State<PhotoMarkupPage> {
  ui.Image? _image;
  Object? _decodeError;
  final List<MarkupStroke> _strokes = <MarkupStroke>[];
  MarkupStroke? _active;
  MarkupTool _tool = MarkupTool.circle;
  int _colour = 0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  Future<void> _decode() async {
    setState(() => _decodeError = null);
    try {
      final image = await decodeImageFromList(widget.photoBytes);
      if (!mounted) {
        image.dispose();
        return;
      }
      setState(() => _image = image);
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _decodeError = error);
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  bool get _hasMark => _strokes.isNotEmpty;

  List<({Color color, String label})> _swatches(PitTheme pit, UiStrings t) => [
    (
      color: pit.tones.pair(PitTone.danger).$1,
      label: t(TechnicianKeys.technicianMarkupColorRed),
    ),
    (
      color: pit.tones.pair(PitTone.warning).$1,
      label: t(TechnicianKeys.technicianMarkupColorAmber),
    ),
    (
      color: TorquePalette.fieldworkDarkText,
      label: t(TechnicianKeys.technicianMarkupColorWhite),
    ),
  ];

  void _undo() {
    if (_strokes.isEmpty) {
      return;
    }
    setState(() => _strokes.removeLast());
  }

  void _clear() {
    if (_strokes.isEmpty) {
      return;
    }
    setState(() => _strokes.clear());
  }

  Future<void> _save() async {
    final image = _image;
    if (image == null || _strokes.isEmpty || _saving) {
      return;
    }
    setState(() => _saving = true);
    try {
      final marked = await renderMarkedPhoto(image, _strokes);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(marked);
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final pit = context.pit;
    final swatches = _swatches(pit, t);
    final headerTitle = widget.title.trim().isEmpty
        ? t(TechnicianKeys.technicianMarkDamage)
        : widget.title.trim();

    return Scaffold(
      backgroundColor: TorquePalette.fieldworkDarkCanvas,
      body: SafeArea(
        child: Column(
          children: [
            _MarkupBar(
              title: headerTitle,
              canUndo: _hasMark && !_saving,
              onClose: () => Navigator.of(context).pop(),
              onUndo: _undo,
              onClear: _clear,
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Padding(
                    padding: EdgeInsetsDirectional.fromSTEB(
                      pit.space.s12,
                      pit.space.s4,
                      pit.space.s12,
                      pit.space.s12,
                    ),
                    child: _decodeError != null
                        ? _DecodeErrorState(
                            message: t(TechnicianKeys.technicianEvidenceFailed),
                            retryLabel: t(TechnicianKeys.retry),
                            closeLabel: MaterialLocalizations.of(context)
                                .closeButtonLabel,
                            onRetry: _decode,
                            onClose: () => Navigator.of(context).pop(),
                          )
                        : Directionality(
                            textDirection: TextDirection.ltr,
                            child: _Canvas(
                              image: _image,
                              loadingLabel: t(
                                TechnicianKeys.technicianMarkupLoading,
                              ),
                              strokes: _strokes,
                              active: _active,
                              onStart: (p) =>
                                  _startStroke(p, swatches[_colour].color),
                              onUpdate: _extendStroke,
                              onEnd: _endStroke,
                            ),
                          ),
                  ),
                ),
              ),
            ),
            _MarkupDock(
              tool: _tool,
              colour: _colour,
              swatches: swatches,
              canUndo: _hasMark,
              saving: _saving,
              onTool: (tool) => setState(() => _tool = tool),
              onColour: (index) => setState(() => _colour = index),
              onCancel: () => Navigator.of(context).pop(),
              onSave: _save,
            ),
          ],
        ),
      ),
    );
  }

  void _startStroke(Offset normalised, Color color) {
    setState(() {
      _active = MarkupStroke(
        tool: _tool,
        colour: color,
        points: <Offset>[normalised],
      );
    });
  }

  void _extendStroke(Offset normalised) {
    final active = _active;
    if (active == null) {
      return;
    }
    setState(() {
      if (active.tool == MarkupTool.circle) {
        active.points
          ..removeRange(1, active.points.length)
          ..add(normalised);
      } else {
        active.points.add(normalised);
      }
    });
  }

  void _endStroke() {
    final active = _active;
    if (active == null) {
      return;
    }
    final meaningful = active.tool == MarkupTool.circle
        ? (active.end - active.start).distance >= 0.02
        : active.points.length >= 2;
    setState(() {
      _active = null;
      if (meaningful) {
        _strokes.add(active);
      }
    });
  }
}

/// Renders the decoded photo with [strokes] at the photo's own resolution.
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

class _MarkupBar extends StatelessWidget {
  const _MarkupBar({
    required this.title,
    required this.canUndo,
    required this.onClose,
    required this.onUndo,
    required this.onClear,
  });

  final String title;
  final bool canUndo;
  final VoidCallback onClose;
  final VoidCallback onUndo;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final pit = context.pit;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: EdgeInsetsDirectional.fromSTEB(
        pit.space.s12,
        pit.space.s8,
        pit.space.s12,
        pit.space.s8,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _DarkIconButton(
            key: const Key('markup-close'),
            icon: rtl ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded,
            label: MaterialLocalizations.of(context).backButtonTooltip,
            onTap: onClose,
          ),
          SizedBox(width: pit.space.s12),
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              style: pit.type.section.copyWith(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: TorquePalette.fieldworkDarkText,
              ),
            ),
          ),
          SizedBox(width: pit.space.s8),
          _DarkIconButton(
            key: const Key('markup-undo'),
            icon: Icons.undo_rounded,
            label: t(TechnicianKeys.technicianUndo),
            onTap: canUndo ? onUndo : null,
          ),
          SizedBox(width: pit.space.s8),
          _DarkIconButton(
            key: const Key('markup-clear'),
            icon: Icons.layers_clear_outlined,
            label: t(TechnicianKeys.technicianClear),
            onTap: canUndo ? onClear : null,
          ),
        ],
      ),
    );
  }
}

class _DecodeErrorState extends StatelessWidget {
  const _DecodeErrorState({
    required this.message,
    required this.retryLabel,
    required this.closeLabel,
    required this.onRetry,
    required this.onClose,
  });

  final String message;
  final String retryLabel;
  final String closeLabel;
  final VoidCallback onRetry;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: pit.type.bodySm.copyWith(
              color: TorquePalette.fieldworkDarkTextMuted,
            ),
          ),
          SizedBox(height: pit.space.s16),
          Wrap(
            spacing: pit.space.s12,
            runSpacing: pit.space.s8,
            alignment: WrapAlignment.center,
            children: [
              _DarkTextButton(
                key: const Key('markup-error-close'),
                label: closeLabel,
                onPressed: onClose,
              ),
              _DarkPrimaryButton(
                key: const Key('markup-retry'),
                label: retryLabel,
                onPressed: onRetry,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Canvas extends StatelessWidget {
  const _Canvas({
    required this.image,
    required this.loadingLabel,
    required this.strokes,
    required this.active,
    required this.onStart,
    required this.onUpdate,
    required this.onEnd,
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
    final pit = context.pit;
    final image = this.image;
    if (image == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: TorquePalette.fieldworkDarkTextMuted,
              ),
            ),
            SizedBox(height: pit.space.s12),
            Text(
              loadingLabel,
              style: pit.type.bodySm.copyWith(
                color: TorquePalette.fieldworkDarkTextMuted,
              ),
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
        return Stack(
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
                  borderRadius: BorderRadius.circular(pit.radius.control),
                  child: CustomPaint(
                    painter: _MarkupPainter(
                      image: image,
                      strokes: [...strokes, ?active],
                    ),
                    size: rect.size,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Offset _normalise(Offset local, Size size) => Offset(
    (local.dx / size.width).clamp(0.0, 1.0),
    (local.dy / size.height).clamp(0.0, 1.0),
  );
}

class _MarkupPainter extends CustomPainter {
  const _MarkupPainter({required this.image, required this.strokes});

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
  bool shouldRepaint(covariant _MarkupPainter oldDelegate) =>
      oldDelegate.strokes != strokes || oldDelegate.image != image;
}

class _MarkupDock extends StatelessWidget {
  const _MarkupDock({
    required this.tool,
    required this.colour,
    required this.swatches,
    required this.canUndo,
    required this.saving,
    required this.onTool,
    required this.onColour,
    required this.onCancel,
    required this.onSave,
  });

  final MarkupTool tool;
  final int colour;
  final List<({Color color, String label})> swatches;
  final bool canUndo;
  final bool saving;
  final ValueChanged<MarkupTool> onTool;
  final ValueChanged<int> onColour;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final pit = context.pit;
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: TorquePalette.fieldworkDarkBar,
        border: Border(
          top: BorderSide(color: TorquePalette.fieldworkDarkStroke),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                pit.space.s16,
                pit.space.s12,
                pit.space.s16,
                pit.space.s12,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: pit.space.s8,
                    runSpacing: pit.space.s8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Wrap(
                        spacing: pit.space.s8,
                        runSpacing: pit.space.s8,
                        children: [
                          _ToolChip(
                            key: const Key('markup-tool-circle'),
                            label: t(TechnicianKeys.technicianMarkupCircle),
                            icon: Icons.circle_outlined,
                            selected: tool == MarkupTool.circle,
                            onTap: () => onTool(MarkupTool.circle),
                          ),
                          _ToolChip(
                            key: const Key('markup-tool-pen'),
                            label: t(TechnicianKeys.technicianMarkupPen),
                            icon: Icons.gesture_rounded,
                            selected: tool == MarkupTool.pen,
                            onTap: () => onTool(MarkupTool.pen),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < swatches.length; i++)
                            Padding(
                              padding: EdgeInsetsDirectional.only(
                                start: i == 0 ? 0 : pit.space.s4,
                              ),
                              child: _Swatch(
                                key: ValueKey<String>('markup-colour-$i'),
                                colour: swatches[i].color,
                                label: swatches[i].label,
                                selected: colour == i,
                                onTap: () => onColour(i),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  SizedBox(height: pit.space.s12),
                  if (highScale) ...[
                    _DarkPrimaryButton(
                      key: const Key('markup-save'),
                      label: canUndo
                          ? t(TechnicianKeys.technicianMarkupSave)
                          : t(TechnicianKeys.technicianMarkupEmpty),
                      icon: canUndo ? Icons.check_rounded : null,
                      saving: saving,
                      onPressed: canUndo && !saving ? onSave : null,
                    ),
                    SizedBox(height: pit.space.s8),
                    _DarkTextButton(
                      key: const Key('markup-cancel'),
                      label: t(TechnicianKeys.cancel),
                      onPressed: saving ? null : onCancel,
                    ),
                  ] else
                    Row(
                      children: [
                        Expanded(
                          child: _DarkTextButton(
                            key: const Key('markup-cancel'),
                            label: t(TechnicianKeys.cancel),
                            onPressed: saving ? null : onCancel,
                          ),
                        ),
                        SizedBox(width: pit.space.s12),
                        Expanded(
                          flex: 2,
                          child: _DarkPrimaryButton(
                            key: const Key('markup-save'),
                            label: canUndo
                                ? t(TechnicianKeys.technicianMarkupSave)
                                : t(TechnicianKeys.technicianMarkupEmpty),
                            icon: canUndo ? Icons.check_rounded : null,
                            saving: saving,
                            onPressed: canUndo && !saving ? onSave : null,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolChip extends StatelessWidget {
  const _ToolChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(pit.radius.pill),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: EdgeInsetsDirectional.symmetric(
            horizontal: pit.space.s12,
            vertical: pit.space.s8,
          ),
          decoration: BoxDecoration(
            color: selected
                ? TorquePalette.fieldworkDarkFillStrong
                : TorquePalette.transparent,
            borderRadius: BorderRadius.circular(pit.radius.pill),
            border: Border.all(
              color: selected
                  ? TorquePalette.fieldworkDarkText
                  : TorquePalette.fieldworkDarkStroke,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected
                    ? TorquePalette.fieldworkDarkText
                    : TorquePalette.fieldworkDarkTextMuted,
              ),
              SizedBox(width: pit.space.s8),
              Flexible(
                child: Text(
                  label,
                  maxLines: 2,
                  style: pit.type.meta.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected
                        ? TorquePalette.fieldworkDarkText
                        : TorquePalette.fieldworkDarkTextMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.colour,
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final Color colour;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: colour,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? TorquePalette.fieldworkDarkText
                        : TorquePalette.fieldworkDarkStroke,
                    width: selected ? 2.5 : 1,
                  ),
                ),
                child: selected
                    ? Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: colour.computeLuminance() > 0.6
                            ? TorquePalette.fieldworkDarkCanvas
                            : TorquePalette.fieldworkDarkText,
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DarkIconButton extends StatelessWidget {
  const _DarkIconButton({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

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
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(pit.radius.control),
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(pit.radius.control),
              border: Border.all(color: TorquePalette.fieldworkDarkStroke),
            ),
            child: Icon(
              icon,
              size: 20,
              color: enabled
                  ? TorquePalette.fieldworkDarkText
                  : TorquePalette.fieldworkDarkTextDisabled,
            ),
          ),
        ),
      ),
    );
  }
}

class _DarkTextButton extends StatelessWidget {
  const _DarkTextButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final enabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(pit.radius.control),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: EdgeInsets.symmetric(
            horizontal: pit.space.s16,
            vertical: pit.space.s12,
          ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(pit.radius.control),
            border: Border.all(color: TorquePalette.fieldworkDarkStroke),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: pit.type.bodySm.copyWith(
              fontWeight: FontWeight.w700,
              color: enabled
                  ? TorquePalette.fieldworkDarkText
                  : TorquePalette.fieldworkDarkTextDisabled,
            ),
          ),
        ),
      ),
    );
  }
}

class _DarkPrimaryButton extends StatelessWidget {
  const _DarkPrimaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.saving = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool saving;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final enabled = onPressed != null;
    final bg = enabled ? pit.colors.accent : TorquePalette.fieldworkDarkFill;
    final fg = enabled
        ? pit.colors.onAccent
        : TorquePalette.fieldworkDarkTextDisabled;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(pit.radius.control),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: EdgeInsets.symmetric(
            horizontal: pit.space.s16,
            vertical: pit.space.s12,
          ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(pit.radius.control),
          ),
          child: saving
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: pit.colors.onAccent,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 18, color: fg),
                      SizedBox(width: pit.space.s8),
                    ],
                    Flexible(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: pit.type.body.copyWith(
                          fontWeight: FontWeight.w700,
                          color: fg,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
