import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:auth/src/app_env.dart';
import 'package:auth/src/auth_repository.dart';
import 'package:auth/src/push_registration.dart';
import 'package:auth/src/session_store.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<ApiClient> apiClientProvider = Provider<ApiClient>((ref) {
  // The session client must outlive individual screens. Riverpod 3 can
  // dispose a provider as soon as it has no listeners, which invalidated the
  // `ref` held by callbacks while the ApiClient was still in use.
  ref.keepAlive();
  // The auth callbacks are wired by AuthController.build(), NOT here.
  //
  // Reading authRepositoryProvider from this provider's `ref` is a circular
  // dependency (the repository watches this client). Riverpod threw
  // `CircularDependencyError` the moment a refresh was attempted, so the
  // refresh silently never ran and the app stayed on a dead session.
  return ApiClient(config: AppEnv.apiConfig());
});

final apiEndpointsProvider = Provider<ApiEndpoints>((ref) {
  return AppEnv.apiEndpoints();
});

final sessionStoreProvider = Provider<SessionStore>((ref) {
  // Same lifetime as the session itself: one store for the whole app.
  ref.keepAlive();
  return SecureSessionStore();
});

final Provider<AuthRepository> authRepositoryProvider =
    Provider<AuthRepository>((ref) {
      // Keeps the sign-out guard and the session epoch stable for the app
      // lifetime instead of resetting them when a screen stops listening.
      ref.keepAlive();
      return AuthRepository(
        ref.watch(apiClientProvider),
        ref.watch(sessionStoreProvider),
        ref.watch(apiEndpointsProvider),
      );
    });

final authControllerProvider = AsyncNotifierProvider<AuthController, Session?>(
  AuthController.new,
);

/// App-provided cleanup run when a sign-out clears the session (M1-11).
///
/// The technician app overrides this to wipe its Drift account data while
/// keeping the unsynced queue (management-controlled recovery, founder
/// decision 2026-12-16). Defaults to a no-op, so the other apps are
/// unchanged; a failure never blocks the sign-out.
final signOutCleanupProvider = Provider<Future<void> Function()>(
  (ref) => () async {},
);

class AuthController extends AsyncNotifier<Session?> {
  /// Resolved on demand instead of stored in `build()`.
  ///
  /// Riverpod can run `build()` again on the same notifier (invalidate/retry).
  /// A `late final` field made that second run throw LateInitializationError,
  /// which left the provider in an error state while the router still saw the
  /// previous session — the app stayed on a protected screen and 401'd
  /// forever instead of going to sign-in.
  AuthRepository get _repository => ref.read(authRepositoryProvider);

  /// True while [build] is restoring; a 401 during that window is reported by
  /// the restore result instead of mutating state mid-build.
  bool _restoring = false;
  bool _expireRequested = false;
  bool _disposed = false;

  /// The push token registered for this session (M5-07/REC-07), so sign-out
  /// deactivates exactly that row. In memory only: after a restart the next
  /// sign-in re-registers (server upsert) and stale rows are deactivated
  /// server-side on handover or an invalid-token answer.
  String? _registeredPushToken;

  @override
  Future<Session?> build() async {
    _disposed = false;
    _expireRequested = false;
    ref.onDispose(() => _disposed = true);

    final repository = ref.watch(authRepositoryProvider);
    final client = ref.watch(apiClientProvider);

    // Session callbacks are wired here, using this controller's own methods.
    // This is the only place that knows both the client and the repository,
    // so it cannot create the circular dependency described in
    // apiClientProvider.
    client.tokenRefresher = repository.refreshAccessToken;
    client.onUnauthorized = () {
      if (_disposed) return;
      if (_restoring) {
        _expireRequested = true;
        return;
      }
      unawaited(signOut());
    };

    _restoring = true;
    try {
      final session = await repository.restore();
      if (_expireRequested) {
        _expireRequested = false;
        unawaited(repository.signOut());
        unawaited(_runSignOutCleanup());
        return null;
      }
      return session;
    } finally {
      _restoring = false;
    }
  }

  Future<AuthResult> signIn(String email, String password) async {
    state = const AsyncLoading();
    try {
      final result = await _repository.signIn(email, password);
      if (result is AuthSuccess) {
        state = AsyncData(result.session);
        unawaited(_registerPush());
      } else {
        state = const AsyncData(null);
      }
      return result;
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      rethrow;
    }
  }

  Future<AuthResult> verifyTwoFactor(String challengeToken, String code) async {
    state = const AsyncLoading();
    try {
      final result = await _repository.verifyTwoFactor(challengeToken, code);
      if (result is AuthSuccess) {
        state = AsyncData(result.session);
        unawaited(_registerPush());
      } else {
        state = const AsyncData(null);
      }
      return result;
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      rethrow;
    }
  }

  /// M7-03: asks the server to mail a signup verification link.
  ///
  /// No session state changes here: the response is neutral (202) whether a
  /// mail was sent, the account already exists or the address is blocked.
  Future<void> requestSignupVerification(String email, {String? captchaToken}) {
    return _repository.requestSignupVerification(
      email,
      captchaToken: captchaToken,
    );
  }

  /// M7-03: exchanges the emailed token for the completion credential.
  Future<SignupVerification> verifySignup(String token) {
    return _repository.verifySignup(token);
  }

  /// M7-03: creates the organisation and signs the owner in (auto-login).
  ///
  /// On success the session state is set exactly like [signIn], so the router
  /// moves the user into the app (branch selection first for ORG scope).
  Future<AuthResult> completeSignup({
    required String completionToken,
    required String orgName,
    required String branchName,
    required String ownerName,
    required String password,
  }) async {
    state = const AsyncLoading();
    try {
      final result = await _repository.completeSignup(
        completionToken: completionToken,
        orgName: orgName,
        branchName: branchName,
        ownerName: ownerName,
        password: password,
      );
      if (result is AuthSuccess) {
        state = AsyncData(result.session);
      } else {
        state = const AsyncData(null);
      }
      return result;
    } catch (error, stackTrace) {
      // The wizard stays open on failure (it is a signed-out route), so the
      // error state cannot strand a protected screen.
      state = AsyncError(error, stackTrace);
      rethrow;
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return _repository.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }

  /// M0-06/M0-07: neutral forgot-password request (no session state change).
  Future<void> forgotPassword(String email) {
    return _repository.forgotPassword(email);
  }

  /// M0-06: redeem a reset token (revokes sessions server-side).
  Future<void> resetPassword(String token, String newPassword) {
    return _repository.resetPassword(token, newPassword);
  }

  /// M1-06 switch protocol: swaps this session's active scope through the
  /// server select endpoints. [authControllerProvider] stays the single
  /// source of truth for the active (oid,wid) tenant key, so tenant-keyed
  /// providers see the change as a dependency update.
  Future<Session?> selectOrganisation(String organisationId) async {
    final session = await _repository.selectOrganisation(organisationId);
    state = AsyncData(session);
    return session;
  }

  Future<Session?> selectWorkshop(
    String workshopId, {
    String? organisationId,
  }) async {
    final session = await _repository.selectWorkshop(
      workshopId,
      organisationId: organisationId,
    );
    state = AsyncData(session);
    return session;
  }

  Future<void> signOut() async {
    // Leave protected screens immediately. The router listens to this state and
    // must not wait for the logout round-trip (which can hang or be offline).
    state = const AsyncData(null);
    // M1-11: wipe account-scoped local data before the revoke round-trip - it
    // is local, must not wait on the network, and must survive a failed call.
    await _runSignOutCleanup();
    // M5-07/REC-07: deactivate this device's push token while the session can
    // still authorize the call, before the revoke round-trip.
    await _unregisterPush();
    // The repository keeps the token for the revoke call and always clears it
    // locally afterwards, so a failed round-trip can never leave a stale token
    // on the wire (that used to make the next request 401 with no way back).
    try {
      await _repository.signOut();
    } on Object {
      // Local sign-out already happened; make sure the session is gone.
      ref.read(apiClientProvider).accessToken = null;
      try {
        await ref.read(sessionStoreProvider).clear();
      } on Object {
        // Storage unavailable: the in-memory state is still signed out.
      }
    }
  }

  /// Best-effort push registration after a successful sign-in (M5-07/REC-07).
  ///
  /// Never blocks or fails the sign-in: with no SDK the provider yields no
  /// token and nothing happens.
  Future<void> _registerPush() async {
    try {
      final push = ref.read(pushRegistrationProvider);
      final token = await push.obtainToken();
      if (token == null || token.isEmpty) return;
      final platform = ref.read(pushPlatformProvider);
      if (platform == null) return;
      await push.register(token, platform);
      _registeredPushToken = token;
    } on Object {
      // Push is best-effort; a failed registration never affects the session.
    }
  }

  /// Best-effort push unregistration before the session is revoked.
  Future<void> _unregisterPush() async {
    final token = _registeredPushToken;
    if (token == null) return;
    _registeredPushToken = null;
    try {
      await ref.read(pushRegistrationProvider).unregister(token);
    } on Object {
      // The server deactivates a stale token on handover or an invalid answer.
    }
  }

  /// Runs the app's sign-out cleanup hook (M1-11); never throws.
  Future<void> _runSignOutCleanup() async {
    try {
      await ref.read(signOutCleanupProvider)();
    } on Object {
      // Local cleanup must never block the sign-out.
    }
  }
}
