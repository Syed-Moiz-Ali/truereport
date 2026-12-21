import 'package:core/core.dart';
import 'package:technician_app/src/field_role.dart';
import 'package:technician_app/src/inspection_models.dart';

import 'evidence_requirement.dart';
import 'item_assessment_controller.dart';
import 'item_payload.dart';
import 'item_score.dart';
import 'item_skip_actions.dart';
import 'item_skip_state.dart';
import 'measurement_rules.dart';

export 'evidence_requirement.dart';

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
  Iterable<double> values, {
  String? fieldCode,
}) {
  MeasurementBand? worst;
  for (final value in values) {
    final band = item.bandForValue(value, fieldCode: fieldCode);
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
  /// Served points for every measurement field (T-07: whatever list the
  /// server serves - REC-05 makes it the item's configured point labels; an
  /// empty list on a multi-point item degrades to one unlabelled slot).
  List<String?> get measurementIndexes =>
      item.multiPoint && item.multiPointIndexes.isNotEmpty
      ? item.multiPointIndexes.cast<String?>()
      : [null];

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

  bool get measurementRequired =>
      item.executableMeasurementFields.any(item.measurementFieldRequired);

  bool get measurementsComplete {
    for (final field in item.executableMeasurementFields) {
      if (!item.measurementFieldRequired(field)) {
        continue;
      }
      for (final index in measurementIndexes) {
        if (measurementsByField[field.fieldCode]?[index] == null) {
          return false;
        }
      }
    }
    return measurementErrors.values.every(
      (slots) =>
          slots.values.every((error) => error == MeasurementInputError.none),
    );
  }

  /// First empty required reading slot (null when only input errors remain).
  String? get firstMissingMeasurementIndex {
    for (final field in item.executableMeasurementFields) {
      if (!item.measurementFieldRequired(field)) {
        continue;
      }
      for (final index in measurementIndexes) {
        if (measurementsByField[field.fieldCode]?[index] == null) {
          return index;
        }
      }
    }
    return null;
  }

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

  /// TCH-01: the score the server resolves with no submitted value - band
  /// default, else the measurement suggestion, else the per-result default.
  /// Mirrors `TechnicianInspectionService.validate`.
  int? get resolvedSuggestedScore => resolveAssessmentScore(
    resultCode: selectedResultCode,
    scoreBand: selectedScoreBand,
    submittedScore: null,
    measurementSuggestedScore: suggestedScore,
  );

  /// TCH-01: the entered score differs from the resolved suggestion, so the
  /// save is a manual override (the server requires and stores a reason).
  bool get scoreIsOverride {
    final value = score;
    final resolved = resolvedSuggestedScore;
    return value != null && resolved != null && value != resolved;
  }

  bool get scoreOverrideReasonMissing =>
      scoreIsOverride && (scoreOverrideReason?.trim().isEmpty ?? true);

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
      // evidence. TPL4-02: a staged entry always stores a reason and a
      // blocked stage accepts only the recorded block states (N/A would
      // close the stage as if it had been executed).
      final issues = <ItemValidationIssue>[
        if (reasonMissing)
          const ItemValidationIssue(ItemValidationKind.reasonRequired),
        if (stageBlocked && skipState == ItemSkipState.notApplicable)
          const ItemValidationIssue(ItemValidationKind.stageBlocked),
      ];
      return issues;
    }
    if (stageBlocked) {
      return const [ItemValidationIssue(ItemValidationKind.stageBlocked)];
    }
    final issues = <ItemValidationIssue>[];
    if (!measurementsComplete) {
      issues.add(
        ItemValidationIssue(
          ItemValidationKind.measurementRequired,
          valueIndex: firstMissingMeasurementIndex,
        ),
      );
    }
    if (scoreMissing) {
      issues.add(const ItemValidationIssue(ItemValidationKind.scoreRequired));
    } else if (!scoreValid) {
      issues.add(const ItemValidationIssue(ItemValidationKind.scoreOutOfRange));
    }
    if (scoreOverrideReasonMissing) {
      issues.add(
        const ItemValidationIssue(
          ItemValidationKind.scoreOverrideReasonRequired,
        ),
      );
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
