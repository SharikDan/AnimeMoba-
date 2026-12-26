import 'dart:ui';
import 'package:flutter/material.dart';
import '../engine.dart';
import 'components.dart';
import 'config.dart';

class WorldPainter extends CustomPainter {
  final World world;
  final Camera camera;

  WorldPainter({required this.world, required this.camera, required Listenable repaint}) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    camera.viewport = size;

    final bg = Paint()..color = const Color(0xFF1A2A1A);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bg);

    camera.apply(canvas);

    final lanePaint = Paint()..color = const Color(0xFF3A4A2A);
    for (final y in GameConfig.laneYs) {
      canvas.drawRect(
        Rect.fromLTWH(-10000, y - GameConfig.laneHeight / 2, GameConfig.worldWidth + 20000, GameConfig.laneHeight),
        lanePaint,
      );
    }

    final basePaint = Paint();
    basePaint.color = const Color(0xFF1E3F7A);
    canvas.drawCircle(Offset(GameConfig.blueBaseX, GameConfig.laneY), 140, basePaint);
    basePaint.color = const Color(0xFF7A1E1E);
    canvas.drawCircle(Offset(GameConfig.redBaseX, GameConfig.laneY), 140, basePaint);

    final paint = Paint()..style = PaintingStyle.fill;
    for (final id in world.query([Position, Renderable])) {
      if (world.has<DeadTag>(id)) continue;
      final h = world.get<Health>(id);
      if (h != null && !h.isAlive) continue;

      final pos = world.get<Position>(id)!.value;
      final rend = world.get<Renderable>(id)!;

      canvas.save();
      canvas.translate(pos.dx, pos.dy);

      paint.color = rend.color;
      if (rend.isSquare) {
        canvas.drawRect(Rect.fromCircle(center: Offset.zero, radius: rend.radius), paint);
      } else {
        canvas.drawCircle(Offset.zero, rend.radius, paint);
      }

      if (h != null && !world.has<ProjectileTag>(id)) {
        _drawBar(canvas, paint, rend.radius, h);
      }

      canvas.restore();
    }

    camera.restore(canvas);
  }

  void _drawBar(Canvas canvas, Paint paint, double radius, Health h) {
    final w = radius * 2;
    const bh = 5.0;
    final top = -radius - 12;
    paint.color = const Color(0x88000000);
    canvas.drawRect(Rect.fromLTWH(-radius, top, w, bh), paint);
    final frac = (h.current / h.max).clamp(0.0, 1.0);
    paint.color = const Color(0xFF44FF44);
    canvas.drawRect(Rect.fromLTWH(-radius, top, w * frac, bh), paint);
  }

  @override
  bool shouldRepaint(covariant WorldPainter oldDelegate) => false;
}