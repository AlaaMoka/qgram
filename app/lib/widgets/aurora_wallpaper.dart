import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Animated Telegram-inspired aurora background with subtle geometric lattice overlay.
class AuroraWallpaper extends StatefulWidget {
  final QGramPalette palette;
  final bool animated;
  final Widget child;

  const AuroraWallpaper({
    super.key,
    required this.palette,
    required this.animated,
    required this.child,
  });

  @override
  State<AuroraWallpaper> createState() => _AuroraWallpaperState();
}

class _AuroraWallpaperState extends State<AuroraWallpaper> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 24))..repeat();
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
      builder: (context, child) {
        final t = widget.animated ? _ctrl.value : 0.12;
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _AuroraPainter(
                  palette: widget.palette,
                  progress: t,
                ),
              ),
            ),
            child!,
          ],
        );
      },
      child: widget.child,
    );
  }
}

class _AuroraPainter extends CustomPainter {
  final QGramPalette palette;
  final double progress;

  _AuroraPainter({required this.palette, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.bgBase);

    final angle = progress * math.pi * 2;
    final colors = palette.auroraColors;
    final opacity = palette.isDark ? 0.18 : 0.24;

    final orbs = [
      Offset(
        size.width * (0.22 + 0.12 * math.sin(angle)),
        size.height * (0.20 + 0.10 * math.cos(angle * 0.8)),
      ),
      Offset(
        size.width * (0.78 + 0.10 * math.cos(angle * 1.1)),
        size.height * (0.34 + 0.14 * math.sin(angle)),
      ),
      Offset(
        size.width * (0.50 + 0.16 * math.sin(angle * 0.7 + 1.5)),
        size.height * (0.82 + 0.08 * math.cos(angle)),
      ),
    ];

    for (var i = 0; i < orbs.length; i++) {
      final radius = math.max(size.width, size.height) * (i == 2 ? 0.55 : 0.45);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            colors[i % colors.length].withValues(alpha: opacity),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: orbs[i], radius: radius));
      canvas.drawCircle(orbs[i], radius, paint);
    }

    // Subtle Telegram-style geometric micro-doodle grid.
    final dotPaint = Paint()
      ..color = (palette.isDark ? Colors.white : palette.accent).withValues(alpha: palette.isDark ? 0.032 : 0.055)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    const step = 64.0;
    for (double x = 24; x < size.width; x += step) {
      for (double y = 24; y < size.height; y += step) {
        final phase = ((x + y) ~/ step) % 4;
        if (phase == 0) {
          canvas.drawCircle(Offset(x, y), 4.5, dotPaint);
        } else if (phase == 1) {
          canvas.drawLine(Offset(x - 4, y - 4), Offset(x + 4, y + 4), dotPaint);
          canvas.drawLine(Offset(x + 4, y - 4), Offset(x - 4, y + 4), dotPaint);
        } else if (phase == 2) {
          final path = Path()
            ..moveTo(x, y - 5)
            ..lineTo(x + 5, y)
            ..lineTo(x, y + 5)
            ..lineTo(x - 5, y)
            ..close();
          canvas.drawPath(path, dotPaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AuroraPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.palette.id != palette.id;
}
