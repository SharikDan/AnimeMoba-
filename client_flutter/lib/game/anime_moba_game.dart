import 'dart:ui';
import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'player.dart';
import 'enemy.dart';
import 'hud.dart';
import 'arena.dart';

class AnimeMobaGame extends FlameGame with HasDraggables, HasTappables, HasCollisionDetection {
  late Player player;
  late JoystickComponent joystick;
  late HUD hud;
  int kills = 0;
  double enemySpawnTimer = 0;

  @override
  Color backgroundColor() => const Color(0xFF0a0015);

  @override
  Future<void> onLoad() async {
    add(Arena(size: size));
    
    player = Player(position: size / 2);
    add(player);
    
    // ВСТРОЕННЫЙ ДЖОЙСТИК FLAME (100% работает в 1.6.0)
    joystick = JoystickComponent(
      knob: CircleComponent(
        radius: 25,
        paint: Paint()..color = const Color(0xFFFF0066),
      ),
      background: CircleComponent(
        radius: 60,
        paint: Paint()..color = const Color(0x33FFFFFF),
      ),
      margin: const EdgeInsets.only(left: 50, bottom: 50),
    );
    add(joystick);

    // ВСТРОЕННАЯ КНОПКА АТАКИ FLAME
    final attackButton = HudButtonComponent(
      button: CircleComponent(
        radius: 45,
        paint: Paint()..color = const Color(0xFFFF3300),
      ),
      buttonDown: CircleComponent(
        radius: 45,
        paint: Paint()..color = const Color(0xFF990000),
      ),
      margin: const EdgeInsets.only(right: 50, bottom: 50),
      onPressed: () {
        final enemies = children.whereType<Enemy>().toList();
        player.attack(enemies);
      },
    );
    add(attackButton);
    
    hud = HUD();
    add(hud);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (player.isAlive) {
      // Используем встроенный delta джойстика
      player.move(joystick.delta, dt);
      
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

class AnimeMobaGameWidget extends StatelessWidget {
  const AnimeMobaGameWidget({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final game = AnimeMobaGame();
    return GameWidget(game: game);
  }
}
