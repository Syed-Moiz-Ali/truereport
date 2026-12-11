import 'package:flutter/material.dart';
import 'package:technician_app/src/ui/torque/torque_palette.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/evidence_capture_service.dart';
import 'package:technician_app/src/ui/pit.dart';

class EvidenceCaptureRequest {
  const EvidenceCaptureRequest({this.source = EvidenceSource.camera});

  final EvidenceSource source;
}

Future<EvidenceCaptureRequest?> showEvidenceCaptureSheet(
  BuildContext context, {
  required List<ReferenceRecord> evidenceTypes,
  required String evidenceType,
}) {
  return showModalBottomSheet<EvidenceCaptureRequest>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: TorquePalette.transparent,
    builder: (sheetContext) => EvidenceCaptureSheet(
      evidenceTypes: evidenceTypes,
      evidenceType: evidenceType,
      onClose: () => Navigator.of(sheetContext).pop(),
      onSubmit: (request) => Navigator.of(sheetContext).pop(request),
    ),
  );
}

/// Source-only Pit Lane bottom sheet for picking an evidence capture source.
class EvidenceCaptureSheet extends StatelessWidget {
  const EvidenceCaptureSheet({
    required this.evidenceTypes,
    required this.evidenceType,
    required this.onSubmit,
    this.onClose,
    super.key,
  });

  final List<ReferenceRecord> evidenceTypes;
  final String evidenceType;
  final ValueChanged<EvidenceCaptureRequest> onSubmit;
  final VoidCallback? onClose;

  void _close(BuildContext context) {
    final close = onClose;
    if (close != null) {
      close();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _submit(EvidenceSource source) {
    onSubmit(EvidenceCaptureRequest(source: source));
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final pit = context.pit;
    final title = switch (evidenceType) {
      'PHOTO' => t(TechnicianKeys.technicianItemAddPhoto),
      'VIDEO' => t(TechnicianKeys.technicianItemAddVideo),
      _ => t(TechnicianKeys.technicianItemAddDocument),
    };
    final guide = switch (evidenceType) {
      'VIDEO' => t(TechnicianKeys.technicianVideoWindow),
      'PHOTO' => t(TechnicianKeys.technicianPhotoGuide),
      _ => t(TechnicianKeys.technicianDocumentGuide),
    };

    return PitDecisionSheet(
      eyebrow: t(TechnicianKeys.technicianEvidence),
      title: title,
      wrapContent: true,
      heightFactor: 0.62,
      onClose: () => _close(context),
      onScrimTap: () => _close(context),
      footer: _buildFooter(context, t, pit),
      child: Text(
        guide,
        style: pit.type.bodySm.copyWith(color: pit.colors.ink2),
      ),
    );
  }

  Widget _buildFooter(BuildContext context, UiStrings t, PitTheme pit) {
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final cancel = PitButton(
      key: const Key('evidence-capture-cancel'),
      label: t(TechnicianKeys.cancel),
      variant: PitButtonVariant.text,
      expand: true,
      onPressed: () => _close(context),
    );

    if (evidenceType != 'PHOTO' && evidenceType != 'VIDEO') {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PitButton(
            key: const Key('evidence-capture-document'),
            label: t(TechnicianKeys.technicianEvidenceChooseFile),
            icon: Icons.attach_file_outlined,
            expand: true,
            onPressed: () => _submit(EvidenceSource.file),
          ),
          SizedBox(height: pit.space.s8),
          cancel,
        ],
      );
    }

    final primary = PitButton(
      key: const Key('evidence-capture-camera'),
      label: evidenceType == 'VIDEO'
          ? t(TechnicianKeys.technicianEvidenceRecordVideo)
          : t(TechnicianKeys.technicianEvidenceTakePhoto),
      icon: evidenceType == 'VIDEO'
          ? Icons.videocam_outlined
          : Icons.photo_camera_outlined,
      expand: true,
      onPressed: () => _submit(EvidenceSource.camera),
    );
    final secondary = PitButton(
      key: const Key('evidence-capture-files'),
      label: t(TechnicianKeys.technicianEvidenceChooseGallery),
      icon: Icons.folder_open_outlined,
      variant: PitButtonVariant.tonal,
      expand: true,
      onPressed: () => _submit(EvidenceSource.file),
    );

    final stackButtons =
        highScale || MediaQuery.sizeOf(context).width < PitTokens.bpMedium;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stackButtons) ...[
          primary,
          SizedBox(height: pit.space.s8),
          secondary,
        ] else
          Row(
            children: [
              Expanded(child: secondary),
              SizedBox(width: pit.space.s12),
              Expanded(child: primary),
            ],
          ),
        SizedBox(height: pit.space.s8),
        cancel,
      ],
    );
  }
}
