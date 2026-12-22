import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

/// Custom Motion / Anime.js-inspired easing curves
class MotionCurves {
  static const Curve easeOutExpo = Cubic(0.16, 1.0, 0.3, 1.0);
  static const Curve easeOutQuint = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Curve springBack = Cubic(0.34, 1.56, 0.64, 1.0);
}

/// Motion-style PageRoute with smooth scale + fade + slide physics.
class MotionPageRoute<T> extends PageRouteBuilder<T> {
  final Widget page;

  MotionPageRoute({required this.page})
      : super(
          transitionDuration: const Duration(milliseconds: 340),
          reverseTransitionDuration: const Duration(milliseconds: 260),
          pageBuilder: (context, animation, secondaryAnimation) => page,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: MotionCurves.easeOutExpo,
              reverseCurve: Curves.easeInCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.045),
                  end: Offset.zero,
                ).animate(curved),
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.95, end: 1.0).animate(curved),
                  child: child,
                ),
              ),
            );
          },
        );
}

/// Framer Motion `whileTap` equivalent with true SpringSimulation rebound.
class MotionSpringPress extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final bool enableHaptic;

  const MotionSpringPress({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.93,
    this.enableHaptic = true,
  });

  @override
  State<MotionSpringPress> createState() => _MotionSpringPressState();
}

class _MotionSpringPressState extends State<MotionSpringPress>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(vsync: this, value: 1.0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateTo(double target, {double velocity = 0}) {
    const spring = SpringDescription(mass: 1.0, stiffness: 420.0, damping: 22.0);
    final sim = SpringSimulation(spring, _controller.value, target, velocity);
    _controller.animateWith(sim);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: (_) => _animateTo(widget.pressedScale),
      onTapUp: (_) {
        _animateTo(1.0, velocity: 2.2);
        if (widget.enableHaptic) HapticFeedback.selectionClick();
        widget.onTap?.call();
      },
      onTapCancel: () => _animateTo(1.0),
      onLongPress: widget.onLongPress,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, child) => Transform.scale(
          scale: _controller.value,
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Anime.js-style staggered entrance animation (slide + scale + fade).
class MotionStaggeredItem extends StatefulWidget {
  final int index;
  final Widget child;
  final int maxStaggerCount;
  final Duration duration;
  final Offset offset;

  const MotionStaggeredItem({
    super.key,
    required this.index,
    required this.child,
    this.maxStaggerCount = 14,
    this.duration = const Duration(milliseconds: 380),
    this.offset = const Offset(0, 18),
  });

  @override
  State<MotionStaggeredItem> createState() => _MotionStaggeredItemState();
}

class _MotionStaggeredItemState extends State<MotionStaggeredItem>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration);
    _anim = CurvedAnimation(parent: _ctrl, curve: MotionCurves.easeOutQuint);
    final delayMs = (widget.index % widget.maxStaggerCount) * 26;
    Future.delayed(Duration(milliseconds: delayMs), () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, child) {
        final v = _anim.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(
              widget.offset.dx * (1 - v),
              widget.offset.dy * (1 - v),
            ),
            child: Transform.scale(
              scale: 0.94 + (0.06 * v),
              child: child,
            ),
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Breathing / pulsing Nothing-style empty-state or status ring.
class MotionPulseRing extends StatefulWidget {
  final Widget child;
  final Color ringColor;
  final double size;

  const MotionPulseRing({
    super.key,
    required this.child,
    this.ringColor = const Color(0xFFD71921),
    this.size = 110,
  });

  @override
  State<MotionPulseRing> createState() => _MotionPulseRingState();
}

class _MotionPulseRingState extends State<MotionPulseRing>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _ctrl,
            builder: (_, __) {
              final t = _ctrl.value;
              final scale = 0.72 + (0.45 * t);
              final opacity = (1.0 - t) * 0.45;
              return Transform.scale(
                scale: scale,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: widget.ringColor.withOpacity(opacity),
                      width: 2,
                    ),
                  ),
                ),
              );
            },
          ),
          AnimatedBuilder(
            animation: _ctrl,
            builder: (_, child) {
              final dy = math.sin(_ctrl.value * 2 * math.pi) * 4.0;
              return Transform.translate(
                offset: Offset(0, dy),
                child: child,
              );
            },
            child: widget.child,
          ),
        ],
      ),
    );
  }
}

/// Smooth rolling integer counter (anime.js count-up effect).
class MotionAnimatedCounter extends StatelessWidget {
  final int value;
  final TextStyle style;
  final String prefix;
  final String suffix;

  const MotionAnimatedCounter({
    super.key,
    required this.value,
    required this.style,
    this.prefix = '',
    this.suffix = '',
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: value, end: value),
      duration: const Duration(milliseconds: 350),
      curve: MotionCurves.easeOutExpo,
      builder: (_, val, __) => Text('$prefix$val$suffix', style: style),
    );
  }
}

/// Dark-mode Nothing shimmer placeholder for loading thumbnails.
class MotionShimmer extends StatefulWidget {
  final double borderRadius;

  const MotionShimmer({super.key, this.borderRadius = 4});

  @override
  State<MotionShimmer> createState() => _MotionShimmerState();
}

class _MotionShimmerState extends State<MotionShimmer>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final slide = (_ctrl.value * 2) - 1;
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              begin: Alignment(slide - 0.8, -0.3),
              end: Alignment(slide + 0.8, 0.3),
              colors: const [
                Color(0xFF141618),
                Color(0xFF22262A),
                Color(0xFF141618),
              ],
            ),
          ),
        );
      },
    );
  }
}
