import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Slow drifting aurora gradient backdrop for Splash & Login (60fps native Flutter).
class CinematicBackdrop extends StatefulWidget {
  final Widget child;
  const CinematicBackdrop({super.key, required this.child});

  @override
  State<CinematicBackdrop> createState() => _CinematicBackdropState();
}

class _CinematicBackdropState extends State<CinematicBackdrop> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 12))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final t = _ctrl.value;
        final dx = math.sin(t * math.pi * 2) * 32;
        final dy = math.cos(t * math.pi * 2) * 26;
        return Stack(
          fit: StackFit.expand,
          children: [
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? const [Color(0xFF060A14), Color(0xFF0D172A), Color(0xFF091221)]
                      : const [Color(0xFFF0F6FF), Color(0xFFF8FAFC), Color(0xFFE6F4F1)],
                ),
              ),
            ),
            Positioned(
              top: -70 + dy,
              left: -50 + dx,
              child: _glowOrb(
                size: 260,
                color: isDark ? const Color(0xFF0284C7).withOpacity(0.24) : const Color(0xFF38BDF8).withOpacity(0.25),
              ),
            ),
            Positioned(
              bottom: -80 - dy,
              right: -40 - dx,
              child: _glowOrb(
                size: 300,
                color: isDark ? const Color(0xFF10B981).withOpacity(0.18) : const Color(0xFF34D399).withOpacity(0.22),
              ),
            ),
            Positioned(
              top: 220 - dx * 0.5,
              right: -80 + dy * 0.6,
              child: _glowOrb(
                size: 200,
                color: isDark ? const Color(0xFF6366F1).withOpacity(0.18) : const Color(0xFF6366F1).withOpacity(0.12),
              ),
            ),
            if (child != null) child,
          ],
        );
      },
      child: widget.child,
    );
  }

  Widget _glowOrb({required double size, required Color color}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, color.withOpacity(0.0)],
        ),
      ),
    );
  }
}

/// Frosted glass panel used over dark/light aurora surfaces.
class FrostedGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;

  const FrostedGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            color: isDark
                ? const Color(0xFF111B2E).withOpacity(0.78)
                : Colors.white.withOpacity(0.86),
            border: Border.all(
              color: isDark
                  ? const Color(0xFF38BDF8).withOpacity(0.22)
                  : Colors.white.withOpacity(0.95),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: (isDark ? Colors.black : const Color(0xFF0F3A66)).withOpacity(isDark ? 0.42 : 0.10),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Staggered fade + smooth slide entrance for cards and dashboard rows.
class CinematicEntrance extends StatelessWidget {
  final Widget child;
  final int index;
  final Duration duration;

  const CinematicEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = const Duration(milliseconds: 420),
  });

  @override
  Widget build(BuildContext context) {
    final clampedDelay = Duration(milliseconds: (index.clamp(0, 8)) * 45);
    final total = duration + clampedDelay;
    final startFrac = clampedDelay.inMilliseconds / total.inMilliseconds;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: total,
      curve: Interval(startFrac.clamp(0.0, 0.8), 1.0, curve: Curves.easeOutCubic),
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 14),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// Smooth numeric count-up animation for KPI metrics.
class AnimatedMetricText extends StatelessWidget {
  final int value;
  final String prefix;
  final String suffix;
  final TextStyle style;

  const AnimatedMetricText({
    super.key,
    required this.value,
    this.prefix = '',
    this.suffix = '',
    required this.style,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (_, val, __) {
        return Text('$prefix${val.round()}$suffix', style: style);
      },
    );
  }
}

/// Soft breathing neon indicator for ON DUTY / LIVE / ALERT status pills.
class LivePulseIndicator extends StatefulWidget {
  final Color color;
  final double size;

  const LivePulseIndicator({super.key, required this.color, this.size = 8});

  @override
  State<LivePulseIndicator> createState() => _LivePulseIndicatorState();
}

class _LivePulseIndicatorState extends State<LivePulseIndicator> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);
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
        final halo = widget.size + (_ctrl.value * 7);
        return SizedBox(
          width: widget.size + 8,
          height: widget.size + 8,
          child: Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: halo,
                  height: halo,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color.withOpacity(0.32 * (1 - _ctrl.value * 0.6)),
                  ),
                ),
                Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Tactile press-scale wrapper + glowing left accent stripe card for Fleet Stations.
class AccentStationCard extends StatefulWidget {
  final Color accentColor;
  final VoidCallback onTap;
  final Widget child;

  const AccentStationCard({
    super.key,
    required this.accentColor,
    required this.onTap,
    required this.child,
  });

  @override
  State<AccentStationCard> createState() => _AccentStationCardState();
}

class _AccentStationCardState extends State<AccentStationCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return AnimatedScale(
      scale: _pressed ? 0.985 : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOut,
      child: Container(
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark ? widget.accentColor.withOpacity(0.30) : context.borderColor,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: (isDark ? Colors.black : const Color(0xFF0F172A)).withOpacity(isDark ? 0.28 : 0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTapDown: (_) => setState(() => _pressed = true),
              onTapCancel: () => setState(() => _pressed = false),
              onTapUp: (_) => setState(() => _pressed = false),
              onTap: widget.onTap,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      width: 4.5,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [widget.accentColor, widget.accentColor.withOpacity(0.55)],
                        ),
                      ),
                    ),
                    Expanded(child: widget.child),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Smooth cinematic fade + slide navigation transition.
class FadeSlidePageRoute<T> extends PageRouteBuilder<T> {
  final WidgetBuilder builder;

  FadeSlidePageRoute({required this.builder})
      : super(
          transitionDuration: const Duration(milliseconds: 300),
          reverseTransitionDuration: const Duration(milliseconds: 240),
          pageBuilder: (context, animation, secondaryAnimation) => builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(begin: const Offset(0.03, 0), end: Offset.zero).animate(curved),
                child: child,
              ),
            );
          },
        );
}
