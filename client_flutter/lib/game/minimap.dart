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
        color: Colors.black.withOpacity(0.75),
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

  Path _polyPath(List<Offset> pts, double sx, double sy) {
    final path = Path();
    path.moveTo(pts[0].dx * sx, pts[0].dy * sy);
    for (int i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx * sx, pts[i].dy * sy);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / GameConfig.worldWidth;
    final sy = size.height / GameConfig.worldHeight;

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), Paint()..color = const Color(0xFF0A161A));
    final terrain = RRect.fromRectAndRadius(
      Rect.fromLTWH(2, 2, size.width - 4, size.height - 4),
      const Radius.circular(6),
    );
    canvas.drawRRect(terrain, Paint()..color = const Color(0xFF1B3824));

    // River
    final riverPath = Path()
      ..moveTo(600 * sx, 500 * sy)
      ..quadraticBezierTo(1600 * sx, 1600 * sy, 2600 * sx, 2700 * sy);
    canvas.drawPath(riverPath, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF1E6B86));

    // Lanes
    final laneOuter = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF2A3524);
    final laneInner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF8B8E74);

    for (final pts in GameConfig.lanePaths) {
      final p = _polyPath(pts, sx, sy);
      canvas.drawPath(p, laneOuter);
      canvas.drawPath(p, laneInner);
    }

    // Bases
    final blueBase = Offset(GameConfig.blueBase.dx * sx, GameConfig.blueBase.dy * sy);
    final redBase = Offset(GameConfig.redBase.dx * sx, GameConfig.redBase.dy * sy);
    canvas.drawCircle(blueBase, 11, Paint()..color = const Color(0xFF234B8C));
    canvas.drawCircle(blueBase, 11, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xFF6CB2FF));
    canvas.drawCircle(redBase, 11, Paint()..color = const Color(0xFF8C2323));
    canvas.drawCircle(redBase, 11, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xFFFF7A7A));

    // Towers & Nexus
    for (final id in world.query([Position, TeamComp, Health]).toList()) {
      if (!world.get<Health>(id)!.isAlive) continue;
      if (world.has<DeadTag>(id)) continue;
      if (world.has<ProjectileTag>(id)) continue;

      final pos = world.get<Position>(id)!.value;
      final team = world.get<TeamComp>(id)!.team;
      final pt = Offset(pos.dx * sx, pos.dy * sy);

      if (world.has<TowerTag>(id)) {
        final c = team == Team.blue ? const Color(0xFF4A8CFF) : const Color(0xFFFF4A4A);
        canvas.drawRect(Rect.fromCenter(center: pt, width: 6, height: 6), Paint()..color = c);
      } else if (world.has<NexusTag>(id)) {
        final c = team == Team.blue ? const Color(0xFF9CC7FF) : const Color(0xFFFF9C9C);
        canvas.drawCircle(pt, 5, Paint()..color = c);
        canvas.drawCircle(pt, 5, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white);
      }
    }

    // Heroes
    for (final id in world.query([HeroTag, Position, Health]).toList()) {
      if (!world.get<Health>(id)!.isAlive) continue;
      if (world.has<DeadTag>(id)) continue;
      final pos = world.get<Position>(id)!.value;
      final pt = Offset(pos.dx * sx, pos.dy * sy);
      final isPlayer = id == world.playerHeroId;
      canvas.drawCircle(pt, isPlayer ? 5 : 4, Paint()..color = isPlayer ? Colors.yellow : Colors.orange);
      if (isPlayer) {
        canvas.drawCircle(pt, 6.5, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white);
      }
    }

    // Camera rect
    if (camera.viewport.width > 0) {
      final viewW = camera.viewport.width / camera.zoom;
      final viewH = camera.viewport.height / camera.zoom;
      final viewRect = Rect.fromCenter(
        center: Offset(camera.position.dx * sx, camera.position.dy * sy),
        width: viewW * sx,
        height: viewH * sy,
      );
      canvas.drawRect(viewRect, Paint()
        ..color = Colors.white.withOpacity(0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2);
    }

    // Labels
    const labelStyle = TextStyle(color: Colors.white70, fontSize: 8, fontWeight: FontWeight.bold);
    void label(String text, Offset pos) {
      final tp = TextPainter(
        text: TextSpan(text: text, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos);
    }
    label('TOP', Offset(4, 4));
    label('MID', Offset(size.width / 2 - 10, size.height / 2 - 14));
    label('BOT', Offset(size.width - 26, size.height - 14));
  }

  @override
  bool shouldRepaint(covariant _MinimapPainter old) => true;
}