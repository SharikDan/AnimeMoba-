import 'dart:ui';
import 'package:flame/components.dart';
import 'package:flame/collisions.dart';
import 'package:flutter/material.dart';
import 'hero.dart';
import 'anime_moba_game.dart';

class Enemy extends PositionComponent with CollisionCallbacks {
  double hp = 50;
  double speed = 80;
  double attackCooldown = 0;
  bool get isAlive => hp > 0;
  final Hero hero;

  Enemy({required Vector2 position, required this.hero})
      : super(position: position, size: Vector2.all(40), anchor: Anchor.center) {
    add(CircleHitbox());
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!isAlive) return;
    if (!hero.isAlive) return;

    final dir = hero.position - position;
    final dist = dir.length;

    if (dist > 50) {
      position += dir.normalized() * speed * dt;
      angle = dir.angle;
    } else {
      attackCooldown -= dt;
      if (attackCooldown <= 0) {
        hero.takeDamage(10);
        attackCooldown = 1.0;
      }
    }
  }

  void takeDamage(double dmg) {
    hp -= dmg;
    if (hp <= 0) {
      (parent as AnimeMobaGame).onKill();
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    if (!isAlive) return;
    
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [const Color(0xFF00FF99), const Color(0xFF003322)],
      ).createShader(Rect.fromCircle(center: size / 2, radius: 20));
    
    canvas.drawCircle(size / 2, 20, paint);
    
    final glowPaint = Paint()
      ..color = const Color(0x6600FF99)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawCircle(size / 2, 25, glowPaint);
    
    final eyePaint = Paint()..color = Colors.red;
    canvas.drawCircle(Offset(size.x / 2 - 6, size.y / 2 - 3), 3, eyePaint);
    canvas.drawCircle(Offset(size.x / 2 + 6, size.y / 2 - 3), 3, eyePaint);
  }
}
