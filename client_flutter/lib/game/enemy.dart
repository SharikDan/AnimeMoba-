import 'dart:ui';
import 'package:flame/components.dart';
import 'package:flame/collisions.dart';
import 'package:flutter/material.dart';
import 'player.dart';
import 'anime_moba_game.dart';

class Enemy extends PositionComponent with CollisionCallbacks {
  double hp = 50;
  double speed = 80;
  double attackCooldown = 0;
  bool get isAlive => hp > 0;
  final Player playerRef;

  Enemy({required Vector2 position, required this.playerRef})
      : super(position: position, size: Vector2.all(40), anchor: Anchor.center) {
    add(CircleHitbox());
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!isAlive || !playerRef.isAlive) return;

    final dir = playerRef.position - position;
    final dist = dir.length;

    if (dist > 50) {
      position += dir.normalized() * speed * dt;
    } else {
      attackCooldown -= dt;
      if (attackCooldown <= 0) {
        playerRef.takeDamage(10);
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
    final center = Offset(size.x / 2, size.y / 2);
    
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [const Color(0xFF00FF99), const Color(0xFF003322)],
      ).createShader(Rect.fromCircle(center: center, radius: 20));
    canvas.drawCircle(center, 20, paint);
    
    final glowPaint = Paint()
      ..color = const Color(0x6600FF99)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawCircle(center, 25, glowPaint);
    
    final eyePaint = Paint()..color = Colors.red;
    canvas.drawCircle(Offset(center.dx - 6, center.dy - 3), 3, eyePaint);
    canvas.drawCircle(Offset(center.dx + 6, center.dy - 3), 3, eyePaint);
  }
}
