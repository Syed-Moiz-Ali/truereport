import 'package:l10n/ui_strings.dart';
import 'package:technician_app/src/features/inspection/option_labels.dart';
import 'package:technician_app/src/field_role.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:technician_app/src/offline/offline_models.dart';

/// Pure derivations for the Torque summary (T5): section counts from
/// the served checklist, issue rows from served assessments. Nothing
/// here invents a result, a severity, or a grade — it only reads the
/// served models.

/// An item counts as answered when the server returned an assessment
/// carrying a result code (the job board's rule).
bool isAnsweredItem(ChecklistItem item) =>
    (item.assessment?.resultCode ?? '').trim().isNotEmpty;

/// One served category with its items (template order) and how many
/// of them are answered. The counts are derived from the same item
/// list the rows render (DESIGN QA item 9).
class SummarySectionData {
  const SummarySectionData({
    required this.category,
    required this.items,
    required this.done,
  });

  final Category category;
  final List<ChecklistItem> items;
  final int done;

  int get total => items.length;
  bool get complete => total > 0 && done >= total;
}

/// Sections in served category order; categories without items never
/// render. Items whose category the server did not also serve are
/// omitted rather than shown under an invented heading.
List<SummarySectionData> summarySectionsOf(Checklist checklist) {
  final categories = [...checklist.categories]
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  final sections = <SummarySectionData>[];
  for (final category in categories) {
    final items = checklist.itemsForCategory(category.code).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    if (items.isEmpty) {
      continue;
    }
    sections.add(
      SummarySectionData(
        category: category,
        items: items,
        done: items.where(isAnsweredItem).length,
      ),
    );
  }
  return sections;
}

/// Results that surface as issues, mirroring the server's key findings
/// (`DEFECT_FOUND` / `ATTENTION_RECOMMENDED`) plus the fixture-era
/// aliases the legacy screens rendered.
const Set<String> _issueResultCodes = <String>{
  'DEFECT_FOUND',
  'FAIL',
  'ATTENTION_RECOMMENDED',
  'ADVISORY',
};

bool _isIssueResult(String? code) =>
    _issueResultCodes.contains((code ?? '').trim().toUpperCase());

/// Severity order (server parity): safety-critical first, then
/// MAJOR, MODERATE, MINOR, anything else last.
int severityRankOf(String? severityCode) {
  return switch ((severityCode ?? '').trim().toUpperCase()) {
    'SAFETY_CRITICAL' => 0,
    'MAJOR' => 1,
    'MODERATE' => 2,
    'MINOR' => 3,
    _ => 4,
  };
}

/// One issue row's data: the served item + assessment, its photo
/// count, and whether it is safety-critical (served flag or served
/// severity code).
class SummaryIssueData {
  const SummaryIssueData({
    required this.item,
    required this.assessment,
    required this.photoCount,
    required this.safetyCritical,
  });

  final ChecklistItem item;
  final Assessment assessment;
  final int photoCount;
  final bool safetyCritical;

  int get severityRank => severityRankOf(assessment.severityCode);
}

/// Every assessed item with an issue result, safety-critical items
/// first, then severity order, then template order.
List<SummaryIssueData> summaryIssuesOf(List<ChecklistItem> items) {
  final issues = <SummaryIssueData>[
    for (final item in items)
      if (item.assessment != null &&
          _isIssueResult(item.assessment!.resultCode))
        SummaryIssueData(
          item: item,
          assessment: item.assessment!,
          photoCount: photoCountOf(item),
          safetyCritical:
              item.safetyCritical ||
              (item.assessment!.severityCode ?? '').trim().toUpperCase() ==
                  'SAFETY_CRITICAL',
        ),
  ];
  issues.sort((a, b) {
    if (a.safetyCritical != b.safetyCritical) {
      return a.safetyCritical ? -1 : 1;
    }
    final bySeverity = a.severityRank.compareTo(b.severityRank);
    if (bySeverity != 0) {
      return bySeverity;
    }
    return a.item.sortOrder.compareTo(b.item.sortOrder);
  });
  return issues;
}

int photoCountOf(ChecklistItem item) => (item.assessment?.evidence ?? const [])
    .where((evidence) => evidence.isPhoto)
    .length;

/// All evidence across the served assessments, template order.
List<Evidence> allEvidenceOf(List<ChecklistItem> items) => [
  for (final item in items) ...?item.assessment?.evidence,
];

/// Localized severity label for an issue row: the served SEVERITY
/// field's option label when the template carries one, otherwise the
/// taxonomy key for the served code, otherwise the served result
/// label. Unknown codes are humanized, never hidden behind a raw
/// enum (the sync screen's rule).
String severityLabelOf(
  UiStrings t,
  String language,
  ChecklistItem item,
  Assessment assessment,
) {
  final code = (assessment.severityCode ?? '').trim();
  final upper = code.toUpperCase();
  final field = item.fieldByRole(FieldRole.severity);
  if (field != null && upper.isNotEmpty) {
    for (final option in field.options) {
      if (option.code.toUpperCase() == upper) {
        return issueOptionLabel(t, option, language);
      }
    }
  }
  return switch (upper) {
    'SAFETY_CRITICAL' => t(TechnicianKeys.safetyCritical),
    'MAJOR' => t(TechnicianKeys.major),
    'MODERATE' => t(TechnicianKeys.moderate),
    'MINOR' => t(TechnicianKeys.minor),
    _ =>
      _resultLabel(t, assessment.resultCode) ??
          (code.isEmpty ? '' : code.replaceAll('_', ' ')),
  };
}

String? _resultLabel(UiStrings t, String? resultCode) {
  return switch ((resultCode ?? '').trim().toUpperCase()) {
    'DEFECT_FOUND' || 'FAIL' => t(TechnicianKeys.defectFound),
    'ATTENTION_RECOMMENDED' ||
    'ADVISORY' => t(TechnicianKeys.attentionRecommended),
    _ => null,
  };
}

/// Status-tone input for a severity chip: safety/MAJOR and defects
/// are blocked (rose); attention is pending (amber); the rest are
/// neutral. The chip label always carries the words — colour never
/// speaks alone.
/// What the disabled "Sign off" reason line points at.
enum SummaryReasonKind {
  none,
  inspectBlocker,
  conflictList,
  syncBlocker,
  signature,
  servedStatus,
}

/// The served blocker reason for the disabled sign-off primary, in
/// legacy order (inspect -> conflicts -> sync rows -> signature).
/// On read-only boards the reason is inert; with no served blocker
/// the served status label explains the disabled primary instead.
({String? message, SummaryReasonKind kind}) summaryReasonOf({
  required bool canComplete,
  required bool readOnly,
  required List<Blocker> inspectBlockers,
  required List<Blocker> syncRows,
  required List<SyncConflictRecord> conflicts,
  required Blocker? signature,
  required String language,
  required String conflictNote,
  required String? readOnlyStatusLabel,
}) {
  if (!canComplete) {
    if (inspectBlockers.isNotEmpty) {
      return (
        message: inspectBlockers.first.messageFor(language),
        kind: SummaryReasonKind.inspectBlocker,
      );
    }
    if (!readOnly && conflicts.isNotEmpty) {
      return (message: conflictNote, kind: SummaryReasonKind.conflictList);
    }
    if (syncRows.isNotEmpty) {
      return (
        message: syncRows.first.messageFor(language),
        kind: SummaryReasonKind.syncBlocker,
      );
    }
    if (signature != null) {
      return (
        message: signature.messageFor(language),
        kind: SummaryReasonKind.signature,
      );
    }
  }
  if (readOnly && readOnlyStatusLabel != null) {
    return (message: readOnlyStatusLabel, kind: SummaryReasonKind.servedStatus);
  }
  return (message: null, kind: SummaryReasonKind.none);
}

bool severityIsBlocked(Assessment assessment) {
  final result = (assessment.resultCode ?? '').trim().toUpperCase();
  return result == 'DEFECT_FOUND' ||
      result == 'FAIL' ||
      severityRankOf(assessment.severityCode) <= 1;
}
