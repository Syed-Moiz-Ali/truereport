import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'photo_markup_canvas.dart';
import 'photo_markup_gestures.dart';
import 'photo_markup_painter.dart';
import 'photo_markup_toolbar.dart';

export 'photo_markup_painter.dart'
    show MarkupStroke, MarkupTool, MarkedPhoto, paintMarkup, renderMarkedPhoto;

/// Marks damage on a photo and returns the marked image as JPEG
/// (T4b Torque rebuild). Light chrome throughout; dark only inside
/// the photo viewport (see DESIGN.md QA item 12). Strokes stay in
/// the legacy normalised model and render through the legacy
/// pipeline (record at photo resolution capped 2000px, JPEG q88).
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
  final MarkupDraftController _draft = MarkupDraftController();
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

  Future<void> _save() async {
    final image = _image;
    if (image == null || _draft.strokes.isEmpty || _saving) {
      return;
    }
    setState(() => _saving = true);
    try {
      final marked = await renderMarkedPhoto(image, _draft.strokes);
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
    final type = context.torque.type;
    final headerTitle = widget.title.trim().isEmpty
        ? t(TechnicianKeys.technicianMarkDamage)
        : widget.title.trim();

    return Scaffold(
      backgroundColor: TorquePalette.canvas,
      body: SafeArea(
        child: Column(
          children: [
            MarkupBar(
              title: headerTitle,
              canUndo: _draft.hasMark && !_saving,
              onClose: () => Navigator.of(context).pop(),
              onUndo: () => setState(_draft.undo),
              onClear: () => setState(_draft.clear),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      TorqueTokens.s12,
                      TorqueTokens.s4,
                      TorqueTokens.s12,
                      TorqueTokens.s12,
                    ),
                    child: _decodeError != null
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  t(TechnicianKeys.technicianEvidenceFailed),
                                  textAlign: TextAlign.center,
                                  style: type.bodySm.copyWith(
                                    color: TorquePalette.muted,
                                  ),
                                ),
                                const SizedBox(height: TorqueTokens.s16),
                                Wrap(
                                  spacing: TorqueTokens.s12,
                                  runSpacing: TorqueTokens.s8,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    TorqueButton(
                                      key: const Key('markup-error-close'),
                                      label: MaterialLocalizations.of(context)
                                          .closeButtonLabel,
                                      variant: TorqueButtonVariant.ghost,
                                      onPressed: () =>
                                          Navigator.of(context).pop(),
                                    ),
                                    TorqueButton(
                                      key: const Key('markup-retry'),
                                      label: t(TechnicianKeys.retry),
                                      onPressed: _decode,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          )
                        : Directionality(
                            textDirection: TextDirection.ltr,
                            child: MarkupCanvas(
                              image: _image,
                              loadingLabel: t(
                                TechnicianKeys.technicianMarkupLoading,
                              ),
                              strokes: _draft.strokes,
                              active: _draft.active,
                              onStart: (p) => setState(
                                () => _draft.start(p, TorquePalette.danger),
                              ),
                              onUpdate: (p) => setState(() => _draft.update(p)),
                              onEnd: () => setState(_draft.end),
                            ),
                          ),
                  ),
                ),
              ),
            ),
            MarkupDock(
              tool: _draft.tool,
              canUndo: _draft.hasMark,
              saving: _saving,
              onTool: (tool) => setState(() => _draft.tool = tool),
              onCancel: () => Navigator.of(context).pop(),
              onSave: _save,
            ),
          ],
        ),
      ),
    );
  }
}
