import 'dart:ui';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

class Arena extends PositionComponent {
  Arena({required Vector2 size}) : super(size: size, position: Vector2.zero());

  @override
  void render(Canvas canvas) {
    final gridPaint = Paint()
      ..color = const Color(0x22FF0066)
      ..strokeWidth = 1;

    for (double x = 0; x < size.x; x += 50) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.y), gridPaint);
    }
    for (double y = 0; y < size.y; y += 50) {
      canvas.drawLine(Offset(0, y), Offset(size.x, y), gridPaint);
    }

    final borderPaint = Paint()
      ..shader = LinearGradient(
        colors: [const Color(0xFFFF0066), const Color(0xFF6600FF), const Color(0xFFFF0066)],
      ).createShader(Rect.fromLTWH(0, 0, size.x, size.y))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    
    canvas.drawRect(Rect.fromLTWH(2, 2, size.x - 4, size.y - 4), borderPaint);
  }
}
