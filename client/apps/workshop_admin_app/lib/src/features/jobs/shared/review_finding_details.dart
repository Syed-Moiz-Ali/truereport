import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';
import 'package:workshop_admin_app/src/workshop_job_providers.dart';

import 'review_video_dialog.dart';

import 'package:workshop_admin_app/src/workshop_job_models.dart';

/// Authorized evidence and structured values used to make a review decision.
class ReviewFindingDetails extends ConsumerWidget {
  const ReviewFindingDetails({
    required this.jobId,
    required this.finding,
    this.comment,
    this.onCommentChanged,
    super.key,
  });
  final String jobId;
  final ReviewFinding finding;
  final String? comment;
  final ValueChanged<String>? onCommentChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = UiStrings.of(context);
    final note =
        Localizations.localeOf(context).languageCode == 'ar' &&
            (finding.notesAr?.isNotEmpty ?? false)
        ? finding.notesAr
        : finding.notesEn;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (note != null && note.isNotEmpty) SelectableText(note),
        if (onCommentChanged != null)
          ExpansionTile(
            title: Text(t(WorkshopAdminKeys.jobsItemChanges)),
            children: [
              TextFormField(
                initialValue: comment,
                maxLength: 2000,
                maxLines: 3,
                onChanged: onCommentChanged,
                decoration: InputDecoration(
                  labelText: t(WorkshopAdminKeys.jobsItemComment),
                ),
              ),
            ],
          ),
        for (final entry in finding.issueValues.entries)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: SelectableText('${entry.key}: ${entry.value}'),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final raw in [
              ...finding.evidencePhotos,
              ...finding.evidenceVideos,
              ...finding.evidenceDocuments,
            ])
              if (raw is Map && raw['id'] is String)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton.icon(
                      icon: Icon(_evidenceIcon(raw['type'])),
                      label: Text(
                        '${t(_evidenceLabelKey(raw['type']))} · ${raw['id'].toString().substring(0, 8)}',
                      ),
                      onPressed: () => _openEvidence(context, ref, raw),
                    ),
                    // R2-02: DOCUMENT evidence only appears on the customer
                    // report when shared - the switch starts hidden (Q135).
                    if (raw['type'] == 'DOCUMENT')
                      EvidenceVisibilityToggle(jobId: jobId, evidence: raw),
                  ],
                ),
          ],
        ),
      ],
    );
  }

  static IconData _evidenceIcon(Object? type) => switch (type) {
    'VIDEO' => Icons.video_library_outlined,
    'DOCUMENT' => Icons.description_outlined,
    _ => Icons.photo_outlined,
  };

  static UiMessageKey _evidenceLabelKey(Object? type) => switch (type) {
    'VIDEO' => WorkshopAdminKeys.technicianVideo,
    'DOCUMENT' => WorkshopAdminKeys.technicianDocument,
    _ => WorkshopAdminKeys.technicianPhoto,
  };

  Future<void> _openEvidence(
    BuildContext context,
    WidgetRef ref,
    Map raw,
  ) async {
    final t = UiStrings.of(context);
    try {
      final bytes = await ref
          .read(adminApiProvider)
          .reviewEvidenceBytes(jobId, raw['id'] as String);
      if (!context.mounted) return;
      final mime = raw['mime']?.toString() ?? '';
      final type = raw['type'];
      if (type == 'VIDEO') {
        final ext = mime == 'video/webm'
            ? 'webm'
            : mime == 'video/quicktime'
            ? 'mov'
            : 'mp4';
        await showDialog<void>(
          context: context,
          builder: (_) => ReviewVideoDialog(
            bytes: Uint8List.fromList(bytes),
            mime: mime,
            filename: '${raw['id']}.$ext',
          ),
        );
      } else if (type == 'DOCUMENT' && !mime.startsWith('image/')) {
        // PDFs and other document formats have no in-app renderer: show the
        // document identity instead of feeding bytes to Image.memory.
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            icon: const Icon(Icons.description_outlined),
            title: Text(t(WorkshopAdminKeys.technicianDocument)),
            content: SelectableText('$mime\n${raw['id']}'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(t(WorkshopAdminKeys.commonBack)),
              ),
            ],
          ),
        );
      } else {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => Dialog(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: InteractiveViewer(
                    child: Image.memory(Uint8List.fromList(bytes)),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(t(WorkshopAdminKeys.commonBack)),
                ),
              ],
            ),
          ),
        );
      }
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t(WorkshopAdminKeys.commonLoadFailed))),
        );
      }
    }
  }
}

/// Per-document customer sharing toggle (R2-02).
///
/// The server owns the flag; the local state only mirrors the last accepted
/// answer so the icon flips immediately. Reused by the review sheet and by the
/// report page's sharing card (R3-01).
class EvidenceVisibilityToggle extends ConsumerStatefulWidget {
  const EvidenceVisibilityToggle({
    required this.jobId,
    required this.evidence,
    super.key,
  });

  final String jobId;
  final Map evidence;

  @override
  ConsumerState<EvidenceVisibilityToggle> createState() =>
      _EvidenceVisibilityToggleState();
}

class _EvidenceVisibilityToggleState
    extends ConsumerState<EvidenceVisibilityToggle> {
  late bool _visible = widget.evidence['customerVisible'] == true;
  bool _busy = false;

  Future<void> _toggle() async {
    final t = UiStrings.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(adminApiProvider)
          .setEvidenceCustomerVisibility(
            widget.jobId,
            widget.evidence['id'] as String,
            customerVisible: !_visible,
          );
      if (!mounted) return;
      setState(() => _visible = !_visible);
      ref.invalidate(jobReviewProvider(widget.jobId));
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t(WorkshopAdminKeys.commonLoadFailed))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = UiStrings.of(context);
    return IconButton(
      key: Key('evidence-share-${widget.evidence['id']}'),
      tooltip: t(WorkshopAdminKeys.jobsShare),
      icon: Icon(
        _visible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
      ),
      onPressed: _busy ? null : _toggle,
    );
  }
}
