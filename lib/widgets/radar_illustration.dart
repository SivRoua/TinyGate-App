import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Animated radar rings around a glowing gateway glyph. Used on the home
/// hero and while the app is scanning for the gateway.
class RadarIllustration extends StatefulWidget {
  const RadarIllustration({
    super.key,
    this.size = 210,
    this.icon = Icons.hub_rounded,
    this.compact = false,
  });

  final double size;
  final IconData icon;
  final bool compact;

  @override
  State<RadarIllustration> createState() => _RadarIllustrationState();
}

class _RadarIllustrationState extends State<RadarIllustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _controller.stop();
      _controller.value = 0.25;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glyphSize = widget.compact ? widget.size * 0.38 : widget.size * 0.36;
    return SizedBox.square(
      dimension: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => CustomPaint(
              size: Size.square(widget.size),
              painter: _RadarPainter(progress: _controller.value),
            ),
          ),
          Container(
            width: glyphSize,
            height: glyphSize,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(glyphSize * 0.32),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF5EEAD4),
                  AppColors.accentBright,
                  AppColors.accent,
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.accent.withValues(alpha: 0.42),
                  blurRadius: 30,
                  spreadRadius: 2,
                ),
                BoxShadow(
                  color: AppColors.cyan.withValues(alpha: 0.18),
                  blurRadius: 46,
                  spreadRadius: 4,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Icon(
              widget.icon,
              size: glyphSize * 0.52,
              color: AppColors.onAccent,
            ),
          ),
        ],
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = size.shortestSide * 0.48;

    // Radar sweep: a soft rotating wedge inside the outer ring.
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(progress * math.pi * 2);
    final sweepRect = Rect.fromCircle(center: Offset.zero, radius: maxRadius);
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi / 2.2,
        colors: [
          AppColors.accent.withValues(alpha: 0),
          AppColors.accent.withValues(alpha: 0.24),
        ],
      ).createShader(sweepRect);
    canvas.drawCircle(Offset.zero, maxRadius, sweepPaint);
    canvas.restore();

    // Concentric rings.
    for (var index = 1; index <= 3; index++) {
      final radius = maxRadius * (index * 0.29);
      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = index == 3 ? 1.4 : 1.1
        ..color = Colors.white.withValues(alpha: index == 3 ? 0.18 : 0.09);
      canvas.drawCircle(center, radius, ringPaint);
    }

    // Orbiting nodes (two sensors and a link pulse).
    final orbits = [
      (radiusFactor: 0.58, speed: 1.0, phase: 0.15, color: AppColors.cyan, r: 3.4),
      (radiusFactor: 0.86, speed: -0.72, phase: 0.55, color: AppColors.accentBright, r: 3.0),
      (radiusFactor: 0.86, speed: -0.72, phase: 0.80, color: AppColors.violet, r: 2.6),
    ];
    for (final node in orbits) {
      final angle =
          node.phase * math.pi * 2 + progress * math.pi * 2 * node.speed;
      final offset = Offset(
        center.dx + math.cos(angle) * maxRadius * node.radiusFactor,
        center.dy + math.sin(angle) * maxRadius * node.radiusFactor,
      );
      canvas.drawCircle(
        offset,
        node.r + 5,
        Paint()..color = node.color.withValues(alpha: 0.12),
      );
      canvas.drawCircle(offset, node.r, Paint()..color = node.color);
    }

    // Outer pulse ring that expands and fades.
    final pulseRadius = maxRadius * (0.55 + 0.45 * progress);
    final pulsePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = AppColors.accentBright.withValues(alpha: 0.30 * (1 - progress));
    canvas.drawCircle(center, pulseRadius, pulsePaint);
  }

  @override
  bool shouldRepaint(_RadarPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
