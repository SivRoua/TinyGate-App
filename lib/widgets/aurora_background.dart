import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Deep-navy canvas with slow, soft aurora light blooms. Motion is disabled
/// when the platform asks for reduced motion.
class AuroraBackground extends StatefulWidget {
  const AuroraBackground({super.key, required this.child, this.intensity = 1});

  final Widget child;
  final double intensity;

  @override
  State<AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<AuroraBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
      value: 0.35,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [AppColors.bgTop, AppColors.bg, Color(0xFF05080F)],
              stops: [0, 0.48, 1],
            ),
          ),
        ),
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            painter: _AuroraPainter(
              progress: _controller.value,
              intensity: widget.intensity,
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _AuroraPainter extends CustomPainter {
  const _AuroraPainter({required this.progress, required this.intensity});

  final double progress;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final shortest = math.min(size.width, size.height);
    final t = Curves.easeInOut.transform(progress);

    _blob(
      canvas,
      center: Offset(
        size.width * (0.08 + 0.10 * t),
        size.height * (0.06 + 0.05 * t),
      ),
      radius: shortest * 0.82,
      color: AppColors.accent,
      alpha: 0.22,
    );
    _blob(
      canvas,
      center: Offset(
        size.width * (0.98 - 0.12 * t),
        size.height * (0.16 + 0.08 * t),
      ),
      radius: shortest * 0.78,
      color: AppColors.cyan,
      alpha: 0.17,
    );
    _blob(
      canvas,
      center: Offset(
        size.width * (0.14 + 0.14 * t),
        size.height * (0.88 - 0.08 * t),
      ),
      radius: shortest * 0.86,
      color: AppColors.violet,
      alpha: 0.16,
    );
    _blob(
      canvas,
      center: Offset(
        size.width * (0.86 - 0.10 * t),
        size.height * (0.92 - 0.06 * t),
      ),
      radius: shortest * 0.65,
      color: const Color(0xFF14B8A6),
      alpha: 0.11,
    );
  }

  void _blob(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required Color color,
    required double alpha,
  }) {
    final scaled = (alpha * intensity).clamp(0.0, 1.0);
    if (scaled <= 0) return;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: scaled),
          color.withValues(alpha: scaled * 0.35),
          color.withValues(alpha: 0),
        ],
        stops: const [0, 0.45, 1],
      ).createShader(rect);
    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(_AuroraPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.intensity != intensity;
}
