import 'package:workshop_admin_app/src/models.dart';

/// One ordered entry in the template sequence.
///
/// Carries the labels the builder needs to render a row and the master item
/// version id the save payload sends. Same shape as the previous builder's
/// private item, made public so the step widgets can take it.
class TemplateSelectedItem {
  const TemplateSelectedItem({
    required this.masterItemVersionId,
    this.categoryId = '',
    required this.categoryLabel,
    required this.label,
    required this.instruction,
    required this.versionNo,
    required this.noteRequirement,
    required this.evidenceRequirement,
    required this.stableCode,
  });

  final String masterItemVersionId;
  final String categoryId;
  final String categoryLabel;
  final String label;
  final String instruction;
  final int versionNo;
  final String noteRequirement;
  final String evidenceRequirement;
  final String stableCode;

  factory TemplateSelectedItem.fromView(TemplateItemView item) =>
      TemplateSelectedItem(
        masterItemVersionId: item.masterItemVersionId,
        categoryId: item.categoryId,
        categoryLabel: item.categoryLabel,
        label: item.label,
        instruction: item.instruction,
        versionNo: item.versionNo,
        noteRequirement: item.noteRequirement,
        evidenceRequirement: item.evidenceRequirement,
        stableCode: item.stableCode,
      );

  factory TemplateSelectedItem.fromPublished(PublishedItem item) {
    final en = item.version.translation('en');
    final resolvedLabel = en.label.isNotEmpty ? en.label : item.labelEn;
    return TemplateSelectedItem(
      masterItemVersionId: item.versionId,
      categoryId: item.categoryId,
      categoryLabel: item.categoryLabelEn,
      label: resolvedLabel,
      instruction: en.instruction,
      versionNo: item.version.versionNo,
      noteRequirement: item.version.noteRequirement,
      evidenceRequirement: item.version.evidenceRequirement,
      stableCode: item.stableCode,
    );
  }
}
