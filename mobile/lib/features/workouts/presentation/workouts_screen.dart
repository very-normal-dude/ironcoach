import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/guest_auth_gate.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../data/models/active_workout_session.dart';
import '../../auth/application/auth_provider.dart';
import '../../home/application/home_tour_provider.dart';
import '../application/active_workout_provider.dart';
import 'exercise_library_tab.dart';
import 'muscle_map_tab.dart';
import 'one_rm_calculator_tab.dart';
import 'weekly_plan_tab.dart';
import 'workout_history_tab.dart';

enum _WorkoutsHubTab { history, plan, exercises, muscleMap, oneRm }

/// Phase 3 Workouts Hub: History, Exercise Library, 1RM Tool, and Log Workout CTA.
class WorkoutsScreen extends ConsumerStatefulWidget {
  const WorkoutsScreen({super.key});

  @override
  ConsumerState<WorkoutsScreen> createState() => _WorkoutsScreenState();
}

class _WorkoutsScreenState extends ConsumerState<WorkoutsScreen> {
  late _WorkoutsHubTab _activeTab;

  @override
  void initState() {
    super.initState();
    _activeTab = ref.read(authProvider).isGuest
        ? _WorkoutsHubTab.exercises
        : _WorkoutsHubTab.history;
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final isGuest = ref.watch(authProvider.select((s) => s.isGuest));
    final activeSession = ref.watch(activeWorkoutSessionProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.nearBlack,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              key: ref.read(walkthroughTargetsProvider).workoutsAreaKey,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.navWorkouts,
                          style: textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          strings.workoutsHubSubtitle,
                          maxLines: 2,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.secondaryGray,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: IronButton(
                      label: strings.logWorkoutCta,
                      icon: Icons.add_rounded,
                      height: 44,
                      onPressed: isGuest
                          ? () => showGuestAuthGateModal(context, ref)
                          : () => context.push(AppRoutes.logWorkout),
                    ),
                  ),
                ],
              ),
            ),
            if (!isGuest &&
                activeSession != null &&
                (activeSession.exercises.isNotEmpty ||
                    activeSession.hasRecordedProgress ||
                    activeSession.isPaused))
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: _ActiveSessionResumeBanner(
                  session: activeSession,
                  strings: strings,
                  onResumeTap: () => context.push(AppRoutes.logWorkout),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.charcoal,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.subtleBorder),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _SegmentedTabButton(
                        label: strings.workoutsTabHistory,
                        selected: _activeTab == _WorkoutsHubTab.history,
                        onTap: () {
                          setState(() => _activeTab = _WorkoutsHubTab.history);
                          if (isGuest) {
                            showGuestAuthGateModal(context, ref);
                          }
                        },
                      ),
                    ),
                    Expanded(
                      child: _SegmentedTabButton(
                        label: strings.workoutsTabPlan,
                        selected: _activeTab == _WorkoutsHubTab.plan,
                        onTap: () =>
                            setState(() => _activeTab = _WorkoutsHubTab.plan),
                      ),
                    ),
                    Expanded(
                      child: _SegmentedTabButton(
                        label: strings.workoutsTabExercises,
                        selected: _activeTab == _WorkoutsHubTab.exercises,
                        onTap: () => setState(
                          () => _activeTab = _WorkoutsHubTab.exercises,
                        ),
                      ),
                    ),
                    Expanded(
                      child: _SegmentedTabButton(
                        label: strings.workoutsTabMuscleMap,
                        selected: _activeTab == _WorkoutsHubTab.muscleMap,
                        onTap: () => setState(
                          () => _activeTab = _WorkoutsHubTab.muscleMap,
                        ),
                      ),
                    ),
                    Expanded(
                      child: _SegmentedTabButton(
                        label: strings.workoutsTabOneRm,
                        selected: _activeTab == _WorkoutsHubTab.oneRm,
                        onTap: () =>
                            setState(() => _activeTab = _WorkoutsHubTab.oneRm),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeIn,
                child: KeyedSubtree(
                  key: ValueKey<_WorkoutsHubTab>(_activeTab),
                  child: switch (_activeTab) {
                    _WorkoutsHubTab.history => WorkoutHistoryTab(
                      onBrowseExercises: () => setState(
                        () => _activeTab = _WorkoutsHubTab.exercises,
                      ),
                    ),
                    _WorkoutsHubTab.plan => const WeeklyPlanTab(),
                    _WorkoutsHubTab.exercises => const ExerciseLibraryTab(),
                    _WorkoutsHubTab.muscleMap => const MuscleMapTab(),
                    _WorkoutsHubTab.oneRm => const OneRmCalculatorTab(),
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentedTabButton extends StatelessWidget {
  const _SegmentedTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IronTactile(
      pressedScale: 0.965,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (!selected) {
              SoundService.instance.playTap();
            }
            onTap();
          },
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.kiwiLime : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: selected
                      ? AppColors.nearBlack
                      : AppColors.secondaryGray,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ActiveSessionResumeBanner extends StatefulWidget {
  const _ActiveSessionResumeBanner({
    required this.session,
    required this.strings,
    required this.onResumeTap,
  });

  final ActiveWorkoutSession session;
  final AppStrings strings;
  final VoidCallback onResumeTap;

  @override
  State<_ActiveSessionResumeBanner> createState() =>
      _ActiveSessionResumeBannerState();
}

class _ActiveSessionResumeBannerState
    extends State<_ActiveSessionResumeBanner> {
  Timer? _ticker;
  DateTime _nowUtc = DateTime.now().toUtc();

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _ActiveSessionResumeBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.isRunning != widget.session.isRunning) {
      _syncTicker();
    }
  }

  void _syncTicker() {
    _ticker?.cancel();
    _ticker = null;
    if (widget.session.isRunning) {
      _nowUtc = DateTime.now().toUtc();
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _nowUtc = DateTime.now().toUtc());
      });
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  static String _formatDuration(Duration d) {
    final total = d.inSeconds < 0 ? 0 : d.inSeconds;
    final hours = total ~/ 3600;
    final minutes = (total % 3600) ~/ 60;
    final seconds = total % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final strings = widget.strings;
    final isRunning = session.isRunning;
    final isPaused = session.isPaused;
    final elapsed = _formatDuration(session.activeElapsedAt(_nowUtc));
    final accent = isRunning ? AppColors.kiwiLime : AppColors.electricBlue;
    final textTheme = Theme.of(context).textTheme;

    return IronCard(
      onTap: widget.onResumeTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      borderColor: accent.withValues(alpha: 0.55),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: accent.withValues(alpha: 0.45)),
            ),
            child: Icon(
              isPaused ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: accent,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isRunning
                      ? strings.activeSessionBannerTitle
                      : (isPaused
                            ? strings.activeSessionPausedBannerTitle
                            : strings.activeSessionReadyBannerTitle),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelLarge?.copyWith(
                    color: AppColors.offWhite,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        elapsed,
                        style: textTheme.labelSmall?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '• ${session.completedSetsCount}/${session.totalSetsCount} ${strings.setsCount(session.totalSetsCount)}',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.secondaryGray,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            strings.resumeActiveSessionCta,
            style: textTheme.labelMedium?.copyWith(
              color: accent,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
