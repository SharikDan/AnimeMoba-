import 'dart:math' as math;
import 'dart:ui';
import 'package:flame/components.dart';
import 'package:flame/collisions.dart';
import 'package:flutter/material.dart' as material;
import 'enemy.dart';

class Player extends PositionComponent with CollisionCallbacks {
  double hp = 100;
  double speed = 200;
  bool isAttacking = false;
  double attackCooldown = 0;
  bool get isAlive => hp > 0;

  Player({required Vector2 position}) : super(position: position, size: Vector2.all(50), anchor: Anchor.center) {
    add(CircleHitbox());
  }

  void move(Vector2 delta, double dt) {
    if (!isAlive) return;
    if (delta.length > 0.1) {
      position += delta.normalized() * speed * dt;
      angle = math.atan2(delta.y, delta.x);
    }
  }

  void updateAutoAttack(double dt, List<Enemy> enemies) {
    if (!isAlive) return;
    if (attackCooldown > 0) {
      attackCooldown -= dt;
    } else {
      for (final enemy in enemies) {
        if (enemy.isAlive && position.distanceTo(enemy.position) < 120) {
          // Атакуем!
          attackCooldown = 0.5;
          isAttacking = true;
          enemy.takeDamage(30);
          Future.delayed(const Duration(milliseconds: 200), () {
            isAttacking = false;
          });
          break; // Бьём только одного врага за раз
        }
      }
    }
  }

  void takeDamage(double dmg) {
    if (!isAlive) return;
    hp -= dmg;
    if (hp < 0) hp = 0;
  }

  @override
  void render(Canvas canvas) {
    if (!isAlive) return;
    final center = Offset(size.x / 2, size.y / 2);
    
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [const material.Color(0xFFFF0066), const material.Color(0xFF660033)],
      ).createShader(Rect.fromCircle(center: center, radius: 25));
    canvas.drawCircle(center, 25, paint);
    
    final glowPaint = Paint()
      ..color = const material.Color(0x66FF0066)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15);
    canvas.drawCircle(center, 30, glowPaint);
    
    if (isAttacking) {
      final slashPaint = Paint()
        ..color = const material.Color(0xAAFF3399)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      canvas.drawCircle(center, 60, slashPaint);
    }
    
    final eyePaint = Paint()..color = material.Colors.white;
    canvas.drawCircle(Offset(center.dx - 8, center.dy - 5), 4, eyePaint);
    canvas.drawCircle(Offset(center.dx + 8, center.dy - 5), 4, eyePaint);
    
    final pupilPaint = Paint()..color = material.Colors.black;
    canvas.drawCircle(Offset(center.dx - 8, center.dy - 5), 2, pupilPaint);
    canvas.drawCircle(Offset(center.dx + 8, center.dy - 5), 2, pupilPaint);
  }
}
