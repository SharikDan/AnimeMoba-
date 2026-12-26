import 'dart:ui';
import 'package:flutter/material.dart';
import '../engine.dart';
import 'components.dart';
import 'config.dart';

class Minimap extends StatelessWidget {
  final World world;
  final Camera camera;

  const Minimap({super.key, required this.world, required this.camera});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 150,
      height: 150,
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.7),
        border: Border.all(color: Colors.white54, width: 1.5),
        borderRadius: BorderRadius.circular(4),
      ),
      child: CustomPaint(
        painter: _MinimapPainter(world: world, camera: camera),
      ),
    );
  }
}

class _MinimapPainter extends CustomPainter {
  final World world;
  final Camera camera;

  _MinimapPainter({required this.world, required this.camera});

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / GameConfig.worldWidth;
    final sy = size.height / GameConfig.worldHeight;

    final lanePaint = Paint()..color = const Color(0xFF3A4A2A);
    for (final y in GameConfig.laneYs) {
      canvas.drawRect(
        Rect.fromLTWH(0, y * sy - 4, size.width, 8),
        lanePaint,
      );
    }

    final labelStyle = TextStyle(
      color: Colors.white.withOpacity(0.7),
      fontSize: 9,
      fontWeight: FontWeight.bold,
    );
    final labels = ['TOP', 'MID', 'BOT'];
    for (int i = 0; i < GameConfig.laneYs.length; i++) {
      final tp = TextPainter(
        text: TextSpan(text: labels[i], style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(4, GameConfig.laneYs[i] * sy - tp.height / 2));
    }

    final baseBlue = Paint()..color = const Color(0xFF1E3F7A);
    final baseRed = Paint()..color = const Color(0xFF7A1E1E);
    canvas.drawCircle(Offset(GameConfig.blueBaseX * sx, GameConfig.laneY * sy), 8, baseBlue);
    canvas.drawCircle(Offset(GameConfig.redBaseX * sx, GameConfig.laneY * sy), 8, baseRed);

    for (final id in world.query([TowerTag, Position, TeamComp, Health]).toList()) {
      if (!world.get<Health>(id)!.isAlive) continue;
      if (world.has<DeadTag>(id)) continue;
      final pos = world.get<Position>(id)!.value;
      final team = world.get<TeamComp>(id)!.team;
      final p = Paint()..color = team == Team.blue ? const Color(0xFF4488FF) : const Color(0xFFFF4444);
      canvas.drawRect(
        Rect.fromCenter(center: Offset(pos.dx * sx, pos.dy * sy), width: 7, height: 7),
        p,
      );
    }

    for (final id in world.query([HeroTag, Position, Health]).toList()) {
      if (!world.get<Health>(id)!.isAlive) continue;
      if (world.has<DeadTag>(id)) continue;
      final pos = world.get<Position>(id)!.value;
      final isPlayer = id == world.playerHeroId;
      final p = Paint()..color = isPlayer ? Colors.yellow : Colors.orange;
      canvas.drawCircle(Offset(pos.dx * sx, pos.dy * sy), isPlayer ? 5 : 4, p);
      if (isPlayer) {
        p.style = PaintingStyle.stroke;
        p.strokeWidth = 1.5;
        p.color = Colors.white;
        canvas.drawCircle(Offset(pos.dx * sx, pos.dy * sy), 6, p);
      }
    }

    if (camera.viewport.width > 0) {
      final viewW = camera.viewport.width / camera.zoom;
      final viewH = camera.viewport.height / camera.zoom;
      final viewRect = Rect.fromCenter(
        center: Offset(camera.position.dx * sx, camera.position.dy * sy),
        width: viewW * sx,
        height: viewH * sy,
      );
      final vp = Paint()
        ..color = Colors.white.withOpacity(0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      canvas.drawRect(viewRect, vp);
    }
  }

  @override
  bool shouldRepaint(covariant _MinimapPainter old) => true;
}