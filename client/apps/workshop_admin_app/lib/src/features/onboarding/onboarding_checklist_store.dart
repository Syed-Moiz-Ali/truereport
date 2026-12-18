import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists the first-run checklist dismissal (M7-03).
///
/// The default is in-memory so widget tests and the UI gallery need no
/// platform plugin; [workshopAppScope] overrides it with the
/// SharedPreferences implementation in the real app.
abstract class OnboardingChecklistStore {
  Future<bool> isDismissed();

  Future<void> dismiss();
}

class MemoryOnboardingChecklistStore implements OnboardingChecklistStore {
  MemoryOnboardingChecklistStore([this._dismissed = false]);

  bool _dismissed;

  @override
  Future<bool> isDismissed() async => _dismissed;

  @override
  Future<void> dismiss() async {
    _dismissed = true;
  }
}

/// Survives restarts: one boolean, no account data.
class SharedPreferencesOnboardingChecklistStore
    implements OnboardingChecklistStore {
  static const String dismissKey = 'onboarding_checklist_dismissed';

  @override
  Future<bool> isDismissed() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(dismissKey) ?? false;
    } on Object {
      // Storage unavailable: show the checklist rather than crash the page.
      return false;
    }
  }

  @override
  Future<void> dismiss() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(dismissKey, true);
    } on Object {
      // Best-effort: the in-memory state hides it for this session.
    }
  }
}

final onboardingChecklistStoreProvider = Provider<OnboardingChecklistStore>(
  (ref) => MemoryOnboardingChecklistStore(),
);

/// Whether the owner dismissed the first-run checklist (false on failure).
final onboardingChecklistDismissedProvider = FutureProvider<bool>(
  (ref) => ref.watch(onboardingChecklistStoreProvider).isDismissed(),
);
