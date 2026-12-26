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

  for (final t in GameConfig.towers) {
    createTower(world, t.team, t.pos, t.lane);
  }

  createNexus(world, Team.blue, GameConfig.blueBase);
  createNexus(world, Team.red, GameConfig.redBase);

  world.playerHeroId = createHero(world, Team.blue, GameConfig.blueSpawn, false);
  world.enemyHeroId  = createHero(world, Team.red,  GameConfig.redSpawn, true);
}