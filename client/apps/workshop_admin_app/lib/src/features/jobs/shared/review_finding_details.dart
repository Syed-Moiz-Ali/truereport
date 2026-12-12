import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:l10n/ui_strings.dart';
import 'package:workshop_admin_app/src/admin_providers.dart';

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
            ])
              if (raw is Map && raw['id'] is String)
                TextButton.icon(
                  icon: Icon(
                    raw['type'] == 'VIDEO'
                        ? Icons.video_library_outlined
                        : Icons.photo_outlined,
                  ),
                  label: Text(
                    '${t(raw['type'] == 'VIDEO' ? WorkshopAdminKeys.technicianVideo : WorkshopAdminKeys.technicianPhoto)} · ${raw['id'].toString().substring(0, 8)}',
                  ),
                  onPressed: () async {
                    try {
                      final bytes = await ref
                          .read(adminApiProvider)
                          .reviewEvidenceBytes(jobId, raw['id'] as String);
                      if (!context.mounted) return;
                      if (raw['type'] == 'PHOTO') {
                        await showDialog<void>(
                          context: context,
                          builder: (dialogContext) => Dialog(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: InteractiveViewer(
                                    child: Image.memory(
                                      Uint8List.fromList(bytes),
                                    ),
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
                      } else {
                        final mime = raw['mime']?.toString() ?? 'video/mp4';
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
                      }
                    } on Object {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              t(WorkshopAdminKeys.commonLoadFailed),
                            ),
                          ),
                        );
                      }
                    }
                  },
                ),
          ],
        ),
      ],
    );
  }
}
