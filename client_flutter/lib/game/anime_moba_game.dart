import 'dart:ui';
import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame/input.dart';
import 'package:flutter/material.dart';
import 'hero.dart';
import 'enemy.dart';
import 'joystick.dart';
import 'hud.dart';
import 'arena.dart';

class AnimeMobaGame extends FlameGame
    with HasDraggableComponents, HasCollisionDetection {
  late Hero hero;
  late Joystick joystick;
  late HUD hud;
  int kills = 0;
  double enemySpawnTimer = 0;

  @override
  Color backgroundColor() => const Color(0xFF0a0015);

  @override
  Future<void> onLoad() async {
    add(Arena(size: size));
    hero = Hero(position: size / 2);
    add(hero);
    joystick = Joystick();
    add(joystick);
    hud = HUD();
    add(hud);
  }

  @override
  void update(double dt) {
    super.update(dt);
    
    if (hero.isAlive) {
      hero.move(joystick.delta, dt);
      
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
    add(Enemy(position: Vector2(randomX, randomY), hero: hero));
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
