import 'dart:ui';
import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart' as material;
import 'player.dart';
import 'enemy.dart';
import 'hud.dart';
import 'arena.dart';

class AnimeMobaGame extends FlameGame with HasDraggables, HasCollisionDetection {
  late Player player;
  late JoystickComponent joystick;
  late HUD hud;
  int kills = 0;
  double enemySpawnTimer = 0;
  
  Vector2 attackBtnPos = Vector2.zero();

  @override
  Color backgroundColor() => const material.Color(0xFF0a0015);

  @override
  Future<void> onLoad() async {
    add(Arena(size: size));
    
    player = Player(position: size / 2);
    add(player);
    
    // ВСТРОЕННЫЙ ДЖОЙСТИК FLAME (100% работает в 1.6.0)
    joystick = JoystickComponent(
      knob: CircleComponent(
        radius: 25,
        paint: Paint()..color = const material.Color(0xFFFF0066),
      ),
      background: CircleComponent(
        radius: 60,
        paint: Paint()..color = const material.Color(0x33FFFFFF),
      ),
      margin: const material.EdgeInsets.only(left: 50, bottom: 50),
    );
    add(joystick);

    // Визуальная кнопка "AUTO" (герой бьёт сам, когда враг близко)
    attackBtnPos = Vector2(size.x - 100, size.y - 100);
    add(AttackButtonVisual(position: attackBtnPos));
    
    hud = HUD();
    add(hud);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (player.isAlive) {
      player.move(joystick.delta, dt);
      
      // Логика авто-атаки
      final enemies = children.whereType<Enemy>().toList();
      player.updateAutoAttack(dt, enemies);
      
      enemySpawnTimer += dt;
      if (enemySpawnTimer > 2.0) {
        enemySpawnTimer = 0;
        spawnEnemy();
      }
    }
  }

  void spawnEnemy() {
    final randomX = (size.x * (0.1 + 0.8 * _random())).clamp(50.0, size.x - 50);
    final randomY = (size.y * (0.1 + 0.8 * _random())).clamp(50.0, size.y - 50);
    add(Enemy(position: Vector2(randomX, randomY), playerRef: player));
  }

  double _random() {
    return (DateTime.now().millisecondsSinceEpoch % 1000) / 1000.0;
  }

  void onKill() {
    kills++;
    hud.updateKills(kills);
  }
}

class AttackButtonVisual extends PositionComponent {
  AttackButtonVisual({required Vector2 position}) 
    : super(position: position, size: Vector2.all(100), anchor: Anchor.center);

  @override
  void render(Canvas canvas) {
    final centerOffset = Offset(size.x / 2, size.y / 2);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [const material.Color(0xFFFF3300), const material.Color(0xFF660000)],
      ).createShader(Rect.fromCircle(center: centerOffset, radius: 50));
    canvas.drawCircle(centerOffset, 50, paint);

    final glow = Paint()
      ..color = const material.Color(0x66FF3300)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15);
    canvas.drawCircle(centerOffset, 55, glow);

    final textPainter = TextPainter(
      text: const TextSpan(
        text: 'AUTO',
        style: material.TextStyle(color: material.Colors.white, fontSize: 20, fontWeight: material.FontWeight.bold),
      ),
      textDirection: material.TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(canvas, Offset(size.x / 2 - textPainter.width / 2, size.y / 2 - textPainter.height / 2));
  }
}

class AnimeMobaGameWidget extends StatelessWidget {
  const AnimeMobaGameWidget({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final game = AnimeMobaGame();
    return GameWidget(game: game);
  }
}
