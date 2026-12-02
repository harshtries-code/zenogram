import 'package:flutter/material.dart';

/// Vector Zenogram brand mark: gradient tile with a rounded Z glyph.
///
/// Drawn entirely in code so in-app branding and generated launcher
/// artwork share one source of truth. [cornerRadiusFactor] is a
/// fraction of the canvas size; pass 0 for full-bleed launcher art
/// (the OS applies its own mask).
class ZenogramMarkPainter extends CustomPainter {
  ZenogramMarkPainter({
    required this.backgroundStart,
    required this.backgroundEnd,
    this.cornerRadiusFactor = 0.22,
  });

  final Color backgroundStart;
  final Color backgroundEnd;
  final double cornerRadiusFactor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final background = Paint()
      ..shader = LinearGradient(
        colors: [backgroundStart, backgroundEnd],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(rect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect,
        Radius.circular(size.shortestSide * cornerRadiusFactor),
      ),
      background,
    );

    final luminance =
        (backgroundStart.computeLuminance() +
            backgroundEnd.computeLuminance()) /
        2;
    final glyphPaint = Paint()
      ..color = luminance > 0.55 ? const Color(0xFF1E1E1E) : Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.13
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final marginX = size.width * 0.24;
    final topY = size.height * 0.30;
    final bottomY = size.height * 0.70;
    canvas.drawPath(
      Path()
        ..moveTo(marginX, topY)
        ..lineTo(size.width - marginX, topY)
        ..lineTo(marginX, bottomY)
        ..lineTo(size.width - marginX, bottomY),
      glyphPaint,
    );
  }

  @override
  bool shouldRepaint(ZenogramMarkPainter oldDelegate) {
    return oldDelegate.backgroundStart != backgroundStart ||
        oldDelegate.backgroundEnd != backgroundEnd ||
        oldDelegate.cornerRadiusFactor != cornerRadiusFactor;
  }
}
