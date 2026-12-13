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

/// Main five-tab navigation shell with an expanding selected tab.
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
        <
          ({String label, Widget icon, Widget activeIcon, GlobalKey? targetKey})
        >[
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
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: Center(
            heightFactor: 1,
            child: Container(
              key: const ValueKey<String>('floating_nav_capsule'),
              constraints: const BoxConstraints(minHeight: 68, maxWidth: 416),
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
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final iconWidth = (width / 7).clamp(48.0, 56.0);
                  final extraWidth = (width - iconWidth * destinations.length)
                      .clamp(0.0, double.infinity);
                  return Row(
                    children: [
                      for (var index = 0; index < destinations.length; index++)
                        _FloatingNavItem(
                          key: destinations[index].targetKey,
                          label: destinations[index].label,
                          icon: currentIndex == index
                              ? destinations[index].activeIcon
                              : destinations[index].icon,
                          selected: currentIndex == index,
                          iconWidth: iconWidth,
                          extraWidth: extraWidth,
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
                    ],
                  );
                },
              ),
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
    required this.iconWidth,
    required this.extraWidth,
    required this.onTap,
  });

  final String label;
  final Widget icon;
  final bool selected;
  final double iconWidth;
  final double extraWidth;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(27);
    final caption = FittedBox(
      fit: BoxFit.scaleDown,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 6),
        child: Text(
          label,
          maxLines: 1,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: AppColors.kiwiLime,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            height: 1.15,
          ),
        ),
      ),
    );

    return TweenAnimationBuilder<double>(
      tween: Tween(end: selected ? 1.0 : 0.0),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      builder: (context, expansion, _) {
        final content = SizedBox(
          height: 54,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                icon,
                if (expansion > 0)
                  Flexible(
                    child: ClipRect(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        widthFactor: expansion,
                        child: Opacity(opacity: expansion, child: caption),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );

        return Expanded(
          flex: (iconWidth + extraWidth * expansion).round(),
          child: Semantics(
            container: true,
            label: label,
            button: true,
            selected: selected,
            child: Tooltip(
              message: label,
              excludeFromSemantics: true,
              child: IronTactile(
                pressedScale: 0.94,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.kiwiLime.withValues(
                      alpha: 0.2 * expansion,
                    ),
                    borderRadius: radius,
                    boxShadow: BoxShadow.lerpList(
                      null,
                      IronGlow.navPill,
                      expansion,
                    ),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      onTap: onTap,
                      borderRadius: radius,
                      splashColor: AppColors.kiwiLime.withValues(alpha: 0.1),
                      highlightColor: AppColors.kiwiLime.withValues(
                        alpha: 0.05,
                      ),
                      child: ExcludeSemantics(child: content),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
