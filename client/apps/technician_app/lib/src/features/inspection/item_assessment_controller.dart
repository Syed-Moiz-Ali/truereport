import 'package:technician_app/src/inspection_models.dart';
import 'package:uuid/uuid.dart';

import 'item_assessment_logic.dart';
import 'item_assessment_outcome.dart';
import 'item_payload.dart';
import 'item_skip_state.dart';

export 'item_assessment_outcome.dart';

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
    int Function()? nowMillis,
    String Function()? idempotencyKeyFactory,
  }) : _nowMillis = nowMillis ?? (() => DateTime.now().millisecondsSinceEpoch),
       _idempotencyKeyFactory =
           idempotencyKeyFactory ?? (() => const Uuid().v7());

  final ChecklistItem item;
  final bool readOnly;
  final AssessmentSaver? saver;
  final OfflineAssessmentQueuer? queuer;
  final int Function() _nowMillis;
  final String Function() _idempotencyKeyFactory;

  String? selectedResultCode;
  int? score;

  /// Parity note: the legacy sheet declared this flag but never set it,
  /// so suggestion recompute may overwrite a manual score. Preserved.
  bool scoreManuallyEdited = false;
  String? suggestedResultCode;
  int? suggestedScore;

  final Map<String, Map<String?, String>> optionValues = {};
  final Map<String, Map<String?, Set<String>>> multiValues = {};
  final Map<String, Map<String?, String>> textValues = {};
  final Map<String?, double> measurements = {};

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

  /// T-01 skip/N-A/unable state and its reason (persisted via the
  /// assessment payload; [ItemSkipState.none] = NOT_DONE).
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
  }

  void removeEvidence(String id) =>
      evidence = evidence.where((e) => e.id != id).toList(growable: false);

  // --- notes -------------------------------------------------------------

  void setCurrentNote(String text) {
    if (noteLanguage == 'ar') {
      notesAr = text;
    } else {
      notesEn = text;
    }
  }

  void setNotes({String? en, String? ar}) {
    if (en != null) notesEn = en;
    if (ar != null) notesAr = ar;
  }

  // --- mutators ------------------------------------------------------------

  void selectResult(String code) {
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
    final severityField = item.field('SEVERITY');
    if (severityField != null && severityCode == null) {
      final offered = optionsFor(severityField);
      if (offered.length == 1) {
        final slot = optionValues.putIfAbsent('SEVERITY', () => {});
        for (final index in indexesFor(severityField)) {
          slot[index] = offered.first.code;
        }
      }
    }
    final band = scoreBandForResult(item, code);
    if (band != null) {
      score = band.defaultScore;
    }
  }

  void setScore(int? value) => score = value;

  void setOptionValue(String fieldCode, String? index, String code) {
    autoSaveArmed = true;
    optionValues.putIfAbsent(fieldCode, () => {})[index] = code;
  }

  void toggleMultiValue(
    String fieldCode,
    String? index,
    String code,
    bool selected,
  ) {
    autoSaveArmed = true;
    final values = multiValues
        .putIfAbsent(fieldCode, () => {})
        .putIfAbsent(index, () => <String>{});
    if (selected) {
      values.add(code);
    } else {
      values.remove(code);
    }
  }

  /// NUMBER/TEXT edits deliberately do not arm auto-save (legacy parity).
  void setTextValue(String fieldCode, String? index, String text) {
    textValues.putIfAbsent(fieldCode, () => {})[index] = text;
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

  void setMeasurement(String? index, double? value) {
    if (value == null) {
      measurements.remove(index);
    } else {
      measurements[index] = value;
    }
    autoSaveArmed = true;
    recomputeSuggestion();
  }

  /// Band suggestion from current measurement values (never auto-selects
  /// a result; may refresh the score like the legacy sheet).
  void recomputeSuggestion() {
    final values = measurementIndexes
        .map((index) => measurements[index])
        .whereType<double>()
        .toList(growable: false);
    final band = worstBandForValues(item, values);
    suggestedResultCode = band?.resultCode;
    suggestedScore = band?.defaultScore;
    if (!scoreManuallyEdited && selectedResultCode != null && band != null) {
      score =
          scoreBandForResult(item, selectedResultCode)?.defaultScore ??
          band.defaultScore;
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
      score: score,
      severityCode: severityCode,
      notesEn: notesAllowed ? trimmedOrNull(notesEn) : null,
      notesAr: notesAllowed ? trimmedOrNull(notesAr) : null,
      reasonCode: skipReason,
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
        measurements: measurements,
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
    busy = true;
    fieldErrors = {};
    error = null;
    try {
      await saveRemote(request, _idempotencyKeyFactory());
      busy = false;
      savedOffline = false;
      autoSaveArmed = false;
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
        lastSavedAt = DateTime.fromMillisecondsSinceEpoch(_nowMillis());
        return const ItemSaveSuccess(offline: true);
      }
      busy = false;
      fieldErrors = fieldErrorsByCode(failure);
      return const ItemSaveFailure();
    }
  }

  // --- skip/N-A/unable (T-01) --------------------------------------------

  /// Template/safety gate for the skip affordances.
  bool get canSkip => !readOnly && !item.safetyCritical;

  bool get isSkipState => skipState != ItemSkipState.none;

  /// Mirror of the server completion rule: skipped and unable items are
  /// not done; N/A is a final answer.
  bool get blocksCompletion =>
      skipState == ItemSkipState.skippedTemp ||
      skipState == ItemSkipState.unableToInspect;

  /// Whether the reason is mandatory for the current state.
  bool get reasonRequired => skipState == ItemSkipState.unableToInspect;

  bool get reasonMissing => reasonRequired && (skipReason?.isEmpty ?? true);

  /// Marks the item SKIPPED_TEMP (persisted as canonical NOT_CHECKED).
  /// Returns false when the state is not allowed (read-only or a
  /// safety-critical item - the config gate). The host saves through
  /// the normal payload path.
  bool skip() {
    if (!canSkip) {
      return false;
    }
    _enterSkipState(ItemSkipState.skippedTemp, skippedResultCode);
    return true;
  }

  /// Marks NOT_APPLICABLE with an optional reason; false when read-only.
  /// Unlike the skip/unable workflow states this is an ordinary result a
  /// template may explicitly offer for any item, safety-critical included.
  bool markNotApplicable({String? reason}) {
    if (readOnly) {
      return false;
    }
    _enterSkipState(ItemSkipState.notApplicable, notApplicableResultCode);
    skipReason = _trimmedReason(reason);
    return true;
  }

  /// Marks UNABLE_TO_INSPECT - the reason is mandatory before saving.
  bool markUnableToInspect(String reason) {
    if (!canSkip) {
      return false;
    }
    _enterSkipState(ItemSkipState.unableToInspect, unableResultCode);
    skipReason = _trimmedReason(reason);
    return true;
  }

  /// Reason text edits do not re-arm auto-save (same as notes; debounce
  /// is T-02) - the host save bar persists the latest reason.
  void setSkipReason(String text) => skipReason = _trimmedReason(text);

  void _enterSkipState(ItemSkipState state, String resultCode) {
    skipState = state;
    selectedResultCode = resultCode;
    score = null;
    suggestedResultCode = null;
    suggestedScore = null;
    autoSaveArmed = true;
  }

  static String? _trimmedReason(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}
