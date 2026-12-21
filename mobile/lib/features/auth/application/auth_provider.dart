import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/api_base_url_provider.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/sound_service.dart';
import '../../../data/models/user.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/local_active_workout_repository.dart';
import '../../../data/repositories/local_body_weight_repository.dart';
import '../../../data/repositories/local_chat_history_repository.dart';
import '../../../data/repositories/local_custom_meal_repository.dart';
import '../../../data/repositories/local_exercise_favorites_repository.dart';
import '../../../data/repositories/local_plan_repository.dart';
import '../../../data/repositories/local_settings_repository.dart';
import '../../home/application/home_tour_provider.dart';

/// Authentication & onboarding lifecycle states for IRON COACH.
enum AuthStatus {
  loading,
  unauthenticated,
  guest,
  needsOnboarding,
  authenticated,
}

/// Immutable authentication state exposed by [authProvider].
class AuthState {
  const AuthState({
    required this.status,
    this.user,
    this.displayName,
    this.startupError,
    this.sessionExpired = false,
  });

  const AuthState.loading({this.startupError})
    : status = AuthStatus.loading,
      user = null,
      displayName = null,
      sessionExpired = false;

  const AuthState.unauthenticated({this.sessionExpired = false})
    : status = AuthStatus.unauthenticated,
      user = null,
      displayName = null,
      startupError = null;

  const AuthState.guest()
    : status = AuthStatus.guest,
      user = null,
      displayName = null,
      startupError = null,
      sessionExpired = false;

  final AuthStatus status;
  final User? user;
  final String? displayName;
  final ApiException? startupError;
  final bool sessionExpired;

  bool get isAuthenticated => status == AuthStatus.authenticated;
  bool get isGuest => status == AuthStatus.guest;

  AuthState copyWith({
    AuthStatus? status,
    User? user,
    String? displayName,
    ApiException? startupError,
    bool clearStartupError = false,
    bool? sessionExpired,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      displayName: displayName ?? this.displayName,
      startupError: clearStartupError
          ? null
          : (startupError ?? this.startupError),
      sessionExpired: sessionExpired ?? this.sessionExpired,
    );
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

/// Manages authentication, onboarding completion, and local display name persistence.
class AuthNotifier extends Notifier<AuthState> {
  static const String displayNamePrefsKey = 'iron_coach_display_name';
  static const String isGuestPrefsKey = 'iron_coach_is_guest';
  int _serverRevision = 0;

  @override
  AuthState build() {
    ref.onDispose(() => _serverRevision++);
    ref.listen<String>(apiBaseUrlProvider, (previous, next) {
      if (previous == next) return;
      _serverRevision++;
      if (state.isGuest) return;
      state = const AuthState.loading();
      _scheduleHydration();
    });
    ref.listen<int>(authSessionExpiredCounterProvider, (previous, next) {
      if (previous != null && next > previous) {
        handleSessionExpired();
      }
    });

    _scheduleHydration();
    return const AuthState.loading();
  }

  AuthRepository get _authRepo => ref.read(authRepositoryProvider);

  Future<SharedPreferences> _prefs() async {
    return ref.read(sharedPreferencesProvider) ??
        await SharedPreferences.getInstance();
  }

  /// Returns true when the authenticated user still needs to finish onboarding.
  static bool needsOnboardingFor(User user) {
    return user.goal == null ||
        user.goal!.trim().isEmpty ||
        user.weightKg == null ||
        user.heightCm == null ||
        user.age == null;
  }

  void _scheduleHydration() {
    final revision = _serverRevision;
    Future<void>.microtask(() => _hydrate(revision));
  }

  Future<void> _hydrate(int revision) async {
    if (revision != _serverRevision) return;
    final repo = _authRepo;
    try {
      final hasToken = await repo.hasToken();
      if (revision != _serverRevision) return;
      if (!hasToken) {
        final prefs = await _prefs();
        if (revision != _serverRevision) return;
        final isGuest = prefs.getBool(isGuestPrefsKey) ?? false;
        state = isGuest
            ? const AuthState.guest()
            : const AuthState.unauthenticated();
        return;
      }

      final user = await repo.getMe();
      if (revision != _serverRevision) return;
      await _setGuestFlag(false);
      final displayName = await _resolveDisplayName(user);
      if (revision != _serverRevision) return;
      state = AuthState(
        status: needsOnboardingFor(user)
            ? AuthStatus.needsOnboarding
            : AuthStatus.authenticated,
        user: user,
        displayName: displayName,
      );
    } on ApiException catch (e) {
      if (revision != _serverRevision) return;
      if (e.isUnauthorized) {
        await _safeClearSession();
        if (revision != _serverRevision) return;
        state = const AuthState.unauthenticated(sessionExpired: true);
      } else {
        state = AuthState.loading(startupError: e);
      }
    } catch (_) {
      if (revision != _serverRevision) return;
      await _safeClearSession();
      if (revision != _serverRevision) return;
      state = const AuthState.unauthenticated();
    }
  }

  /// Retries initial session hydration after a startup network error.
  Future<void> retryHydration() async {
    state = const AuthState.loading();
    await _hydrate(_serverRevision);
  }

  /// Enters local read-only Guest Mode without calling any backend auth API.
  Future<void> continueAsGuest() async {
    await _setGuestFlag(true);
    state = const AuthState.guest();
  }

  /// Clears Guest Mode and transitions to [AuthStatus.unauthenticated].
  Future<void> exitGuestMode() async {
    await _setGuestFlag(false);
    state = const AuthState.unauthenticated();
  }

  /// Signs in via `POST /auth/login` (form-urlencoded) and fetches `/auth/me`.
  Future<void> login({required String email, required String password}) async {
    final revision = _serverRevision;
    final repo = _authRepo;
    await repo.login(email: email, password: password);
    if (revision != _serverRevision) return;
    final user = await repo.getMe();
    if (revision != _serverRevision) return;
    await _setGuestFlag(false);
    final displayName = await _resolveDisplayName(user);
    if (!needsOnboardingFor(user)) {
      await ref
          .read(homeTourProvider.notifier)
          .triggerAfterSignIn(userScope: user.email);
    }
    if (revision != _serverRevision) return;
    SoundService.instance.play(IronSound.login);
    state = AuthState(
      status: needsOnboardingFor(user)
          ? AuthStatus.needsOnboarding
          : AuthStatus.authenticated,
      user: user,
      displayName: displayName,
    );
  }

  /// Registers via `POST /auth/register`, then signs in and loads `/auth/me`.
  Future<void> register({
    required int age,
    required bool acceptedTerms,
    required String email,
    required String password,
    String? displayName,
  }) async {
    final revision = _serverRevision;
    final repo = _authRepo;
    await repo.register(
      age: age,
      acceptedTerms: acceptedTerms,
      email: email,
      password: password,
      displayName: displayName,
    );
    if (revision != _serverRevision) return;
    await repo.login(email: email, password: password);
    if (revision != _serverRevision) return;
    final user = await repo.getMe();
    if (revision != _serverRevision) return;
    await _setGuestFlag(false);
    final resolvedName = user.displayName;
    if (resolvedName != null && resolvedName.isNotEmpty) {
      await _saveDisplayName(resolvedName, email: user.email, userId: user.id);
    } else {
      await _clearActiveDisplayName();
    }
    if (revision != _serverRevision) return;
    state = AuthState(
      status: needsOnboardingFor(user)
          ? AuthStatus.needsOnboarding
          : AuthStatus.authenticated,
      user: user,
      displayName: resolvedName,
    );
  }

  /// Saves display name on backend & locally and submits `PATCH /auth/me` to complete onboarding.
  Future<void> completeOnboarding({
    required String displayName,
    required String goal,
    required int age,
    required double heightCm,
    required double weightKg,
  }) async {
    final revision = _serverRevision;
    final trimmedName = displayName.trim();
    final updatedUser = await _authRepo.updateMe(
      UserProfileUpdate(
        displayName: trimmedName.isEmpty ? null : trimmedName,
        includeDisplayName: true,
        weightKg: weightKg,
        heightCm: heightCm,
        age: age,
        goal: goal,
      ),
    );
    if (revision != _serverRevision) return;
    final resolvedName =
        updatedUser.displayName ?? (trimmedName.isEmpty ? null : trimmedName);
    await _saveDisplayName(
      resolvedName ?? '',
      email: updatedUser.email,
      userId: updatedUser.id,
    );
    if (!needsOnboardingFor(updatedUser)) {
      await ref
          .read(homeTourProvider.notifier)
          .triggerAfterSignIn(userScope: updatedUser.email);
    }
    if (revision != _serverRevision) return;
    state = AuthState(
      status: needsOnboardingFor(updatedUser)
          ? AuthStatus.needsOnboarding
          : AuthStatus.authenticated,
      user: updatedUser,
      displayName: resolvedName,
    );
  }

  /// Updates the display name and body profile via `PATCH /auth/me` and local cache.
  Future<void> updateProfile({
    required String displayName,
    required String goal,
    required int age,
    required double heightCm,
    required double weightKg,
  }) async {
    final revision = _serverRevision;
    final trimmedName = displayName.trim();
    final updatedUser = await _authRepo.updateMe(
      UserProfileUpdate(
        displayName: trimmedName.isEmpty ? null : trimmedName,
        includeDisplayName: true,
        weightKg: weightKg,
        heightCm: heightCm,
        age: age,
        goal: goal,
      ),
    );
    if (revision != _serverRevision) return;
    final resolvedName =
        updatedUser.displayName ?? (trimmedName.isEmpty ? null : trimmedName);
    await _saveDisplayName(
      resolvedName ?? '',
      email: updatedUser.email,
      userId: updatedUser.id,
    );
    if (revision != _serverRevision) return;
    state = AuthState(
      status: needsOnboardingFor(updatedUser)
          ? AuthStatus.needsOnboarding
          : AuthStatus.authenticated,
      user: updatedUser,
      displayName: resolvedName,
    );
  }

  /// Clears token and active local display name, then transitions to unauthenticated.
  Future<void> logout() async {
    final revision = _serverRevision;
    await _safeClearSession();
    if (revision != _serverRevision) return;
    state = const AuthState.unauthenticated();
  }

  /// Clears the transient expired-session notice flag once surfaced or dismissed.
  void clearSessionExpiredNotice() {
    if (state.status == AuthStatus.unauthenticated && state.sessionExpired) {
      state = const AuthState.unauthenticated();
    }
  }

  /// Clears user-scoped local account and session data (token, display name,
  /// avatar, body-weight entries, weekly workout schedule, and AI chat history)
  /// without deleting unrelated app preferences, locale, server URL, or assets.
  Future<void> clearLocalAccountData() async {
    final user = state.user;
    final email = user?.email;
    final userId = user?.id;
    final server = ref.read(apiClientProvider).baseUrl;
    state = const AuthState.unauthenticated();

    await _safeClearSession();

    final prefs = await _prefs();
    const avatarPrefsKey = 'iron_coach_avatar_b64';
    await prefs.remove(avatarPrefsKey);
    await prefs.remove(LocalSettingsRepository.freezeKey(server, user));
    if (user != null) {
      final coachKey = LocalSettingsRepository.coachKey(server, user);
      await prefs.remove('$coachKey:personalize');
      await prefs.remove('$coachKey:nutrition');
    }
    if (email != null && email.trim().isNotEmpty) {
      final normalizedEmail = email.trim().toLowerCase();
      await prefs.remove(_emailKey(email));
      await prefs.remove('${avatarPrefsKey}_$normalizedEmail');
      await prefs.remove(
        '${HomeTourNotifier.guidedTourCompletedPrefix}_$normalizedEmail',
      );
      await prefs.remove(
        '${HomeTourNotifier.guidedTourPendingPrefix}_$normalizedEmail',
      );
    }
    if (userId != null) {
      await prefs.remove(_idKey(userId));
    }

    final weights = ref.read(localBodyWeightRepositoryProvider);
    await weights.clearAll(userScope: email);
    if (userId != null && email != null) {
      await weights.clearSyncedHistory(server, userId, email);
    }
    await ref
        .read(localCustomMealRepositoryProvider)
        .clearAll(userScope: email);
    await ref
        .read(localExerciseFavoritesRepositoryProvider)
        .clearAll(userScope: email);
    await ref
        .read(localActiveWorkoutRepositoryProvider)
        .clearSession(userScope: email);
    await ref.read(localPlanRepositoryProvider).clearSchedule(userScope: email);
    await ref
        .read(localChatHistoryRepositoryProvider)
        .clearAll(userScope: userId?.toString());

    state = const AuthState.unauthenticated();
  }

  /// Handles HTTP 401 from an authenticated API request.
  Future<void> handleSessionExpired() async {
    if (state.status == AuthStatus.unauthenticated ||
        state.status == AuthStatus.guest) {
      return;
    }
    final revision = _serverRevision;
    await _safeClearSession();
    if (revision != _serverRevision) return;
    state = const AuthState.unauthenticated(sessionExpired: true);
  }

  Future<void> _safeClearSession() async {
    final revision = _serverRevision;
    try {
      await _authRepo.logout();
    } catch (_) {
      // Ignore storage cleanup errors during logout.
    }
    if (revision != _serverRevision) return;
    ref.read(homeTourProvider.notifier).hideForSessionExit();
    await _setGuestFlag(false);
    await _clearActiveDisplayName();
    final prefs = await _prefs();
    await prefs.remove('iron_coach_avatar_b64');
  }

  Future<void> _setGuestFlag(bool value) async {
    final prefs = await _prefs();
    if (value) {
      await prefs.setBool(isGuestPrefsKey, true);
    } else {
      await prefs.remove(isGuestPrefsKey);
    }
  }

  Future<String?> _resolveDisplayName(User user) async {
    final serverName = user.displayName?.trim();
    if (serverName != null && serverName.isNotEmpty) {
      await _saveDisplayName(serverName, email: user.email, userId: user.id);
      return serverName;
    }
    return _readDisplayName(user.email, userId: user.id);
  }

  Future<String?> _readDisplayName(String email, {int? userId}) async {
    final prefs = await _prefs();
    final perEmail = prefs.getString(_emailKey(email))?.trim();
    if (perEmail != null && perEmail.isNotEmpty) {
      await prefs.setString(displayNamePrefsKey, perEmail);
      return perEmail;
    }
    if (userId != null) {
      final perId = prefs.getString(_idKey(userId))?.trim();
      if (perId != null && perId.isNotEmpty) {
        await prefs.setString(displayNamePrefsKey, perId);
        await prefs.setString(_emailKey(email), perId);
        return perId;
      }
    }
    final active = prefs.getString(displayNamePrefsKey)?.trim();
    if (active != null && active.isNotEmpty) {
      return active;
    }
    return null;
  }

  Future<void> _saveDisplayName(
    String name, {
    required String email,
    int? userId,
  }) async {
    final prefs = await _prefs();
    if (name.isEmpty) {
      await prefs.remove(displayNamePrefsKey);
      await prefs.remove(_emailKey(email));
      if (userId != null) await prefs.remove(_idKey(userId));
      return;
    }
    await prefs.setString(displayNamePrefsKey, name);
    await prefs.setString(_emailKey(email), name);
    if (userId != null) {
      await prefs.setString(_idKey(userId), name);
    }
  }

  Future<void> _clearActiveDisplayName() async {
    final prefs = await _prefs();
    await prefs.remove(displayNamePrefsKey);
  }

  static String _emailKey(String email) =>
      '${displayNamePrefsKey}_${email.trim().toLowerCase()}';

  static String _idKey(int userId) => '${displayNamePrefsKey}_id_$userId';
}
