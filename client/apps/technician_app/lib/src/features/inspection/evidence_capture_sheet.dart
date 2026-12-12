import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:reference_data/reference_data.dart';
import 'package:technician_app/src/features/inspection/clean_shared.dart';
import 'package:technician_app/src/features/inspection/evidence_capture_service.dart';
import 'package:technician_app/src/ui/torque/torque.dart';

/// Capture request returned by [showEvidenceCaptureSheet]: the chosen
/// source (and evidence type when the picker changed it).
class EvidenceCaptureRequest {
  const EvidenceCaptureRequest({
    this.source = EvidenceSource.camera,
    this.type,
  });

  final EvidenceSource source;

  /// Selected evidence type code (PHOTO/VIDEO/DOCUMENT) when the
  /// type picker was shown; null means "the requested type".
  final String? type;
}

Future<EvidenceCaptureRequest?> showEvidenceCaptureSheet(
  BuildContext context, {
  required List<ReferenceRecord> evidenceTypes,
  required String evidenceType,
  String? errorMessage,
}) {
  return showModalBottomSheet<EvidenceCaptureRequest>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: TorquePalette.transparent,
    builder: (sheetContext) => EvidenceCaptureSheet(
      evidenceTypes: evidenceTypes,
      evidenceType: evidenceType,
      errorMessage: errorMessage,
      onClose: () => Navigator.of(sheetContext).pop(),
      onSubmit: (request) => Navigator.of(sheetContext).pop(request),
    ),
  );
}

/// Torque capture sheet (T4b): served evidence-type picker when more
/// than one type is offered, guide copy, optional validation-failure
/// banner with the exact reason, and 56px source actions. Service
/// calls and the result type are unchanged from the legacy sheet.
class EvidenceCaptureSheet extends StatefulWidget {
  const EvidenceCaptureSheet({
    required this.evidenceTypes,
    required this.evidenceType,
    required this.onSubmit,
    this.onClose,
    this.errorMessage,
    super.key,
  });

  final List<ReferenceRecord> evidenceTypes;
  final String evidenceType;
  final ValueChanged<EvidenceCaptureRequest> onSubmit;
  final VoidCallback? onClose;

  /// Exact validation-failure reason shown as a danger banner.
  final String? errorMessage;

  @override
  State<EvidenceCaptureSheet> createState() => _EvidenceCaptureSheetState();
}

class _EvidenceCaptureSheetState extends State<EvidenceCaptureSheet> {
  late String _selectedType;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.evidenceType;
  }

  void _close(BuildContext context) {
    final close = widget.onClose;
    if (close != null) {
      close();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _submit(EvidenceSource source) {
    widget.onSubmit(
      EvidenceCaptureRequest(source: source, type: _selectedType),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final type = context.torque.type;
    final width = MediaQuery.sizeOf(context).width;
    final centered = width >= TorqueTokens.bpMedium;
    final title = switch (_selectedType) {
      'PHOTO' => t(TechnicianKeys.technicianItemAddPhoto),
      'VIDEO' => t(TechnicianKeys.technicianItemAddVideo),
      _ => t(TechnicianKeys.technicianItemAddDocument),
    };
    final guide = switch (_selectedType) {
      'VIDEO' => t(TechnicianKeys.technicianVideoWindow),
      'PHOTO' => t(TechnicianKeys.technicianPhotoGuide),
      _ => t(TechnicianKeys.technicianDocumentGuide),
    };
    final isDocument = _selectedType != 'PHOTO' && _selectedType != 'VIDEO';

    final sheet = Container(
      constraints: BoxConstraints(maxWidth: centered ? 640 : double.infinity),
      decoration: BoxDecoration(
        color: TorquePalette.surface,
        borderRadius: centered
            ? BorderRadius.circular(TorqueTokens.radiusSheet)
            : const BorderRadius.vertical(
                top: Radius.circular(TorqueTokens.radiusSheet),
              ),
        border: Border.all(color: TorquePalette.border),
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(
        TorqueTokens.s20,
        TorqueTokens.s12,
        TorqueTokens.s20,
        TorqueTokens.s20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: TorqueTokens.sheetGrabberWidth,
              height: TorqueTokens.sheetGrabberHeight,
              decoration: BoxDecoration(
                color: TorquePalette.borderStrong,
                borderRadius: BorderRadius.circular(TorqueTokens.radiusPill),
              ),
            ),
          ),
          const SizedBox(height: TorqueTokens.s8),
          Row(
            children: [
              Expanded(
                child: Text(
                  t(TechnicianKeys.technicianEvidence),
                  style: type.eyebrow,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TorqueIconButton(
                key: const Key('evidence-capture-close'),
                icon: Icons.close,
                tooltip: MaterialLocalizations.of(context).closeButtonLabel,
                onPressed: () => _close(context),
              ),
            ],
          ),
          Text(title, style: type.section, maxLines: 2),
          const SizedBox(height: TorqueTokens.s8),
          Text(guide, style: type.bodySm.copyWith(color: TorquePalette.ink2)),
          if (widget.evidenceTypes.length > 1) ...[
            const SizedBox(height: TorqueTokens.s16),
            TorqueSegmented<String>(
              value: _selectedType,
              options: [
                for (final record in widget.evidenceTypes)
                  (
                    record.code,
                    evidenceTypeLabel(widget.evidenceTypes, record.code),
                  ),
              ],
              onChanged: (value) => setState(() => _selectedType = value),
            ),
          ],
          if (widget.errorMessage != null &&
              widget.errorMessage!.isNotEmpty) ...[
            const SizedBox(height: TorqueTokens.s12),
            TorqueBanner(
              tone: TorqueBannerTone.danger,
              icon: Icons.error_outline,
              message: widget.errorMessage!,
            ),
          ],
          const SizedBox(height: TorqueTokens.s20),
          if (isDocument)
            TorqueButton(
              key: const Key('evidence-capture-document'),
              label: t(TechnicianKeys.technicianEvidenceChooseFile),
              icon: Icons.attach_file_outlined,
              expand: true,
              onPressed: () => _submit(EvidenceSource.file),
            )
          else ...[
            TorqueButton(
              key: const Key('evidence-capture-camera'),
              label: _selectedType == 'VIDEO'
                  ? t(TechnicianKeys.technicianEvidenceRecordVideo)
                  : t(TechnicianKeys.technicianEvidenceTakePhoto),
              icon: _selectedType == 'VIDEO'
                  ? Icons.videocam_outlined
                  : Icons.photo_camera_outlined,
              expand: true,
              onPressed: () => _submit(EvidenceSource.camera),
            ),
            const SizedBox(height: TorqueTokens.s8),
            TorqueButton(
              key: const Key('evidence-capture-files'),
              label: t(TechnicianKeys.technicianEvidenceChooseGallery),
              icon: Icons.folder_open_outlined,
              variant: TorqueButtonVariant.tonal,
              expand: true,
              onPressed: () => _submit(EvidenceSource.file),
            ),
          ],
          const SizedBox(height: TorqueTokens.s8),
          TorqueButton(
            key: const Key('evidence-capture-cancel'),
            label: t(TechnicianKeys.cancel),
            variant: TorqueButtonVariant.ghost,
            expand: true,
            onPressed: () => _close(context),
          ),
        ],
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _close(context),
      child: ColoredBox(
        color: TorquePalette.ink.withValues(alpha: 0.36),
        child: Align(
          alignment: centered ? Alignment.center : Alignment.bottomCenter,
          child: GestureDetector(onTap: () {}, child: sheet),
        ),
      ),
    );
  }
}
