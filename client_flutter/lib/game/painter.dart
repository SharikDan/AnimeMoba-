import 'dart:ui';
import 'package:flutter/material.dart';
import '../engine.dart';
import 'components.dart';
import 'config.dart';

class WorldPainter extends CustomPainter {
  final World world;
  final Camera camera;

  WorldPainter({required this.world, required this.camera, required Listenable repaint}) : super(repaint: repaint);

  static final List<Offset> _trees = _genTrees();
  static final List<double> _treeRadii = _genTreeRadii();

  static List<Offset> _genTrees() {
    final list = <Offset>[];
    int seed = 12345;
    int next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed;
    }
    for (int i = 0; i < 420; i++) {
      final x = (next() % 3200).toDouble();
      final y = (next() % 3200).toDouble();
      bool inLane = false;
      for (final ly in GameConfig.laneYs) {
        if ((y - ly).abs() < GameConfig.laneHeight / 2 + 40) { inLane = true; break; }
      }
      if (inLane) continue;
      if (x < 260 || x > 2940) continue;
      list.add(Offset(x, y));
    }
    return list;
  }

  static List<double> _genTreeRadii() {
    final list = <double>[];
    int seed = 54321;
    int next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed;
    }
    for (int i = 0; i < _trees.length; i++) {
      list.add(10 + (next() % 9).toDouble());
    }
    return list;
  }

  @override
  void paint(Canvas canvas, Size size) {
    camera.viewport = size;

    final bg = Paint()..color = const Color(0xFF142016);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bg);

    camera.apply(canvas);

    // Jungle trees
    final treeDark = Paint()..color = const Color(0xFF0E1C12);
    final treeLight = Paint()..color = const Color(0xFF1D3622);
    for (int i = 0; i < _trees.length; i++) {
      final p = _trees[i];
      final r = _treeRadii[i];
      canvas.drawCircle(p, r + 3, treeDark);
      canvas.drawCircle(p, r, treeLight);
    }

    // Lanes
    final laneOuter = Paint()..color = const Color(0xFF2B3A1F);
    final laneInner = Paint()..color = const Color(0xFF56643F);
    for (final y in GameConfig.laneYs) {
      canvas.drawRect(
        Rect.fromLTWH(-10000, y - GameConfig.laneHeight / 2 - 10, GameConfig.worldWidth + 20000, GameConfig.laneHeight + 20),
        laneOuter,
      );
      canvas.drawRect(
        Rect.fromLTWH(-10000, y - GameConfig.laneHeight / 2, GameConfig.worldWidth + 20000, GameConfig.laneHeight),
        laneInner,
      );
    }

    // Bases
    _drawBase(canvas, Team.blue);
    _drawBase(canvas, Team.red);

    // Units
    final paint = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5;

    for (final id in world.query([Position, Renderable])) {
      if (world.has<DeadTag>(id)) continue;
      final h = world.get<Health>(id);
      if (h != null && !h.isAlive) continue;

      final pos = world.get<Position>(id)!.value;
      final rend = world.get<Renderable>(id)!;
      final isHero = world.has<HeroTag>(id);
      final isProj = world.has<ProjectileTag>(id);
      final teamComp = world.get<TeamComp>(id);

      canvas.save();
      canvas.translate(pos.dx, pos.dy);

      paint.color = rend.color;
      if (rend.isSquare) {
        final r = Rect.fromCircle(center: Offset.zero, radius: rend.radius);
        canvas.drawRect(r, paint);
        stroke.color = Colors.white.withOpacity(0.85);
        canvas.drawRect(r, stroke);
        paint.color = Colors.black.withOpacity(0.25);
        canvas.drawRect(Rect.fromCircle(center: Offset.zero, radius: rend.radius * 0.45), paint);
      } else {
        canvas.drawCircle(Offset.zero, rend.radius, paint);
        if (isHero) {
          stroke.color = id == world.playerHeroId ? Colors.white : const Color(0xFFFFD54F);
          canvas.drawCircle(Offset.zero, rend.radius, stroke);
        }
      }

      if (h != null && !isProj) {
        Color barColor = const Color(0xFF44FF44);
        if (teamComp != null) {
          barColor = teamComp.team == Team.blue ? const Color(0xFF55CCFF) : const Color(0xFFFF6B6B);
        }
        _drawBar(canvas, paint, rend.radius, h, barColor);
      }

      canvas.restore();
    }

    camera.restore(canvas);
  }

  void _drawBase(Canvas canvas, Team team) {
    final isBlue = team == Team.blue;
    final rect = isBlue
        ? const Rect.fromLTWH(-100, 1320, 300, 560)
        : Rect.fromLTWH(GameConfig.worldWidth - 200, 1320, 300, 560);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(40));
    canvas.drawRRect(rrect, Paint()..color = isBlue ? const Color(0xFF1D3160) : const Color(0xFF5A1D1D));
    canvas.drawRRect(rrect, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = isBlue ? const Color(0xFF4A7BD0) : const Color(0xFFD04A4A));

    final nexus = isBlue ? const Offset(110, 1600) : Offset(GameConfig.worldWidth - 110, 1600);
    canvas.drawCircle(nexus, 46, Paint()..color = isBlue ? const Color(0xFF2E4F9E) : const Color(0xFF9E2E2E));
    canvas.drawCircle(nexus, 46, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = Colors.white.withOpacity(0.5));
    canvas.drawCircle(nexus, 22, Paint()..color = isBlue ? const Color(0xFF7FB2FF) : const Color(0xFFFF8A8A));
  }

  void _drawBar(Canvas canvas, Paint paint, double radius, Health h, Color color) {
    final w = radius * 2;
    const bh = 5.0;
    final top = -radius - 12;
    paint.color = const Color(0x88000000);
    canvas.drawRect(Rect.fromLTWH(-radius, top, w, bh), paint);
    final frac = (h.current / h.max).clamp(0.0, 1.0);
    paint.color = color;
    canvas.drawRect(Rect.fromLTWH(-radius, top, w * frac, bh), paint);
  }

  @override
  bool shouldRepaint(covariant WorldPainter oldDelegate) => false;
}