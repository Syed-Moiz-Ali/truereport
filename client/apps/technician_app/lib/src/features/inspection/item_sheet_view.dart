import 'dart:typed_data';
import 'package:technician_app/src/ui/torque/torque_palette.dart';

import 'package:design_system/design_system.dart';
import 'package:flutter/material.dart';
import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/evidence_upload_queue.dart';
import 'package:technician_app/src/features/inspection/option_labels.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/ui/pit.dart';

/// Transparent modal scaffold hosting a [PitDecisionSheet] over the dimmed
/// job board behind it.
class ItemSheetFrame extends StatelessWidget {
  const ItemSheetFrame({
    required this.eyebrow,
    required this.title,
    required this.onClose,
    required this.footer,
    required this.child,
    this.scrollController,
    super.key,
  });

  final String eyebrow;
  final String title;
  final VoidCallback onClose;
  final Widget footer;
  final Widget child;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TorquePalette.transparent,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        bottom: false,
        child: PitDecisionSheet(
          eyebrow: eyebrow,
          title: title,
          onClose: onClose,
          onScrimTap: onClose,
          scrollController: scrollController,
          footer: footer,
          child: child,
        ),
      ),
    );
  }
}

/// View model for one verdict row inside [ItemResultList].
class ItemResultOptionView {
  const ItemResultOptionView({
    required this.code,
    required this.label,
    required this.tone,
  });

  final String code;
  final String label;
  final StatusTone tone;
}

/// One [PitList] of three primary 72px result rows, with an inline-expanding
/// "More options" row for the remaining served result codes.
class ItemResultList extends StatefulWidget {
  const ItemResultList({
    required this.primary,
    required this.rest,
    required this.selected,
    required this.moreOptionsLabel,
    required this.onSelect,
    this.trailingPillLabel,
    this.trailingPillTone = PitTone.danger,
    this.error,
    super.key,
  });

  final List<ItemResultOptionView> primary;
  final List<ItemResultOptionView> rest;
  final String? selected;
  final String moreOptionsLabel;
  final ValueChanged<String> onSelect;
  final String? trailingPillLabel;
  final PitTone trailingPillTone;
  final String? error;

  @override
  State<ItemResultList> createState() => _ItemResultListState();
}

class _ItemResultListState extends State<ItemResultList> {
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _expanded = widget.rest.any((o) => o.code == widget.selected);
  }

  @override
  void didUpdateWidget(covariant ItemResultList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.rest.any((o) => o.code == widget.selected)) {
      _expanded = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final rows = <Widget>[
      for (final option in widget.primary) _row(context, option, minHeight: 72),
      if (widget.rest.isNotEmpty) ...[
        PitRow(
          key: const Key('item-result-more-options'),
          minHeight: PitTokens.listRowHeight,
          title: Text(
            widget.moreOptionsLabel,
            style: pit.type.body.copyWith(color: pit.colors.ink2),
          ),
          trailing: Icon(
            _expanded ? Icons.expand_less : Icons.expand_more,
            size: pit.space.s20,
            color: pit.colors.ink2,
          ),
          onTap: () => setState(() => _expanded = !_expanded),
        ),
        if (_expanded)
          for (final option in widget.rest)
            _row(context, option, minHeight: PitTokens.listRowHeight),
      ],
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        PitList(children: rows),
        if (widget.error != null && widget.error!.isNotEmpty) ...[
          SizedBox(height: pit.space.s8),
          PitNote(
            tone: PitTone.danger,
            icon: Icons.error_outline,
            message: widget.error!,
          ),
        ],
      ],
    );
  }

  Widget _row(
    BuildContext context,
    ItemResultOptionView option, {
    required double minHeight,
  }) {
    final pit = context.pit;
    final selected = option.code == widget.selected;
    final showPill =
        selected &&
        widget.trailingPillLabel != null &&
        widget.trailingPillLabel!.isNotEmpty;
    return PitRow(
      key: ValueKey<String>('item-result-${option.code}'),
      minHeight: minHeight,
      selected: selected,
      title: Text(
        option.label,
        style: pit.type.body.copyWith(fontWeight: FontWeight.w700),
      ),
      trailing: showPill
          ? PitPill(
              label: widget.trailingPillLabel!,
              tone: widget.trailingPillTone,
              dense: true,
            )
          : null,
      onTap: () => widget.onSelect(option.code),
    );
  }
}

/// Renders the item's REAL issue fields in template order: choice chips
/// (single/multi/boolean) and [PitField] inputs (text/number).
class ItemIssueDetails extends StatelessWidget {
  const ItemIssueDetails({
    required this.title,
    required this.item,
    required this.result,
    required this.language,
    required this.fieldErrors,
    required this.showValidation,
    required this.optionValues,
    required this.multiValues,
    required this.controllers,
    required this.focusNodes,
    required this.dependencySatisfied,
    required this.indexesFor,
    required this.isMulti,
    required this.optionsFor,
    required this.requiredFor,
    required this.missing,
    required this.onOptionChanged,
    required this.onMultiChanged,
    required this.controllerFor,
    required this.focusNodeFor,
    required this.booleanLabel,
    required this.enabled,
    super.key,
  });

  final String title;
  final ChecklistItem item;
  final String? result;
  final String language;
  final Map<String, ApiFieldError> fieldErrors;
  final bool showValidation;
  final Map<String, Map<String?, String>> optionValues;
  final Map<String, Map<String?, Set<String>>> multiValues;
  final Map<String, Map<String?, TextEditingController>> controllers;
  final Map<String, Map<String?, FocusNode>> focusNodes;
  final bool Function(IssueField field, String? index) dependencySatisfied;
  final List<String?> Function(IssueField field) indexesFor;
  final bool Function(IssueField field) isMulti;
  final List<IssueOption> Function(IssueField field) optionsFor;
  final bool Function(IssueField field) requiredFor;
  final bool Function(IssueField field, String? index) missing;
  final void Function(IssueField field, String? index, String code)
  onOptionChanged;
  final void Function(
    IssueField field,
    String? index,
    String code,
    bool selected,
  )
  onMultiChanged;
  final TextEditingController Function(IssueField field, String? index)
  controllerFor;
  final FocusNode Function(IssueField field, String? index) focusNodeFor;
  final String Function(UiStrings t, String code) booleanLabel;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final pit = context.pit;
    final widgets = <Widget>[];

    for (final field in item.issueFields) {
      if (field.fieldCode == 'MEASUREMENT' ||
          (field.inputType == 'TEXT' && !field.allowFreeText)) {
        continue;
      }
      for (final index in indexesFor(field)) {
        if (!dependencySatisfied(field, index)) {
          continue;
        }
        final required = requiredFor(field);
        final fieldLabel = index == null
            ? field.labelFor(language)
            : '${field.labelFor(language)} · $index';
        final fullLabel = required ? '$fieldLabel *' : fieldLabel;
        final serverErr = fieldErrors[field.fieldCode]?.messageFor(language);
        final missingErr =
            showValidation && missing(field, index)
                ? t(TechnicianKeys.technicianIssueFieldRequired)
                : null;
        final errorText = serverErr ?? missingErr;

        if (field.inputType == 'NUMBER' || field.inputType == 'TEXT') {
          widgets.add(
            PitField(
              key: ValueKey<String>(
                'issue-field-${field.fieldCode}-${index ?? 'single'}',
              ),
              label: fullLabel,
              controller: controllerFor(field, index),
              focusNode: focusNodeFor(field, index),
              enabled: enabled,
              helper: field.unitSetCode,
              error: errorText,
              keyboardType: field.inputType == 'NUMBER'
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : TextInputType.text,
            ),
          );
          widgets.add(SizedBox(height: pit.space.s12));
          continue;
        }

        final options = optionsFor(field);
        if (options.isEmpty) {
          continue;
        }
        final multi = isMulti(field);
        final selectedSet = multiValues[field.fieldCode]?[index] ?? const {};
        final selectedSingle = optionValues[field.fieldCode]?[index];

        widgets.add(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                fullLabel,
                style: pit.type.bodySm.copyWith(fontWeight: FontWeight.w600),
              ),
              SizedBox(height: pit.space.s8),
              Wrap(
                spacing: pit.space.s8,
                runSpacing: pit.space.s8,
                children: [
                  for (final option in options)
                    () {
                      final isSelected = multi
                          ? selectedSet.contains(option.code)
                          : selectedSingle == option.code;
                      final label = field.inputType == 'BOOLEAN' &&
                              option.labelEn.isEmpty &&
                              option.labelAr.isEmpty
                          ? booleanLabel(t, option.code)
                          : issueOptionLabel(t, option, language);
                      return _SelectableChip(
                        key: ValueKey<String>(
                          'issue-chip-${field.fieldCode}-${index ?? 'single'}-${option.code}',
                        ),
                        label: label,
                        selected: isSelected,
                        onTap: !enabled
                            ? null
                            : () {
                                if (multi) {
                                  onMultiChanged(
                                    field,
                                    index,
                                    option.code,
                                    !isSelected,
                                  );
                                } else {
                                  onOptionChanged(field, index, option.code);
                                }
                              },
                      );
                    }(),
                ],
              ),
              if (errorText != null && errorText.isNotEmpty) ...[
                SizedBox(height: pit.space.s8),
                Text(
                  errorText,
                  style: pit.type.meta.copyWith(
                    color: pit.tones.pair(PitTone.danger).$1,
                  ),
                ),
              ],
            ],
          ),
        );
        widgets.add(SizedBox(height: pit.space.s12));
      }
    }

    if (widgets.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: pit.type.section),
        SizedBox(height: pit.space.s12),
        ...widgets.take(widgets.length - 1),
      ],
    );
  }
}

class _SelectableChip extends StatelessWidget {
  const _SelectableChip({
    required this.label,
    required this.selected,
    this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return PitPress(
      onTap: onTap,
      selected: selected,
      semanticLabel: label,
      radius: pit.radius.control,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: EdgeInsetsDirectional.symmetric(
          horizontal: pit.space.s12,
          vertical: pit.space.s8,
        ),
        decoration: BoxDecoration(
          color: selected ? pit.colors.accentSubtle : pit.colors.surface,
          borderRadius: BorderRadius.circular(pit.radius.control),
          border: Border.all(
            color: selected ? pit.colors.ink : pit.colors.borderStrong,
            width: selected ? PitTokens.focusRingWidth : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              Icon(Icons.check, size: pit.space.s16, color: pit.colors.ink),
              SizedBox(width: pit.space.s4),
            ],
            Flexible(
              child: Text(
                label,
                style: pit.type.bodySm.copyWith(
                  color: pit.colors.ink,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Per-tile upload state for [ItemEvidenceStrip].
enum EvidenceTileState { uploading, queued, failed, ready }

EvidenceTileState tileStateFor({
  required Evidence item,
  required EvidenceUploadState upload,
  required String? uploadingSha,
  required String? failedSha,
}) {
  final sha = item.sha256;
  if (uploadingSha != null &&
      sha != null &&
      uploadingSha == sha &&
      (upload.stage == EvidenceUploadStage.capturing ||
          upload.stage == EvidenceUploadStage.uploading)) {
    return EvidenceTileState.uploading;
  }
  if (failedSha != null && sha != null && failedSha == sha) {
    return EvidenceTileState.failed;
  }
  if (item.id.startsWith('local-')) {
    return EvidenceTileState.queued;
  }
  return EvidenceTileState.ready;
}

/// 80px thumbnail strip for captured evidence tiles.
class ItemEvidenceStrip extends StatelessWidget {
  const ItemEvidenceStrip({
    required this.items,
    required this.upload,
    required this.uploadingSha,
    required this.failedSha,
    required this.interactive,
    required this.onOpen,
    required this.onDelete,
    required this.loadBytes,
    super.key,
  });

  final List<Evidence> items;
  final EvidenceUploadState upload;
  final String? uploadingSha;
  final String? failedSha;
  final bool interactive;
  final ValueChanged<Evidence> onOpen;
  final ValueChanged<Evidence> onDelete;
  final Future<Uint8List?> Function(Evidence item) loadBytes;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final pit = context.pit;
    return Wrap(
      spacing: pit.space.s8,
      runSpacing: pit.space.s8,
      children: [
        for (final item in items)
          _EvidenceTile(
            key: ValueKey<String>('evidence-tile-${item.id}'),
            item: item,
            state: tileStateFor(
              item: item,
              upload: upload,
              uploadingSha: uploadingSha,
              failedSha: failedSha,
            ),
            badge: _badgeLabel(t, tileStateFor(
              item: item,
              upload: upload,
              uploadingSha: uploadingSha,
              failedSha: failedSha,
            )),
            interactive: interactive,
            onOpen: () => onOpen(item),
            onDelete: () => onDelete(item),
            loadBytes: loadBytes,
          ),
      ],
    );
  }

  String _badgeLabel(UiStrings t, EvidenceTileState state) {
    return switch (state) {
      EvidenceTileState.uploading => t(
        TechnicianKeys.technicianEvidenceStateUploading,
      ),
      EvidenceTileState.queued => t(
        TechnicianKeys.technicianEvidenceStateQueued,
      ),
      EvidenceTileState.failed => t(
        TechnicianKeys.technicianEvidenceStateFailed,
      ),
      EvidenceTileState.ready => '',
    };
  }
}

class _EvidenceTile extends StatefulWidget {
  const _EvidenceTile({
    required this.item,
    required this.state,
    required this.badge,
    required this.interactive,
    required this.onOpen,
    required this.onDelete,
    required this.loadBytes,
    super.key,
  });

  final Evidence item;
  final EvidenceTileState state;
  final String badge;
  final bool interactive;
  final VoidCallback onOpen;
  final VoidCallback onDelete;
  final Future<Uint8List?> Function(Evidence item) loadBytes;

  @override
  State<_EvidenceTile> createState() => _EvidenceTileState();
}

class _EvidenceTileState extends State<_EvidenceTile> {
  Future<Uint8List?>? _bytesFuture;

  @override
  void initState() {
    super.initState();
    if (widget.item.isPhoto) {
      _bytesFuture = widget.loadBytes(widget.item);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    final t = UiStrings.of(context);
    final IconData typeIcon = widget.item.isPhoto
        ? Icons.photo_outlined
        : widget.item.isVideo
        ? Icons.videocam_outlined
        : Icons.description_outlined;
    final String typeLabel = widget.item.isPhoto
        ? t(TechnicianKeys.technicianPhoto)
        : widget.item.isVideo
        ? t(TechnicianKeys.technicianVideo)
        : t(TechnicianKeys.technicianDocument);
    final durationLabel = widget.item.isVideo && widget.item.durationMs != null
        ? _formatDuration(widget.item.durationMs!)
        : '';
    final bottomBadge = widget.badge.isNotEmpty ? widget.badge : durationLabel;

    return SizedBox(
      width: 80,
      height: 80,
      child: Stack(
        children: [
          Positioned.fill(
            child: PitPress(
              onTap: widget.onOpen,
              semanticLabel: widget.badge.isEmpty
                  ? typeLabel
                  : '$typeLabel, ${widget.badge}',
              radius: pit.radius.control,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(pit.radius.control),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: pit.colors.surfaceMuted,
                    borderRadius: BorderRadius.circular(pit.radius.control),
                    border: Border.all(color: pit.colors.border),
                  ),
                  child: _bytesFuture == null
                      ? widget.item.isDocument
                            ? ExcludeSemantics(
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: pit.space.s4,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        typeIcon,
                                        size: pit.space.s24,
                                        color: pit.colors.ink2,
                                      ),
                                      const SizedBox(height: 2),
                                      Directionality(
                                        textDirection: TextDirection.ltr,
                                        child: Text(
                                          _documentShortName(widget.item),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: pit.type.meta.copyWith(
                                            fontSize: 10.5,
                                            color: pit.colors.ink,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : Center(
                                child: Icon(
                                  typeIcon,
                                  size: pit.space.s24,
                                  color: pit.colors.ink2,
                                ),
                              )
                      : FutureBuilder<Uint8List?>(
                          future: _bytesFuture,
                          builder: (context, snapshot) {
                            final bytes = snapshot.data;
                            if (bytes == null || bytes.isEmpty) {
                              return Center(
                                child: Icon(
                                  typeIcon,
                                  size: pit.space.s24,
                                  color: pit.colors.ink2,
                                ),
                              );
                            }
                            return Image.memory(
                              bytes,
                              fit: BoxFit.cover,
                              gaplessPlayback: true,
                            );
                          },
                        ),
                ),
              ),
            ),
          ),
          if (widget.interactive)
            PositionedDirectional(
              top: 4,
              end: 4,
              child: Semantics(
                button: true,
                label: t(TechnicianKeys.technicianDeleteEvidence),
                excludeSemantics: true,
                child: GestureDetector(
                  key: ValueKey<String>('evidence-delete-${widget.item.id}'),
                  onTap: widget.onDelete,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: pit.colors.inverse,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.close,
                      size: 14,
                      color: pit.colors.onInverse,
                    ),
                  ),
                ),
              ),
            ),
          if (durationLabel.isNotEmpty && widget.badge.isNotEmpty)
            PositionedDirectional(
              start: 4,
              top: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: pit.colors.inverse.withValues(alpha: 0.84),
                  borderRadius: BorderRadius.circular(pit.radius.plate),
                ),
                child: Text(
                  durationLabel,
                  style: pit.type.meta.copyWith(
                    fontSize: 10,
                    color: pit.colors.onInverse,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          if (bottomBadge.isNotEmpty)
            PositionedDirectional(
              start: 4,
              end: 4,
              bottom: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: widget.state == EvidenceTileState.failed
                      ? pit.tones.pair(PitTone.danger).$2
                      : pit.colors.inverse.withValues(alpha: 0.84),
                  borderRadius: BorderRadius.circular(pit.radius.plate),
                ),
                child: Text(
                  bottomBadge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: pit.type.meta.copyWith(
                    fontSize: 10,
                    color: widget.state == EvidenceTileState.failed
                        ? pit.tones.pair(PitTone.danger).$1
                        : pit.colors.onInverse,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _documentShortName(Evidence item) {
    final mime = (item.mime ?? '').trim();
    final parts = mime.split('/');
    final subtype = parts.length > 1 ? parts.last.trim() : mime;
    return subtype.isEmpty ? 'FILE' : subtype.toUpperCase();
  }

  String _formatDuration(int ms) {
    final totalSeconds = (ms / 1000).round();
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}

/// Evidence section: header + required count + 80px strip & capture tiles +
/// upload progress / retry / required warning.
class ItemEvidenceSection extends StatelessWidget {
  const ItemEvidenceSection({
    required this.photos,
    required this.minPhotos,
    required this.videos,
    required this.minVideos,
    required this.onCapturePhoto,
    required this.onCaptureVideo,
    this.documents = 0,
    this.minDocuments = 0,
    this.onCaptureDocument,
    this.interactive = true,
    this.busy = false,
    this.progress,
    this.progressLabel,
    this.onCancel,
    this.failed = false,
    this.onRetry,
    this.error,
    this.queued = false,
    this.strip,
    super.key,
  });

  final int photos;
  final int minPhotos;
  final int videos;
  final int minVideos;
  final int documents;
  final int minDocuments;
  final VoidCallback onCapturePhoto;
  final VoidCallback onCaptureVideo;
  final VoidCallback? onCaptureDocument;
  final bool interactive;
  final bool busy;
  final double? progress;
  final String? progressLabel;
  final VoidCallback? onCancel;
  final bool failed;
  final VoidCallback? onRetry;
  final String? error;
  final bool queued;
  final Widget? strip;

  bool get _satisfied =>
      photos >= minPhotos &&
      videos >= minVideos &&
      (minDocuments == 0 || documents >= minDocuments);

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final pit = context.pit;
    final totalCaptured = photos + videos + documents;
    final totalRequired = minPhotos + minVideos + minDocuments;

    final tiles = <Widget>[
      ?strip,
      if (interactive && !busy) ...[
        _CaptureTile(
          key: const Key('item-evidence-add-photo'),
          icon: Icons.photo_camera_outlined,
          label: t(TechnicianKeys.technicianItemAddPhoto),
          onTap: onCapturePhoto,
        ),
        _CaptureTile(
          key: const Key('item-evidence-add-video'),
          icon: Icons.videocam_outlined,
          label: t(TechnicianKeys.technicianItemAddVideo),
          onTap: onCaptureVideo,
        ),
        if (minDocuments > 0 && onCaptureDocument != null)
          _CaptureTile(
            key: const Key('item-evidence-add-document'),
            icon: Icons.description_outlined,
            label: t(TechnicianKeys.technicianItemAddDocument),
            onTap: onCaptureDocument!,
          ),
      ],
    ];

    final missingParts = <String>[
      if (photos < minPhotos)
        t(TechnicianKeys.technicianItemMorePhotosRequired, {
          'count': minPhotos - photos,
        }),
      if (videos < minVideos)
        t(TechnicianKeys.technicianItemMoreVideosRequired, {
          'count': minVideos - videos,
        }),
      if (minDocuments > 0 && documents < minDocuments)
        t(TechnicianKeys.technicianItemMoreDocsRequired, {
          'count': minDocuments - documents,
        }),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                t(TechnicianKeys.technicianItemEvidenceTitle),
                style: pit.type.section,
              ),
            ),
            if (totalRequired > 0)
              Text(
                t(TechnicianKeys.technicianItemEvidenceCount, {
                  'have': totalCaptured,
                  'need': totalRequired,
                }),
                style: pit.type.meta.copyWith(
                  color: _satisfied
                      ? pit.tones.pair(PitTone.success).$1
                      : pit.colors.ink2,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
        SizedBox(height: pit.space.s12),
        if (tiles.isNotEmpty)
          Wrap(
            spacing: pit.space.s8,
            runSpacing: pit.space.s8,
            children: tiles,
          ),
        if (busy) ...[
          SizedBox(height: pit.space.s12),
          PitProgress(
            value: progress ?? 0.3,
            label: progressLabel,
          ),
          if (onCancel != null) ...[
            SizedBox(height: pit.space.s8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: PitButton(
                key: const Key('item-evidence-cancel'),
                label: t(TechnicianKeys.cancel),
                variant: PitButtonVariant.text,
                onPressed: onCancel,
              ),
            ),
          ],
        ],
        if (error != null && error!.isNotEmpty) ...[
          SizedBox(height: pit.space.s12),
          PitNote(
            tone: PitTone.danger,
            icon: Icons.error_outline,
            message: error!,
            action: failed && onRetry != null
                ? PitButton(
                    key: const Key('item-evidence-retry'),
                    label: t(TechnicianKeys.technicianRetryUpload),
                    variant: PitButtonVariant.text,
                    onPressed: onRetry,
                  )
                : null,
          ),
        ] else if (failed && onRetry != null) ...[
          SizedBox(height: pit.space.s12),
          PitNote(
            tone: PitTone.danger,
            icon: Icons.error_outline,
            message: t(TechnicianKeys.technicianEvidenceFailed),
            action: PitButton(
              key: const Key('item-evidence-retry'),
              label: t(TechnicianKeys.technicianRetryUpload),
              variant: PitButtonVariant.text,
              onPressed: onRetry,
            ),
          ),
        ],
        if (queued) ...[
          SizedBox(height: pit.space.s12),
          PitNote(
            tone: PitTone.info,
            icon: Icons.cloud_queue_outlined,
            message: t(TechnicianKeys.technicianEvidenceStateQueued),
          ),
        ],
        if (!_satisfied && missingParts.isNotEmpty) ...[
          SizedBox(height: pit.space.s12),
          PitNote(
            tone: PitTone.warning,
            icon: Icons.warning_amber_rounded,
            message: missingParts.join('\n'),
          ),
        ],
      ],
    );
  }
}

class _CaptureTile extends StatelessWidget {
  const _CaptureTile({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    return PitPress(
      onTap: onTap,
      semanticLabel: label,
      radius: pit.radius.control,
      child: Container(
        constraints: const BoxConstraints(minWidth: 80, minHeight: 80),
        padding: EdgeInsetsDirectional.all(pit.space.s8),
        decoration: BoxDecoration(
          color: pit.colors.surfaceMuted,
          borderRadius: BorderRadius.circular(pit.radius.control),
          border: Border.all(color: pit.colors.borderStrong),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: pit.space.s20, color: pit.colors.ink),
            SizedBox(height: pit.space.s4),
            Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              style: pit.type.meta.copyWith(
                fontSize: 11.5,
                color: pit.colors.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Inline Pit Lane prompt to mark a defect photo or re-mark a marked one.
class ItemMarkPrompt extends StatelessWidget {
  const ItemMarkPrompt({
    required this.defect,
    required this.onMark,
    this.marked = false,
    this.onDismiss,
    super.key,
  });

  final bool defect;
  final bool marked;
  final VoidCallback onMark;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    final pit = context.pit;
    final highScale = MediaQuery.textScalerOf(context).scale(1) > 1.3;

    if (marked) {
      return PitCard(
        key: const Key('item-mark-prompt'),
        padding: EdgeInsetsDirectional.all(pit.space.s12),
        child: Row(
          children: [
            Icon(
              Icons.check_circle_outline,
              size: pit.space.s20,
              color: pit.tones.pair(PitTone.success).$1,
            ),
            SizedBox(width: pit.space.s12),
            Expanded(
              child: Text(
                t(TechnicianKeys.technicianMarkPhotoDone),
                style: pit.type.bodySm.copyWith(
                  fontWeight: FontWeight.w700,
                  color: pit.colors.ink,
                ),
              ),
            ),
            PitButton(
              key: const Key('item-mark-redo'),
              label: t(TechnicianKeys.technicianMarkPhotoRedo),
              variant: PitButtonVariant.text,
              onPressed: onMark,
            ),
          ],
        ),
      );
    }

    final action = PitButton(
      key: const Key('item-mark-damage'),
      label: t(TechnicianKeys.technicianMarkPhotoAction),
      variant: defect ? PitButtonVariant.tonal : PitButtonVariant.tonal,
      onPressed: onMark,
    );

    return PitCard(
      key: const Key('item-mark-prompt'),
      padding: EdgeInsetsDirectional.all(pit.space.s12),
      child: highScale
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.add_photo_alternate_outlined,
                      size: pit.space.s20,
                      color: defect
                          ? pit.tones.pair(PitTone.danger).$1
                          : pit.colors.ink,
                    ),
                    SizedBox(width: pit.space.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            t(TechnicianKeys.technicianMarkPhotoTitle),
                            style: pit.type.bodySm.copyWith(
                              fontWeight: FontWeight.w700,
                              color: pit.colors.ink,
                            ),
                          ),
                          SizedBox(height: pit.space.s4),
                          Text(
                            t(TechnicianKeys.technicianMarkPhotoHint),
                            style: pit.type.meta.copyWith(
                              color: pit.colors.ink2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: pit.space.s8),
                action,
              ],
            )
          : Row(
              children: [
                Icon(
                  Icons.add_photo_alternate_outlined,
                  size: pit.space.s20,
                  color: defect
                      ? pit.tones.pair(PitTone.danger).$1
                      : pit.colors.ink,
                ),
                SizedBox(width: pit.space.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        t(TechnicianKeys.technicianMarkPhotoTitle),
                        style: pit.type.bodySm.copyWith(
                          fontWeight: FontWeight.w700,
                          color: pit.colors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        t(TechnicianKeys.technicianMarkPhotoHint),
                        style: pit.type.meta.copyWith(color: pit.colors.ink2),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: pit.space.s8),
                action,
              ],
            ),
    );
  }
}

/// Sticky sheet footer: Skip + Save & next in edit mode; Close only in
/// read-only / loading / error / not-found states.
class ItemSheetFooter extends StatelessWidget {
  const ItemSheetFooter({
    required this.primaryLabel,
    required this.onPrimary,
    this.saving = false,
    this.skipLabel,
    this.onSkip,
    this.readOnly = false,
    super.key,
  });

  final String primaryLabel;
  final VoidCallback? onPrimary;
  final bool saving;
  final String? skipLabel;
  final VoidCallback? onSkip;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final pit = context.pit;
    if (readOnly || skipLabel == null || onSkip == null) {
      return PitButton(
        key: const Key('item-sheet-primary'),
        label: primaryLabel,
        variant: readOnly ? PitButtonVariant.tonal : PitButtonVariant.primary,
        loading: saving,
        expand: true,
        onPressed: saving ? null : onPrimary,
      );
    }

    return Row(
      children: [
        PitButton(
          key: const Key('item-sheet-skip'),
          label: skipLabel!,
          variant: PitButtonVariant.text,
          onPressed: saving ? null : onSkip,
        ),
        SizedBox(width: pit.space.s12),
        Expanded(
          child: PitButton(
            key: const Key('item-sheet-primary'),
            label: primaryLabel,
            variant: PitButtonVariant.primary,
            loading: saving,
            expand: true,
            onPressed: saving ? null : onPrimary,
          ),
        ),
      ],
    );
  }
}
