import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/iron_glow.dart';
import '../../../core/widgets/iron_coach_robot_icon.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../home/application/home_tour_provider.dart';

/// Main 5-tab floating curved capsule navigation shell for authenticated users.
class MainShell extends ConsumerWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final currentIndex = navigationShell.currentIndex;
    final targets = ref.read(walkthroughTargetsProvider);

    final destinations =
        <({String label, Widget icon, Widget activeIcon, GlobalKey? targetKey})>[
      (
        label: strings.navHome,
        targetKey: null,
        icon: const Icon(
          Icons.home_outlined,
          size: 22,
          color: AppColors.secondaryGray,
        ),
        activeIcon: const Icon(
          Icons.home_rounded,
          size: 22,
          color: AppColors.kiwiLime,
        ),
      ),
      (
        label: strings.navWorkouts,
        targetKey: targets.workoutsNavKey,
        icon: const Icon(
          Icons.fitness_center_outlined,
          size: 22,
          color: AppColors.secondaryGray,
        ),
        activeIcon: const Icon(
          Icons.fitness_center_rounded,
          size: 22,
          color: AppColors.kiwiLime,
        ),
      ),
      (
        label: strings.navNutrition,
        targetKey: targets.nutritionNavKey,
        icon: const Icon(
          Icons.restaurant_outlined,
          size: 22,
          color: AppColors.secondaryGray,
        ),
        activeIcon: const Icon(
          Icons.restaurant_rounded,
          size: 22,
          color: AppColors.kiwiLime,
        ),
      ),
      (
        label: strings.navProgress,
        targetKey: targets.progressNavKey,
        icon: const Icon(
          Icons.analytics_outlined,
          size: 22,
          color: AppColors.secondaryGray,
        ),
        activeIcon: const Icon(
          Icons.analytics_rounded,
          size: 22,
          color: AppColors.kiwiLime,
        ),
      ),
      (
        label: strings.navAiCoach,
        targetKey: targets.coachNavKey,
        icon: const IronCoachRobotIcon(
          size: 22,
          active: false,
          showGlow: false,
        ),
        activeIcon: const IronCoachRobotIcon(size: 22, active: true),
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.nearBlack,
      body: navigationShell,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Container(
            key: const ValueKey<String>('floating_nav_capsule'),
            constraints: const BoxConstraints(minHeight: 68),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.charcoal.withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: AppColors.offWhite.withValues(alpha: 0.08),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.48),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: AppColors.nearBlack.withValues(alpha: 0.7),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                for (var index = 0; index < destinations.length; index++)
                  Expanded(
                    child: _FloatingNavItem(
                      key: destinations[index].targetKey,
                      label: destinations[index].label,
                      icon: currentIndex == index
                          ? destinations[index].activeIcon
                          : destinations[index].icon,
                      selected: currentIndex == index,
                      onTap: () {
                        if (index != currentIndex) {
                          SoundService.instance.playTap();
                        }
                        navigationShell.goBranch(
                          index,
                          initialLocation: index == currentIndex,
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingNavItem extends StatelessWidget {
  const _FloatingNavItem({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Widget icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return IronTactile(
      pressedScale: 0.94,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          splashColor: AppColors.kiwiLime.withValues(alpha: 0.1),
          highlightColor: AppColors.kiwiLime.withValues(alpha: 0.05),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 54),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.kiwiLime.withValues(alpha: 0.14)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(24),
              boxShadow: selected ? IronGlow.navPill : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                icon,
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: textTheme.labelSmall?.copyWith(
                      color: selected
                          ? AppColors.kiwiLime
                          : AppColors.secondaryGray,
                      fontSize: 10.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      height: 1.15,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
