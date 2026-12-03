import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/locale_provider.dart';
import '../../auth/application/auth_provider.dart';

/// Shared [GlobalKey] registry for targets highlighted by the interactive
/// post-login guided walkthrough across tabs and screens.
class WalkthroughTargets {
  final GlobalKey workoutsNavKey = GlobalKey(debugLabel: 'tour_workouts_nav');
  final GlobalKey workoutsAreaKey = GlobalKey(debugLabel: 'tour_workouts_area');
  final GlobalKey nutritionNavKey = GlobalKey(debugLabel: 'tour_nutrition_nav');
  final GlobalKey nutritionAreaKey = GlobalKey(
    debugLabel: 'tour_nutrition_area',
  );
  final GlobalKey progressNavKey = GlobalKey(debugLabel: 'tour_progress_nav');
  final GlobalKey progressAreaKey = GlobalKey(debugLabel: 'tour_progress_area');
  final GlobalKey coachNavKey = GlobalKey(debugLabel: 'tour_coach_nav');
  final GlobalKey coachAreaKey = GlobalKey(debugLabel: 'tour_coach_area');
  final GlobalKey profileSettingsIconKey = GlobalKey(
    debugLabel: 'tour_profile_settings_icon',
  );
  final GlobalKey profileHeaderCardKey = GlobalKey(
    debugLabel: 'tour_profile_header_card',
  );
}

final walkthroughTargetsProvider = Provider<WalkthroughTargets>(
  (ref) => WalkthroughTargets(),
);

/// State for the interactive post-login guided walkthrough.
///
/// Step indices:
/// - `0`: Welcome intro card on Home
/// - `1`: Workouts (`/workouts`)
/// - `2`: Nutrition (`/nutrition`)
/// - `3`: Progress (`/progress`)
/// - `4`: AI Coach (`/coach`)
/// - `5`: Profile & Settings (`/profile`)
class HomeTourState {
  const HomeTourState({required this.isVisible, required this.stepIndex});

  final bool isVisible;
  final int stepIndex;

  static const int totalFeatureSteps = 5;
  static const int totalSteps = 6;

  bool get isWelcomeStep => stepIndex == 0;
  bool get isLastStep => stepIndex >= totalSteps - 1;
  int get featureStepNumber => stepIndex.clamp(1, totalFeatureSteps);

  HomeTourState copyWith({bool? isVisible, int? stepIndex}) {
    return HomeTourState(
      isVisible: isVisible ?? this.isVisible,
      stepIndex: stepIndex ?? this.stepIndex,
    );
  }
}

final homeTourProvider = NotifierProvider<HomeTourNotifier, HomeTourState>(
  HomeTourNotifier.new,
);

/// Persists and controls the interactive guided walkthrough (`shared_preferences`).
///
/// Automatically triggers once per signed-in user right after sign-in (or
/// onboarding completion), and can be replayed anytime from Profile & Settings.
class HomeTourNotifier extends Notifier<HomeTourState> {
  static const String tourCompletedKey = 'iron_coach_home_tour_completed';
  static const String tourPendingKey = 'iron_coach_home_tour_pending';
  static const String guidedTourCompletedPrefix =
      'iron_coach_guided_tour_v2_completed';
  static const String guidedTourPendingPrefix =
      'iron_coach_guided_tour_v2_pending';

  String? _activeScope;

  @override
  HomeTourState build() {
    final authSlice = ref.watch(
      authProvider.select((s) => (status: s.status, email: s.user?.email)),
    );
    final status = authSlice.status;
    final email = authSlice.email;
    _activeScope = email;

    if (status != AuthStatus.authenticated) {
      return const HomeTourState(isVisible: false, stepIndex: 0);
    }

    final prefs = ref.watch(sharedPreferencesProvider);
    if (prefs != null) {
      final completed = _isCompleted(prefs, email);
      final pending = _isPending(prefs, email);
      return HomeTourState(isVisible: pending && !completed, stepIndex: 0);
    }
    _hydrateFromDisk(email);
    return const HomeTourState(isVisible: false, stepIndex: 0);
  }

  Future<SharedPreferences> _prefs() async {
    return ref.read(sharedPreferencesProvider) ??
        await SharedPreferences.getInstance();
  }

  static String _completedKeyFor(String? userScope) {
    final clean = userScope?.trim().toLowerCase();
    if (clean == null || clean.isEmpty) return tourCompletedKey;
    return '${guidedTourCompletedPrefix}_$clean';
  }

  static String _pendingKeyFor(String? userScope) {
    final clean = userScope?.trim().toLowerCase();
    if (clean == null || clean.isEmpty) return tourPendingKey;
    return '${guidedTourPendingPrefix}_$clean';
  }

  bool _isCompleted(SharedPreferences prefs, String? userScope) {
    return prefs.getBool(_completedKeyFor(userScope)) ?? false;
  }

  bool _isPending(SharedPreferences prefs, String? userScope) {
    return prefs.getBool(_pendingKeyFor(userScope)) ?? false;
  }

  Future<void> _hydrateFromDisk(String? userScope) async {
    final prefs = await SharedPreferences.getInstance();
    if (_activeScope != userScope) return;
    final completed = _isCompleted(prefs, userScope);
    final pending = _isPending(prefs, userScope);
    final shouldShow = pending && !completed;
    if (shouldShow != state.isVisible) {
      state = HomeTourState(isVisible: shouldShow, stepIndex: 0);
    }
  }

  /// Schedules the guided tour to appear once right after sign-in or onboarding
  /// if this account has not already completed or dismissed it.
  Future<void> triggerAfterSignIn({String? userScope}) async {
    final scope = userScope ?? _activeScope;
    final prefs = await _prefs();
    if (_isCompleted(prefs, scope)) {
      return;
    }
    await prefs.setBool(_pendingKeyFor(scope), true);
    state = const HomeTourState(isVisible: true, stepIndex: 0);
  }

  /// Backward-compatible alias for triggering right after onboarding completes.
  Future<void> triggerAfterOnboarding({String? userScope}) =>
      triggerAfterSignIn(userScope: userScope);

  /// Re-opens the guided tour from the beginning (triggered from Profile/Settings).
  Future<void> replayTour() async {
    state = const HomeTourState(isVisible: true, stepIndex: 0);
  }

  /// Advances to the next step, or finishes the tour on the final step.
  Future<void> nextStep() async {
    if (state.stepIndex + 1 >= HomeTourState.totalSteps) {
      await completeTour();
      return;
    }
    state = state.copyWith(stepIndex: state.stepIndex + 1);
  }

  /// Returns to the previous step when `stepIndex > 0`.
  void previousStep() {
    if (state.stepIndex <= 0) return;
    state = state.copyWith(stepIndex: state.stepIndex - 1);
  }

  /// Hides the walkthrough temporarily (e.g. on sign-out) without marking a
  /// pending tour as completed.
  void hideForSessionExit() {
    if (state.isVisible || state.stepIndex != 0) {
      state = const HomeTourState(isVisible: false, stepIndex: 0);
    }
  }

  /// Skips or completes the guided tour and persists completion so it won't
  /// auto-show again after sign-in.
  Future<void> completeTour() async {
    final scope = _activeScope ?? ref.read(authProvider).user?.email;
    state = const HomeTourState(isVisible: false, stepIndex: 0);
    final prefs = await _prefs();
    await prefs.setBool(_completedKeyFor(scope), true);
    await prefs.setBool(_pendingKeyFor(scope), false);
    await prefs.setBool(tourCompletedKey, true);
    await prefs.setBool(tourPendingKey, false);
  }
}
