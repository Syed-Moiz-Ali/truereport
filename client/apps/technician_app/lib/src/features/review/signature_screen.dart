import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/clean_shared.dart';
import 'package:technician_app/src/features/jobs/bay_format.dart';
import 'package:technician_app/src/features/jobs/queue/jobs_queue_format.dart';
import 'package:technician_app/src/features/jobs/queue/queue_model.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/technician_providers.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

import 'signature_pad_surface.dart';
import 'signature_page.dart';

import 'package:uuid/uuid.dart';

/// The customer's signature, captured on the device.
class TechnicianSignaturePage extends ConsumerStatefulWidget {
  const TechnicianSignaturePage({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<TechnicianSignaturePage> createState() =>
      _TechnicianSignaturePageState();
}

class _TechnicianSignaturePageState
    extends ConsumerState<TechnicianSignaturePage> {
  final _padKey = GlobalKey();
  final _name = TextEditingController();
  final _nameFocus = FocusNode();
  final List<List<Offset>> _strokes = [];
  List<Offset>? _current;
  int _paintVersion = 0;
  String? _error;
  bool _submitting = false;
  String? _signatureFingerprint;
  String? _signatureKey;

  /// The server-returned signature after a successful submit: the
  /// page switches to the signed confirmation (no re-sign offered).
  Signature? _submitted;

  bool _prefilledName = false;
  bool _nameBlurred = false;
  bool _submitAttempted = false;

  bool get _nameValid => _name.text.trim().isNotEmpty;

  bool get _ready => _strokes.isNotEmpty && _nameValid;

  @override
  void initState() {
    super.initState();
    _nameFocus.addListener(_handleNameFocus);
    _name.addListener(_handleNameChanged);
  }

  @override
  void dispose() {
    _nameFocus
      ..removeListener(_handleNameFocus)
      ..dispose();
    _name
      ..removeListener(_handleNameChanged)
      ..dispose();
    super.dispose();
  }

  void _handleNameFocus() {
    if (!_nameFocus.hasFocus && mounted) {
      setState(() => _nameBlurred = true);
    }
  }

  void _handleNameChanged() {
    if (mounted) {
      setState(() => _error = null);
    }
  }

  String? _nameError(UiStrings t) {
    if (_nameValid || (!_nameBlurred && !_submitAttempted)) {
      return null;
    }
    return t(TechnicianKeys.technicianSignerNameRequired);
  }

  void _startStroke(Offset point) {
    if (_current != null) {
      return;
    }
    _nameFocus.unfocus();
    setState(() {
      _nameBlurred = true;
      _current = [point];
      _strokes.add(_current!);
      _paintVersion++;
      _error = null;
    });
  }

  void _extendStroke(Offset point) {
    final stroke = _current;
    if (stroke == null) {
      return;
    }
    setState(() {
      stroke.add(point);
      _paintVersion++;
    });
  }

  void _endStroke() {
    setState(() => _current = null);
  }

  void _undo() {
    if (_strokes.isEmpty) {
      return;
    }
    setState(() {
      _strokes.removeLast();
      _paintVersion++;
    });
  }

  void _clear() {
    setState(() {
      _strokes.clear();
      _current = null;
      _paintVersion++;
      _error = null;
    });
  }

  /// The saved image: white sheet, ink strokes, at the pad's own resolution.
  Future<Uint8List?> _exportPng() async {
    final box = _padKey.currentContext?.findRenderObject();
    if (box is! RenderBox) {
      return null;
    }
    final size = box.size;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(Offset.zero & size, Paint()..color = TorquePalette.card);
    final paint = Paint()
      ..color = TorquePalette.ink
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final stroke in _strokes) {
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
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      size.width.round().clamp(1, 4096),
      size.height.round().clamp(1, 4096),
    );
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    return data?.buffer.asUint8List();
  }

  Future<void> _submit() async {
    final t = UiStrings.of(context);
    if (!_ready) {
      if (!_nameValid) {
        _nameFocus.requestFocus();
      }
      setState(() {
        _submitAttempted = true;
        _error = t(TechnicianKeys.technicianSignatureRequired);
      });
      return;
    }
    final bytes = await _exportPng();
    if (bytes == null) {
      setState(() => _error = t(TechnicianKeys.technicianSignatureRequired));
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final deviceId = await DeviceIdentity.deviceId();
      final fingerprint = sha256
          .convert(
            utf8.encode(
              '${_name.text.trim()}|$deviceId|${base64Encode(bytes)}',
            ),
          )
          .toString();
      if (_signatureFingerprint != fingerprint) {
        _signatureFingerprint = fingerprint;
        _signatureKey = const Uuid().v7();
      }
      final signature = await ref
          .read(technicianApiProvider)
          .submitSignature(
            widget.jobId,
            SignatureRequest(
              signerName: _name.text.trim(),
              deviceId: deviceId,
              method: 'DRAWN',
              mime: 'image/png',
              signatureBase64: base64Encode(bytes),
            ),
            idempotencyKey: _signatureKey,
          );
      ref.invalidate(technicianSummaryProvider(widget.jobId));
      ref.invalidate(technicianReviewProvider(widget.jobId));
      ref.invalidate(technicianChecklistProvider(widget.jobId));
      if (!mounted) {
        return;
      }
      setState(() {
        _submitting = false;
        _submitted = signature;
      });
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _submitting = false;
        _error = t(TechnicianKeys.technicianSignatureFailed);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final job = ref
        .watch(technicianJobSummaryProvider(widget.jobId))
        .asData
        ?.value;
    if (!_prefilledName && job != null) {
      _prefilledName = true;
      final customerName = job.customerName.trim();
      if (_name.text.isEmpty && customerName.isNotEmpty) {
        _name.text = customerName;
      }
    }

    final readOnly = job == null || verbFor(job) == QueueVerb.view;
    final vehicle = job == null ? '' : queueVehicleLabel(job);
    final plate = (job?.vehiclePlate ?? '').trim();

    final submitted = _submitted;
    return SignaturePage(
      title: t(TechnicianKeys.technicianSignature),
      backTooltip: MaterialLocalizations.of(context).backButtonTooltip,
      onBack: _pop,
      vehicle: vehicle,
      plate: plate,
      signingTitle: t(TechnicianKeys.technicianSignatureTitle),
      signingHint: t(TechnicianKeys.technicianSignatureHint),
      nameController: _name,
      nameFocus: _nameFocus,
      nameLabel: t(TechnicianKeys.technicianSignerName),
      nameHint: t(TechnicianKeys.fullNameHint),
      nameHelper: t(TechnicianKeys.technicianSignerHelper),
      nameError: _nameError(t),
      onNameChanged: (_) => setState(() => _error = null),
      onNameSubmitted: (_) => FocusScope.of(context).unfocus(),
      pad: SignaturePadSurface(
        padKey: _padKey,
        strokes: _strokes,
        version: _paintVersion,
        showPrompt: _strokes.isEmpty,
        onStart: _startStroke,
        onUpdate: _extendStroke,
        onEnd: _endStroke,
        onUndo: _submitting || _strokes.isEmpty ? null : _undo,
        onClear: _submitting || _strokes.isEmpty ? null : _clear,
      ),
      ready: _ready,
      requiredHelper: t(TechnicianKeys.technicianSignatureRequiredHelper),
      primaryLabel: t(TechnicianKeys.technicianConfirmSignature),
      onPrimary: _ready && !_submitting ? _submit : null,
      error: _error,
      submitting: _submitting && !readOnly,
      showSignedCard: submitted != null || readOnly,
      submittedCard: submitted != null,
      signedTitle: t(TechnicianKeys.technicianSigned),
      signedName: submitted?.signerName ?? job?.customerName,
      signedAtLabel: submitted == null
          ? null
          : _signedAtLabel(
              Localizations.localeOf(context).languageCode,
              submitted.signedAt,
            ),
      signedBody: submitted != null
          ? t(TechnicianKeys.technicianSignatureSuccess)
          : t(TechnicianKeys.technicianSignatureReadOnly),
      backToSummaryLabel: t(TechnicianKeys.technicianBackToSummary),
    );
  }

  /// Humanized signed-at line from the served signature; an
  /// unparseable served value is shown verbatim, never invented.
  String? _signedAtLabel(String language, String? signedAt) {
    final raw = (signedAt ?? '').trim();
    if (raw.isEmpty) {
      return null;
    }
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) {
      return raw;
    }
    final local = parsed.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${bayDateLabel(local, language)} · $hour:$minute';
  }

  void _pop() => Navigator.of(context).maybePop();
}
