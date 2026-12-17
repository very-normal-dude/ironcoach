import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_error_banner.dart';
import '../../../core/widgets/iron_loader.dart';
import '../../../core/widgets/iron_tactile.dart';
import '../../../data/models/body_weight.dart';
import '../../../data/models/stats.dart';
import '../../workouts/presentation/workout_widgets.dart';
import '../application/progress_providers.dart';

/// Compact segmented window chip (`30d` / `90d` / `365d` or `7d` / `30d`).
class ProgressWindowChip extends StatelessWidget {
  const ProgressWindowChip({
    super.key,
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
      pressedScale: 0.94,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.kiwiLime.withValues(alpha: 0.16)
                  : AppColors.nearBlack,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? AppColors.kiwiLime : AppColors.subtleBorder,
              ),
            ),
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: selected ? AppColors.kiwiLime : AppColors.secondaryGray,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Summary stat tile inside the Activity & Consistency card.
class ActivitySummaryTile extends StatelessWidget {
  const ActivitySummaryTile({
    super.key,
    required this.label,
    required this.value,
    this.accentColor = AppColors.offWhite,
  });

  final String label;
  final String value;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.nearBlack,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              value,
              maxLines: 1,
              style: textTheme.titleSmall?.copyWith(
                color: accentColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              label,
              maxLines: 1,
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.secondaryGray,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A streak freeze changes the date marker without changing activity totals.
class ActivityHeatmapGrid extends StatefulWidget {
  const ActivityHeatmapGrid({
    super.key,
    required this.summary,
    required this.strings,
    this.metric = HeatmapMetric.workouts,
    this.protectedDates = const {},
  });

  final ActivityTimelineSummary summary;
  final AppStrings strings;
  final HeatmapMetric metric;
  final Set<String> protectedDates;

  @override
  State<ActivityHeatmapGrid> createState() => _ActivityHeatmapGridState();
}

class _ActivityHeatmapGridState extends State<ActivityHeatmapGrid> {
  String? _selectedDate;

  bool _isFrozen(ActivityDay day) => widget.protectedDates.contains(day.date);

  Widget _buildCell(ActivityDay day, double maxValue, {double radius = 6}) {
    return _HeatmapCell(
      day: day,
      color: _cellColor(day, maxValue),
      frozen: _isFrozen(day),
      selected: _selectedDate == day.date,
      strings: widget.strings,
      borderRadius: radius,
      onTap: () => setState(() {
        _selectedDate = _selectedDate == day.date ? null : day.date;
      }),
    );
  }

  double _metricValue(ActivityDay day) {
    return switch (widget.metric) {
      HeatmapMetric.workouts => day.workouts.toDouble(),
      HeatmapMetric.sets => day.sets.toDouble(),
      HeatmapMetric.volumeKg => day.volumeKg,
    };
  }

  Color _cellColor(ActivityDay day, double maxMetricValue) {
    final value = _metricValue(day);
    if (value <= 0) {
      return AppColors.nearBlack;
    }
    if (maxMetricValue <= 0) {
      return AppColors.kiwiLime.withValues(alpha: 0.75);
    }
    final ratio = (value / maxMetricValue).clamp(0.0, 1.0);
    if (ratio >= 0.75) return AppColors.kiwiLime;
    if (ratio >= 0.45) return AppColors.kiwiLime.withValues(alpha: 0.72);
    if (ratio >= 0.2) return AppColors.kiwiLime.withValues(alpha: 0.45);
    return AppColors.kiwiLime.withValues(alpha: 0.26);
  }

  String _formatShortDate(String iso, AppStrings strings) {
    final parsed = DateTime.tryParse(iso);
    if (parsed == null) return iso;
    return '${strings.monthShort(parsed.month)} ${parsed.day}';
  }

  String _formatRangeLabel(List<ActivityDay> timeline, AppStrings strings) {
    if (timeline.isEmpty) return '';
    return '${_formatShortDate(timeline.first.date, strings)} – ${_formatShortDate(timeline.last.date, strings)}';
  }

  String _formatSelectedValue(ActivityDay day, AppStrings strings) {
    if (_isFrozen(day) && !day.hasTraining) return strings.frozenDayLabel;
    final value = switch (widget.metric) {
      HeatmapMetric.workouts =>
        '${day.workouts} ${strings.heatmapMetricWorkouts}',
      HeatmapMetric.sets => strings.setsCount(day.sets),
      HeatmapMetric.volumeKg =>
        '${formatWeightValue(day.volumeKg)} ${strings.unitKg}',
    };
    return _isFrozen(day) ? '${strings.frozenWorkoutLabel} · $value' : value;
  }

  ActivityDay? _findSelectedDay(List<ActivityDay> timeline) {
    if (_selectedDate == null) return null;
    for (final day in timeline) {
      if (day.date == _selectedDate) return day;
    }
    return null;
  }

  List<({int col, String label})> _monthHeadersForColumns(
    List<ActivityDay> timeline,
    int columnCount,
    AppStrings strings,
  ) {
    final headers = <({int col, String label})>[];
    int? lastMonth;
    var lastCol = -3;
    for (var col = 0; col < columnCount; col++) {
      final idx = col * 7;
      if (idx >= timeline.length) break;
      final date = DateTime.tryParse(timeline[idx].date);
      if (date == null) continue;
      if (lastMonth != date.month && (col - lastCol) >= 2) {
        headers.add((col: col, label: strings.monthShort(date.month)));
        lastMonth = date.month;
        lastCol = col;
      } else {
        lastMonth = date.month;
      }
    }
    return headers;
  }

  Widget _buildMonthLabelRow({
    required int columnCount,
    required double cellSize,
    required double spacing,
    required List<({int col, String label})> headers,
    required TextTheme textTheme,
  }) {
    final totalWidth = columnCount * cellSize + (columnCount - 1) * spacing;
    return SizedBox(
      width: totalWidth,
      height: 18,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final h in headers)
            PositionedDirectional(
              start: h.col * (cellSize + spacing),
              top: 0,
              child: Text(
                h.label,
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.secondaryGray,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildColumnMatrix({
    required List<ActivityDay> timeline,
    required int columnCount,
    required double cellSize,
    required double spacing,
    required double maxMetricValue,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var col = 0; col < columnCount; col++) ...[
          if (col > 0) SizedBox(width: spacing),
          Column(
            children: [
              for (var row = 0; row < 7; row++) ...[
                if (row > 0) SizedBox(height: spacing),
                if (col * 7 + row < timeline.length)
                  SizedBox(
                    width: cellSize,
                    height: cellSize,
                    child: _buildCell(
                      timeline[col * 7 + row],
                      maxMetricValue,
                      radius: cellSize >= 16 ? 5 : 3,
                    ),
                  )
                else
                  SizedBox(width: cellSize, height: cellSize),
              ],
            ],
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final textTheme = Theme.of(context).textTheme;
    final timeline = widget.summary.timeline;
    final maxMetricValue = timeline.fold<double>(0, (best, item) {
      final v = _metricValue(item);
      return v > best ? v : best;
    });
    final selectedDay = _findSelectedDay(timeline);
    final legendStyle = textTheme.labelSmall?.copyWith(
      color: AppColors.offWhite.withValues(alpha: 0.8),
    );

    Widget grid;
    if (widget.summary.days <= 30) {
      final midDay = timeline.isNotEmpty
          ? timeline[timeline.length ~/ 2]
          : null;
      grid = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (timeline.isNotEmpty) ...[
            Text(
              _formatRangeLabel(timeline, strings),
              style: textTheme.labelSmall?.copyWith(
                color: AppColors.secondaryGray,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
          ],
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: timeline.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 10,
              mainAxisSpacing: 5,
              crossAxisSpacing: 5,
              childAspectRatio: 1,
            ),
            itemBuilder: (context, index) =>
                _buildCell(timeline[index], maxMetricValue),
          ),
          if (timeline.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatShortDate(timeline.first.date, strings),
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.secondaryGray,
                    fontSize: 10,
                  ),
                ),
                if (midDay != null)
                  Text(
                    _formatShortDate(midDay.date, strings),
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.secondaryGray,
                      fontSize: 10,
                    ),
                  ),
                Text(
                  _formatShortDate(timeline.last.date, strings),
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.secondaryGray,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ],
        ],
      );
    } else if (widget.summary.days <= 120) {
      // 90-day view: fill full card width responsively across ~13 week columns.
      final columnCount = (timeline.length / 7).ceil();
      final headers = _monthHeadersForColumns(timeline, columnCount, strings);
      grid = Directionality(
        textDirection: strings.isArabic ? TextDirection.rtl : TextDirection.ltr,
        child: LayoutBuilder(
          builder: (context, constraints) {
            const spacing = 4.0;
            final availableWidth = constraints.maxWidth;
            final cellSize =
                ((availableWidth - (spacing * (columnCount - 1))) / columnCount)
                    .clamp(10.0, 28.0);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildMonthLabelRow(
                  columnCount: columnCount,
                  cellSize: cellSize,
                  spacing: spacing,
                  headers: headers,
                  textTheme: textTheme,
                ),
                const SizedBox(height: 4),
                _buildColumnMatrix(
                  timeline: timeline,
                  columnCount: columnCount,
                  cellSize: cellSize,
                  spacing: spacing,
                  maxMetricValue: maxMetricValue,
                ),
              ],
            );
          },
        ),
      );
    } else {
      // 365-day view: smooth horizontal scroll with aligned month labels.
      final columnCount = (timeline.length / 7).ceil();
      final headers = _monthHeadersForColumns(timeline, columnCount, strings);
      const cellSize = 12.0;
      const spacing = 4.0;
      grid = Directionality(
        textDirection: strings.isArabic ? TextDirection.rtl : TextDirection.ltr,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildMonthLabelRow(
                columnCount: columnCount,
                cellSize: cellSize,
                spacing: spacing,
                headers: headers,
                textTheme: textTheme,
              ),
              const SizedBox(height: 4),
              _buildColumnMatrix(
                timeline: timeline,
                columnCount: columnCount,
                cellSize: cellSize,
                spacing: spacing,
                maxMetricValue: maxMetricValue,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        grid,
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            if (timeline.any((day) => _isFrozen(day) && !day.hasTraining))
              _FreezeLegendItem(label: strings.frozenDayLabel),
            if (timeline.any((day) => _isFrozen(day) && day.hasTraining))
              _FreezeLegendItem(
                label: strings.frozenWorkoutLabel,
                trained: true,
              ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(strings.activityLessLabel, style: legendStyle),
                const SizedBox(width: 4),
                for (final alpha in <double>[0.0, 0.26, 0.45, 0.72, 1.0])
                  Container(
                    width: 9,
                    height: 9,
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    decoration: BoxDecoration(
                      color: alpha == 0.0
                          ? AppColors.nearBlack
                          : AppColors.kiwiLime.withValues(alpha: alpha),
                      borderRadius: BorderRadius.circular(2.5),
                      border: Border.all(
                        color: alpha == 0.0
                            ? AppColors.subtleBorder
                            : Colors.transparent,
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                Text(strings.activityMoreLabel, style: legendStyle),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 160),
          child: Align(
            key: ValueKey(selectedDay?.date),
            alignment: AlignmentDirectional.centerStart,
            child: selectedDay == null
                ? Text(strings.tapDayForDetailsHint, style: legendStyle)
                : Semantics(
                    liveRegion: true,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          selectedDay.date,
                          textDirection: TextDirection.ltr,
                          style: legendStyle,
                        ),
                        Text(
                          _formatSelectedValue(selectedDay, strings),
                          style: textTheme.labelMedium?.copyWith(
                            color: _isFrozen(selectedDay)
                                ? AppColors.offWhite
                                : AppColors.kiwiLime,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

extension on ActivityDay {
  bool get hasTraining => workouts > 0 || sets > 0 || volumeKg > 0;
}

class _FreezeLegendItem extends StatelessWidget {
  const _FreezeLegendItem({required this.label, this.trained = false});

  final String label;
  final bool trained;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: trained ? AppColors.kiwiLime : AppColors.electricBlue,
            border: Border.all(color: AppColors.electricBlue, width: 2),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: AppColors.offWhite),
          ),
        ),
      ],
    );
  }
}

class _HeatmapCell extends StatelessWidget {
  const _HeatmapCell({
    required this.day,
    required this.color,
    required this.strings,
    required this.onTap,
    required this.frozen,
    required this.selected,
    required this.borderRadius,
  });

  final ActivityDay day;
  final Color color;
  final AppStrings strings;
  final VoidCallback onTap;
  final bool frozen;
  final bool selected;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final stats = day.hasTraining
        ? '${day.workouts} • ${strings.setsCount(day.sets)} • ${formatWeightValue(day.volumeKg)} ${strings.unitKg}'
        : '0';
    final description = switch ((frozen, day.hasTraining)) {
      (true, false) => strings.frozenDayLabel,
      (true, true) => '${strings.frozenWorkoutLabel} • $stats',
      _ => stats,
    };
    final fill = switch ((frozen, day.hasTraining)) {
      (true, false) => AppColors.electricBlue,
      // A workout can have zero volume (for example a bodyweight session).
      (true, true) when color == AppColors.nearBlack =>
        AppColors.kiwiLime.withValues(alpha: 0.26),
      _ => color,
    };
    final border = switch ((frozen, selected, day.hasTraining)) {
      (true, _, _) => AppColors.electricBlue,
      (_, true, _) => AppColors.offWhite,
      (_, _, true) => AppColors.kiwiLime.withValues(alpha: 0.35),
      _ => AppColors.subtleBorder,
    };

    return Tooltip(
      message: '${day.date}: $description',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          key: ValueKey('activity_day_${day.date}'),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: border,
              width: frozen && day.hasTraining ? 2 : (selected ? 1.6 : 1),
            ),
            boxShadow: frozen && selected
                ? const [
                    BoxShadow(color: AppColors.offWhite, spreadRadius: 1.5),
                  ]
                : null,
          ),
        ),
      ),
    );
  }
}

/// `fl_chart` BarChart + per-muscle breakdown for `GET /stats/muscle-volume`.
class MuscleVolumeChartSection extends StatelessWidget {
  const MuscleVolumeChartSection({
    super.key,
    required this.items,
    required this.strings,
  });

  final List<MuscleVolume> items;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final chartItems = items.take(6).toList(growable: false);
    final maxVolume = items.fold<double>(
      0,
      (best, item) => item.volumeKg > best ? item.volumeKg : best,
    );
    final maxY = maxVolume <= 0 ? 100.0 : (maxVolume * 1.2).ceilToDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 155,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxY,
                minY: 0,
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => AppColors.charcoalElevated,
                    tooltipBorder: const BorderSide(
                      color: AppColors.subtleBorder,
                    ),
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      if (groupIndex < 0 || groupIndex >= chartItems.length) {
                        return null;
                      }
                      final item = chartItems[groupIndex];
                      final label = strings.translateMuscle(item.muscleGroup);
                      return BarTooltipItem(
                        '$label\n${formatWeightValue(item.volumeKg)} ${strings.unitKg} • ${strings.setsCount(item.sets)}',
                        textTheme.labelSmall!.copyWith(
                          color: AppColors.offWhite,
                          fontWeight: FontWeight.w700,
                        ),
                      );
                    },
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: maxY / 2,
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
                      reservedSize: 42,
                      interval: maxY / 2,
                      getTitlesWidget: (value, meta) => Text(
                        value.toInt().toString(),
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
                      reservedSize: 34,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= chartItems.length) {
                          return const SizedBox.shrink();
                        }
                        final translated = strings.translateMuscle(
                          chartItems[idx].muscleGroup,
                        );
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: SizedBox(
                            width: 54,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                translated,
                                maxLines: 1,
                                textAlign: TextAlign.center,
                                style: textTheme.labelSmall?.copyWith(
                                  color: AppColors.secondaryGray,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < chartItems.length; i++)
                    BarChartGroupData(
                      x: i,
                      barRods: [
                        BarChartRodData(
                          toY: chartItems[i].volumeKg,
                          width: 18,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6),
                          ),
                          color: i == 0
                              ? AppColors.kiwiLime
                              : AppColors.electricBlue,
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _MuscleBreakdownRow(
            item: items[i],
            maxVolume: maxVolume,
            isTop: i == 0,
            strings: strings,
          ),
        ],
      ],
    );
  }
}

class _MuscleBreakdownRow extends StatelessWidget {
  const _MuscleBreakdownRow({
    required this.item,
    required this.maxVolume,
    required this.isTop,
    required this.strings,
  });

  final MuscleVolume item;
  final double maxVolume;
  final bool isTop;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final ratio = maxVolume <= 0
        ? 0.0
        : (item.volumeKg / maxVolume).clamp(0.0, 1.0);
    final barColor = isTop ? AppColors.kiwiLime : AppColors.electricBlue;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.nearBlack,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  strings.translateMuscle(item.muscleGroup),
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                strings.setsCount(item.sets),
                style: textTheme.labelSmall?.copyWith(
                  color: AppColors.secondaryGray,
                ),
              ),
              const SizedBox(width: 10),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  '${formatWeightValue(item.volumeKg)} ${strings.unitKg}',
                  style: textTheme.labelLarge?.copyWith(
                    color: barColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 5,
              backgroundColor: AppColors.charcoalElevated,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
        ],
      ),
    );
  }
}

/// `fl_chart` LineChart for `GET /exercises/{id}/progress`.
class ExerciseOneRmLineChart extends StatelessWidget {
  const ExerciseOneRmLineChart({
    super.key,
    required this.points,
    required this.strings,
  });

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

    return SizedBox(
      height: 155,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: LineChart(
          LineChartData(
            minX: points.length == 1 ? -0.5 : 0,
            maxX: points.length == 1 ? 0.5 : (points.length - 1).toDouble(),
            minY: minY,
            maxY: maxY,
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) =>
                  const FlLine(color: AppColors.subtleBorder, strokeWidth: 1),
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
                    final raw = points[idx].date;
                    final label = raw.length >= 10 ? raw.substring(5) : raw;
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        label,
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
    );
  }
}

class BodyWeightTrendChart extends StatelessWidget {
  const BodyWeightTrendChart({
    super.key,
    required this.entries,
    required this.strings,
  });

  final List<BodyWeightEntry> entries;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final spots = <FlSpot>[
      for (var i = 0; i < entries.length; i++)
        FlSpot(i.toDouble(), entries[i].weightKg),
    ];
    final values = entries.map((e) => e.weightKg).toList();
    final minVal = values.reduce((a, b) => a < b ? a : b);
    final maxVal = values.reduce((a, b) => a > b ? a : b);
    final span = maxVal - minVal;
    final pad = span == 0 ? 2.5 : span * 0.25;
    final minY = (minVal - pad).clamp(0.0, double.infinity);
    final maxY = maxVal + pad;

    return SizedBox(
      height: 155,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: LineChart(
          LineChartData(
            minY: minY,
            maxY: maxY,
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => AppColors.charcoalElevated,
                tooltipBorder: const BorderSide(color: AppColors.subtleBorder),
                getTooltipItems: (touchedSpots) => touchedSpots.map((spot) {
                  final idx = spot.x.toInt().clamp(0, entries.length - 1);
                  final entry = entries[idx];
                  final shortDate = entry.date.length >= 10
                      ? entry.date.substring(5)
                      : entry.date;
                  return LineTooltipItem(
                    '$shortDate\n${entry.weightKg.toStringAsFixed(1)} ${strings.unitKg}',
                    textTheme.labelSmall!.copyWith(
                      color: AppColors.electricBlue,
                      fontWeight: FontWeight.w700,
                    ),
                  );
                }).toList(),
              ),
            ),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              getDrawingHorizontalLine: (_) =>
                  const FlLine(color: AppColors.subtleBorder, strokeWidth: 1),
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
                  interval: entries.length <= 4
                      ? 1
                      : (entries.length / 4).ceilToDouble(),
                  getTitlesWidget: (value, meta) {
                    final idx = value.toInt();
                    if (idx < 0 || idx >= entries.length) {
                      return const SizedBox.shrink();
                    }
                    final raw = entries[idx].date;
                    final label = raw.length >= 10 ? raw.substring(5) : raw;
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        label,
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
                isCurved: entries.length > 2,
                color: AppColors.electricBlue,
                barWidth: 2.8,
                isStrokeCapRound: true,
                dotData: FlDotData(
                  show: true,
                  getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                    radius: 3.5,
                    color: AppColors.electricBlue,
                    strokeWidth: 1.5,
                    strokeColor: AppColors.nearBlack,
                  ),
                ),
                belowBarData: BarAreaData(
                  show: true,
                  color: AppColors.electricBlue.withValues(alpha: 0.12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Searchable modal bottom sheet to choose an exercise for the 1RM Progress inspector.
class ProgressExercisePickerSheet extends ConsumerStatefulWidget {
  const ProgressExercisePickerSheet({super.key});

  @override
  ConsumerState<ProgressExercisePickerSheet> createState() =>
      _ProgressExercisePickerSheetState();
}

class _ProgressExercisePickerSheetState
    extends ConsumerState<ProgressExercisePickerSheet> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() => _query = value);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final strings = AppStrings.forLocale(locale);
    final resultsAsync = ref.watch(progressExerciseSearchProvider(_query));

    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.subtleBorder,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.pickExerciseModalTitle,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: strings.close,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    color: AppColors.secondaryGray,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: TextField(
                controller: _searchController,
                onChanged: _onQueryChanged,
                cursorColor: AppColors.kiwiLime,
                decoration: InputDecoration(
                  hintText: strings.searchExercisesHint,
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppColors.secondaryGray,
                  ),
                ),
              ),
            ),
            Expanded(
              child: resultsAsync.when(
                loading: () =>
                    IronLoader(skeleton: true, message: strings.loading),
                error: (error, _) => Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      IronErrorBanner(
                        message: error is ApiException
                            ? error.localizedMessage(strings)
                            : strings.errorForStatus(null),
                      ),
                      const SizedBox(height: 12),
                      IronButton(
                        label: strings.retry,
                        variant: IronButtonVariant.secondary,
                        expanded: true,
                        onPressed: () => ref.invalidate(
                          progressExerciseSearchProvider(_query),
                        ),
                      ),
                    ],
                  ),
                ),
                data: (exercises) {
                  if (exercises.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          strings.noExercisesFoundTitle,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppColors.secondaryGray),
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    itemCount: exercises.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final exercise = exercises[index];
                      return IronCard(
                        onTap: () => Navigator.of(context).pop(exercise),
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Directionality(
                                    textDirection:
                                        strings.isArabic &&
                                            exercise.nameAr != null
                                        ? TextDirection.rtl
                                        : TextDirection.ltr,
                                    child: Text(
                                      exercise.localizedName(strings.isArabic),
                                      textAlign: TextAlign.start,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  IronMetaPill(
                                    label: strings.translateMuscle(
                                      exercise.muscleGroup,
                                    ),
                                    accentColor: AppColors.kiwiLime,
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.secondaryGray,
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
