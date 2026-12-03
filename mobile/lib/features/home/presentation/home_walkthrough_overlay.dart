import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/iron_glow.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_logo.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../auth/application/auth_provider.dart';
import '../application/home_tour_provider.dart';

class _TourStepSpec {
  const _TourStepSpec({
    required this.icon,
    required this.title,
    required this.description,
    this.primaryKey,
    this.secondaryKey,
    this.pointToSecondary = false,
  });

  final IconData icon;
  final String title;
  final String description;
  final GlobalKey? primaryKey;
  final GlobalKey? secondaryKey;
  final bool pointToSecondary;
}

/// Global interactive post-login guided walkthrough overlay.
///
/// Renders above [MaterialApp.router]'s navigator so transitions across
/// `MainShell` tabs (`/home`, `/workouts`, `/nutrition`, `/progress`, `/coach`)
/// and `/profile` stay smooth, directional arrows adapt automatically to LTR
/// and RTL layouts, and cards never clip or overflow.
class AppWalkthroughOverlay extends ConsumerStatefulWidget {
  const AppWalkthroughOverlay({super.key});

  @override
  ConsumerState<AppWalkthroughOverlay> createState() =>
      _AppWalkthroughOverlayState();
}

class _AppWalkthroughOverlayState extends ConsumerState<AppWalkthroughOverlay>
    with WidgetsBindingObserver {
  final GlobalKey _overlayKey = GlobalKey();
  Rect? _primaryRect;
  Rect? _secondaryRect;
  Timer? _retryTimerShort;
  Timer? _retryTimerTransition;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cancelTimers();
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    _scheduleMeasurement(includeTransitionRetry: false);
  }

  void _cancelTimers() {
    _retryTimerShort?.cancel();
    _retryTimerShort = null;
    _retryTimerTransition?.cancel();
    _retryTimerTransition = null;
  }

  void _scheduleMeasurement({bool includeTransitionRetry = true}) {
    _cancelTimers();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _measureTargets();
    });
    if (includeTransitionRetry) {
      _retryTimerShort = Timer(const Duration(milliseconds: 90), () {
        if (mounted) _measureTargets();
      });
      _retryTimerTransition = Timer(const Duration(milliseconds: 340), () {
        if (mounted) _measureTargets();
      });
    }
  }

  Rect? _measureKey(GlobalKey? key, RenderBox overlayBox) {
    if (key == null) return null;
    final ctx = key.currentContext;
    if (ctx == null || !ctx.mounted) return null;

    var isOffstage = false;
    ctx.visitAncestorElements((element) {
      final widget = element.widget;
      if (widget is Offstage && widget.offstage) {
        isOffstage = true;
        return false;
      }
      return true;
    });
    if (isOffstage) return null;

    final renderObj = ctx.findRenderObject();
    if (renderObj is! RenderBox || !renderObj.attached || !renderObj.hasSize) {
      return null;
    }
    final offset = renderObj.localToGlobal(Offset.zero, ancestor: overlayBox);
    final rect = offset & renderObj.size;
    if (rect.isEmpty) return null;
    return rect.inflate(5);
  }

  _TourStepSpec _specForStep(
    int stepIndex,
    AppStrings strings,
    WalkthroughTargets targets,
  ) {
    return switch (stepIndex) {
      0 => _TourStepSpec(
        icon: Icons.bolt_rounded,
        title: strings.tourWelcomeTitle,
        description: strings.tourWelcomeSubtitle,
      ),
      1 => _TourStepSpec(
        icon: Icons.fitness_center_rounded,
        title: strings.tourWorkoutsTitle,
        description: strings.tourWorkoutsBody,
        primaryKey: targets.workoutsNavKey,
        secondaryKey: targets.workoutsAreaKey,
      ),
      2 => _TourStepSpec(
        icon: Icons.restaurant_rounded,
        title: strings.tourNutritionTitle,
        description: strings.tourNutritionBody,
        primaryKey: targets.nutritionNavKey,
        secondaryKey: targets.nutritionAreaKey,
      ),
      3 => _TourStepSpec(
        icon: Icons.analytics_rounded,
        title: strings.tourProgressTitle,
        description: strings.tourProgressBody,
        primaryKey: targets.progressNavKey,
        secondaryKey: targets.progressAreaKey,
      ),
      4 => _TourStepSpec(
        icon: Icons.auto_awesome_rounded,
        title: strings.tourCoachTitle,
        description: strings.tourCoachBody,
        primaryKey: targets.coachNavKey,
        secondaryKey: targets.coachAreaKey,
      ),
      _ => _TourStepSpec(
        icon: Icons.manage_accounts_rounded,
        title: strings.tourProfileTitle,
        description: strings.tourProfileBody,
        primaryKey: targets.profileSettingsIconKey,
        secondaryKey: targets.profileHeaderCardKey,
        pointToSecondary: true,
      ),
    };
  }

  void _measureTargets() {
    final tourState = ref.read(homeTourProvider);
    if (!tourState.isVisible) {
      if (_primaryRect != null || _secondaryRect != null) {
        setState(() {
          _primaryRect = null;
          _secondaryRect = null;
        });
      }
      return;
    }

    final overlayObj = _overlayKey.currentContext?.findRenderObject();
    if (overlayObj is! RenderBox || !overlayObj.hasSize) return;

    final strings = AppStrings.forLocale(ref.read(localeProvider));
    final targets = ref.read(walkthroughTargetsProvider);
    final spec = _specForStep(tourState.stepIndex, strings, targets);

    final nextPrimary = _measureKey(spec.primaryKey, overlayObj);
    final nextSecondary = _measureKey(spec.secondaryKey, overlayObj);

    if (nextPrimary != _primaryRect || nextSecondary != _secondaryRect) {
      setState(() {
        _primaryRect = nextPrimary;
        _secondaryRect = nextSecondary;
      });
    }
  }

  void _navigateForStep(int stepIndex) {
    final router = ref.read(routerProvider);
    final currentPath = router.routerDelegate.currentConfiguration.uri.path;
    switch (stepIndex) {
      case 0:
        if (currentPath != AppRoutes.home) {
          router.go(AppRoutes.home);
        }
      case 1:
        router.go(AppRoutes.workouts);
      case 2:
        router.go(AppRoutes.nutrition);
      case 3:
        router.go(AppRoutes.progress);
      case 4:
        router.go(AppRoutes.coach);
      case 5:
        if (currentPath != AppRoutes.profile) {
          router.push(AppRoutes.profile);
        }
    }
  }

  Future<void> _goNext() async {
    if (_isBusy) return;
    final tourState = ref.read(homeTourProvider);
    if (tourState.isLastStep) {
      await _finish();
      return;
    }
    SoundService.instance.playTap();
    final nextIndex = tourState.stepIndex + 1;
    _navigateForStep(nextIndex);
    await ref.read(homeTourProvider.notifier).nextStep();
    if (mounted) _scheduleMeasurement();
  }

  void _goPrevious() {
    if (_isBusy) return;
    final tourState = ref.read(homeTourProvider);
    if (tourState.stepIndex <= 0) return;
    SoundService.instance.playTap();
    final prevIndex = tourState.stepIndex - 1;
    _navigateForStep(prevIndex);
    ref.read(homeTourProvider.notifier).previousStep();
    if (mounted) _scheduleMeasurement();
  }

  Future<void> _skipAll() async {
    if (_isBusy) return;
    _isBusy = true;
    try {
      SoundService.instance.playTap();
      await ref.read(homeTourProvider.notifier).completeTour();
      final router = ref.read(routerProvider);
      if (router.routerDelegate.currentConfiguration.uri.path !=
          AppRoutes.home) {
        router.go(AppRoutes.home);
      }
    } finally {
      _isBusy = false;
    }
  }

  Future<void> _finish() async {
    if (_isBusy) return;
    _isBusy = true;
    try {
      SoundService.instance.playSuccess();
      await ref.read(homeTourProvider.notifier).completeTour();
      final router = ref.read(routerProvider);
      if (router.routerDelegate.currentConfiguration.uri.path !=
          AppRoutes.home) {
        router.go(AppRoutes.home);
      }
    } finally {
      _isBusy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tourState = ref.watch(homeTourProvider);
    final authStatus = ref.watch(authProvider.select((s) => s.status));
    final canDisplay =
        tourState.isVisible &&
        (authStatus == AuthStatus.authenticated ||
            authStatus == AuthStatus.guest);

    ref.listen<HomeTourState>(homeTourProvider, (previous, next) {
      if (!next.isVisible) {
        _cancelTimers();
        if (_primaryRect != null || _secondaryRect != null) {
          setState(() {
            _primaryRect = null;
            _secondaryRect = null;
          });
        }
        return;
      }
      if (previous == null ||
          !previous.isVisible ||
          previous.stepIndex != next.stepIndex) {
        _scheduleMeasurement();
      }
    });

    if (!canDisplay) {
      return const SizedBox.shrink();
    }

    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final targets = ref.read(walkthroughTargetsProvider);
    final spec = _specForStep(tourState.stepIndex, strings, targets);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (tourState.stepIndex > 0) {
          _goPrevious();
        } else {
          _skipAll();
        }
      },
      child: Positioned.fill(
        key: _overlayKey,
        child: Material(
          type: MaterialType.transparency,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = Size(constraints.maxWidth, constraints.maxHeight);
              final padding = MediaQuery.paddingOf(context);

              if (tourState.isWelcomeStep) {
                return _buildWelcomeOverlay(
                  context: context,
                  size: size,
                  padding: padding,
                  strings: strings,
                );
              }

              return _buildGuidedStepOverlay(
                context: context,
                size: size,
                padding: padding,
                tourState: tourState,
                spec: spec,
                strings: strings,
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildWelcomeOverlay({
    required BuildContext context,
    required Size size,
    required EdgeInsets padding,
    required AppStrings strings,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final horizontalMargin = math.min(20.0, size.width * 0.05);
    final maxWidth = math.min(430.0, math.max(240.0, size.width - horizontalMargin * 2));
    final maxHeight = math.max(
      240.0,
      size.height - padding.top - padding.bottom - 32,
    );

    final previewChips = <({IconData icon, String label})>[
      (icon: Icons.fitness_center_rounded, label: strings.navWorkouts),
      (icon: Icons.restaurant_rounded, label: strings.navNutrition),
      (icon: Icons.analytics_rounded, label: strings.navProgress),
      (icon: Icons.auto_awesome_rounded, label: strings.navAiCoach),
      (icon: Icons.person_outline_rounded, label: strings.navProfile),
    ];

    return Stack(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {},
          child: ColoredBox(
            color: AppColors.nearBlack.withValues(alpha: 0.82),
            child: const SizedBox.expand(),
          ),
        ),
        SafeArea(
          child: Center(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalMargin,
                vertical: 16,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: maxWidth,
                  maxHeight: maxHeight,
                ),
                child: Container(
                  key: const ValueKey<String>('walkthrough_welcome_card'),
                  decoration: BoxDecoration(
                    color: AppColors.charcoal,
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(
                      color: AppColors.kiwiLime.withValues(alpha: 0.65),
                      width: 1.4,
                    ),
                    boxShadow: [
                      ...IronGlow.custom(
                        opacity: 0.20,
                        blurRadius: 28,
                        spreadRadius: 0,
                        offset: const Offset(0, 4),
                      ),
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.65),
                        blurRadius: 26,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(25),
                    child: Stack(
                      children: [
                        PositionedDirectional(
                          top: -56,
                          start: -44,
                          width: 176,
                          height: 176,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    AppColors.kiwiLime.withValues(alpha: 0.16),
                                    AppColors.kiwiLime.withValues(alpha: 0.04),
                                    Colors.transparent,
                                  ],
                                  stops: const [0.0, 0.55, 1.0],
                                ),
                              ),
                            ),
                          ),
                        ),
                        SingleChildScrollView(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const IronLogo(size: 48, showGlow: true),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Align(
                                      alignment: AlignmentDirectional.centerStart,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 11,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.nearBlack,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          border: Border.all(
                                            color: AppColors.kiwiLime.withValues(
                                              alpha: 0.48,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          strings.tourWelcomeBadge,
                                          style: textTheme.labelSmall?.copyWith(
                                            color: AppColors.kiwiLime,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                strings.tourWelcomeTitle,
                                style: textTheme.titleLarge?.copyWith(
                                  color: AppColors.offWhite,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                strings.tourWelcomeSubtitle,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: AppColors.offWhite.withValues(
                                    alpha: 0.88,
                                  ),
                                  height: 1.45,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final item in previewChips)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.nearBlack,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: AppColors.subtleBorder,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            item.icon,
                                            size: 14,
                                            color: AppColors.kiwiLime,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            item.label,
                                            style: textTheme.labelSmall
                                                ?.copyWith(
                                                  color: AppColors.offWhite,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Text(
                                strings.tourWelcomeHint,
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.secondaryGray,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 20),
                              Row(
                                children: [
                                  Expanded(
                                    child: IronButton(
                                      key: const ValueKey<String>(
                                        'walkthrough_skip_all_btn',
                                      ),
                                      label: strings.tourSkipAll,
                                      variant: IronButtonVariant.secondary,
                                      height: 46,
                                      onPressed: _skipAll,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: IronButton(
                                      key: const ValueKey<String>(
                                        'walkthrough_next_btn',
                                      ),
                                      label: strings.next,
                                      icon: Icons.arrow_forward_rounded,
                                      height: 46,
                                      onPressed: _goNext,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGuidedStepOverlay({
    required BuildContext context,
    required Size size,
    required EdgeInsets padding,
    required HomeTourState tourState,
    required _TourStepSpec spec,
    required AppStrings strings,
  }) {
    final textTheme = Theme.of(context).textTheme;
    const double horizontalMargin = 16;
    const double arrowGap = 38;

    final Rect? arrowTarget = spec.pointToSecondary
        ? (_secondaryRect ?? _primaryRect)
        : _primaryRect;
    final Rect? extraHighlight = spec.pointToSecondary
        ? _primaryRect
        : _secondaryRect;

    final double cardMaxWidth = math.min(
      420,
      math.max(240, size.width - horizontalMargin * 2),
    );
    final double cardLeft = ((size.width - cardMaxWidth) / 2).clamp(
      horizontalMargin,
      size.width - horizontalMargin,
    );
    final double cardRight = cardLeft + cardMaxWidth;

    final bool placeBelow =
        arrowTarget == null || arrowTarget.center.dy < size.height * 0.45;

    final double safeTop = padding.top + 12;
    final double safeBottom = padding.bottom + 12;

    double? cardTop;
    double? cardBottom;
    double maxCardHeight;

    if (arrowTarget == null) {
      cardTop = (size.height * 0.25).clamp(
        safeTop,
        math.max(safeTop, size.height - 260 - safeBottom),
      );
      maxCardHeight = math.max(180, size.height - cardTop - safeBottom);
    } else if (placeBelow) {
      final proposedTop = (arrowTarget.bottom + arrowGap).clamp(
        safeTop,
        math.max(safeTop, size.height - 200 - safeBottom),
      );
      cardTop = proposedTop.toDouble();
      maxCardHeight = math.max(170, size.height - proposedTop - safeBottom);
    } else {
      final proposedBottom = (size.height - arrowTarget.top + arrowGap).clamp(
        safeBottom,
        math.max(safeBottom, size.height - 200 - safeTop),
      );
      cardBottom = proposedBottom.toDouble();
      maxCardHeight = math.max(170, size.height - proposedBottom - safeTop);
    }

    // Only display the secondary highlight if it does not collide with the card.
    Rect? visibleExtraHighlight = extraHighlight;
    if (visibleExtraHighlight != null) {
      final cardTopEdge = cardTop ?? (size.height - cardBottom! - 260);
      final cardBottomEdge = cardBottom != null
          ? (size.height - cardBottom)
          : (cardTop! + 260);
      final overlapsCard =
          visibleExtraHighlight.bottom > cardTopEdge - 8 &&
          visibleExtraHighlight.top < cardBottomEdge + 8;
      if (overlapsCard && maxCardHeight < 260) {
        visibleExtraHighlight = null;
      }
    }

    Offset? arrowStart;
    Offset? arrowEnd;
    if (arrowTarget != null) {
      final clampedTargetX = arrowTarget.center.dx.clamp(16.0, size.width - 16.0);
      final anchorX = arrowTarget.center.dx.clamp(
        cardLeft + 26.0,
        cardRight - 26.0,
      );
      if (placeBelow && cardTop != null) {
        arrowStart = Offset(anchorX, cardTop);
        arrowEnd = Offset(
          clampedTargetX,
          (arrowTarget.bottom + 4).clamp(12.0, cardTop - 6),
        );
      } else if (!placeBelow && cardBottom != null) {
        final cardEdgeY = size.height - cardBottom;
        arrowStart = Offset(anchorX, cardEdgeY);
        arrowEnd = Offset(
          clampedTargetX,
          (arrowTarget.top - 4).clamp(cardEdgeY + 6, size.height - 12.0),
        );
      }
    }

    final tooltipCard = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: cardMaxWidth,
        maxHeight: maxCardHeight,
      ),
      child: Container(
        key: ValueKey<String>('walkthrough_step_card_${tourState.stepIndex}'),
        decoration: BoxDecoration(
          color: AppColors.charcoalElevated,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: AppColors.kiwiLime.withValues(alpha: 0.72),
            width: 1.5,
          ),
          boxShadow: [
            ...IronGlow.custom(
              opacity: 0.16,
              blurRadius: 24,
              spreadRadius: -2,
              offset: const Offset(0, 4),
            ),
            BoxShadow(
              color: AppColors.nearBlack.withValues(alpha: 0.72),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(21),
          child: Stack(
            children: [
              PositionedDirectional(
                top: -48,
                start: -40,
                width: 150,
                height: 150,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          AppColors.kiwiLime.withValues(alpha: 0.14),
                          AppColors.kiwiLime.withValues(alpha: 0.03),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.55, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
              SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: AppColors.kiwiLime.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: AppColors.kiwiLime.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Icon(
                            spec.icon,
                            size: 18,
                            color: AppColors.kiwiLime,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            spec.title,
                            style: textTheme.titleSmall?.copyWith(
                              color: AppColors.offWhite,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.nearBlack,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: AppColors.subtleBorder),
                          ),
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              strings.tourStepCounter(
                                tourState.featureStepNumber,
                                HomeTourState.totalFeatureSteps,
                              ),
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.kiwiLime,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      spec.description,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.offWhite.withValues(alpha: 0.92),
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        for (
                          var i = 1;
                          i <= HomeTourState.totalFeatureSteps;
                          i++
                        ) ...[
                          if (i > 1) const SizedBox(width: 5),
                          Expanded(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              height: 3.5,
                              decoration: BoxDecoration(
                                color: i == tourState.featureStepNumber
                                    ? AppColors.kiwiLime
                                    : i < tourState.featureStepNumber
                                    ? AppColors.kiwiLime.withValues(alpha: 0.42)
                                    : AppColors.subtleBorder,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        IronTactile(
                          pressedScale: 0.95,
                          child: TextButton(
                            key: const ValueKey<String>(
                              'walkthrough_skip_all_btn',
                            ),
                            onPressed: _skipAll,
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.secondaryGray,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text(strings.tourSkipAll),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IronButton(
                              key: const ValueKey<String>(
                                'walkthrough_prev_btn',
                              ),
                              label: strings.tourPrevious,
                              variant: IronButtonVariant.secondary,
                              height: 38,
                              onPressed: _goPrevious,
                            ),
                            const SizedBox(width: 8),
                            IronButton(
                              key: const ValueKey<String>(
                                'walkthrough_next_btn',
                              ),
                              label: tourState.isLastStep
                                  ? strings.tourDone
                                  : strings.next,
                              icon: tourState.isLastStep
                                  ? Icons.check_rounded
                                  : Icons.arrow_forward_rounded,
                              height: 38,
                              onPressed: _goNext,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Stack(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {},
          child: CustomPaint(
            size: size,
            painter: _SpotlightScrimPainter(
              primaryRect: arrowTarget,
              secondaryRect: visibleExtraHighlight,
            ),
          ),
        ),
        if (arrowStart != null && arrowEnd != null)
          IgnorePointer(
            child: CustomPaint(
              size: size,
              painter: _CurvedDirectionalArrowPainter(
                start: arrowStart,
                end: arrowEnd,
              ),
            ),
          ),
        Positioned(
          left: horizontalMargin,
          right: horizontalMargin,
          top: cardTop,
          bottom: cardBottom,
          child: Center(
            heightFactor: 1,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              switchInCurve: Curves.easeOutCubic,
              child: KeyedSubtree(
                key: ValueKey<int>(tourState.stepIndex),
                child: tooltipCard,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SpotlightScrimPainter extends CustomPainter {
  const _SpotlightScrimPainter({
    required this.primaryRect,
    this.secondaryRect,
  });

  final Rect? primaryRect;
  final Rect? secondaryRect;

  @override
  void paint(Canvas canvas, Size size) {
    final fullRect = Offset.zero & size;
    final scrimPaint = Paint()
      ..color = AppColors.nearBlack.withValues(alpha: 0.78)
      ..style = PaintingStyle.fill;

    if (primaryRect == null && secondaryRect == null) {
      canvas.drawRect(fullRect, scrimPaint);
      return;
    }

    final cutoutPath = Path();
    RRect? primaryCutout;
    RRect? secondaryCutout;

    if (primaryRect != null) {
      primaryCutout = RRect.fromRectAndRadius(
        primaryRect!,
        const Radius.circular(22),
      );
      cutoutPath.addRRect(primaryCutout);
    }
    if (secondaryRect != null) {
      secondaryCutout = RRect.fromRectAndRadius(
        secondaryRect!,
        const Radius.circular(20),
      );
      cutoutPath.addRRect(secondaryCutout);
    }

    final scrimPath = Path.combine(
      PathOperation.difference,
      Path()..addRect(fullRect),
      cutoutPath,
    );
    canvas.drawPath(scrimPath, scrimPaint);

    if (secondaryCutout != null) {
      final secondaryBorder = Paint()
        ..color = AppColors.kiwiLime.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      canvas.drawRRect(secondaryCutout, secondaryBorder);
    }

    if (primaryCutout != null) {
      final glowPaint = Paint()
        ..color = AppColors.kiwiLime.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawRRect(primaryCutout, glowPaint);

      final primaryBorder = Paint()
        ..color = AppColors.kiwiLime
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2;
      canvas.drawRRect(primaryCutout, primaryBorder);
    }
  }

  @override
  bool shouldRepaint(covariant _SpotlightScrimPainter oldDelegate) {
    return oldDelegate.primaryRect != primaryRect ||
        oldDelegate.secondaryRect != secondaryRect;
  }
}

class _CurvedDirectionalArrowPainter extends CustomPainter {
  const _CurvedDirectionalArrowPainter({
    required this.start,
    required this.end,
  });

  final Offset start;
  final Offset end;

  @override
  void paint(Canvas canvas, Size size) {
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
   final dist = math.sqrt(dx * dx + dy * dy);
    if (dist < 6) return;

    // Gentle S-like quadratic bend that collapses to a straight line when aligned.
    final control = Offset(
      start.dx + dx * 0.25,
      start.dy + dy * 0.65,
    );

    final shaftPath = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);

    final glowPaint = Paint()
      ..color = AppColors.kiwiLime.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawPath(shaftPath, glowPaint);

    final strokePaint = Paint()
      ..color = AppColors.kiwiLime
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(shaftPath, strokePaint);

    // Compute final tangent angle at t = 1 for the quadratic Bezier:
    // tangent(1) = 2 * (end - control)
    final tangentX = end.dx - control.dx;
    final tangentY = end.dy - control.dy;
    final angle = (tangentX == 0 && tangentY == 0)
        ? math.atan2(dy, dx)
        : math.atan2(tangentY, tangentX);

    const double headLength = 11;
    const double headSpread = 0.52;
    final p1 = Offset(
      end.dx - headLength * math.cos(angle - headSpread),
      end.dy - headLength * math.sin(angle - headSpread),
    );
    final p2 = Offset(
      end.dx - headLength * math.cos(angle + headSpread),
      end.dy - headLength * math.sin(angle + headSpread),
    );

    final headPath = Path()
      ..moveTo(end.dx, end.dy)
      ..lineTo(p1.dx, p1.dy)
      ..lineTo(p2.dx, p2.dy)
      ..close();

    final fillPaint = Paint()
      ..color = AppColors.kiwiLime
      ..style = PaintingStyle.fill;
    canvas.drawPath(headPath, fillPaint);

    // Subtle anchor dot on the tooltip card edge.
    canvas.drawCircle(start, 3.5, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _CurvedDirectionalArrowPainter oldDelegate) {
    return oldDelegate.start != start || oldDelegate.end != end;
  }
}
