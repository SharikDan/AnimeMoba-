import 'dart:ui';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'enemy.dart';
import 'anime_moba_game.dart';

class Joystick extends PositionComponent with Draggable {
  final Vector2 _knobPos = Vector2.zero();
  final Vector2 _center = Vector2(100, 100);
  final double _radius = 60;
  bool _active = false;

  Joystick() : super(position: Vector2(100, 100), size: Vector2.all(150), anchor: Anchor.center) {
    _knobPos.setFrom(_center);
  }

  Vector2 get delta => _active ? (_knobPos - _center) : Vector2.zero();

  @override
  bool containsLocalPoint(Vector2 point) {
    return point.distanceTo(_center) <= _radius + 30;
  }

  @override
  void onDragStart(int pointerId, Vector2 position) {
    _active = true;
    _knobPos.setFrom(position - this.position);
  }

  @override
  void onDragUpdate(int pointerId, Vector2 position) {
    if (!_active) return;
    final local = position - this.position;
    final dir = local - _center;
    if (dir.length > _radius) {
      _knobPos.setFrom(_center + dir.normalized() * _radius);
    } else {
      _knobPos.setFrom(local);
    }
  }

  @override
  void onDragEnd(int pointerId) {
    _active = false;
    _knobPos.setFrom(_center);
  }

  @override
  void render(Canvas canvas) {
    final centerOffset = _center.toOffset();
    final basePaint = Paint()
      ..color = const Color(0x33FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawCircle(centerOffset, _radius, basePaint);

    final knobPaint = Paint()
      ..shader = RadialGradient(
        colors: [const Color(0xFFFF0066), const Color(0xFF990033)],
      ).createShader(Rect.fromCircle(center: _knobPos.toOffset(), radius: 25));
    canvas.drawCircle(_knobPos.toOffset(), 25, knobPaint);
  }
}

class AttackButton extends PositionComponent with Tappable {
  AttackButton() : super(position: Vector2(0, 0), size: Vector2.all(100), anchor: Anchor.center);

  @override
  bool onTapDown(TapDownInfo info) {
    final game = parent as AnimeMobaGame;
    final enemies = game.children.whereType<Enemy>().toList();
    game.player.attack(enemies);
    return true;
  }

  @override
  void render(Canvas canvas) {
    final centerOffset = Offset(size.x / 2, size.y / 2);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [const Color(0xFFFF3300), const Color(0xFF660000)],
      ).createShader(Rect.fromCircle(center: centerOffset, radius: 50));
    canvas.drawCircle(centerOffset, 50, paint);

    final glow = Paint()
      ..color = const Color(0x66FF3300)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15);
    canvas.drawCircle(centerOffset, 55, glow);

    final textPainter = TextPainter(
      text: const TextSpan(
        text: 'ATK',
        style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(canvas, Offset(size.x / 2 - textPainter.width / 2, size.y / 2 - textPainter.height / 2));
  }
}
