import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../utils/app_colors.dart';

/// Tactile press-scale wrapper providing responsive pointer press feedback
/// and subtle desktop hover response without interfering with inner tap targets.
class TactileScaleButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final double pressedScale;
  final double hoverScale;
  final BorderRadius? borderRadius;

  const TactileScaleButton({
    super.key,
    required this.child,
    this.onPressed,
    this.pressedScale = 0.96,
    this.hoverScale = 1.015,
    this.borderRadius,
  });

  @override
  State<TactileScaleButton> createState() => _TactileScaleButtonState();
}

class _TactileScaleButtonState extends State<TactileScaleButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final targetScale = !enabled
        ? 1.0
        : (_pressed
            ? widget.pressedScale
            : (_hovered ? widget.hoverScale : 1.0));

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) {
        if (enabled && !_hovered) setState(() => _hovered = true);
      },
      onExit: (_) {
        if (_hovered || _pressed) {
          setState(() {
            _hovered = false;
            _pressed = false;
          });
        }
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled
            ? (_) {
                setState(() => _pressed = false);
                widget.onPressed?.call();
              }
            : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        child: AnimatedScale(
          scale: targetScale,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Damped horizontal error shake container triggered whenever [shakeTrigger] increments.
class ShakeErrorBox extends StatefulWidget {
  final int shakeTrigger;
  final Widget child;

  const ShakeErrorBox({
    super.key,
    required this.shakeTrigger,
    required this.child,
  });

  @override
  State<ShakeErrorBox> createState() => _ShakeErrorBoxState();
}

class _ShakeErrorBoxState extends State<ShakeErrorBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
  );

  @override
  void didUpdateWidget(covariant ShakeErrorBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.shakeTrigger != oldWidget.shakeTrigger &&
        widget.shakeTrigger > 0) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value;
        final decay = 1.0 - t;
        final dx = math.sin(t * math.pi * 6) * 8.0 * decay;
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: widget.child,
    );
  }
}

/// Data model for a single drifting callout pop inside [FloatingBurstHost].
class FloatingBurstEvent {
  final int id;
  final String label;
  final Color color;
  final IconData? icon;

  const FloatingBurstEvent({
    required this.id,
    required this.label,
    required this.color,
    this.icon,
  });
}

/// Controller that triggers arcade callout pops (`+25 PTS`, `3x COMBO`, `+2s`)
/// cleanly without memory leaks or dangling timers.
class FloatingBurstController extends ChangeNotifier {
  final List<FloatingBurstEvent> _events = [];
  final List<Timer> _cleanupTimers = [];
  int _nextId = 1;

  List<FloatingBurstEvent> get events => List.unmodifiable(_events);

  void emit(
    String label, {
    Color color = AppColors.brandLime,
    IconData? icon,
  }) {
    final id = _nextId++;
    _events.add(
      FloatingBurstEvent(id: id, label: label, color: color, icon: icon),
    );
    if (_events.length > 4) {
      _events.removeAt(0);
    }
    notifyListeners();

    late final Timer timer;
    timer = Timer(const Duration(milliseconds: 950), () {
      _cleanupTimers.remove(timer);
      _events.removeWhere((e) => e.id == id);
      notifyListeners();
    });
    _cleanupTimers.add(timer);
  }

  @override
  void dispose() {
    for (final t in _cleanupTimers) {
      t.cancel();
    }
    _cleanupTimers.clear();
    super.dispose();
  }
}

/// Positioned drifting arcade burst overlay anchored above gameplay content.
class FloatingBurstHost extends StatelessWidget {
  final FloatingBurstController controller;
  final Widget child;
  final Alignment alignment;

  const FloatingBurstHost({
    super.key,
    required this.controller,
    required this.child,
    this.alignment = Alignment.topCenter,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                final items = controller.events;
                if (items.isEmpty) return const SizedBox.shrink();
                return Align(
                  alignment: alignment,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final event in items)
                          _SingleBurstPill(
                            key: ValueKey('burst-${event.id}'),
                            event: event,
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _SingleBurstPill extends StatefulWidget {
  final FloatingBurstEvent event;

  const _SingleBurstPill({super.key, required this.event});

  @override
  State<_SingleBurstPill> createState() => _SingleBurstPillState();
}

class _SingleBurstPillState extends State<_SingleBurstPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(_controller.value);
        final opacity = t < 0.2
            ? (t / 0.2)
            : (1.0 - ((t - 0.2) / 0.8)).clamp(0.0, 1.0);
        return Transform.translate(
          offset: Offset(0, -28 * t),
          child: Opacity(opacity: opacity, child: child),
        );
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLowest.withAlpha(235),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: widget.event.color.withAlpha(190),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(110),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.event.icon != null) ...[
                  Icon(widget.event.icon, size: 14, color: widget.event.color),
                  const SizedBox(width: 5),
                ],
                Text(
                  widget.event.label,
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    color: widget.event.color,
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

/// Smooth animated integer counter for results, scores, and earned XP.
class AnimatedStatRollup extends StatelessWidget {
  final int target;
  final String prefix;
  final String suffix;
  final TextStyle? style;
  final Duration duration;

  const AnimatedStatRollup({
    super.key,
    required this.target,
    this.prefix = '',
    this.suffix = '',
    this.style,
    this.duration = const Duration(milliseconds: 650),
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: target.toDouble()),
      duration: duration,
      curve: Curves.easeOutExpo,
      builder: (context, val, _) {
        final shown = val.round();
        return Text('$prefix$shown$suffix', style: style);
      },
    );
  }
}

/// Expanding concentric sonar ring animation for Spot the Difference hit/miss cues.
class SonarPulseRing extends StatefulWidget {
  final Color color;
  final bool isError;
  final double size;

  const SonarPulseRing({
    super.key,
    required this.color,
    this.isError = false,
    this.size = 56,
  });

  @override
  State<SonarPulseRing> createState() => _SonarPulseRingState();
}

class _SonarPulseRingState extends State<SonarPulseRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 580),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = Curves.easeOutCubic.transform(_controller.value);
          final alpha = ((1.0 - t) * 220).round().clamp(0, 255);
          return SizedBox(
            width: widget.size,
            height: widget.size,
            child: CustomPaint(
              painter: _SonarRingPainter(
                progress: t,
                color: widget.color.withAlpha(alpha),
                isError: widget.isError,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SonarRingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final bool isError;

  const _SonarRingPainter({
    required this.progress,
    required this.color,
    required this.isError,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.width / 2;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 * (1.0 - progress * 0.5);

    if (isError) {
      final arm = maxR * 0.36 * (0.65 + 0.35 * progress);
      canvas.drawLine(
        center - Offset(arm, arm),
        center + Offset(arm, arm),
        stroke,
      );
      canvas.drawLine(
        center + Offset(arm, -arm),
        center - Offset(arm, -arm),
        stroke,
      );
      canvas.drawCircle(center, maxR * (0.4 + 0.5 * progress), stroke);
    } else {
      canvas.drawCircle(center, maxR * (0.25 + 0.72 * progress), stroke);
      if (progress > 0.15) {
        canvas.drawCircle(
          center,
          maxR * (0.15 + 0.55 * progress),
          stroke..strokeWidth = 1.4,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SonarRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.isError != isError;
}
