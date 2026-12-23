import 'dart:math';
import 'dart:ui';
import 'package:flame/components.dart';
import 'package:flame/collisions.dart';
import 'package:flutter/material.dart';
import 'enemy.dart';

class Hero extends PositionComponent with CollisionCallbacks {
  double hp = 100;
  double maxHp = 100;
  double speed = 200;
  bool isAttacking = false;
  double attackCooldown = 0;
  bool get isAlive => hp > 0;

  Hero({required Vector2 position}) : super(position: position, size: Vector2.all(50), anchor: Anchor.center) {
    add(CircleHitbox());
  }

  void move(Vector2 delta, double dt) {
    if (!isAlive) return;
    if (delta.length > 0.1) {
      position += delta.normalized() * speed * dt;
      angle = delta.angle;
    }
    if (attackCooldown > 0) attackCooldown -= dt;
  }

  void attack(List<Enemy> enemies) {
    if (!isAlive || attackCooldown > 0) return;
    attackCooldown = 0.5;
    isAttacking = true;
    
    for (final enemy in enemies) {
      if (enemy.isAlive && position.distanceTo(enemy.position) < 100) {
        enemy.takeDamage(30);
      }
    }
    
    Future.delayed(const Duration(milliseconds: 200), () {
      isAttacking = false;
    });
  }

  void takeDamage(double dmg) {
    if (!isAlive) return;
    hp -= dmg;
    if (hp < 0) hp = 0;
  }

  @override
  void render(Canvas canvas) {
    if (!isAlive) return;
    
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [const Color(0xFFFF0066), const Color(0xFF660033)],
      ).createShader(Rect.fromCircle(center: size / 2, radius: 25));
    
    canvas.drawCircle(size / 2, 25, paint);
    
    final glowPaint = Paint()
      ..color = const Color(0x66FF0066)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15);
    canvas.drawCircle(size / 2, 30, glowPaint);
    
    if (isAttacking) {
      final slashPaint = Paint()
        ..color = const Color(0xAAFF3399)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      canvas.drawCircle(size / 2, 60, slashPaint);
    }
    
    final eyePaint = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(size.x / 2 - 8, size.y / 2 - 5), 4, eyePaint);
    canvas.drawCircle(Offset(size.x / 2 + 8, size.y / 2 - 5), 4, eyePaint);
    
    final pupilPaint = Paint()..color = Colors.black;
    canvas.drawCircle(Offset(size.x / 2 - 8, size.y / 2 - 5), 2, pupilPaint);
    canvas.drawCircle(Offset(size.x / 2 + 8, size.y / 2 - 5), 2, pupilPaint);
  }
}
