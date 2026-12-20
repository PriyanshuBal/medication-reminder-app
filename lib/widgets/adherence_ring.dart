import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Holographic circular HUD gauge with outer tick marks, gradient arc, and glow.
class AdherenceRing extends StatelessWidget {
  const AdherenceRing({
    super.key,
    required this.progress,
    this.size = 82,
    this.strokeWidth = 7.5,
    this.trackColor,
    this.progressColor,
    this.centerLabel,
  });

  final double progress;
  final double size;
  final double strokeWidth;
  final Color? trackColor;
  final Color? progressColor;
  final Widget? centerLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final clamped = progress.clamp(0.0, 1.0);
    final percent = (clamped * 100).round();
    final primary = progressColor ?? theme.colorScheme.primary;
    final secondary = isDark ? AppTheme.neonBlue : AppTheme.lightBlue;
    final tertiary = isDark ? AppTheme.cyberPurple : AppTheme.lightPurple;

    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: clamped),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) {
          return CustomPaint(
            painter: _HudRingPainter(
              progress: value,
              strokeWidth: strokeWidth,
              isDark: isDark,
              trackColor: trackColor ??
                  primary.withValues(alpha: isDark ? 0.14 : 0.12),
              primaryColor: primary,
              secondaryColor: secondary,
              tertiaryColor: tertiary,
            ),
            child: Center(
              child: child ??
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$percent%',
                        style: AppTheme.monoStyle(
                          context,
                          fontSize: size * 0.21,
                          fontWeight: FontWeight.w800,
                          color: theme.colorScheme.onSurface,
                          letterSpacing: -0.2,
                        ),
                      ),
                      Text(
                        'SYNC',
                        style: AppTheme.hudLabelStyle(
                          context,
                          fontSize: (size * 0.09).clamp(7.5, 9.5),
                          color: primary,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ],
                  ),
            ),
          );
        },
        child: centerLabel,
      ),
    );
  }
}

class _HudRingPainter extends CustomPainter {
  _HudRingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.isDark,
    required this.trackColor,
    required this.primaryColor,
    required this.secondaryColor,
    required this.tertiaryColor,
  });

  final double progress;
  final double strokeWidth;
  final bool isDark;
  final Color trackColor;
  final Color primaryColor;
  final Color secondaryColor;
  final Color tertiaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = math.min(size.width, size.height) / 2;
    final arcRadius = outerRadius - strokeWidth - 5;

    // Fine outer HUD tick ring.
    const tickCount = 24;
    final tickPaint = Paint()
      ..color = primaryColor.withValues(alpha: isDark ? 0.26 : 0.2)
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < tickCount; i++) {
      final angle = (2 * math.pi * i / tickCount) - math.pi / 2;
      final isMajor = i % 6 == 0;
      final inner = outerRadius - (isMajor ? 4.5 : 2.8);
      final p1 = Offset(
        center.dx + inner * math.cos(angle),
        center.dy + inner * math.sin(angle),
      );
      final p2 = Offset(
        center.dx + outerRadius * math.cos(angle),
        center.dy + outerRadius * math.sin(angle),
      );
      canvas.drawLine(p1, p2, tickPaint);
    }

    // Track circle.
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, arcRadius, trackPaint);

    // Subtle inner dashed-feel guide circle.
    final innerGuidePaint = Paint()
      ..color = primaryColor.withValues(alpha: isDark ? 0.12 : 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    canvas.drawCircle(center, arcRadius - strokeWidth * 0.9, innerGuidePaint);

    if (progress > 0) {
      final rect = Rect.fromCircle(center: center, radius: arcRadius);
      final sweepAngle = 2 * math.pi * progress;

      final gradient = SweepGradient(
        startAngle: 0,
        endAngle: 2 * math.pi,
        colors: [
          primaryColor,
          secondaryColor,
          tertiaryColor,
          primaryColor,
        ],
        stops: const [0.0, 0.45, 0.78, 1.0],
        transform: const GradientRotation(-math.pi / 2),
      );

      // Controlled outer bloom glow.
      if (isDark) {
        final glowPaint = Paint()
          ..shader = gradient.createShader(rect)
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth + 3
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
        canvas.drawArc(rect, -math.pi / 2, sweepAngle, false, glowPaint);
      }

      // Crisp primary progress arc.
      final progressPaint = Paint()
        ..shader = gradient.createShader(rect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, -math.pi / 2, sweepAngle, false, progressPaint);

      // Leading glowing tip dot.
      final tipAngle = -math.pi / 2 + sweepAngle;
      final tip = Offset(
        center.dx + arcRadius * math.cos(tipAngle),
        center.dy + arcRadius * math.sin(tipAngle),
      );
      canvas.drawCircle(
        tip,
        strokeWidth * 0.46,
        Paint()..color = isDark ? Colors.white : primaryColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HudRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.isDark != isDark;
  }
}
