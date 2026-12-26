import 'dart:ui';
import '../engine.dart';
import 'components.dart';
import 'config.dart';
import 'factories.dart';
import 'systems.dart';

void setupBattle(World world) {
  world.addSystem(SpawnSystem());
  world.addSystem(AISystem());
  world.addSystem(MinionSystem());
  world.addSystem(MovementSystem());
  world.addSystem(CombatSystem());
  world.addSystem(HeroSystem());
  world.addSystem(ProjectileSystem());
  world.addSystem(DeathSystem());
  world.addSystem(RespawnSystem());

  for (int lane = 0; lane < GameConfig.laneYs.length; lane++) {
    final y = GameConfig.laneYs[lane];
    createTower(world, Team.blue, Offset(GameConfig.blueTowerX, y), lane);
    createTower(world, Team.red, Offset(GameConfig.redTowerX, y), lane);
  }

  world.playerHeroId = createHero(world, Team.blue, Offset(GameConfig.blueSpawnX, GameConfig.laneY), false);
  world.enemyHeroId  = createHero(world, Team.red,  Offset(GameConfig.redSpawnX, GameConfig.laneY), true);
}