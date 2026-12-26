import 'dart:ui';
import '../engine.dart';
import 'components.dart';
import 'config.dart';

int createHero(World world, Team team, Offset pos, bool isBot) {
  final id = world.create();
  world.add(id, Position(pos));
  world.add(id, TeamComp(team));
  world.add(id, Health(max: GameConfig.heroHp));
  world.add(id, Attack(damage: GameConfig.heroDamage, range: GameConfig.heroAttackRange, cooldownMax: GameConfig.heroAttackCooldown));
  world.add(id, MoveSpeed(GameConfig.heroSpeed));
  world.add(id, Renderable(radius: GameConfig.heroRadius, color: team == Team.blue ? const Color(0xFF4488FF) : const Color(0xFFFF4444)));
  world.add(id, HeroTag(isBot: isBot));
  world.add(id, Mana(max: GameConfig.heroMana, regen: GameConfig.heroManaRegen));
  world.add(id, Abilities([
    Ability(name: '\u041E\u0433\u043E\u043D\u044C', cooldown: 1, manaCost: 50, type: 'projectile', damage: 150),
    Ability(name: '\u0425\u0438\u043B', cooldown: 1, manaCost: 80, type: 'self_heal', damage: 300),
  ]));
  world.add(id, MoveTarget());
  world.add(id, Inventory());
  if (isBot) world.add(id, AITag());
  return id;
}

int createMinion(World world, Team team, Offset pos, int laneIndex) {
  final id = world.create();
  world.add(id, Position(pos));
  world.add(id, TeamComp(team));
  world.add(id, Health(max: GameConfig.minionHp));
  world.add(id, Attack(damage: GameConfig.minionDamage, range: GameConfig.minionAttackRange, cooldownMax: GameConfig.minionAttackCooldown));
  world.add(id, MoveSpeed(GameConfig.minionSpeed));
  world.add(id, Renderable(radius: GameConfig.minionRadius, color: team == Team.blue ? const Color(0xFF4488FF) : const Color(0xFFFF4444)));
  world.add(id, MinionTag());
  world.add(id, MoveTarget());
  world.add(id, Lane(laneIndex));
  return id;
}

int createTower(World world, Team team, Offset pos, int laneIndex) {
  final id = world.create();
  world.add(id, Position(pos));
  world.add(id, TeamComp(team));
  world.add(id, Health(max: GameConfig.towerHp));
  world.add(id, Attack(damage: GameConfig.towerDamage, range: GameConfig.towerAttackRange, cooldownMax: GameConfig.towerAttackCooldown));
  world.add(id, MoveSpeed(0));
  world.add(id, Renderable(radius: GameConfig.towerRadius, color: team == Team.blue ? const Color(0xFF0000AA) : const Color(0xFFAA0000), isSquare: true));
  world.add(id, TowerTag());
  world.add(id, Lane(laneIndex));
  return id;
}