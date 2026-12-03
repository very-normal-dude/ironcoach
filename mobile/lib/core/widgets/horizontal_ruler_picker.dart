import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/sound_service.dart';
import '../theme/app_colors.dart';
import 'iron_card.dart';
import 'iron_tactile.dart';

/// A selectable unit option for [UnitPillSwitcher].
class RulerUnitOption<T> {
  const RulerUnitOption({required this.value, required this.label});

  final T value;
  final String label;
}

/// Pill-shaped unit switcher (`KG` / `LBS`, `CM` / `FT`).
///
/// Active pill is solid `#C7FF35` with dark `#080A07` text; inactive pill is
/// dark `#191D19` with a subtle border.
class UnitPillSwitcher<T> extends StatelessWidget {
  const UnitPillSwitcher({
    super.key,
    required this.options,
    required this.selectedValue,
    required this.onChanged,
    this.enabled = true,
  });

  final List<RulerUnitOption<T>> options;
  final T selectedValue;
  final ValueChanged<T> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          _UnitPillButton(
            label: options[i].label,
            selected: options[i].value == selectedValue,
            enabled: enabled,
            textStyle: textTheme.labelSmall,
            onTap: () {
              if (options[i].value == selectedValue) return;
              HapticFeedback.selectionClick();
              SoundService.instance.playTap();
              onChanged(options[i].value);
            },
          ),
        ],
      ],
    );
  }
}

class _UnitPillButton extends StatelessWidget {
  const _UnitPillButton({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.textStyle,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final TextStyle? textStyle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IronTactile(
      enabled: enabled,
      enableHaptics: false,
      pressedScale: 0.94,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(999),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minWidth: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.kiwiLime : AppColors.charcoal,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? AppColors.kiwiLime : AppColors.subtleBorder,
              ),
              boxShadow: selected
                  ? <BoxShadow>[
                      BoxShadow(
                        color: AppColors.kiwiLime.withValues(alpha: 0.22),
                        blurRadius: 10,
                        spreadRadius: -2,
                      ),
                    ]
                  : null,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: textStyle?.copyWith(
                  color: selected ? AppColors.nearBlack : AppColors.offWhite,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.3,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Interactive horizontal sliding ruler wheel with major/minor tick marks,
/// scale labels, glowing `#C7FF35` center indicator, snap-to-step behavior,
/// mouse + touch drag support, and tick sound + haptic feedback.
class HorizontalRulerPicker extends StatefulWidget {
  const HorizontalRulerPicker({
    super.key,
    required this.minValue,
    required this.maxValue,
    required this.step,
    required this.value,
    required this.onChanged,
    this.majorTickInterval = 10,
    this.mediumTickInterval = 5,
    this.tickLabelBuilder,
    this.tickSpacing = 12.0,
    this.height = 76.0,
    this.enabled = true,
  });

  final double minValue;
  final double maxValue;
  final double step;
  final double value;
  final ValueChanged<double> onChanged;
  final int majorTickInterval;
  final int mediumTickInterval;
  final String Function(double value)? tickLabelBuilder;
  final double tickSpacing;
  final double height;
  final bool enabled;

  @override
  State<HorizontalRulerPicker> createState() => _HorizontalRulerPickerState();
}

class _HorizontalRulerPickerState extends State<HorizontalRulerPicker> {
  late final ScrollController _scrollController;
  late int _currentIndex;
  int? _pendingSyncIndex;
  bool _isSyncingController = false;
  bool _isSnapping = false;

  int get _stepCount => ((widget.maxValue - widget.minValue) / widget.step)
      .round()
      .clamp(1, 5000);

  double _valueForIndex(int index) {
    final raw = widget.minValue + index * widget.step;
    final clamped = raw.clamp(widget.minValue, widget.maxValue);
    return (clamped * 100).round() / 100;
  }

  int _indexForValue(double value) {
    return ((value - widget.minValue) / widget.step).round().clamp(
      0,
      _stepCount,
    );
  }

  @override
  void initState() {
    super.initState();
    _currentIndex = _indexForValue(widget.value);
    _scrollController = ScrollController(
      initialScrollOffset: _currentIndex * widget.tickSpacing,
    );
    _scrollController.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant HorizontalRulerPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    final rangeChanged =
        oldWidget.minValue != widget.minValue ||
        oldWidget.maxValue != widget.maxValue ||
        oldWidget.step != widget.step ||
        oldWidget.tickSpacing != widget.tickSpacing;
    final nextIndex = _indexForValue(widget.value);
    final isActivelyScrolling =
        _scrollController.hasClients &&
        _scrollController.position.isScrollingNotifier.value;

    if (rangeChanged || (nextIndex != _currentIndex && !isActivelyScrolling)) {
      _currentIndex = nextIndex;
      _pendingSyncIndex = nextIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _pendingSyncIndex == null) return;
        final idx = _pendingSyncIndex!;
        _pendingSyncIndex = null;
        _jumpToIndex(idx);
      });
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _jumpToIndex(int index) {
    if (!_scrollController.hasClients) return;
    final target = (index * widget.tickSpacing).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    _isSyncingController = true;
    _scrollController.jumpTo(target);
    _isSyncingController = false;
  }

  void _onScroll() {
    if (_isSyncingController || !_scrollController.hasClients) return;
    final nextIndex = (_scrollController.offset / widget.tickSpacing)
        .round()
        .clamp(0, _stepCount);
    if (nextIndex != _currentIndex) {
      _currentIndex = nextIndex;
      HapticFeedback.selectionClick();
      SoundService.instance.playTick();
      widget.onChanged(_valueForIndex(nextIndex));
    }
  }

  Future<void> _snapToNearest() async {
    if (_isSnapping || _isSyncingController || !_scrollController.hasClients) {
      return;
    }
    final target = (_currentIndex * widget.tickSpacing).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    if ((_scrollController.offset - target).abs() <= 0.5) {
      return;
    }
    _isSnapping = true;
    try {
      await _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
      );
    } catch (_) {
      // Ignore if controller detached mid-animation.
    } finally {
      _isSnapping = false;
    }
  }

  Future<void> _nudgeSteps(int deltaSteps) async {
    if (!widget.enabled || !_scrollController.hasClients) return;
    final nextIndex = (_currentIndex + deltaSteps).clamp(0, _stepCount);
    if (nextIndex == _currentIndex) return;
    final target = (nextIndex * widget.tickSpacing).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    await _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        height: widget.height,
        decoration: BoxDecoration(
          color: AppColors.nearBlack,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.subtleBorder),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final viewportWidth = constraints.maxWidth;
              final trackWidth =
                  viewportWidth + _stepCount * widget.tickSpacing;

              return Listener(
                onPointerSignal: (event) {
                  if (!widget.enabled) return;
                  if (event is PointerScrollEvent) {
                    final delta =
                        event.scrollDelta.dx.abs() > event.scrollDelta.dy.abs()
                        ? event.scrollDelta.dx
                        : event.scrollDelta.dy;
                    if (delta != 0) {
                      _nudgeSteps(delta > 0 ? 1 : -1);
                    }
                  }
                },
                child: MouseRegion(
                  cursor: widget.enabled
                      ? SystemMouseCursors.grab
                      : SystemMouseCursors.basic,
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTapUp: widget.enabled
                        ? (details) {
                            final dx = details.localPosition.dx;
                            final center = viewportWidth / 2;
                            if (dx < center - 16) {
                              _nudgeSteps(-1);
                            } else if (dx > center + 16) {
                              _nudgeSteps(1);
                            }
                          }
                        : null,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _RulerTicksPainter(
                              scrollController: _scrollController,
                              initialIndex: _currentIndex,
                              minValue: widget.minValue,
                              step: widget.step,
                              stepCount: _stepCount,
                              tickSpacing: widget.tickSpacing,
                              majorTickInterval: widget.majorTickInterval,
                              mediumTickInterval: widget.mediumTickInterval,
                              tickLabelBuilder: widget.tickLabelBuilder,
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: NotificationListener<ScrollNotification>(
                            onNotification: (notification) {
                              if (notification is ScrollEndNotification &&
                                  !_isSyncingController) {
                                WidgetsBinding.instance.addPostFrameCallback((
                                  _,
                                ) {
                                  if (mounted) _snapToNearest();
                                });
                              }
                              return false;
                            },
                            child: ScrollConfiguration(
                              behavior: ScrollConfiguration.of(context)
                                  .copyWith(
                                    dragDevices: const <PointerDeviceKind>{
                                      PointerDeviceKind.touch,
                                      PointerDeviceKind.mouse,
                                      PointerDeviceKind.stylus,
                                      PointerDeviceKind.trackpad,
                                    },
                                  ),
                              child: SingleChildScrollView(
                                controller: _scrollController,
                                scrollDirection: Axis.horizontal,
                                physics: widget.enabled
                                    ? const ClampingScrollPhysics()
                                    : const NeverScrollableScrollPhysics(),
                                child: SizedBox(
                                  width: trackWidth,
                                  height: widget.height,
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Edge fade gradients for smooth depth
                        Positioned(
                          left: 0,
                          top: 0,
                          bottom: 0,
                          width: math.min(44, viewportWidth * 0.16),
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                  colors: [
                                    AppColors.nearBlack,
                                    AppColors.nearBlack.withValues(alpha: 0.0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          top: 0,
                          bottom: 0,
                          width: math.min(44, viewportWidth * 0.16),
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.centerRight,
                                  end: Alignment.centerLeft,
                                  colors: [
                                    AppColors.nearBlack,
                                    AppColors.nearBlack.withValues(alpha: 0.0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Glowing #C7FF35 vertical center indicator line
                        Positioned.fill(
                          child: IgnorePointer(
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CustomPaint(
                                    size: const Size(10, 6),
                                    painter: _CenterPointerPainter(),
                                  ),
                                  Container(
                                    width: 2.5,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      color: AppColors.kiwiLime,
                                      borderRadius: BorderRadius.circular(999),
                                      boxShadow: <BoxShadow>[
                                        BoxShadow(
                                          color: AppColors.kiwiLime.withValues(
                                            alpha: 0.72,
                                          ),
                                          blurRadius: 10,
                                          spreadRadius: 0.5,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CenterPointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.kiwiLime
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _RulerTicksPainter extends CustomPainter {
  _RulerTicksPainter({
    required this.scrollController,
    required this.initialIndex,
    required this.minValue,
    required this.step,
    required this.stepCount,
    required this.tickSpacing,
    required this.majorTickInterval,
    required this.mediumTickInterval,
    required this.tickLabelBuilder,
  }) : super(repaint: scrollController);

  final ScrollController scrollController;
  final int initialIndex;
  final double minValue;
  final double step;
  final int stepCount;
  final double tickSpacing;
  final int majorTickInterval;
  final int mediumTickInterval;
  final String Function(double value)? tickLabelBuilder;

  @override
  void paint(Canvas canvas, Size size) {
    final offset = scrollController.hasClients
        ? scrollController.offset
        : initialIndex * tickSpacing;
    final centerX = size.width / 2.0;

    final firstVisible = ((offset - centerX) / tickSpacing).floor().clamp(
      0,
      stepCount,
    );
    final lastVisible = ((offset + centerX) / tickSpacing).ceil().clamp(
      0,
      stepCount,
    );

    final tickPaint = Paint()..strokeCap = StrokeCap.round;

    for (var i = firstVisible; i <= lastVisible; i++) {
      final x = centerX + (i * tickSpacing - offset);
      final distFromCenter = (x - centerX).abs();
      final proximity = (1.0 - (distFromCenter / (size.width * 0.45))).clamp(
        0.0,
        1.0,
      );

      final isMajor = majorTickInterval > 0 && i % majorTickInterval == 0;
      final isMedium =
          !isMajor && mediumTickInterval > 0 && i % mediumTickInterval == 0;

      const topY = 12.0;
      final tickHeight = isMajor ? 27.0 : (isMedium ? 18.0 : 11.0);
      tickPaint.strokeWidth = isMajor ? 2.0 : (isMedium ? 1.5 : 1.15);

      if (isMajor) {
        tickPaint.color =
            Color.lerp(
              AppColors.secondaryGray.withValues(alpha: 0.72),
              AppColors.offWhite,
              proximity,
            ) ??
            AppColors.offWhite;
      } else if (isMedium) {
        tickPaint.color = AppColors.secondaryGray.withValues(
          alpha: 0.45 + proximity * 0.3,
        );
      } else {
        tickPaint.color = AppColors.secondaryGray.withValues(
          alpha: 0.28 + proximity * 0.2,
        );
      }

      canvas.drawLine(Offset(x, topY), Offset(x, topY + tickHeight), tickPaint);

      if (isMajor) {
        final value = ((minValue + i * step) * 100).round() / 100;
        final labelText =
            tickLabelBuilder?.call(value) ??
            (value % 1 == 0
                ? value.toStringAsFixed(0)
                : value.toStringAsFixed(1));
        final isCentered = distFromCenter < tickSpacing * 0.7;

        final textPainter = TextPainter(
          text: TextSpan(
            text: labelText,
            style: TextStyle(
              color: isCentered
                  ? AppColors.kiwiLime
                  : AppColors.secondaryGray.withValues(alpha: 0.88),
              fontSize: 11,
              fontWeight: isCentered ? FontWeight.w800 : FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();

        textPainter.paint(
          canvas,
          Offset(x - textPainter.width / 2, topY + 33.0),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RulerTicksPainter oldDelegate) {
    return oldDelegate.minValue != minValue ||
        oldDelegate.step != step ||
        oldDelegate.stepCount != stepCount ||
        oldDelegate.tickSpacing != tickSpacing ||
        oldDelegate.majorTickInterval != majorTickInterval ||
        oldDelegate.mediumTickInterval != mediumTickInterval ||
        oldDelegate.tickLabelBuilder != tickLabelBuilder;
  }
}

/// Complete dark metric card combining a title, optional [UnitPillSwitcher],
/// large bold central `#C7FF35` readout, and [HorizontalRulerPicker].
class BodyMetricRulerCard extends StatelessWidget {
  const BodyMetricRulerCard({
    super.key,
    required this.label,
    required this.formattedValue,
    required this.unitLabel,
    required this.minValue,
    required this.maxValue,
    required this.step,
    required this.value,
    required this.onChanged,
    this.unitSwitcher,
    this.staticUnitBadge,
    this.majorTickInterval = 10,
    this.mediumTickInterval = 5,
    this.tickLabelBuilder,
    this.tickSpacing = 12.0,
    this.enabled = true,
  });

  final String label;
  final String formattedValue;
  final String unitLabel;
  final double minValue;
  final double maxValue;
  final double step;
  final double value;
  final ValueChanged<double> onChanged;
  final Widget? unitSwitcher;
  final String? staticUnitBadge;
  final int majorTickInterval;
  final int mediumTickInterval;
  final String Function(double value)? tickLabelBuilder;
  final double tickSpacing;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return IronCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    color: AppColors.offWhite,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (unitSwitcher != null)
                unitSwitcher!
              else if (staticUnitBadge != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.nearBlack,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.subtleBorder),
                  ),
                  child: Text(
                    staticUnitBadge!,
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.secondaryGray,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      formattedValue,
                      style: textTheme.displaySmall?.copyWith(
                        color: AppColors.kiwiLime,
                        fontSize: 38,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        height: 1.05,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        shadows: <Shadow>[
                          Shadow(
                            color: AppColors.kiwiLime.withValues(alpha: 0.25),
                            blurRadius: 16,
                          ),
                        ],
                      ),
                    ),
                    if (unitLabel.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Text(
                        unitLabel,
                        style: textTheme.titleMedium?.copyWith(
                          color: AppColors.offWhite.withValues(alpha: 0.85),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          HorizontalRulerPicker(
            minValue: minValue,
            maxValue: maxValue,
            step: step,
            value: value,
            onChanged: onChanged,
            majorTickInterval: majorTickInterval,
            mediumTickInterval: mediumTickInterval,
            tickLabelBuilder: tickLabelBuilder,
            tickSpacing: tickSpacing,
            enabled: enabled,
          ),
        ],
      ),
    );
  }
}
