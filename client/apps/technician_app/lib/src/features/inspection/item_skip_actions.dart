import 'item_assessment_controller.dart';
import 'item_skip_state.dart';

/// Skip / N-A / unable workflow for an item assessment (T-01), split out of
/// `item_assessment_controller.dart` to respect the 400-line cap (T-02).
/// Every state is ordinary controller state persisted through the normal
/// assessment payload; the helpers only gate and enter it.
extension ItemSkipActions on ItemAssessmentController {
  /// Template/safety gate for the skip affordances.
  bool get canSkip => !readOnly && !item.safetyCritical;

  bool get isSkipState => skipState != ItemSkipState.none;

  /// Mirror of the server completion rule: skipped and unable items are
  /// not done; N/A is a final answer.
  bool get blocksCompletion =>
      skipState == ItemSkipState.skippedTemp ||
      skipState == ItemSkipState.unableToInspect;

  /// Whether the reason is mandatory for the current state. TPL4-02: a
  /// staged entry always stores why it was not inspected.
  bool get reasonRequired =>
      skipState == ItemSkipState.unableToInspect ||
      (skipState != ItemSkipState.none && item.stageCode != null);

  /// TPL4-02: recording a block is allowed for a blocked stage even on a
  /// safety-critical item - the recorded reason is the exception path, a
  /// plain skip stays gated as before.
  bool get canRecordBlock =>
      !readOnly && (stageBlocked || !item.safetyCritical);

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
    if (!canRecordBlock) {
      return false;
    }
    _enterSkipState(ItemSkipState.unableToInspect, unableResultCode);
    skipReason = _trimmedReason(reason);
    return true;
  }

  /// Reason text edits re-arm auto-save (T-02): the reason rides the
  /// payload and must survive a crash like every other input.
  void setSkipReason(String text) {
    final trimmed = _trimmedReason(text);
    if ((skipReason ?? '') == trimmed) return;
    skipReason = trimmed;
    autoSaveArmed = true;
    markEdited();
  }

  void _enterSkipState(ItemSkipState state, String resultCode) {
    skipState = state;
    selectedResultCode = resultCode;
    score = null;
    suggestedResultCode = null;
    suggestedScore = null;
    autoSaveArmed = true;
    markEdited();
  }

  static String? _trimmedReason(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}
