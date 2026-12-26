# phase4a-realmap.ps1 - real MOBA map: corner bases, diagonal mid, river, jungle
# SAVE AS FILE - do not paste into console

$ErrorActionPreference = 'Stop'
$root = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
Set-Location $root

$bp = Join-Path $root 'bootstrap.ps1'
if (-not (Test-Path $bp)) { throw "bootstrap.ps1 not found" }

Write-Host "== Phase 4a: real MOBA map ==" -ForegroundColor Cyan

function WriteFile([string]$rel, [string]$text) {
    $full = Join-Path $root $rel
    $dir  = Split-Path -Parent $full
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    [System.IO.File]::WriteAllText($full, $text.Trim(), (New-Object System.Text.UTF8Encoding $false))
    Write-Host "  wrote: $rel" -ForegroundColor Green
}

# ---------- 1. config.dart ----------
$cfg = @'
import 'dart:ui';
import '../engine.dart';

class TowerSpawn {
  final Team team;
  final Offset pos;
  final int lane;
  const TowerSpawn(this.team, this.pos, this.lane);
}

class GameConfig {
  static const double worldWidth = 3200;
  static const double worldHeight = 3200;

  static const double laneHeight = 130;
  static const double riverHalfWidth = 120;

  static const Offset blueBase = Offset(260, 2940);
  static const Offset redBase = Offset(2940, 260);
  static const Offset blueSpawn = Offset(420, 2780);
  static const Offset redSpawn = Offset(2780, 420);

  static const List<List<Offset>> lanePaths = [
    [
      Offset(380, 2820),
      Offset(280, 2100),
      Offset(280, 1050),
      Offset(320, 320),
      Offset(1100, 280),
      Offset(2100, 280),
      Offset(2820, 380),
    ],
    [
      Offset(380, 2820),
      Offset(900, 2300),
      Offset(1600, 1600),
      Offset(2300, 900),
      Offset(2820, 380),
    ],
    [
      Offset(380, 2820),
      Offset(950, 2920),
      Offset(2100, 2920),
      Offset(2880, 2880),
      Offset(2920, 2100),
      Offset(2920, 1050),
      Offset(2820, 380),
    ],
  ];

  static const List<TowerSpawn> towers = [
    TowerSpawn(Team.blue, Offset(280, 1950), 0),
    TowerSpawn(Team.blue, Offset(280, 1000), 0),
    TowerSpawn(Team.red, Offset(1200, 280), 0),
    TowerSpawn(Team.red, Offset(2200, 280), 0),

    TowerSpawn(Team.blue, Offset(860, 2340), 1),
    TowerSpawn(Team.blue, Offset(1220, 1980), 1),
    TowerSpawn(Team.red, Offset(1980, 1220), 1),
    TowerSpawn(Team.red, Offset(2340, 860), 1),

    TowerSpawn(Team.blue, Offset(900, 2920), 2),
    TowerSpawn(Team.blue, Offset(1750, 2920), 2),
    TowerSpawn(Team.red, Offset(2920, 1950), 2),
    TowerSpawn(Team.red, Offset(2920, 1000), 2),
  ];

  static const double minionSpawnInterval = 7.0;
  static const double minionSpeed = 68;
  static const double minionHp = 180;
  static const double minionDamage = 18;
  static const double minionAttackRange = 50;
  static const double minionAttackCooldown = 1.1;
  static const double minionRadius = 12;

  static const double heroSpeed = 165;
  static const double heroHp = 900;
  static const double heroDamage = 55;
  static const double heroAttackRange = 135;
  static const double heroAttackCooldown = 0.9;
  static const double heroRadius = 22;
  static const double heroMana = 300;
  static const double heroManaRegen = 12;

  static const double towerHp = 2500;
  static const double towerDamage = 90;
  static const double towerAttackRange = 230;
  static const double towerAttackCooldown = 1.0;
  static const double towerRadius = 32;

  static const double nexusHp = 4500;
  static const double nexusDamage = 120;
  static const double nexusAttackRange = 260;
  static const double nexusAttackCooldown = 1.0;
  static const double nexusRadius = 50;

  static const double respawnDelay = 5.0;

  static const int minionGold = 30;
  static const int minionXp = 40;
  static const int towerGold = 300;
  static const int towerXp = 200;
  static const int heroKillGold = 200;
  static const int heroKillXp = 150;
  static const int nexusGold = 500;
  static const int nexusXp = 300;

  static const int maxLevel = 18;
  static const int xpBase = 100;
  static const int xpGrowth = 60;
  static const double hpPerLevel = 80;
  static const double damagePerLevel = 6;
  static const double manaPerLevel = 30;
  static const double xpRadius = 700;

  static int xpForLevel(int level) => xpBase + (level - 1) * xpGrowth;
}
'@
WriteFile 'client_flutter\lib\game\config.dart' $cfg

# ---------- 2. components.dart ----------
$comp = @'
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
'@
WriteFile 'client_flutter\lib\game\components.dart' $comp

# ---------- 3. factories.dart ----------
$fac = @'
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
  world.add(id, Lane(laneIndex, 1));
  return id;
}

int createTower(World world, Team team, Offset pos, int laneIndex) {
  final id = world.create();
  world.add(id, Position(pos));
  world.add(id, TeamComp(team));
  world.add(id, Health(max: GameConfig.towerHp));
  world.add(id, Attack(damage: GameConfig.towerDamage, range: GameConfig.towerAttackRange, cooldownMax: GameConfig.towerAttackCooldown));
  world.add(id, MoveSpeed(0));
  world.add(id, Renderable(radius: GameConfig.towerRadius, color: team == Team.blue ? const Color(0xFF2266FF) : const Color(0xFFFF3333), isSquare: true));
  world.add(id, TowerTag());
  world.add(id, Lane(laneIndex, 0));
  return id;
}

int createNexus(World world, Team team, Offset pos) {
  final id = world.create();
  world.add(id, Position(pos));
  world.add(id, TeamComp(team));
  world.add(id, Health(max: GameConfig.nexusHp));
  world.add(id, Attack(damage: GameConfig.nexusDamage, range: GameConfig.nexusAttackRange, cooldownMax: GameConfig.nexusAttackCooldown));
  world.add(id, MoveSpeed(0));
  world.add(id, Renderable(radius: GameConfig.nexusRadius, color: team == Team.blue ? const Color(0xFF66AAFF) : const Color(0xFFFF6666)));
  world.add(id, NexusTag());
  return id;
}
'@
WriteFile 'client_flutter\lib\game\factories.dart' $fac

# ---------- 4. systems.dart ----------
$sys = @'
import 'dart:ui';
import '../engine.dart';
import 'abilities.dart';
import 'components.dart';
import 'config.dart';
import 'factories.dart';

class SpawnSystem extends System {
  double _timer = 0;
  int _wave = 0;

  @override
  void update(World world, double dt) {
    _timer += dt;
    if (_timer < GameConfig.minionSpawnInterval) return;
    _timer = 0;
    _wave++;
    final idx = (_wave % 3) - 1;
    final off = Offset(idx * 24.0, idx * 24.0);

    for (int lane = 0; lane < GameConfig.lanePaths.length; lane++) {
      final path = GameConfig.lanePaths[lane];
      final start = path.first;
      final end = path.last;
      createMinion(world, Team.blue, start + off, lane);
      createMinion(world, Team.red, end - off, lane);
    }
  }
}

class AISystem extends System {
  @override
  void update(World world, double dt) {
    for (final id in world.query([AITag, Position, TeamComp, Health]).toList()) {
      if (!world.get<Health>(id)!.isAlive) continue;
      if (world.has<DeadTag>(id)) continue;
      final ai = world.get<AITag>(id)!;
      ai.thinkTimer += dt;
      if (ai.thinkTimer < 0.2) continue;
      ai.thinkTimer = 0;
      final pos = world.get<Position>(id)!.value;
      final team = world.get<TeamComp>(id)!.team;

      int? targetId;
      double bestScore = double.infinity;
      for (final t in world.query([Position, TeamComp, Health])) {
        if (world.get<TeamComp>(t)!.team == team) continue;
        if (!world.get<Health>(t)!.isAlive) continue;
        if (world.has<DeadTag>(t)) continue;
        if (world.has<ProjectileTag>(t)) continue;
        final d = (world.get<Position>(t)!.value - pos).distance;
        double weight = 1.0;
        if (world.has<HeroTag>(t)) weight = 0.5;
        if (world.has<TowerTag>(t)) weight = 1.6;
        if (world.has<NexusTag>(t)) weight = 1.4;
        final score = d * weight;
        if (score < bestScore) { bestScore = score; targetId = t; }
      }

      if (targetId == null) {
        for (final t in world.query([NexusTag, TeamComp, Position])) {
          if (world.get<TeamComp>(t)!.team != team) {
            world.get<MoveTarget>(id)!.value = world.get<Position>(t)!.value;
            break;
          }
        }
        continue;
      }

      world.get<MoveTarget>(id)!.value = world.get<Position>(targetId)!.value;
      _tryAbilities(world, id);
    }
  }

  void _tryAbilities(World world, int heroId) {
    if (!world.has<Abilities>(heroId)) return;
    final abilities = world.get<Abilities>(heroId)!;
    final mana = world.get<Mana>(heroId)!;
    final health = world.get<Health>(heroId)!;
    final pos = world.get<Position>(heroId)!.value;
    final team = world.get<TeamComp>(heroId)!.team;

    for (int i = 0; i < abilities.list.length; i++) {
      final ab = abilities.list[i];
      if (!ab.ready) continue;
      if (mana.current < ab.manaCost) continue;
      if (ab.type == 'self_heal') {
        if (health.current < health.max * 0.5) useAbility(world, heroId, i);
      } else if (ab.type == 'projectile') {
        bool hasTarget = false;
        for (final e in world.query([Position, TeamComp, Health])) {
          if (world.get<TeamComp>(e)!.team == team) continue;
          if (!world.get<Health>(e)!.isAlive) continue;
          final d = (world.get<Position>(e)!.value - pos).distance;
          if (d < 700) { hasTarget = true; break; }
        }
        if (hasTarget) useAbility(world, heroId, i);
      }
    }
  }
}

class MinionSystem extends System {
  @override
  void update(World world, double dt) {
    for (final id in world.query([MinionTag, Position, TeamComp, Health, MoveTarget, Attack, Lane]).toList()) {
      final health = world.get<Health>(id)!;
      if (!health.isAlive) continue;
      if (world.has<DeadTag>(id)) continue;

      final pos = world.get<Position>(id)!.value;
      final team = world.get<TeamComp>(id)!.team;
      final atkRange = world.get<Attack>(id)!.range;

      bool hasTargetInRange = false;
      for (final t in world.query([Position, TeamComp, Health])) {
        if (world.get<TeamComp>(t)!.team == team) continue;
        if (!world.get<Health>(t)!.isAlive) continue;
        if (world.has<DeadTag>(t)) continue;
        if (world.has<ProjectileTag>(t)) continue;
        final d = (world.get<Position>(t)!.value - pos).distance;
        if (d <= atkRange) { hasTargetInRange = true; break; }
      }

      if (hasTargetInRange) {
        world.get<MoveTarget>(id)!.value = pos;
        continue;
      }

      final lane = world.get<Lane>(id)!;
      final path = GameConfig.lanePaths[lane.index];
      final isBlue = team == Team.blue;
      final maxWp = path.length - 1;

      if (lane.wpIndex <= maxWp) {
        final targetIndex = isBlue ? lane.wpIndex : (maxWp - lane.wpIndex);
        if (targetIndex >= 0 && targetIndex < path.length) {
          final targetPos = path[targetIndex];
          final dist = (targetPos - pos).distance;
          if (dist < 48 && lane.wpIndex < maxWp) {
            lane.wpIndex++;
            world.get<MoveTarget>(id)!.value = pos;
            continue;
          }
          if (dist >= 48) {
            world.get<MoveTarget>(id)!.value = targetPos;
            continue;
          }
        }
      }

      int? enemyNexus;
      for (final e in world.query([NexusTag, TeamComp, Position, Health])) {
        if (world.get<TeamComp>(e)!.team != team && world.get<Health>(e)!.isAlive) {
          enemyNexus = e;
          break;
        }
      }
      if (enemyNexus != null) {
        world.get<MoveTarget>(id)!.value = world.get<Position>(enemyNexus)!.value;
      }
    }
  }
}

class MovementSystem extends System {
  @override
  void update(World world, double dt) {
    for (final id in world.query([Position, MoveSpeed, MoveTarget]).toList()) {
      if (world.has<DeadTag>(id)) continue;
      final speed = world.get<MoveSpeed>(id)!.value;
      if (speed <= 0) continue;
      final pos = world.get<Position>(id)!.value;
      final target = world.get<MoveTarget>(id)!.value;
      if (target == null) continue;
      final dir = target - pos;
      final len = dir.distance;
      if (len < 6) { world.get<MoveTarget>(id)!.value = null; continue; }
      world.get<Position>(id)!.value = pos + (dir / len) * speed * dt;
    }
  }
}

class CombatSystem extends System {
  @override
  void update(World world, double dt) {
    for (final id in world.query([Attack, Position, TeamComp, Health]).toList()) {
      if (!world.get<Health>(id)!.isAlive) continue;
      if (world.has<DeadTag>(id)) continue;
      final attack = world.get<Attack>(id)!;
      if (attack.cooldown > 0) { attack.cooldown -= dt; continue; }
      final pos = world.get<Position>(id)!.value;
      final team = world.get<TeamComp>(id)!.team;
      int? targetId;
      double bestDist = double.infinity;
      for (final t in world.query([Position, TeamComp, Health])) {
        if (world.get<TeamComp>(t)!.team == team) continue;
        if (!world.get<Health>(t)!.isAlive) continue;
        if (world.has<DeadTag>(t)) continue;
        if (world.has<ProjectileTag>(t)) continue;
        final d = (world.get<Position>(t)!.value - pos).distance;
        if (d <= attack.range && d < bestDist) { bestDist = d; targetId = t; }
      }
      if (targetId == null) continue;
      final targetHealth = world.get<Health>(targetId)!;
      targetHealth.damage(attack.damage);
      targetHealth.lastAttackerId = id;
      attack.cooldown = attack.cooldownMax;
    }
  }
}

class ProjectileSystem extends System {
  @override
  void update(World world, double dt) {
    for (final id in world.query([ProjectileTag, Position]).toList()) {
      final tag = world.get<ProjectileTag>(id)!;
      tag.ttl -= dt;
      if (tag.ttl <= 0) { world.destroy(id); continue; }
      final pos = world.get<Position>(id)!.value;
      world.get<Position>(id)!.value = pos + tag.velocity * dt;

      for (final t in world.query([Position, TeamComp, Health, Renderable])) {
        if (t == id) continue;
        if (world.has<ProjectileTag>(t)) continue;
        if (world.get<TeamComp>(t)!.team == tag.team) continue;
        if (!world.get<Health>(t)!.isAlive) continue;
        if (world.has<DeadTag>(t)) continue;
        final tPos = world.get<Position>(t)!.value;
        final tRad = world.get<Renderable>(t)!.radius;
        if (circleOverlap(world.get<Position>(id)!.value, 9, tPos, tRad)) {
          final tHealth = world.get<Health>(t)!;
          tHealth.damage(tag.damage);
          tHealth.lastAttackerId = tag.casterId;
          world.destroy(id);
          break;
        }
      }
    }
  }
}

class HeroSystem extends System {
  @override
  void update(World world, double dt) {
    for (final id in world.query([HeroTag, Mana, Abilities])) {
      if (world.has<DeadTag>(id)) continue;
      world.get<Mana>(id)!.tick(dt);
      for (final ab in world.get<Abilities>(id)!.list) {
        if (ab.remaining > 0) ab.remaining -= dt;
      }
    }
  }
}

class DeathSystem extends System {
  @override
  void update(World world, double dt) {
    for (final id in world.query([Health]).toList()) {
      final health = world.get<Health>(id)!;
      if (health.isAlive) continue;
      if (world.has<DeadTag>(id)) continue;

      if (health.lastAttackerId != null) {
        final killer = health.lastAttackerId!;
        if (world.entities.contains(killer) && world.has<HeroTag>(killer)) {
          world.get<HeroTag>(killer)!.gold += _goldValue(world, id);
        }
      }

      final pos = world.has<Position>(id) ? world.get<Position>(id)!.value : Offset.zero;
      final xp = _xpValue(world, id);
      for (final h in world.query([HeroTag, Position, Health])) {
        if (world.has<DeadTag>(h)) continue;
        if (!world.get<Health>(h)!.isAlive) continue;
        if ((world.get<Position>(h)!.value - pos).distance <= GameConfig.xpRadius) {
          _giveXp(world, h, xp);
        }
      }

      if (world.has<HeroTag>(id)) {
        world.add(id, DeadTag(GameConfig.respawnDelay));
      } else if (world.has<NexusTag>(id)) {
        final team = world.get<TeamComp>(id)!.team;
        world.winnerTeam = team == Team.blue ? Team.red : Team.blue;
        world.gameOver = true;
      } else if (world.has<TowerTag>(id)) {
        world.destroy(id);
      } else {
        world.destroy(id);
      }
    }
  }

  int _goldValue(World w, int id) {
    if (w.has<NexusTag>(id)) return GameConfig.nexusGold;
    if (w.has<HeroTag>(id)) return GameConfig.heroKillGold;
    if (w.has<TowerTag>(id)) return GameConfig.towerGold;
    if (w.has<MinionTag>(id)) return GameConfig.minionGold;
    return 0;
  }

  int _xpValue(World w, int id) {
    if (w.has<NexusTag>(id)) return GameConfig.nexusXp;
    if (w.has<HeroTag>(id)) return GameConfig.heroKillXp;
    if (w.has<TowerTag>(id)) return GameConfig.towerXp;
    if (w.has<MinionTag>(id)) return GameConfig.minionXp;
    return 0;
  }

  void _giveXp(World w, int heroId, int amount) {
    final tag = w.get<HeroTag>(heroId)!;
    if (tag.level >= GameConfig.maxLevel) return;
    tag.xp += amount;
    while (tag.level < GameConfig.maxLevel) {
      final needed = GameConfig.xpForLevel(tag.level);
      if (tag.xp < needed) break;
      tag.xp -= needed;
      tag.level++;
      final health = w.get<Health>(heroId);
      if (health != null) { health.max += GameConfig.hpPerLevel; health.current = health.max; }
      final atk = w.get<Attack>(heroId);
      if (atk != null) atk.damage += GameConfig.damagePerLevel;
      final mana = w.get<Mana>(heroId);
      if (mana != null) { mana.max += GameConfig.manaPerLevel; mana.current = mana.max; }
    }
  }
}

class RespawnSystem extends System {
  @override
  void update(World world, double dt) {
    for (final id in world.query([DeadTag, HeroTag]).toList()) {
      final tag = world.get<DeadTag>(id)!;
      tag.timer -= dt;
      if (tag.timer > 0) continue;
      world.remove<DeadTag>(id);
      final health = world.get<Health>(id);
      if (health != null) health.current = health.max;
      final mana = world.get<Mana>(id);
      if (mana != null) mana.current = mana.max;
      final team = world.get<TeamComp>(id)!.team;
      final pos = world.get<Position>(id);
      if (pos != null) {
        pos.value = team == Team.blue ? GameConfig.blueSpawn : GameConfig.redSpawn;
      }
      world.get<MoveTarget>(id)?.value = null;
    }
  }
}
'@
WriteFile 'client_flutter\lib\game\systems.dart' $sys

# ---------- 5. scene.dart ----------
$scene = @'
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
'@
WriteFile 'client_flutter\lib\game\scene.dart' $scene

# ---------- 6. painter.dart ----------
$paint = @'
import 'dart:ui';
import 'package:flutter/material.dart';
import '../engine.dart';
import 'components.dart';
import 'config.dart';

class WorldPainter extends CustomPainter {
  final World world;
  final Camera camera;

  WorldPainter({required this.world, required this.camera, required Listenable repaint}) : super(repaint: repaint);

  static final List<Offset> _trees = _genTrees();
  static final List<double> _treeRadii = _genRadii(_trees.length, 11, 9, 777);
  static final List<Offset> _rocks = _genRocks();
  static final List<double> _rockRadii = _genRadii(_rocks.length, 24, 16, 888);

  static bool _inLaneOrBaseOrRiver(Offset p) {
    if (p.dx < 120 || p.dx > 3080 || p.dy < 120 || p.dy > 3080) return true;
    for (final path in GameConfig.lanePaths) {
      for (int i = 0; i < path.length - 1; i++) {
        if (_distToSeg(p, path[i], path[i + 1]) < 95) return true;
      }
    }
    if (_distToRiver(p) < 175) return true;
    if ((p - GameConfig.blueBase).distance < 250) return true;
    if ((p - GameConfig.redBase).distance < 250) return true;
    return false;
  }

  static double _distToSeg(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final ap = p - a;
    final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
    if (len2 == 0) return (p - a).distance;
    double t = (ap.dx * ab.dx + ap.dy * ab.dy) / len2;
    t = t.clamp(0.0, 1.0);
    final proj = a + ab * t;
    return (p - proj).distance;
  }

  static double _distToRiver(Offset p) {
    const p0 = Offset(600, 500);
    const p1 = Offset(1600, 1600);
    const p2 = Offset(2600, 2700);
    double best = double.infinity;
    Offset prev = p0;
    for (int i = 1; i <= 24; i++) {
      final t = i / 24.0;
      final inv = 1 - t;
      final x = inv * inv * p0.dx + 2 * inv * t * p1.dx + t * t * p2.dx;
      final y = inv * inv * p0.dy + 2 * inv * t * p1.dy + t * t * p2.dy;
      final cur = Offset(x, y);
      final d = _distToSeg(p, prev, cur);
      if (d < best) best = d;
      prev = cur;
    }
    return best;
  }

  static List<Offset> _genTrees() {
    final list = <Offset>[];
    int seed = 12345;
    int next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed;
    }
    int tries = 0;
    while (list.length < 380 && tries < 3000) {
      tries++;
      final x = 140.0 + (next() % 2920);
      final y = 140.0 + (next() % 2920);
      final p = Offset(x, y);
      if (_inLaneOrBaseOrRiver(p)) continue;
      bool tooClose = false;
      for (final q in list) {
        if ((q - p).distance < 36) { tooClose = true; break; }
      }
      if (tooClose) continue;
      list.add(p);
    }
    return list;
  }

  static List<Offset> _genRocks() {
    final list = <Offset>[];
    int seed = 54321;
    int next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed;
    }
    int tries = 0;
    while (list.length < 36 && tries < 2000) {
      tries++;
      final x = 180.0 + (next() % 2840);
      final y = 180.0 + (next() % 2840);
      final p = Offset(x, y);
      if (_inLaneOrBaseOrRiver(p)) continue;
      if (_distToRiver(p) < 210) continue;
      bool tooClose = false;
      for (final q in list) {
        if ((q - p).distance < 130) { tooClose = true; break; }
      }
      if (tooClose) continue;
      list.add(p);
    }
    return list;
  }

  static List<double> _genRadii(int count, double minR, double span, int seedInit) {
    final list = <double>[];
    int seed = seedInit;
    int next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed;
    }
    for (int i = 0; i < count; i++) {
      list.add(minR + (next() % (span * 100)) / 100.0);
    }
    return list;
  }

  Path _polyPath(List<Offset> pts) {
    final path = Path();
    path.moveTo(pts[0].dx, pts[0].dy);
    for (int i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    camera.viewport = size;

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), Paint()..color = const Color(0xFF071116));

    camera.apply(canvas);

    final outerRect = RRect.fromRectAndRadius(const Rect.fromLTWH(40, 40, 3120, 3120), const Radius.circular(150));
    canvas.drawRRect(outerRect, Paint()..color = const Color(0xFF1A2B2E));
    canvas.drawRRect(outerRect, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..color = const Color(0xFF314A4F));

    final innerRect = RRect.fromRectAndRadius(const Rect.fromLTWH(90, 90, 3020, 3020), const Radius.circular(120));
    canvas.drawRRect(innerRect, Paint()..color = const Color(0xFF1B3824));

    final grassPatch = Paint()..color = const Color(0xFF234A2B).withOpacity(0.55);
    canvas.drawCircle(const Offset(900, 900), 520, grassPatch);
    canvas.drawCircle(const Offset(2300, 900), 520, grassPatch);
    canvas.drawCircle(const Offset(900, 2300), 520, grassPatch);
    canvas.drawCircle(const Offset(2300, 2300), 520, grassPatch);

    // River (perpendicular diagonal)
    final riverPath = Path()
      ..moveTo(600, 500)
      ..quadraticBezierTo(1600, 1600, 2600, 2700);
    canvas.drawPath(riverPath, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 230
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF0E232C));
    canvas.drawPath(riverPath, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 170
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF154A5E));
    canvas.drawPath(riverPath, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 85
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF1E6B86).withOpacity(0.65));

    final pitPaint = Paint()..color = const Color(0xFF123747);
    final pitRim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = const Color(0xFF2C6E85);
    canvas.drawCircle(const Offset(1100, 1050), 95, pitPaint);
    canvas.drawCircle(const Offset(1100, 1050), 95, pitRim);
    canvas.drawCircle(const Offset(2100, 2150), 95, pitPaint);
    canvas.drawCircle(const Offset(2100, 2150), 95, pitRim);

    // Rocks / cliffs
    for (int i = 0; i < _rocks.length; i++) {
      final p = _rocks[i];
      final r = _rockRadii[i];
      canvas.drawCircle(p + const Offset(0, 6), r + 6, Paint()..color = const Color(0xFF101B1E));
      canvas.drawCircle(p, r, Paint()..color = const Color(0xFF2A3B40));
      canvas.drawCircle(p - Offset(r * 0.25, r * 0.3), r * 0.6, Paint()..color = const Color(0xFF3D555C));
    }

    // Lanes
    final laneOuter = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 150
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF2A3720);
    final laneMid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 112
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF5F624D);
    final laneInner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 86
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF7B7E67);

    for (final pts in GameConfig.lanePaths) {
      final path = _polyPath(pts);
      canvas.drawPath(path, laneOuter);
      canvas.drawPath(path, laneMid);
      canvas.drawPath(path, laneInner);
    }

    // Bases
    _drawBase(canvas, Team.blue, GameConfig.blueBase);
    _drawBase(canvas, Team.red, GameConfig.redBase);

    // Trees
    final treeShadow = Paint()..color = const Color(0xFF0B1A10);
    final treeDark = Paint()..color = const Color(0xFF16361E);
    final treeLight = Paint()..color = const Color(0xFF255A32);
    for (int i = 0; i < _trees.length; i++) {
      final p = _trees[i];
      final r = _treeRadii[i];
      canvas.drawCircle(p + const Offset(0, 4), r + 2, treeShadow);
      canvas.drawCircle(p, r, treeDark);
      canvas.drawCircle(p - Offset(r * 0.28, r * 0.32), r * 0.62, treeLight);
    }

    // Units
    final paint = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    for (final id in world.query([Position, Renderable])) {
      if (world.has<DeadTag>(id)) continue;
      final h = world.get<Health>(id);
      if (h != null && !h.isAlive) continue;

      final pos = world.get<Position>(id)!.value;
      final rend = world.get<Renderable>(id)!;
      final isHero = world.has<HeroTag>(id);
      final isTower = world.has<TowerTag>(id);
      final isNexus = world.has<NexusTag>(id);
      final isProj = world.has<ProjectileTag>(id);
      final teamComp = world.get<TeamComp>(id);

      canvas.save();
      canvas.translate(pos.dx, pos.dy);

      if (isProj) {
        paint.color = rend.color.withOpacity(0.35);
        canvas.drawCircle(Offset.zero, rend.radius * 2.0, paint);
        paint.color = rend.color;
        canvas.drawCircle(Offset.zero, rend.radius, paint);
        canvas.drawCircle(Offset.zero, rend.radius * 0.5, Paint()..color = Colors.white);
        canvas.restore();
        continue;
      }

      if (isNexus) {
        final c = teamComp!.team == Team.blue ? const Color(0xFF5CA8FF) : const Color(0xFFFF5C5C);
        canvas.drawCircle(Offset.zero, rend.radius * 1.5, Paint()..color = c.withOpacity(0.25));
        canvas.drawCircle(Offset.zero, rend.radius, Paint()..color = c.withOpacity(0.9));
        final diamond = Path()
          ..moveTo(0, -rend.radius * 0.7)
          ..lineTo(rend.radius * 0.5, 0)
          ..lineTo(0, rend.radius * 0.7)
          ..lineTo(-rend.radius * 0.5, 0)
          ..close();
        canvas.drawPath(diamond, Paint()..color = Colors.white.withOpacity(0.85));
        canvas.drawCircle(Offset.zero, rend.radius, stroke..color = Colors.white);
        _drawBar(canvas, paint, rend.radius, h!, c);
        canvas.restore();
        continue;
      }

      if (isTower) {
        final c = teamComp!.team == Team.blue ? const Color(0xFF2E6BFF) : const Color(0xFFFF3B3B);
        canvas.drawCircle(Offset.zero, rend.radius * 1.35, Paint()..color = c.withOpacity(0.22));
        final body = Path()..addPolygon([
          Offset(0, -rend.radius),
          Offset(rend.radius * 0.85, -rend.radius * 0.35),
          Offset(rend.radius * 0.85, rend.radius * 0.35),
          Offset(0, rend.radius),
          Offset(-rend.radius * 0.85, rend.radius * 0.35),
          Offset(-rend.radius * 0.85, -rend.radius * 0.35),
        ], true);
        canvas.drawPath(body, Paint()..color = c.withOpacity(0.85));
        canvas.drawPath(body, stroke..color = Colors.white.withOpacity(0.85));
        canvas.drawCircle(Offset.zero, rend.radius * 0.35, Paint()..color = Colors.white.withOpacity(0.75));
        _drawBar(canvas, paint, rend.radius, h!, c);
        canvas.restore();
        continue;
      }

      // Hero / minion
      canvas.drawCircle(const Offset(2, 6), rend.radius, Paint()..color = const Color(0x55000000));
      paint.color = rend.color;
      canvas.drawCircle(Offset.zero, rend.radius, paint);
      if (isHero) {
        stroke.color = id == world.playerHeroId ? Colors.white : const Color(0xFFFFD54F);
        canvas.drawCircle(Offset.zero, rend.radius, stroke);
        canvas.drawCircle(Offset.zero, rend.radius * 0.45, Paint()..color = Colors.white.withOpacity(0.35));
      } else {
        stroke.color = Colors.white.withOpacity(0.55);
        stroke.strokeWidth = 1.8;
        canvas.drawCircle(Offset.zero, rend.radius, stroke);
      }

      if (h != null) {
        Color barColor = const Color(0xFF44FF44);
        if (teamComp != null) {
          barColor = teamComp.team == Team.blue ? const Color(0xFF55CCFF) : const Color(0xFFFF6B6B);
        }
        _drawBar(canvas, paint, rend.radius, h, barColor);
      }

      canvas.restore();
    }

    camera.restore(canvas);
  }

  void _drawBase(Canvas canvas, Team team, Offset center) {
    final isBlue = team == Team.blue;
    final outer = isBlue ? const Color(0xFF1B3159) : const Color(0xFF591B1B);
    final rim = isBlue ? const Color(0xFF5CA8FF) : const Color(0xFFFF5C5C);

    canvas.drawCircle(center, 185, Paint()..color = outer);
    canvas.drawCircle(center, 185, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..color = rim.withOpacity(0.75));
    canvas.drawCircle(center, 140, Paint()..color = rim.withOpacity(0.18));
    canvas.drawCircle(center, 140, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = Colors.white.withOpacity(0.35));
  }

  void _drawBar(Canvas canvas, Paint paint, double radius, Health h, Color color) {
    final w = radius * 2;
    const bh = 5.0;
    final top = -radius - 14;
    paint.color = const Color(0xAA000000);
    canvas.drawRect(Rect.fromLTWH(-radius - 1, top - 1, w + 2, bh + 2), paint);
    final frac = (h.current / h.max).clamp(0.0, 1.0);
    paint.color = color;
    canvas.drawRect(Rect.fromLTWH(-radius, top, w * frac, bh), paint);
  }

  @override
  bool shouldRepaint(covariant WorldPainter oldDelegate) => false;
}
'@
WriteFile 'client_flutter\lib\game\painter.dart' $paint

# ---------- 7. minimap.dart ----------
$minimap = @'
import 'dart:ui';
import 'package:flutter/material.dart';
import '../engine.dart';
import 'components.dart';
import 'config.dart';

class Minimap extends StatelessWidget {
  final World world;
  final Camera camera;

  const Minimap({super.key, required this.world, required this.camera});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 150,
      height: 150,
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.75),
        border: Border.all(color: Colors.white54, width: 1.5),
        borderRadius: BorderRadius.circular(4),
      ),
      child: CustomPaint(
        painter: _MinimapPainter(world: world, camera: camera),
      ),
    );
  }
}

class _MinimapPainter extends CustomPainter {
  final World world;
  final Camera camera;

  _MinimapPainter({required this.world, required this.camera});

  Path _polyPath(List<Offset> pts, double sx, double sy) {
    final path = Path();
    path.moveTo(pts[0].dx * sx, pts[0].dy * sy);
    for (int i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx * sx, pts[i].dy * sy);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / GameConfig.worldWidth;
    final sy = size.height / GameConfig.worldHeight;

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), Paint()..color = const Color(0xFF0A161A));
    final terrain = RRect.fromRectAndRadius(
      Rect.fromLTWH(2, 2, size.width - 4, size.height - 4),
      const Radius.circular(6),
    );
    canvas.drawRRect(terrain, Paint()..color = const Color(0xFF1B3824));

    // River
    final riverPath = Path()
      ..moveTo(600 * sx, 500 * sy)
      ..quadraticBezierTo(1600 * sx, 1600 * sy, 2600 * sx, 2700 * sy);
    canvas.drawPath(riverPath, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF1E6B86));

    // Lanes
    final laneOuter = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF2A3524);
    final laneInner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF8B8E74);

    for (final pts in GameConfig.lanePaths) {
      final p = _polyPath(pts, sx, sy);
      canvas.drawPath(p, laneOuter);
      canvas.drawPath(p, laneInner);
    }

    // Bases
    final blueBase = Offset(GameConfig.blueBase.dx * sx, GameConfig.blueBase.dy * sy);
    final redBase = Offset(GameConfig.redBase.dx * sx, GameConfig.redBase.dy * sy);
    canvas.drawCircle(blueBase, 11, Paint()..color = const Color(0xFF234B8C));
    canvas.drawCircle(blueBase, 11, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xFF6CB2FF));
    canvas.drawCircle(redBase, 11, Paint()..color = const Color(0xFF8C2323));
    canvas.drawCircle(redBase, 11, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xFFFF7A7A));

    // Towers & Nexus
    for (final id in world.query([Position, TeamComp, Health]).toList()) {
      if (!world.get<Health>(id)!.isAlive) continue;
      if (world.has<DeadTag>(id)) continue;
      if (world.has<ProjectileTag>(id)) continue;

      final pos = world.get<Position>(id)!.value;
      final team = world.get<TeamComp>(id)!.team;
      final pt = Offset(pos.dx * sx, pos.dy * sy);

      if (world.has<TowerTag>(id)) {
        final c = team == Team.blue ? const Color(0xFF4A8CFF) : const Color(0xFFFF4A4A);
        canvas.drawRect(Rect.fromCenter(center: pt, width: 6, height: 6), Paint()..color = c);
      } else if (world.has<NexusTag>(id)) {
        final c = team == Team.blue ? const Color(0xFF9CC7FF) : const Color(0xFFFF9C9C);
        canvas.drawCircle(pt, 5, Paint()..color = c);
        canvas.drawCircle(pt, 5, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white);
      }
    }

    // Heroes
    for (final id in world.query([HeroTag, Position, Health]).toList()) {
      if (!world.get<Health>(id)!.isAlive) continue;
      if (world.has<DeadTag>(id)) continue;
      final pos = world.get<Position>(id)!.value;
      final pt = Offset(pos.dx * sx, pos.dy * sy);
      final isPlayer = id == world.playerHeroId;
      canvas.drawCircle(pt, isPlayer ? 5 : 4, Paint()..color = isPlayer ? Colors.yellow : Colors.orange);
      if (isPlayer) {
        canvas.drawCircle(pt, 6.5, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white);
      }
    }

    // Camera rect
    if (camera.viewport.width > 0) {
      final viewW = camera.viewport.width / camera.zoom;
      final viewH = camera.viewport.height / camera.zoom;
      final viewRect = Rect.fromCenter(
        center: Offset(camera.position.dx * sx, camera.position.dy * sy),
        width: viewW * sx,
        height: viewH * sy,
      );
      canvas.drawRect(viewRect, Paint()
        ..color = Colors.white.withOpacity(0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2);
    }

    // Labels
    const labelStyle = TextStyle(color: Colors.white70, fontSize: 8, fontWeight: FontWeight.bold);
    void label(String text, Offset pos) {
      final tp = TextPainter(
        text: TextSpan(text: text, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos);
    }
    label('TOP', Offset(4, 4));
    label('MID', Offset(size.width / 2 - 10, size.height / 2 - 14));
    label('BOT', Offset(size.width - 26, size.height - 14));
  }

  @override
  bool shouldRepaint(covariant _MinimapPainter old) => true;
}
'@
WriteFile 'client_flutter\lib\game\minimap.dart' $minimap

# ---------- 8. Patch bootstrap.ps1 ----------
Write-Host "Patching bootstrap.ps1..." -ForegroundColor Cyan
$c = [System.IO.File]::ReadAllText($bp, [System.Text.Encoding]::UTF8)
$nl = if ($c.Contains("`r`n")) { "`r`n" } else { "`n" }

function ReplaceBlock([string]$content, [string]$marker, [string]$newBody, [string]$nlStr, [string]$label) {
    $idx = $content.IndexOf($marker)
    if ($idx -lt 0) { Write-Host "  SKIP: $label (marker not found)" -ForegroundColor Yellow; return $content }
    $start = $idx + $marker.Length
    $end = $content.IndexOf("'@", $start)
    if ($end -lt 0) { Write-Host "  SKIP: $label (end not found)" -ForegroundColor Yellow; return $content }
    $body = $newBody.Trim().Replace("`r`n", "`n").Replace("`n", $nlStr)
    $wrapped = $nlStr + $body + $nlStr
    Write-Host "  patched: $label" -ForegroundColor Green
    return $content.Substring(0, $start) + $wrapped + $content.Substring($end)
}

$c = ReplaceBlock $c "W 'client_flutter/lib/game/config.dart' @'" $cfg $nl 'config.dart'
$c = ReplaceBlock $c "W 'client_flutter/lib/game/components.dart' @'" $comp $nl 'components.dart'
$c = ReplaceBlock $c "W 'client_flutter/lib/game/factories.dart' @'" $fac $nl 'factories.dart'
$c = ReplaceBlock $c "W 'client_flutter/lib/game/systems.dart' @'" $sys $nl 'systems.dart'
$c = ReplaceBlock $c "W 'client_flutter/lib/game/scene.dart' @'" $scene $nl 'scene.dart'
$c = ReplaceBlock $c "W 'client_flutter/lib/game/painter.dart' @'" $paint $nl 'painter.dart'
$c = ReplaceBlock $c "W 'client_flutter/lib/game/minimap.dart' @'" $minimap $nl 'minimap.dart'

[System.IO.File]::WriteAllText($bp, $c, (New-Object System.Text.UTF8Encoding $false))

Write-Host ""
Write-Host "DONE. Real MOBA map applied." -ForegroundColor Green
Write-Host ""
Write-Host "Next:" -ForegroundColor Cyan
Write-Host "  git add -A"
Write-Host "  git commit -m 'Real MOBA map: corner bases, diagonal mid, river, jungle, 12 towers + Nexus'"
Write-Host "  git push"