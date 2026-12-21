import 'package:technician_app/src/field_role.dart';
import 'package:technician_app/src/inspection_models.dart';
import 'package:uuid/uuid.dart';

import 'item_assessment_logic.dart';
import 'item_assessment_outcome.dart';
import 'item_payload.dart';
import 'item_score.dart';
import 'item_skip_state.dart';
import 'measurement_rules.dart';

export 'item_assessment_outcome.dart';

part 'item_measurement_state.dart';

/// Persistence seams injected by the host (same API/offline paths the
/// legacy sheet used). Pure typedefs keep this controller widget-free.
typedef AssessmentSaver = Future<Assessment> Function(
  AssessmentRequest request,
  String idempotencyKey,
);
typedef OfflineAssessmentQueuer = Future<void> Function(
  AssessmentRequest request,
);

/// Plain Dart state machine for one checklist item assessment (T4).
/// Holds every form value, performs saves through injected persistence
/// seams, and exposes validation/derived structure via
/// `item_assessment_logic.dart` extensions. No BuildContext, no widget
/// imports of its own — fully unit-testable without pumping widgets.
/// Construct via [seedItemAssessmentController] in `item_payload.dart`.
class ItemAssessmentController {
  ItemAssessmentController({
    required this.item,
    required this.readOnly,
    this.saver,
    this.queuer,
    this.stageBlocked = false,
    this.prerequisiteStageName,
    int Function()? nowMillis,
    String Function()? idempotencyKeyFactory,
  }) : _nowMillis = nowMillis ?? (() => DateTime.now().millisecondsSinceEpoch),
       _idempotencyKeyFactory =
           idempotencyKeyFactory ?? (() => const Uuid().v7());

  final ChecklistItem item;
  final bool readOnly;

  /// TPL4-02: the item's stage has an incomplete prerequisite stage. The
  /// server refuses ordinary results then - only a recorded block (skip or
  /// unable with a reason) is accepted as the authorised exception. Set by
  /// the sheet from the pinned stage data before the first build.
  bool stageBlocked;

  /// Name of the blocking prerequisite stage, resolved for display.
  String? prerequisiteStageName;
  final AssessmentSaver? saver;
  final OfflineAssessmentQueuer? queuer;
  final int Function() _nowMillis;
  final String Function() _idempotencyKeyFactory;

  String? selectedResultCode;
  int? score;

  /// TCH-01: the technician's reason for a manual score override. Sent (and
  /// stored server-side) only while [scoreIsOverride] holds.
  String? scoreOverrideReason;

  /// Parity note: the legacy sheet declared this flag but never set it,
  /// so suggestion recompute may overwrite a manual score. Preserved.
  bool scoreManuallyEdited = false;
  String? suggestedResultCode;
  int? suggestedScore;

  final Map<String, Map<String?, String>> optionValues = {};
  final Map<String, Map<String?, Set<String>>> multiValues = {};
  final Map<String, Map<String?, String>> textValues = {};

  /// Readings per executable measurement field and served point index
  /// (T-07: field-scoped values, any point list the server serves).
  final Map<String, Map<String?, double>> measurementsByField = {};

  /// Rejected readings (unparseable / beyond the stored scale) per field
  /// and index; they block save until corrected or cleared.
  final Map<String, Map<String?, MeasurementInputError>> measurementErrors = {};

  String? notesEn;
  String? notesAr;

  /// Locale whose note slot [currentNote] reads/writes (host-set).
  String noteLanguage = 'en';

  List<Evidence> evidence = const [];
  bool busy = false;
  String? error;
  Map<String, ApiFieldError> fieldErrors = {};
  DateTime? lastSavedAt;
  bool savedOffline = false;
  bool autoSaveArmed = false;

  /// T-02 exit protection: every payload-affecting edit bumps the
  /// revision; a successful save records the revision it persisted.
  int _revision = 0;
  int _savedRevision = 0;

  /// True while edits are not yet persisted (drives the exit dialog).
  bool get hasUnsavedChanges =>
      autoSaveArmed || busy || _revision != _savedRevision;

  /// Records a payload-affecting edit (also called by the skip actions).
  void markEdited() => _revision += 1;

  /// T-01 skip/N-A/unable state + reason (payload-persisted; none = NOT_DONE).
  ItemSkipState skipState = ItemSkipState.none;
  String? skipReason;

  String? get severityCode => severityCodeOf(
    item: item,
    optionValues: optionValues,
    multiValues: multiValues,
  );

  // --- evidence ----------------------------------------------------------

  void setEvidence(List<Evidence> list) => evidence = list;

  void addEvidence(Evidence value) {
    if (evidence.any((e) => e.id == value.id)) {
      return;
    }
    evidence = [...evidence, value];
    autoSaveArmed = true;
    markEdited();
  }

  void removeEvidence(String id) {
    evidence = evidence.where((e) => e.id != id).toList(growable: false);
    markEdited();
  }

  // --- notes -------------------------------------------------------------

  void setCurrentNote(String text) {
    if (noteLanguage == 'ar') {
      notesAr = text;
    } else {
      notesEn = text;
    }
    markEdited();
  }

  void setNotes({String? en, String? ar}) {
    if (en != null) notesEn = en;
    if (ar != null) notesAr = ar;
    markEdited();
  }

  // --- mutators ------------------------------------------------------------

  void selectResult(String code) {
    final before = (selectedResultCode, score);
    final changed = code != selectedResultCode;
    selectedResultCode = code;
    skipState = skipStateForResult(code);
    if (skipState == ItemSkipState.none) {
      skipReason = null;
    } else {
      score = null;
      suggestedResultCode = null;
      suggestedScore = null;
    }
    scoreManuallyEdited = false;
    if (changed) {
      autoSaveArmed = true;
      pruneStaleSelections();
    }
    final severityField = item.fieldByRole(FieldRole.severity);
    if (severityField != null && severityCode == null) {
      final offered = optionsFor(severityField);
      if (offered.length == 1) {
        final slot = optionValues.putIfAbsent(
          severityField.fieldCode,
          () => {},
        );
        for (final index in indexesFor(severityField)) {
          slot[index] = offered.first.code;
        }
      }
    }
    final band = scoreBandForResult(item, code);
    if (band != null) {
      score = band.defaultScore;
    }
    if (before != (selectedResultCode, score)) markEdited();
  }

  void setScore(int? value) {
    if (value != score) markEdited();
    score = value;
  }

  void setScoreOverrideReason(String? value) {
    final trimmed = value?.trim() ?? '';
    final normalized = trimmed.isEmpty ? null : trimmed;
    if (normalized != scoreOverrideReason) markEdited();
    scoreOverrideReason = normalized;
  }

  void setOptionValue(String fieldCode, String? index, String code) {
    autoSaveArmed = true;
    markEdited();
    optionValues.putIfAbsent(fieldCode, () => {})[index] = code;
  }

  void toggleMultiValue(
    String fieldCode,
    String? index,
    String code,
    bool selected,
  ) {
    autoSaveArmed = true;
    markEdited();
    final values = multiValues
        .putIfAbsent(fieldCode, () => {})
        .putIfAbsent(index, () => <String>{});
    if (selected) {
      values.add(code);
    } else {
      values.remove(code);
    }
  }

  /// TEXT/NUMBER edits arm auto-save (T-02); an unparseable NUMBER never
  /// does - the payload builder would drop it and lose the stored value.
  void setTextValue(String fieldCode, String? index, String text) {
    if ((textValues[fieldCode]?[index] ?? '') == text) return;
    textValues.putIfAbsent(fieldCode, () => {})[index] = text;
    markEdited();
    if (item.field(fieldCode)?.inputType != 'NUMBER' ||
        text.trim().isEmpty ||
        double.tryParse(text.trim().replaceAll(',', '.')) != null) {
      autoSaveArmed = true;
    }
  }

  /// Generic issue-value setter mirroring the migrated state maps.
  void setIssueValue(IssueField field, String? index, IssueValue value) {
    if (isMulti(field)) {
      if (value.optionValueCode != null) {
        toggleMultiValue(field.fieldCode, index, value.optionValueCode!, true);
      }
      return;
    }
    if (value.optionValueCode != null) {
      setOptionValue(field.fieldCode, index, value.optionValueCode!);
    } else if (value.numericValue != null) {
      setTextValue(
        field.fieldCode,
        index,
        formatItemNumber(value.numericValue!),
      );
    } else if (value.textValue != null) {
      setTextValue(field.fieldCode, index, value.textValue!);
    }
  }

  void useSuggestion() {
    final suggestion = suggestedResultCode;
    if (suggestion != null) {
      selectResult(suggestion);
    }
  }

  // --- payload + save -------------------------------------------------------

  AssessmentRequest buildRequest() {
    String? trimmedOrNull(String? value) {
      final trimmed = value?.trim() ?? '';
      return trimmed.isEmpty ? null : trimmed;
    }

    // Server rejects notes entirely when free text is not allowed
    // (NOTES_NOT_ALLOWED): strip seeded/typed notes in that case.
    final notesAllowed = item.allowFreeTextNote;
    return buildAssessmentRequest(
      item: item,
      resultCode: selectedResultCode!,
      // T-03: submit exactly the score the server would resolve (band
      // default, measurement suggestion, per-result default) - the server
      // stays authoritative and never sees a null it would silently fill.
      score: resolveAssessmentScore(
        resultCode: selectedResultCode,
        scoreBand: scoreBandForResult(item, selectedResultCode),
        submittedScore: score,
        measurementSuggestedScore: suggestedScore,
      ),
      severityCode: severityCode,
      notesEn: notesAllowed ? trimmedOrNull(notesEn) : null,
      notesAr: notesAllowed ? trimmedOrNull(notesAr) : null,
      reasonCode: skipReason,
      // TCH-01: the reason travels only with an actual override - editing the
      // score back to the suggestion must not leave a stale justification.
      scoreOverrideReason: scoreIsOverride
          ? trimmedOrNull(scoreOverrideReason)
          : null,
      clientRevision: _nowMillis(),
      issueValues: buildIssueValues(
        item: item,
        optionValues: optionValues,
        multiValues: multiValues,
        textValues: textValues,
        dependencySatisfied: dependencySatisfied,
        indexesFor: indexesFor,
      ),
      measurements: buildMeasurementsPayload(
        item: item,
        measurementsByField: measurementsByField,
        indexes: measurementIndexes,
      ),
    );
  }

  /// Saves through the injected seams: online first; on network failure
  /// queues offline (treated as saved, like the legacy sheet). Sets
  /// [busy], [fieldErrors], [savedOffline], [lastSavedAt].
  Future<ItemSaveOutcome> save() async {
    if (busy) {
      return const ItemSaveFailure(alreadyBusy: true);
    }
    final issues = validationIssues;
    if (issues.isNotEmpty) {
      fieldErrors = {};
      error = null;
      return ItemSaveValidationFailed(issues);
    }
    final saveRemote = saver;
    if (saveRemote == null) {
      throw StateError('ItemAssessmentController.save without a saver');
    }
    final request = buildRequest();
    final savingRevision = _revision;
    busy = true;
    fieldErrors = {};
    error = null;
    try {
      await saveRemote(request, _idempotencyKeyFactory());
      busy = false;
      savedOffline = false;
      autoSaveArmed = false;
      _savedRevision = savingRevision;
      lastSavedAt = DateTime.fromMillisecondsSinceEpoch(_nowMillis());
      return const ItemSaveSuccess(offline: false);
    } on Object catch (failure) {
      if (isNetworkFailure(failure)) {
        final queueOffline = queuer;
        if (queueOffline == null) {
          busy = false;
          return const ItemSaveFailure();
        }
        try {
          await queueOffline(request);
        } on Object {
          // Never leak busy: a queue failure must not wedge the form.
          busy = false;
          return const ItemSaveFailure();
        }
        busy = false;
        savedOffline = true;
        autoSaveArmed = false;
        _savedRevision = savingRevision;
        lastSavedAt = DateTime.fromMillisecondsSinceEpoch(_nowMillis());
        return const ItemSaveSuccess(offline: true);
      }
      busy = false;
      fieldErrors = fieldErrorsByCode(failure);
      return const ItemSaveFailure();
    }
  }
}
