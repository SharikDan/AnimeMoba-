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
  static final List<double> _treeRadii = _genRadii(_trees.length, 11, 9, 777);
  static final List<Offset> _rocks = _genRocks();
  static final List<double> _rockRadii = _genRadii(_rocks.length, 24, 16, 888);

  static bool _inLaneOrBaseOrRiver(Offset p) {
    if (p.dx < 120 || p.dx > 3080 || p.dy < 120 || p.dy > 3080) return true;
    for (final path in GameConfig.lanePaths) {
      for (int i = 0; i < path.length - 1; i++) {
        if (_distToSeg(p, path[i], path[i + 1]) < 95) return true;
      }
    }
    if (_distToRiver(p) < 175) return true;
    if ((p - GameConfig.blueBase).distance < 250) return true;
    if ((p - GameConfig.redBase).distance < 250) return true;
    return false;
  }

  static double _distToSeg(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final ap = p - a;
    final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
    if (len2 == 0) return (p - a).distance;
    double t = (ap.dx * ab.dx + ap.dy * ab.dy) / len2;
    t = t.clamp(0.0, 1.0);
    final proj = a + ab * t;
    return (p - proj).distance;
  }

  static double _distToRiver(Offset p) {
    const p0 = Offset(600, 500);
    const p1 = Offset(1600, 1600);
    const p2 = Offset(2600, 2700);
    double best = double.infinity;
    Offset prev = p0;
    for (int i = 1; i <= 24; i++) {
      final t = i / 24.0;
      final inv = 1 - t;
      final x = inv * inv * p0.dx + 2 * inv * t * p1.dx + t * t * p2.dx;
      final y = inv * inv * p0.dy + 2 * inv * t * p1.dy + t * t * p2.dy;
      final cur = Offset(x, y);
      final d = _distToSeg(p, prev, cur);
      if (d < best) best = d;
      prev = cur;
    }
    return best;
  }

  static List<Offset> _genTrees() {
    final list = <Offset>[];
    int seed = 12345;
    int next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed;
    }
    int tries = 0;
    while (list.length < 380 && tries < 3000) {
      tries++;
      final x = 140.0 + (next() % 2920);
      final y = 140.0 + (next() % 2920);
      final p = Offset(x, y);
      if (_inLaneOrBaseOrRiver(p)) continue;
      bool tooClose = false;
      for (final q in list) {
        if ((q - p).distance < 36) { tooClose = true; break; }
      }
      if (tooClose) continue;
      list.add(p);
    }
    return list;
  }

  static List<Offset> _genRocks() {
    final list = <Offset>[];
    int seed = 54321;
    int next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed;
    }
    int tries = 0;
    while (list.length < 36 && tries < 2000) {
      tries++;
      final x = 180.0 + (next() % 2840);
      final y = 180.0 + (next() % 2840);
      final p = Offset(x, y);
      if (_inLaneOrBaseOrRiver(p)) continue;
      if (_distToRiver(p) < 210) continue;
      bool tooClose = false;
      for (final q in list) {
        if ((q - p).distance < 130) { tooClose = true; break; }
      }
      if (tooClose) continue;
      list.add(p);
    }
    return list;
  }

  static List<double> _genRadii(int count, double minR, double span, int seedInit) {
    final list = <double>[];
    int seed = seedInit;
    int next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed;
    }
    for (int i = 0; i < count; i++) {
      list.add(minR + (next() % (span * 100)) / 100.0);
    }
    return list;
  }

  Path _polyPath(List<Offset> pts) {
    final path = Path();
    path.moveTo(pts[0].dx, pts[0].dy);
    for (int i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    camera.viewport = size;

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), Paint()..color = const Color(0xFF071116));

    camera.apply(canvas);

    final outerRect = RRect.fromRectAndRadius(const Rect.fromLTWH(40, 40, 3120, 3120), const Radius.circular(150));
    canvas.drawRRect(outerRect, Paint()..color = const Color(0xFF1A2B2E));
    canvas.drawRRect(outerRect, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..color = const Color(0xFF314A4F));

    final innerRect = RRect.fromRectAndRadius(const Rect.fromLTWH(90, 90, 3020, 3020), const Radius.circular(120));
    canvas.drawRRect(innerRect, Paint()..color = const Color(0xFF1B3824));

    final grassPatch = Paint()..color = const Color(0xFF234A2B).withOpacity(0.55);
    canvas.drawCircle(const Offset(900, 900), 520, grassPatch);
    canvas.drawCircle(const Offset(2300, 900), 520, grassPatch);
    canvas.drawCircle(const Offset(900, 2300), 520, grassPatch);
    canvas.drawCircle(const Offset(2300, 2300), 520, grassPatch);

    // River (perpendicular diagonal)
    final riverPath = Path()
      ..moveTo(600, 500)
      ..quadraticBezierTo(1600, 1600, 2600, 2700);
    canvas.drawPath(riverPath, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 230
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF0E232C));
    canvas.drawPath(riverPath, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 170
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF154A5E));
    canvas.drawPath(riverPath, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 85
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF1E6B86).withOpacity(0.65));

    final pitPaint = Paint()..color = const Color(0xFF123747);
    final pitRim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = const Color(0xFF2C6E85);
    canvas.drawCircle(const Offset(1100, 1050), 95, pitPaint);
    canvas.drawCircle(const Offset(1100, 1050), 95, pitRim);
    canvas.drawCircle(const Offset(2100, 2150), 95, pitPaint);
    canvas.drawCircle(const Offset(2100, 2150), 95, pitRim);

    // Rocks / cliffs
    for (int i = 0; i < _rocks.length; i++) {
      final p = _rocks[i];
      final r = _rockRadii[i];
      canvas.drawCircle(p + const Offset(0, 6), r + 6, Paint()..color = const Color(0xFF101B1E));
      canvas.drawCircle(p, r, Paint()..color = const Color(0xFF2A3B40));
      canvas.drawCircle(p - Offset(r * 0.25, r * 0.3), r * 0.6, Paint()..color = const Color(0xFF3D555C));
    }

    // Lanes
    final laneOuter = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 150
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF2A3720);
    final laneMid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 112
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF5F624D);
    final laneInner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 86
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF7B7E67);

    for (final pts in GameConfig.lanePaths) {
      final path = _polyPath(pts);
      canvas.drawPath(path, laneOuter);
      canvas.drawPath(path, laneMid);
      canvas.drawPath(path, laneInner);
    }

    // Bases
    _drawBase(canvas, Team.blue, GameConfig.blueBase);
    _drawBase(canvas, Team.red, GameConfig.redBase);

    // Trees
    final treeShadow = Paint()..color = const Color(0xFF0B1A10);
    final treeDark = Paint()..color = const Color(0xFF16361E);
    final treeLight = Paint()..color = const Color(0xFF255A32);
    for (int i = 0; i < _trees.length; i++) {
      final p = _trees[i];
      final r = _treeRadii[i];
      canvas.drawCircle(p + const Offset(0, 4), r + 2, treeShadow);
      canvas.drawCircle(p, r, treeDark);
      canvas.drawCircle(p - Offset(r * 0.28, r * 0.32), r * 0.62, treeLight);
    }

    // Units
    final paint = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    for (final id in world.query([Position, Renderable])) {
      if (world.has<DeadTag>(id)) continue;
      final h = world.get<Health>(id);
      if (h != null && !h.isAlive) continue;

      final pos = world.get<Position>(id)!.value;
      final rend = world.get<Renderable>(id)!;
      final isHero = world.has<HeroTag>(id);
      final isTower = world.has<TowerTag>(id);
      final isNexus = world.has<NexusTag>(id);
      final isProj = world.has<ProjectileTag>(id);
      final teamComp = world.get<TeamComp>(id);

      canvas.save();
      canvas.translate(pos.dx, pos.dy);

      if (isProj) {
        paint.color = rend.color.withOpacity(0.35);
        canvas.drawCircle(Offset.zero, rend.radius * 2.0, paint);
        paint.color = rend.color;
        canvas.drawCircle(Offset.zero, rend.radius, paint);
        canvas.drawCircle(Offset.zero, rend.radius * 0.5, Paint()..color = Colors.white);
        canvas.restore();
        continue;
      }

      if (isNexus) {
        final c = teamComp!.team == Team.blue ? const Color(0xFF5CA8FF) : const Color(0xFFFF5C5C);
        canvas.drawCircle(Offset.zero, rend.radius * 1.5, Paint()..color = c.withOpacity(0.25));
        canvas.drawCircle(Offset.zero, rend.radius, Paint()..color = c.withOpacity(0.9));
        final diamond = Path()
          ..moveTo(0, -rend.radius * 0.7)
          ..lineTo(rend.radius * 0.5, 0)
          ..lineTo(0, rend.radius * 0.7)
          ..lineTo(-rend.radius * 0.5, 0)
          ..close();
        canvas.drawPath(diamond, Paint()..color = Colors.white.withOpacity(0.85));
        canvas.drawCircle(Offset.zero, rend.radius, stroke..color = Colors.white);
        _drawBar(canvas, paint, rend.radius, h!, c);
        canvas.restore();
        continue;
      }

      if (isTower) {
        final c = teamComp!.team == Team.blue ? const Color(0xFF2E6BFF) : const Color(0xFFFF3B3B);
        canvas.drawCircle(Offset.zero, rend.radius * 1.35, Paint()..color = c.withOpacity(0.22));
        final body = Path()..addPolygon([
          Offset(0, -rend.radius),
          Offset(rend.radius * 0.85, -rend.radius * 0.35),
          Offset(rend.radius * 0.85, rend.radius * 0.35),
          Offset(0, rend.radius),
          Offset(-rend.radius * 0.85, rend.radius * 0.35),
          Offset(-rend.radius * 0.85, -rend.radius * 0.35),
        ], true);
        canvas.drawPath(body, Paint()..color = c.withOpacity(0.85));
        canvas.drawPath(body, stroke..color = Colors.white.withOpacity(0.85));
        canvas.drawCircle(Offset.zero, rend.radius * 0.35, Paint()..color = Colors.white.withOpacity(0.75));
        _drawBar(canvas, paint, rend.radius, h!, c);
        canvas.restore();
        continue;
      }

      // Hero / minion
      canvas.drawCircle(const Offset(2, 6), rend.radius, Paint()..color = const Color(0x55000000));
      paint.color = rend.color;
      canvas.drawCircle(Offset.zero, rend.radius, paint);
      if (isHero) {
        stroke.color = id == world.playerHeroId ? Colors.white : const Color(0xFFFFD54F);
        canvas.drawCircle(Offset.zero, rend.radius, stroke);
        canvas.drawCircle(Offset.zero, rend.radius * 0.45, Paint()..color = Colors.white.withOpacity(0.35));
      } else {
        stroke.color = Colors.white.withOpacity(0.55);
        stroke.strokeWidth = 1.8;
        canvas.drawCircle(Offset.zero, rend.radius, stroke);
      }

      if (h != null) {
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

  void _drawBase(Canvas canvas, Team team, Offset center) {
    final isBlue = team == Team.blue;
    final outer = isBlue ? const Color(0xFF1B3159) : const Color(0xFF591B1B);
    final rim = isBlue ? const Color(0xFF5CA8FF) : const Color(0xFFFF5C5C);

    canvas.drawCircle(center, 185, Paint()..color = outer);
    canvas.drawCircle(center, 185, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..color = rim.withOpacity(0.75));
    canvas.drawCircle(center, 140, Paint()..color = rim.withOpacity(0.18));
    canvas.drawCircle(center, 140, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = Colors.white.withOpacity(0.35));
  }

  void _drawBar(Canvas canvas, Paint paint, double radius, Health h, Color color) {
    final w = radius * 2;
    const bh = 5.0;
    final top = -radius - 14;
    paint.color = const Color(0xAA000000);
    canvas.drawRect(Rect.fromLTWH(-radius - 1, top - 1, w + 2, bh + 2), paint);
    final frac = (h.current / h.max).clamp(0.0, 1.0);
    paint.color = color;
    canvas.drawRect(Rect.fromLTWH(-radius, top, w * frac, bh), paint);
  }

  @override
  bool shouldRepaint(covariant WorldPainter oldDelegate) => false;
}