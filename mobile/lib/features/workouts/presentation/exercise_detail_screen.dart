import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/guest_auth_gate.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_loader.dart';
import '../../../data/models/exercise.dart';
import '../../../data/models/stats.dart';
import '../../../data/repositories/local_settings_repository.dart';
import '../../auth/application/auth_provider.dart';
import '../../settings/application/settings_provider.dart';
import '../application/exercise_favorites_provider.dart';
import '../application/workouts_providers.dart';
import 'workout_widgets.dart';
import 'ates_recommendations_screen.dart';

/// Exercise Detail screen (`/workouts/exercise/:id`) showing image carousel,
/// muscles/equipment metadata, 1RM progress chart, instructions, and log CTA.
class ExerciseDetailScreen extends ConsumerWidget {
  const ExerciseDetailScreen({super.key, required this.exerciseId});

  final int exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final displayMode = ref.watch(
      settingsProvider.select((s) => s.exerciseDisplayMode),
    );
    final metaStrings = displayMode == ExerciseDisplayMode.englishOnly
        ? AppStrings.forLocale(const Locale('en'))
        : strings;
    final detailAsync = ref.watch(exerciseDetailProvider(exerciseId));
    final progressAsync = ref.watch(exerciseProgressProvider(exerciseId));
    final isGuest = ref.watch(authProvider.select((s) => s.isGuest));
    final isFavorite = ref.watch(
      favoriteExerciseIdsProvider.select((ids) => ids.contains(exerciseId)),
    );
    final loadedDetail = detailAsync.valueOrNull;

    return Scaffold(
      backgroundColor: AppColors.nearBlack,
      appBar: AppBar(
        title: Text(strings.exerciseDetailsTitle),
        actions: [
          if (loadedDetail != null && !isGuest)
            IconButton(
              tooltip: strings.isArabic
                  ? 'توصيات التدريب'
                  : 'Training recommendations',
              icon: const Icon(Icons.insights_rounded),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      AtesRecommendationsScreen(exercise: loadedDetail),
                ),
              ),
            ),
          if (loadedDetail != null)
            IconButton(
              key: ValueKey<String>('exercise_detail_fav_btn_$exerciseId'),
              tooltip: strings.toggleFavoriteTooltip,
              icon: Icon(
                isFavorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
              ),
              color: isFavorite ? AppColors.kiwiLime : AppColors.offWhite,
              onPressed: () async {
                HapticFeedback.selectionClick();
                final nowFav = await ref
                    .read(exerciseFavoritesProvider.notifier)
                    .toggleFavoriteDetail(loadedDetail);
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(
                          nowFav
                              ? strings.addedToFavoritesMessage
                              : strings.removedFromFavoritesMessage,
                        ),
                      ),
                    );
                }
              },
            ),
        ],
      ),
      body: detailAsync.when(
        loading: () => IronLoader(message: strings.loading),
        error: (error, _) {
          final message = error is ApiException
              ? error.localizedMessage(strings)
              : strings.errorForStatus(null);
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                IronErrorBanner(message: message),
                const SizedBox(height: 14),
                IronButton(
                  label: strings.retry,
                  icon: Icons.refresh_rounded,
                  variant: IronButtonVariant.secondary,
                  expanded: true,
                  onPressed: () =>
                      ref.invalidate(exerciseDetailProvider(exerciseId)),
                ),
              ],
            ),
          );
        },
        data: (detail) => _ExerciseDetailBody(
          detail: detail,
          progressAsync: progressAsync,
          strings: strings,
          metaStrings: metaStrings,
        ),
      ),
      bottomNavigationBar: detailAsync.maybeWhen(
        data: (detail) => Container(
          decoration: const BoxDecoration(
            color: AppColors.charcoal,
            border: Border(
              top: BorderSide(color: AppColors.subtleBorder, width: 1),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: IronButton(
                label: strings.logWithThisExerciseCta,
                icon: Icons.add_rounded,
                expanded: true,
                onPressed: isGuest
                    ? () => showGuestAuthGateModal(context, ref)
                    : () => context.push(
                        AppRoutes.logWorkoutPath(exerciseId: detail.id),
                        extra: detail,
                      ),
              ),
            ),
          ),
        ),
        orElse: () => null,
      ),
    );
  }
}

class _ExerciseDetailBody extends StatelessWidget {
  const _ExerciseDetailBody({
    required this.detail,
    required this.progressAsync,
    required this.strings,
    required this.metaStrings,
  });

  final ExerciseDetail detail;
  final AsyncValue<List<OneRMPoint>> progressAsync;
  final AppStrings strings;
  final AppStrings metaStrings;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final useArabicSteps = detail.hasLocalizedInstructions(metaStrings.isArabic);
    final instructions = useArabicSteps ? detail.instructionsAr : detail.instructions;
    final primaryMuscles = detail.primaryMuscles.isNotEmpty
        ? detail.primaryMuscles
        : <String>[detail.muscleGroup];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ExerciseImageCarousel(imageUrls: detail.imageUrls),
          const SizedBox(height: 18),
          Directionality(
            textDirection: metaStrings.isArabic && detail.nameAr != null
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: Text(
              detail.localizedName(metaStrings.isArabic),
              textAlign: TextAlign.start,
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (detail.equipment != null &&
                  detail.equipment!.trim().isNotEmpty)
                IronMetaPill(
                  label: metaStrings.translateEquipment(detail.equipment),
                  icon: Icons.fitness_center_rounded,
                ),
              if (detail.level != null && detail.level!.trim().isNotEmpty)
                IronMetaPill(
                  label: metaStrings.translateLevel(detail.level),
                  accentColor: AppColors.electricBlue,
                ),
              if (detail.category != null && detail.category!.trim().isNotEmpty)
                IronMetaPill(
                  label: metaStrings.translateCategory(detail.category),
                ),
            ],
          ),
          const SizedBox(height: 16),
          IronCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.primaryMusclesLabel,
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.secondaryGray,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final muscle in primaryMuscles)
                      IronMetaPill(
                        label: metaStrings.translateMuscle(muscle),
                        accentColor: AppColors.kiwiLime,
                      ),
                  ],
                ),
                if (detail.secondaryMuscles.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    strings.secondaryMusclesLabel,
                    style: textTheme.labelMedium?.copyWith(
                      color: AppColors.secondaryGray,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final muscle in detail.secondaryMuscles)
                        IronMetaPill(
                          label: metaStrings.translateMuscle(muscle),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          progressAsync.maybeWhen(
            data: (points) {
              if (points.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 14),
                child: _OneRmProgressCard(points: points, strings: strings),
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
          const SizedBox(height: 14),
          IronCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings.instructionsLabel,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                if (instructions.isEmpty)
                  Text(
                    strings.noInstructionsAvailable,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.secondaryGray,
                    ),
                  )
                else
                  Directionality(
                    textDirection: useArabicSteps ? TextDirection.rtl : TextDirection.ltr,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (
                          var i = 0;
                          i < instructions.length;
                          i++
                        ) ...[
                          if (i > 0) const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 24,
                                height: 24,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: AppColors.kiwiLime.withValues(
                                    alpha: 0.16,
                                  ),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.kiwiLime.withValues(
                                      alpha: 0.55,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  '${i + 1}',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: AppColors.kiwiLime,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  instructions[i],
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: AppColors.offWhite,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseImageCarousel extends StatefulWidget {
  const _ExerciseImageCarousel({required this.imageUrls});

  final List<String> imageUrls;

  @override
  State<_ExerciseImageCarousel> createState() => _ExerciseImageCarouselState();
}

class _ExerciseImageCarouselState extends State<_ExerciseImageCarousel> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final urls = widget.imageUrls
        .map((url) => url.trim())
        .where((url) => url.isNotEmpty)
        .toList(growable: false);

    return IronCard(
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: 220,
        child: urls.isEmpty
            ? const Center(
                child: Icon(
                  Icons.fitness_center_rounded,
                  color: AppColors.secondaryGray,
                  size: 48,
                ),
              )
            : Stack(
                children: [
                  PageView.builder(
                    controller: _pageController,
                    itemCount: urls.length,
                    onPageChanged: (index) =>
                        setState(() => _currentPage = index),
                    itemBuilder: (context, index) {
                      return Container(
                        color: AppColors.nearBlack,
                        padding: const EdgeInsets.all(12),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            urls[index],
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Center(
                              child: Icon(
                                Icons.fitness_center_rounded,
                                color: AppColors.secondaryGray,
                                size: 44,
                              ),
                            ),
                            loadingBuilder: (context, child, progress) {
                              if (progress == null) return child;
                              return const IronLoader(size: 24);
                            },
                          ),
                        ),
                      );
                    },
                  ),
                  if (urls.length > 1)
                    Positioned(
                      bottom: 10,
                      left: 0,
                      right: 0,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < urls.length; i++)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: _currentPage == i ? 18 : 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: _currentPage == i
                                    ? AppColors.kiwiLime
                                    : AppColors.subtleBorder,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _OneRmProgressCard extends StatelessWidget {
  const _OneRmProgressCard({required this.points, required this.strings});

  final List<OneRMPoint> points;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final spots = <FlSpot>[
      for (var i = 0; i < points.length; i++)
        FlSpot(i.toDouble(), points[i].bestEstimated1rmKg),
    ];

    final values = points.map((p) => p.bestEstimated1rmKg).toList();
    final minVal = values.reduce((a, b) => a < b ? a : b);
    final maxVal = values.reduce((a, b) => a > b ? a : b);
    final span = maxVal - minVal;
    final pad = span == 0 ? 5.0 : span * 0.2;
    final minY = (minVal - pad).clamp(0.0, double.infinity);
    final maxY = maxVal + pad;
    final latest = points.last.bestEstimated1rmKg;

    return IronCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.trending_up_rounded,
                color: AppColors.kiwiLime,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.oneRmProgressChartTitle,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  '${latest.toStringAsFixed(1)} ${strings.unitKg}',
                  style: textTheme.labelLarge?.copyWith(
                    color: AppColors.kiwiLime,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 150,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: LineChart(
                LineChartData(
                  minX: points.length == 1 ? -0.5 : 0,
                  maxX: points.length == 1
                      ? 0.5
                      : (points.length - 1).toDouble(),
                  minY: minY,
                  maxY: maxY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => const FlLine(
                      color: AppColors.subtleBorder,
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 40,
                        getTitlesWidget: (value, meta) => Text(
                          value.toStringAsFixed(0),
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.secondaryGray,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 22,
                        interval: points.length <= 2
                            ? 1
                            : ((points.length - 1) / 2).ceilToDouble(),
                        getTitlesWidget: (value, meta) {
                          final idx = value.round();
                          if (idx < 0 || idx >= points.length) {
                            return const SizedBox.shrink();
                          }
                          final rawDate = points[idx].date;
                          final shortDate = rawDate.length >= 10
                              ? rawDate.substring(5)
                              : rawDate;
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              shortDate,
                              style: textTheme.labelSmall?.copyWith(
                                color: AppColors.secondaryGray,
                                fontSize: 10,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: points.length > 2,
                      color: AppColors.kiwiLime,
                      barWidth: 3,
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (spot, percent, barData, index) =>
                            FlDotCirclePainter(
                              radius: 3.5,
                              color: AppColors.kiwiLime,
                              strokeWidth: 1.5,
                              strokeColor: AppColors.nearBlack,
                            ),
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        color: AppColors.kiwiLime.withValues(alpha: 0.12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
