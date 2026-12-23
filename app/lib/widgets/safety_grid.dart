import 'package:flutter/material.dart';

/// Telegram Secret Chat-style 4x4 visual key fingerprint identicon grid.
class SafetyGrid extends StatelessWidget {
  final List<int> values;
  final double size;
  final Color colorA;
  final Color colorB;

  const SafetyGrid({
    super.key,
    required this.values,
    this.size = 112,
    this.colorA = const Color(0xFF8B5CF6),
    this.colorB = const Color(0xFF06B6D4),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        boxShadow: [
          BoxShadow(color: colorA.withValues(alpha: 0.28), blurRadius: 20, spreadRadius: 1),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: CustomPaint(
          painter: _SafetyGridPainter(values: values, colorA: colorA, colorB: colorB),
        ),
      ),
    );
  }
}

class _SafetyGridPainter extends CustomPainter {
  final List<int> values;
  final Color colorA;
  final Color colorB;

  _SafetyGridPainter({required this.values, required this.colorA, required this.colorB});

  @override
  void paint(Canvas canvas, Size size) {
    final cellW = size.width / 4;
    final cellH = size.height / 4;
    final palette = [
      const Color(0xFF0F172A),
      colorA.withValues(alpha: 0.45),
      colorA,
      colorB.withValues(alpha: 0.65),
      colorB,
      const Color(0xFFF43F5E),
      const Color(0xFFF59E0B),
      const Color(0xFF10B981),
    ];

    for (var row = 0; row < 4; row++) {
      for (var col = 0; col < 4; col++) {
        final idx = row * 4 + col;
        final v = idx < values.length ? values[idx] : (idx * 3) % 16;
        final paint = Paint()..color = palette[v % palette.length];
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(col * cellW + 1.5, row * cellH + 1.5, cellW - 3, cellH - 3),
            const Radius.circular(4),
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SafetyGridPainter oldDelegate) => oldDelegate.values != values;
}
