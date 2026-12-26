import 'dart:ui';
import '../engine.dart';

class Position {
  Offset value;
  Position(this.value);
}

class MoveSpeed {
  final double value;
  MoveSpeed(this.value);
}

class Health {
  double current;
  double max;
  int? lastAttackerId;
  Health({required this.max}) : current = max;
  bool get isAlive => current > 0;
  void damage(double a) => current = (current - a).clamp(0.0, max);
  void heal(double a) => current = (current + a).clamp(0.0, max);
}

class Attack {
  double damage;
  final double range;
  final double cooldownMax;
  double cooldown = 0;
  Attack({required this.damage, required this.range, required this.cooldownMax});
  bool get ready => cooldown <= 0;
}

class TeamComp {
  final Team team;
  TeamComp(this.team);
}

class Renderable {
  final double radius;
  final Color color;
  final bool isSquare;
  Renderable({required this.radius, required this.color, this.isSquare = false});
}

class MinionTag { const MinionTag(); }
class TowerTag { const TowerTag(); }
class NexusTag { const NexusTag(); }

class HeroTag {
  final bool isBot;
  int level = 1;
  int xp = 0;
  int gold = 0;
  HeroTag({required this.isBot});
}

class ProjectileTag {
  Offset velocity;
  final double damage;
  final Team team;
  final int? casterId;
  double ttl = 2.5;
  ProjectileTag({required this.velocity, required this.damage, required this.team, this.casterId});
}

class AITag {
  double thinkTimer = 0;
}

class MoveTarget {
  Offset? value;
  MoveTarget([this.value]);
}

class DeadTag {
  double timer;
  DeadTag(this.timer);
}

class Mana {
  double current;
  double max;
  final double regen;
  Mana({required this.max, required this.regen}) : current = max;
  void tick(double dt) => current = (current + regen * dt).clamp(0.0, max);
}

class Ability {
  final String name;
  final double cooldown;
  final double manaCost;
  final String type;
  final double damage;
  double remaining = 0;
  Ability({required this.name, required this.cooldown, required this.manaCost, required this.type, this.damage = 0});
  bool get ready => remaining <= 0;
}

class Abilities {
  final List<Ability> list;
  Abilities(this.list);
}

class Lane {
  final int index;
  int wpIndex;
  Lane(this.index, [this.wpIndex = 0]);
}

class Inventory {
  final List<String> itemIds = [];
  Inventory();
}