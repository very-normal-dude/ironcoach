import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Reusable tactile press & micro-interaction wrapper for IRON COACH.
///
/// Applies subtle scale press feedback (`~0.965`) with a short finite curve
/// and optional [HapticFeedback.lightImpact] on press.
///
/// When [onTap] and [onLongPress] are omitted, it observes pointer events via
/// [Listener] so wrapped Material buttons and [InkWell] widgets retain their
/// native ripple, semantics, and gesture handling.
class IronTactile extends StatefulWidget {
  const IronTactile({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.965,
    this.duration = const Duration(milliseconds: 120),
    this.curve = Curves.easeOutCubic,
    this.enableHaptics = true,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final Duration duration;
  final Curve curve;
  final bool enableHaptics;
  final bool enabled;

  @override
  State<IronTactile> createState() => _IronTactileState();
}

class _IronTactileState extends State<IronTactile> {
  bool _isPressed = false;

  void _setPressed(bool pressed, {bool triggerHaptic = false}) {
    if (!widget.enabled) {
      if (_isPressed && mounted) {
        setState(() => _isPressed = false);
      }
      return;
    }
    if (triggerHaptic && widget.enableHaptics && pressed && !_isPressed) {
      HapticFeedback.lightImpact();
    }
    if (_isPressed != pressed && mounted) {
      setState(() => _isPressed = pressed);
    }
  }

  @override
  void didUpdateWidget(covariant IronTactile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && _isPressed) {
      _isPressed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scaled = AnimatedScale(
      scale: (_isPressed && widget.enabled) ? widget.pressedScale : 1.0,
      duration: widget.duration,
      curve: widget.curve,
      child: widget.child,
    );

    if (widget.onTap != null || widget.onLongPress != null) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.enabled
            ? (_) => _setPressed(true, triggerHaptic: true)
            : null,
        onTapUp: widget.enabled ? (_) => _setPressed(false) : null,
        onTapCancel: widget.enabled ? () => _setPressed(false) : null,
        onTap: widget.enabled ? widget.onTap : null,
        onLongPress: widget.enabled ? widget.onLongPress : null,
        child: scaled,
      );
    }

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: widget.enabled
          ? (_) => _setPressed(true, triggerHaptic: true)
          : null,
      onPointerUp: widget.enabled ? (_) => _setPressed(false) : null,
      onPointerCancel: widget.enabled ? (_) => _setPressed(false) : null,
      child: scaled,
    );
  }
}
