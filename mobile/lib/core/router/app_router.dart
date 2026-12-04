import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models/exercise.dart';
import '../../data/models/nutrition.dart';
import '../../data/models/training_plan.dart';
import '../../features/auth/application/auth_provider.dart';
import '../../features/auth/presentation/loading_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/auth/presentation/welcome_screen.dart';
import '../../features/coach/presentation/coach_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/nutrition/presentation/food_detail_screen.dart';
import '../../features/nutrition/presentation/foods_browser_sheet.dart';
import '../../features/nutrition/presentation/log_meal_screen.dart';
import '../../features/nutrition/presentation/nutrition_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/progress/presentation/progress_screen.dart';
import '../../features/settings/presentation/legal_document_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/shell/presentation/main_shell.dart';
import '../../features/workouts/presentation/exercise_detail_screen.dart';
import '../../features/workouts/presentation/log_workout_screen.dart';
import '../../features/workouts/presentation/workouts_screen.dart';

/// Canonical route paths for IRON COACH.
abstract final class AppRoutes {
  static const String loading = '/loading';
  static const String welcome = '/welcome';
  static const String login = '/login';
  static const String register = '/register';
  static const String onboarding = '/onboarding';
  static const String home = '/home';
  static const String workouts = '/workouts';
  static const String exerciseDetail = '/workouts/exercise/:id';
  static String exerciseDetailPath(int id) => '/workouts/exercise/$id';
  static const String logWorkout = '/workouts/log';
  static String logWorkoutPath({int? exerciseId}) => exerciseId != null
      ? '/workouts/log?exerciseId=$exerciseId'
      : '/workouts/log';
  static String starterWorkoutPath(String templateId) => Uri(
    path: logWorkout,
    queryParameters: {'templateId': templateId},
  ).toString();
  static const String nutrition = '/nutrition';
  static const String foodsBrowser = '/nutrition/foods';
  static const String foodDetail = '/nutrition/foods/:id';
  static String foodDetailPath(int id) => '/nutrition/foods/$id';
  static const String logMeal = '/nutrition/log';
  static String logMealPath({int? foodId, String? date}) {
    final params = <String, String>{
      if (foodId != null) 'foodId': '$foodId',
      if (date != null && date.trim().isNotEmpty) 'date': date.trim(),
    };
    return Uri(
      path: logMeal,
      queryParameters: params.isEmpty ? null : params,
    ).toString();
  }

  static const String progress = '/progress';
  static const String coach = '/coach';
  static const String profile = '/profile';
  static const String settings = '/settings';
  static const String privacyPolicy = '/settings/privacy';
  static const String termsOfService = '/settings/terms';
}

class _RouterRefreshNotifier extends ChangeNotifier {
  void trigger() => notifyListeners();
}

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.listen<AuthState>(authProvider, (_, _) {
    refreshNotifier.trigger();
  });
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: AppRoutes.loading,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final location = state.matchedLocation;

      switch (authState.status) {
        case AuthStatus.loading:
          return location == AppRoutes.loading ? null : AppRoutes.loading;

        case AuthStatus.unauthenticated:
          const allowedUnauthenticated = <String>{
            AppRoutes.welcome,
            AppRoutes.login,
            AppRoutes.register,
          };
          if (allowedUnauthenticated.contains(location)) {
            return null;
          }
          return authState.sessionExpired ? AppRoutes.login : AppRoutes.welcome;

        case AuthStatus.guest:
          if (location == AppRoutes.logWorkout) {
            return AppRoutes.workouts;
          }
          if (location == AppRoutes.logMeal) {
            return AppRoutes.nutrition;
          }
          const authFlowRoutes = <String>{
            '/',
            AppRoutes.loading,
            AppRoutes.welcome,
            AppRoutes.login,
            AppRoutes.register,
            AppRoutes.onboarding,
          };
          return authFlowRoutes.contains(location) ? AppRoutes.home : null;

        case AuthStatus.needsOnboarding:
          return location == AppRoutes.onboarding ? null : AppRoutes.onboarding;

        case AuthStatus.authenticated:
          const authFlowRoutes = <String>{
            '/',
            AppRoutes.loading,
            AppRoutes.welcome,
            AppRoutes.login,
            AppRoutes.register,
            AppRoutes.onboarding,
          };
          return authFlowRoutes.contains(location) ? AppRoutes.home : null;
      }
    },
    routes: [
      GoRoute(
        path: AppRoutes.loading,
        builder: (context, state) => const LoadingScreen(),
      ),
      GoRoute(
        path: AppRoutes.welcome,
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.profile,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: AppRoutes.settings,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SettingsScreen(),
        routes: [
          GoRoute(
            path: 'privacy',
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) => const LegalDocumentScreen(
              documentType: LegalDocumentType.privacyPolicy,
            ),
          ),
          GoRoute(
            path: 'terms',
            parentNavigatorKey: _rootNavigatorKey,
            builder: (context, state) => const LegalDocumentScreen(
              documentType: LegalDocumentType.termsOfService,
            ),
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.workouts,
                builder: (context, state) => const WorkoutsScreen(),
                routes: [
                  GoRoute(
                    path: 'exercise/:id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) {
                      final id =
                          int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
                      return ExerciseDetailScreen(exerciseId: id);
                    },
                  ),
                  GoRoute(
                    path: 'log',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) {
                      final extra = state.extra;
                      final queryId = int.tryParse(
                        state.uri.queryParameters['exerciseId'] ?? '',
                      );
                      return LogWorkoutScreen(
                        initialExercise: extra is Exercise ? extra : null,
                        initialExerciseDetail: extra is ExerciseDetail
                            ? extra
                            : null,
                        initialExerciseId: queryId,
                        initialTemplate: extra is WorkoutTemplate
                            ? extra
                            : StarterWorkoutTemplates.byId(
                                state.uri.queryParameters['templateId'],
                              ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.nutrition,
                builder: (context, state) => const NutritionScreen(),
                routes: [
                  GoRoute(
                    path: 'foods',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const FoodsBrowserScreen(),
                    routes: [
                      GoRoute(
                        path: ':id',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) {
                          final id =
                              int.tryParse(state.pathParameters['id'] ?? '') ??
                              0;
                          return FoodDetailScreen(foodId: id);
                        },
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'log',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) {
                      final extra = state.extra;
                      final foodId = int.tryParse(
                        state.uri.queryParameters['foodId'] ?? '',
                      );
                      final date = state.uri.queryParameters['date'];
                      return LogMealScreen(
                        initialFood: extra is Food ? extra : null,
                        initialFoodId: foodId,
                        initialDate: date,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.progress,
                builder: (context, state) => const ProgressScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.coach,
                builder: (context, state) => const CoachScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
