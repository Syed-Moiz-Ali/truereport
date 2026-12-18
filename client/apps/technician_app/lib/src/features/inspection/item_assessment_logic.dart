import 'package:core/core.dart';
import 'package:technician_app/src/field_role.dart';
import 'package:technician_app/src/inspection_models.dart';

import 'item_assessment_controller.dart';
import 'item_payload.dart';
import 'item_score.dart';
import 'item_skip_actions.dart';

/// Evidence minimums per result (mirrors server `requirements()`:
/// a published rule is enforced exactly as written, including zero
/// minimums; only when no rule exists for the result does the default
/// apply — 2 photos for DEFECT_FOUND, 1 otherwise, never a video.
/// Moved from clean_shared (T4) so the controller chain stays
/// widget-free; clean_shared re-exports it.
class EvidenceRequirement {
  const EvidenceRequirement({
    required this.minPhotos,
    required this.minVideos,
    required this.requiredEvidenceType,
    required this.minNotesChars,
  });

  final int minPhotos;
  final int minVideos;
  final String? requiredEvidenceType;
  final int minNotesChars;

  bool get requiresDocument => requiredEvidenceType == 'DOCUMENT';

  /// Mirrors the server `requirements()` exactly (FIX.3/D-FF-03): matching
  /// published rules are enforced as written (zero minimums included);
  /// the default (2 photos for DEFECT_FOUND, else 1, never a video) only
  /// applies when no rule exists for the result.
  static EvidenceRequirement forResult(ChecklistItem item, String? resultCode) {
    var photos = 0;
    var videos = 0;
    var notes = 0;
    String? requiredType;
    var explicit = false;
    for (final rule in item.evidenceRules) {
      if (rule.resultCode != resultCode) {
        continue;
      }
      explicit = true;
      if (rule.minPhotos > photos) {
        photos = rule.minPhotos;
      }
      if (rule.minVideos > videos) {
        videos = rule.minVideos;
      }
      notes = rule.minNotesChars;
      requiredType = rule.requiredEvidenceType;
    }
    if (!explicit) {
      photos = resultCode == 'DEFECT_FOUND' ? 2 : 1;
    }
    return EvidenceRequirement(
      minPhotos: photos,
      minVideos: videos,
      requiredEvidenceType: requiredType,
      minNotesChars: notes,
    );
  }

  /// Count already captured for the configured required type.
  int countFor(
    String type, {
    required int photos,
    required int videos,
    required int documents,
  }) {
    return switch (type) {
      'PHOTO' => photos,
      'VIDEO' => videos,
      'DOCUMENT' => documents,
      _ => 0,
    };
  }
}

int resultSeverityRank(String? resultCode) => switch (resultCode) {
  'DEFECT_FOUND' => 4,
  'ATTENTION_RECOMMENDED' => 3,
  'COULD_NOT_VERIFY' => 2,
  'NO_ISSUE_OBSERVED' => 1,
  'NOT_APPLICABLE' => 0,
  _ => 0,
};

MeasurementBand? worstBandForValues(
  ChecklistItem item,
  Iterable<double> values,
) {
  MeasurementBand? worst;
  for (final value in values) {
    final band = item.bandForValue(value);
    if (band == null) {
      continue;
    }
    if (worst == null ||
        resultSeverityRank(band.resultCode) >
            resultSeverityRank(worst.resultCode)) {
      worst = band;
    }
  }
  return worst;
}

bool isNetworkFailure(Object failure) {
  if (failure is AppFailure) {
    if (failure.code == 'CANCELLED') {
      return false;
    }
    // An HTTP response (even a 5xx) is not a transport failure; retrying is
    // a different decision from queuing offline.
    if (failure.statusCode != null) {
      return false;
    }
    if (failure.messageKey == 'error.network' || failure.code == 'NETWORK') {
      return true;
    }
    return true;
  }
  final name = failure.runtimeType.toString().toLowerCase();
  return name.contains('socket') || name.contains('clientexception');
}

Map<String, ApiFieldError> fieldErrorsByCode(Object failure) {
  final errors = ApiFieldError.fromFailure(failure);
  return {for (final error in errors) error.field: error};
}

/// Derived structure + validation for [ItemAssessmentController]
/// (T4): pure functions over served models and controller state,
/// split out only to respect the 400-line file cap. The public API
/// surface is the extension members below (same names the legacy
/// sheet used internally).
extension ItemAssessmentDerived on ItemAssessmentController {
  List<String?> get measurementIndexes =>
      item.multiPoint ? item.multiPointIndexes.cast<String?>() : [null];

  bool isMulti(IssueField field) => isMultiField(field);

  bool isIndexed(IssueField field) =>
      item.multiPoint &&
      (isMulti(field) ||
          field.inputType == 'NUMBER' ||
          field.inputType == 'MULTI_SELECT' ||
          field.role == FieldRole.location);

  List<String?> indexesFor(IssueField field) =>
      isIndexed(field) ? item.multiPointIndexes.cast<String?>() : [null];

  List<IssueOption> optionsFor(IssueField field) {
    final options = field.options
        .where((option) => field.isAllowed(option.code))
        .toList(growable: false);
    if (field.role == FieldRole.severity) {
      const minor = {'MINOR', 'MODERATE'};
      const major = {'MAJOR', 'SAFETY_CRITICAL'};
      final Set<String>? wanted = selectedResultCode == 'ATTENTION_RECOMMENDED'
          ? minor
          : selectedResultCode == 'DEFECT_FOUND'
          ? major
          : null;
      if (wanted != null) {
        final filtered = options
            .where((option) => wanted.contains(option.code))
            .toList();
        if (filtered.isNotEmpty) {
          return filtered;
        }
      }
    }
    if (field.inputType == 'BOOLEAN' && options.isEmpty) {
      return const [
        IssueOption(code: 'YES', labelEn: '', labelAr: '', sortOrder: 0),
        IssueOption(code: 'NO', labelEn: '', labelAr: '', sortOrder: 1),
      ];
    }
    return options;
  }

  bool dependencySatisfied(IssueField field, String? index) {
    final parentCode = field.dependsOnFieldCode;
    if (parentCode == null || parentCode.isEmpty) {
      return true;
    }
    final parent = item.field(parentCode);
    if (parent == null) {
      return true;
    }
    final parentIndex = isIndexed(parent) ? index : null;
    if (isMulti(parent)) {
      return multiValues[parentCode]?[parentIndex]?.contains(
            field.dependsOnValueCode,
          ) ??
          false;
    }
    return optionValues[parentCode]?[parentIndex] == field.dependsOnValueCode;
  }

  bool requiredFor(IssueField field) => field.requiredForStatuses.isEmpty
      ? field.required
      : field.requiredForStatuses.contains(selectedResultCode);

  bool get showIssueDetails {
    final result = selectedResultCode;
    if (result == null || result.isEmpty) {
      return true;
    }
    if (result != 'NO_ISSUE_OBSERVED') {
      return true;
    }
    return item.issueFields.any(
      (field) => field.requiredForStatuses.contains('NO_ISSUE_OBSERVED'),
    );
  }

  bool isMissing(IssueField field, String? index) {
    if (!requiredFor(field)) {
      return false;
    }
    if (isMulti(field)) {
      return multiValues[field.fieldCode]?[index]?.isEmpty ?? true;
    }
    switch (field.inputType) {
      case 'NUMBER':
      case 'TEXT':
        return (textValues[field.fieldCode]?[index]?.trim() ?? '').isEmpty;
      case 'BOOLEAN':
      case 'SELECT':
      case 'MULTI_SELECT':
        return (optionValues[field.fieldCode]?[index] ?? '').isEmpty;
      default:
        return false;
    }
  }

  /// Removes selections the newly selected result no longer offers.
  void pruneStaleSelections() {
    for (final field in item.issueFields) {
      final offered = optionsFor(field).map((option) => option.code).toSet();
      for (final index in indexesFor(field)) {
        final current = optionValues[field.fieldCode]?[index];
        if (current != null &&
            current.isNotEmpty &&
            !offered.contains(current)) {
          optionValues[field.fieldCode]!.remove(index);
        }
        multiValues[field.fieldCode]?[index]?.retainAll(offered);
      }
    }
  }

  String? get measurementUnit {
    if (item.measurementUnit != null) {
      return item.measurementUnit;
    }
    for (final band in item.measurementBands) {
      if (band.unitCode != null) {
        return band.unitCode;
      }
    }
    return null;
  }

  bool get measurementRequired => item.measurementBands.isNotEmpty;

  bool get measurementsComplete =>
      !measurementRequired ||
      measurementIndexes.every((index) => measurements[index] != null);

  ScoreBand? get selectedScoreBand =>
      scoreBandForResult(item, selectedResultCode);

  /// T-03: a banded result always stores a score (the server resolves a
  /// null to the band default), so a cleared field blocks save instead of
  /// saving null and having the server silently replace it.
  bool get scoreMissing => selectedScoreBand != null && score == null;

  bool get scoreValid {
    final band = selectedScoreBand;
    final value = score;
    if (band == null || value == null) {
      return true;
    }
    return value >= band.minScore && value <= band.maxScore;
  }

  EvidenceRequirement get evidenceRequirement =>
      EvidenceRequirement.forResult(item, selectedResultCode);
  int get photoCount => evidence.where((e) => e.isPhoto).length;
  int get videoCount => evidence.where((e) => e.isVideo).length;
  int get documentCount => evidence.where((e) => e.isDocument).length;

  bool get evidenceSatisfied {
    final requirement = evidenceRequirement;
    return photoCount >= requirement.minPhotos &&
        videoCount >= requirement.minVideos &&
        (!requirement.requiresDocument || documentCount > 0);
  }

  /// Notes are editable only when the item allows free text — the
  /// server rejects notes otherwise (NOTES_NOT_ALLOWED), regardless
  /// of noteRequirement (T4 QA B1).
  bool get notesVisible => item.allowFreeTextNote;

  /// Combined trimmed note length across both locales (server rule).
  int get combinedNoteLength =>
      (notesEn?.trim().length ?? 0) + (notesAr?.trim().length ?? 0);

  String get currentNote => (noteLanguage == 'ar' ? notesAr : notesEn) ?? '';

  int get minNotesChars => evidenceRequirement.minNotesChars;

  /// All current validation issues, in legacy `_formValid` order
  /// (result → measurement → score → evidence → issue fields), with
  /// note rules appended. Pure: reads only controller state.
  List<ItemValidationIssue> get validationIssues {
    if (readOnly) {
      return const [ItemValidationIssue.readOnlyBlocked()];
    }
    final result = selectedResultCode;
    if (result == null || result.isEmpty) {
      return const [ItemValidationIssue.resultRequired()];
    }
    if (isSkipState) {
      // T-01: a skip/N-A/unable state carries no readings, issue values or
      // evidence; only the unable state needs its reason.
      return reasonMissing
          ? const [ItemValidationIssue(ItemValidationKind.reasonRequired)]
          : const [];
    }
    final issues = <ItemValidationIssue>[];
    if (!measurementsComplete) {
      final missingIndex = measurementIndexes.firstWhere(
        (index) => measurements[index] == null,
      );
      issues.add(
        ItemValidationIssue(
          ItemValidationKind.measurementRequired,
          valueIndex: missingIndex,
        ),
      );
    }
    if (scoreMissing) {
      issues.add(const ItemValidationIssue(ItemValidationKind.scoreRequired));
    } else if (!scoreValid) {
      issues.add(const ItemValidationIssue(ItemValidationKind.scoreOutOfRange));
    }
    if (!evidenceSatisfied) {
      issues.add(
        const ItemValidationIssue(ItemValidationKind.evidenceRequired),
      );
    }
    for (final field in item.issueFields) {
      if (field.role == FieldRole.measurement ||
          (field.inputType == 'TEXT' && !field.allowFreeText)) {
        continue;
      }
      for (final index in indexesFor(field)) {
        if (!dependencySatisfied(field, index)) {
          continue;
        }
        if (isMissing(field, index)) {
          issues.add(
            ItemValidationIssue(
              ItemValidationKind.issueFieldRequired,
              fieldCode: field.fieldCode,
              valueIndex: index,
            ),
          );
        }
      }
    }
    if (notesVisible) {
      final combined = combinedNoteLength;
      if (item.noteRequirement == 'REQUIRED' && combined == 0) {
        issues.add(const ItemValidationIssue(ItemValidationKind.noteRequired));
      } else if (minNotesChars > 0 && combined < minNotesChars) {
        issues.add(const ItemValidationIssue(ItemValidationKind.noteTooShort));
      }
    }
    return issues;
  }

  bool get canSave => validationIssues.isEmpty;

  ItemValidationIssue? get firstIssue {
    final issues = validationIssues;
    return issues.isEmpty ? null : issues.first;
  }
}
