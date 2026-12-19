/// T-01: persisted per-item state for the states that are not an
/// inspection result (NOT_DONE is [ItemSkipState.none]).
///
/// Each state rides the ordinary assessment payload as an existing
/// canonical result code plus `reasonCode`, so it survives reload, exit
/// and offline sync with no new schema:
///   SKIPPED_TEMP      -> NOT_CHECKED
///   NOT_APPLICABLE    -> NOT_APPLICABLE
///   UNABLE_TO_INSPECT -> COULD_NOT_VERIFY (+ required reason)
///
/// Completion rules (mirrored by the server): SKIPPED_TEMP and
/// UNABLE_TO_INSPECT block sign-off (`ITEM_SKIPPED` /
/// `ITEM_UNABLE_TO_INSPECT`); NOT_APPLICABLE is a final answer and does
/// not block.
library;

enum ItemSkipState { none, skippedTemp, notApplicable, unableToInspect }

const String skippedResultCode = 'NOT_CHECKED';
const String notApplicableResultCode = 'NOT_APPLICABLE';
const String unableResultCode = 'COULD_NOT_VERIFY';

const Set<String> nonInspectionResultCodes = {
  skippedResultCode,
  notApplicableResultCode,
  unableResultCode,
};

/// Non-inspection states that are not done: they block sign-off (the
/// server mirrors this in its completion check).
const Set<String> blockingNonInspectionResultCodes = {
  skippedResultCode,
  unableResultCode,
};

/// Maps a served result code to its persisted skip state.
ItemSkipState skipStateForResult(String? code) => switch (code) {
  skippedResultCode => ItemSkipState.skippedTemp,
  notApplicableResultCode => ItemSkipState.notApplicable,
  unableResultCode => ItemSkipState.unableToInspect,
  _ => ItemSkipState.none,
};

bool isNonInspectionResult(String? code) =>
    nonInspectionResultCodes.contains(code);
