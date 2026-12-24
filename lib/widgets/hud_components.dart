import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Subtle sci-fi technical grid & controlled ambient glow background.
class HudGridBackground extends StatelessWidget {
  const HudGridBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(
            color: isDark ? AppTheme.darkBackground : AppTheme.lightBackground,
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _HudGridPainter(isDark: isDark),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _HudGridPainter extends CustomPainter {
  _HudGridPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    // Controlled ambient glow (top-right cyan, bottom-left subtle purple).
    final topGlow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.85, -0.9),
        radius: 1.05,
        colors: [
          (isDark ? AppTheme.cyanAccent : AppTheme.lightCyanAccent)
              .withValues(alpha: isDark ? 0.08 : 0.06),
          Colors.transparent,
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, topGlow);

    final bottomGlow = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.85, 0.9),
        radius: 0.95,
        colors: [
          (isDark ? AppTheme.cyberPurple : AppTheme.lightPurple)
              .withValues(alpha: isDark ? 0.065 : 0.04),
          Colors.transparent,
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, bottomGlow);

    // Fine technical grid lines.
    const step = 36.0;
    final gridPaint = Paint()
      ..color = (isDark ? AppTheme.cyanAccent : AppTheme.lightCyanAccent)
          .withValues(alpha: isDark ? 0.032 : 0.045)
      ..strokeWidth = 0.6;

    for (double x = 0; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _HudGridPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// Translucent glassmorphism container with thin luminous border & optional HUD ticks.
class GlassHudCard extends StatelessWidget {
  const GlassHudCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius = 18,
    this.accentColor,
    this.showCornerTicks = false,
    this.enableBlur = false,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? accentColor;
  final bool showCornerTicks;
  final bool enableBlur;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = accentColor ?? theme.colorScheme.primary;
    final bgColor = isDark
        ? AppTheme.darkCard.withValues(alpha: enableBlur ? 0.68 : 0.88)
        : AppTheme.lightCard.withValues(alpha: enableBlur ? 0.78 : 0.94);

    Widget content = Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: accent.withValues(alpha: isDark ? 0.22 : 0.18),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? accent.withValues(alpha: 0.06)
                : const Color(0xFF0F1B29).withValues(alpha: 0.05),
            blurRadius: isDark ? 16 : 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          if (showCornerTicks)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _CornerTicksPainter(
                    color: accent.withValues(alpha: isDark ? 0.65 : 0.45),
                    radius: borderRadius,
                  ),
                ),
              ),
            ),
          Material(
            type: MaterialType.transparency,
            child: onTap == null
                ? Padding(padding: padding, child: child)
                : InkWell(
                    onTap: onTap,
                    borderRadius: BorderRadius.circular(borderRadius),
                    child: Padding(padding: padding, child: child),
                  ),
          ),
        ],
      ),
    );

    if (enableBlur) {
      content = ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: content,
        ),
      );
    } else {
      content = ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: content,
      );
    }

    return content;
  }
}

class _CornerTicksPainter extends CustomPainter {
  _CornerTicksPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    const len = 10.0;
    const inset = 1.0;

    // Top-left bracket
    canvas.drawLine(
      const Offset(inset, inset + len),
      const Offset(inset, inset + 4),
      paint,
    );
    canvas.drawLine(
      const Offset(inset + 4, inset),
      const Offset(inset + len, inset),
      paint,
    );
    // Top-right bracket
    canvas.drawLine(
      Offset(size.width - inset - len, inset),
      Offset(size.width - inset - 4, inset),
      paint,
    );
    canvas.drawLine(
      Offset(size.width - inset, inset + 4),
      Offset(size.width - inset, inset + len),
      paint,
    );
    // Bottom-right bracket
    canvas.drawLine(
      Offset(size.width - inset, size.height - inset - len),
      Offset(size.width - inset, size.height - inset - 4),
      paint,
    );
    canvas.drawLine(
      Offset(size.width - inset - 4, size.height - inset),
      Offset(size.width - inset - len, size.height - inset),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _CornerTicksPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Subtle breathing luminous indicator dot used for live protocol headers.
class BreathingGlowDot extends StatefulWidget {
  const BreathingGlowDot({
    super.key,
    required this.color,
    this.size = 7,
  });

  final Color color;
  final double size;

  @override
  State<BreathingGlowDot> createState() => _BreathingGlowDotState();
}

class _BreathingGlowDotState extends State<BreathingGlowDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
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
      builder: (context, _) {
        final glow = 0.25 + (_controller.value * 0.45);
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            color: widget.color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: glow),
                blurRadius: 4 + (_controller.value * 5),
                spreadRadius: _controller.value * 1.2,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Technical uppercase section header with glowing indicator and optional counter.
class HudSectionHeader extends StatelessWidget {
  const HudSectionHeader({
    super.key,
    required this.title,
    this.counter,
    this.icon,
    this.accentColor,
  });

  final String title;
  final String? counter;
  final IconData? icon;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = accentColor ?? theme.colorScheme.primary;

    return Row(
      children: [
        BreathingGlowDot(color: accent, size: 6.5),
        const SizedBox(width: 8),
        if (icon != null) ...[
          Icon(icon, size: 15, color: accent),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: Text(
            title.toUpperCase(),
            style: AppTheme.hudLabelStyle(
              context,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.onSurface,
              letterSpacing: 1.5,
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 24,
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  accent.withValues(alpha: 0.4),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        if (counter != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: accent.withValues(alpha: 0.28)),
            ),
            child: Text(
              counter!,
              style: AppTheme.monoStyle(
                context,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: accent,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Subtle reactive press animation wrapper for buttons & interactive cards.
class HudReactiveTap extends StatefulWidget {
  const HudReactiveTap({
    super.key,
    required this.child,
    this.onTap,
  });

  final Widget child;
  final VoidCallback? onTap;

  @override
  State<HudReactiveTap> createState() => _HudReactiveTapState();
}

class _HudReactiveTapState extends State<HudReactiveTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap?.call();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Subtle staggered fade + slide-up entrance animation.
class AnimatedHudEntrance extends StatelessWidget {
  const AnimatedHudEntrance({
    super.key,
    required this.child,
    this.delayMs = 0,
  });

  final Widget child;
  final int delayMs;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 340 + delayMs.clamp(0, 320)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 12),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
