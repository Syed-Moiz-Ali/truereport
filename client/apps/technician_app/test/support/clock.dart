/// The single place technician tests may read the wall clock (T0 hygiene
/// guard bans `DateTime.now()` everywhere else under `test/`).
///
/// Deterministic fixtures should prefer `fixedNow()`/`fixedTodayKey()` from
/// `fixtures.dart`; this helper exists only for tests that must measure
/// real elapsed time (e.g. debounce timing in the summary screen).
library;

/// Current wall-clock time. Tests only — production code reads its own
/// clock (or an injected `now`).
DateTime wallNow() => DateTime.now();

/// Current wall-clock epoch milliseconds (see [wallNow]).
int wallEpochMs() => DateTime.now().millisecondsSinceEpoch;
