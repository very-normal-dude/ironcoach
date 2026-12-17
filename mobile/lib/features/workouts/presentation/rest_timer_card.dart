import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/services/sound_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/iron_button.dart';
import '../../../core/widgets/iron_card.dart';
import '../../../core/widgets/iron_tactile.dart';

/// Non-blocking Rest Timer card embedded in the workout logging session.
///
/// Offers quick preset chips (`60s`, `90s`, `120s`), `-15s`/`+15s` adjustments,
/// start/pause/reset/skip controls, smooth progress display, and a clear
/// visual + haptic cue when the rest interval finishes.
class RestTimerCard extends StatefulWidget {
  const RestTimerCard({
    super.key,
    required this.strings,
    this.vibrationEnabled = true,
    this.flashEnabled = true,
    this.soundCueEnabled = true,
  });

  final AppStrings strings;
  final bool vibrationEnabled;
  final bool flashEnabled;
  final bool soundCueEnabled;

  @override
  State<RestTimerCard> createState() => _RestTimerCardState();
}

class _RestTimerCardState extends State<RestTimerCard> {
  static const List<int> _presets = <int>[60, 90, 120];
  static const int _maxSeconds = 600;

  int _selectedPresetSeconds = 90;
  int _totalSeconds = 90;
  int _remainingSeconds = 90;
  bool _isRunning = false;
  bool _isFinished = false;
  bool _isFlashing = false;
  Timer? _timer;
  Timer? _flashTimer;

  @override
  void dispose() {
    _timer?.cancel();
    _flashTimer?.cancel();
    super.dispose();
  }

  void _selectPreset(int seconds) {
    HapticFeedback.selectionClick();
    SoundService.instance.playTap();
    setState(() {
      _selectedPresetSeconds = seconds;
      _totalSeconds = seconds;
      _remainingSeconds = seconds;
      _isFinished = false;
    });
  }

  void _adjustSeconds(int delta) {
    HapticFeedback.selectionClick();
    SoundService.instance.playTap();
    final next = (_remainingSeconds + delta).clamp(0, _maxSeconds);
    if (next == 0 && _isRunning) {
      _completeTimer();
      return;
    }
    setState(() {
      _remainingSeconds = next;
      if (!_isRunning && !_isFinished) {
        _totalSeconds = next > 0 ? next : _selectedPresetSeconds;
      } else if (next > _totalSeconds) {
        _totalSeconds = next;
      }
      if (delta > 0) {
        _isFinished = false;
      }
    });
  }

  void _startOrResume() {
    if (_isRunning) return;
    HapticFeedback.lightImpact();
    setState(() {
      if (_remainingSeconds <= 0 || _isFinished) {
        _remainingSeconds = _selectedPresetSeconds;
        _totalSeconds = _selectedPresetSeconds;
      }
      _isRunning = true;
      _isFinished = false;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) {
        _timer?.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        _completeTimer();
      } else {
        setState(() => _remainingSeconds -= 1);
        if (widget.soundCueEnabled && _remainingSeconds <= 3) {
          SoundService.instance.play(IronSound.countdown);
        }
      }
    });
  }

  void _pause() {
    _timer?.cancel();
    _timer = null;
    if (!_isRunning) return;
    HapticFeedback.lightImpact();
    setState(() => _isRunning = false);
  }

  void _reset() {
    _timer?.cancel();
    _timer = null;
    HapticFeedback.lightImpact();
    setState(() {
      _isRunning = false;
      _isFinished = false;
      _totalSeconds = _selectedPresetSeconds;
      _remainingSeconds = _selectedPresetSeconds;
    });
  }

  void _skip() {
    _timer?.cancel();
    _timer = null;
    HapticFeedback.lightImpact();
    setState(() {
      _isRunning = false;
      _isFinished = false;
      _totalSeconds = _selectedPresetSeconds;
      _remainingSeconds = _selectedPresetSeconds;
    });
  }

  void _completeTimer() {
    _timer?.cancel();
    _timer = null;
    _flashTimer?.cancel();
    if (widget.vibrationEnabled) {
      HapticFeedback.heavyImpact();
      HapticFeedback.vibrate();
    }
    if (widget.soundCueEnabled) {
      SoundService.instance.playTimerDone();
    }
    if (!mounted) return;
    setState(() {
      _remainingSeconds = 0;
      _isRunning = false;
      _isFinished = true;
      _isFlashing = widget.flashEnabled;
    });
    if (widget.flashEnabled) {
      _flashTimer = Timer(const Duration(milliseconds: 520), () {
        if (mounted) {
          setState(() => _isFlashing = false);
        }
      });
    }
  }

  static String _formatMmSs(int totalSeconds) {
    final safe = totalSeconds < 0 ? 0 : totalSeconds;
    final minutes = (safe ~/ 60).toString().padLeft(2, '0');
    final seconds = (safe % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final textTheme = Theme.of(context).textTheme;
    final progress = _totalSeconds <= 0
        ? 0.0
        : (_remainingSeconds / _totalSeconds).clamp(0.0, 1.0);
    final isPaused =
        !_isRunning && !_isFinished && _remainingSeconds < _totalSeconds;

    final statusText = _isFinished
        ? strings.restStatusFinished
        : _isRunning
        ? strings.restStatusRunning
        : isPaused
        ? strings.restStatusPaused
        : strings.restStatusReady;

    final primaryActionLabel = _isRunning
        ? strings.restPause
        : (isPaused ? strings.restResume : strings.restStart);
    final primaryActionIcon = _isRunning
        ? Icons.pause_rounded
        : Icons.play_arrow_rounded;

    return IronCard(
      padding: const EdgeInsets.all(14),
      backgroundColor: _isFlashing
          ? AppColors.kiwiLime.withValues(alpha: 0.22)
          : null,
      borderColor: _isFinished
          ? AppColors.kiwiLime
          : (_isRunning
                ? AppColors.kiwiLime.withValues(alpha: 0.55)
                : AppColors.subtleBorder),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: _isFinished
                      ? AppColors.kiwiLime
                      : AppColors.kiwiLime.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: AppColors.kiwiLime.withValues(alpha: 0.45),
                  ),
                ),
                child: Icon(
                  _isFinished
                      ? Icons.notifications_active_rounded
                      : Icons.timer_outlined,
                  size: 16,
                  color: _isFinished ? AppColors.nearBlack : AppColors.kiwiLime,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.restTimerTitle,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 160),
                      child: Align(
                        key: ValueKey<String>(statusText),
                        alignment: AlignmentDirectional.centerStart,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            statusText,
                            maxLines: 1,
                            style: textTheme.labelSmall?.copyWith(
                              color: _isFinished
                                  ? AppColors.kiwiLime
                                  : AppColors.secondaryGray,
                              fontWeight: _isFinished
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  _formatMmSs(_remainingSeconds),
                  style: textTheme.titleLarge?.copyWith(
                    color: _isFinished || _isRunning
                        ? AppColors.kiwiLime
                        : AppColors.offWhite,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: progress),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return LinearProgressIndicator(
                  value: value,
                  minHeight: 5,
                  backgroundColor: AppColors.nearBlack,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    _isFinished ? AppColors.kiwiLime : AppColors.kiwiLime,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final preset in _presets)
                _RestChip(
                  label: strings.restSecondsShort(preset),
                  selected: _selectedPresetSeconds == preset,
                  onTap: () => _selectPreset(preset),
                ),
              _RestChip(
                label: strings.restAdjustMinus15,
                selected: false,
                onTap: () => _adjustSeconds(-15),
              ),
              _RestChip(
                label: strings.restAdjustPlus15,
                selected: false,
                onTap: () => _adjustSeconds(15),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: IronButton(
                  label: primaryActionLabel,
                  icon: primaryActionIcon,
                  height: 38,
                  onPressed: _isRunning ? _pause : _startOrResume,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: IronButton(
                  label: strings.restReset,
                  variant: IronButtonVariant.secondary,
                  height: 38,
                  onPressed: _reset,
                ),
              ),
              const SizedBox(width: 8),
              IronButton(
                label: strings.restSkip,
                variant: IronButtonVariant.ghost,
                height: 38,
                onPressed: _skip,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RestChip extends StatelessWidget {
  const _RestChip({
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
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: selected ? AppColors.kiwiLime : AppColors.offWhite,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
