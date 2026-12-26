# phase4a-lanes.ps1 - 3 lanes, 2D world 3200x3200, 6 towers
# SAVE AS FILE - do not paste into console

$ErrorActionPreference = 'Stop'
$root = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
Set-Location $root

$bp = Join-Path $root 'bootstrap.ps1'
if (-not (Test-Path $bp)) { throw "bootstrap.ps1 not found" }

Write-Host "== Phase 4a: 3 lanes ==" -ForegroundColor Cyan

function WriteFile([string]$rel, [string]$text) {
    $full = Join-Path $root $rel
    $dir  = Split-Path -Parent $full
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    [System.IO.File]::WriteAllText($full, $text.Trim(), (New-Object System.Text.UTF8Encoding $false))
    Write-Host "  wrote: $rel" -ForegroundColor Green
}

# ---------- 1. config.dart ----------
$cfg = @'
class GameConfig {
  static const double worldWidth = 3200;
  static const double worldHeight = 3200;
  static const double laneY = 1600;
  static const double laneHeight = 160;
  static const List<double> laneYs = [400, 1600, 2800];

  static const double minionSpawnInterval = 7.0;
  static const double minionSpeed = 55;
  static const double minionHp = 180;
  static const double minionDamage = 18;
  static const double minionAttackRange = 45;
  static const double minionAttackCooldown = 1.2;
  static const double minionRadius = 12;

  static const double heroSpeed = 150;
  static const double heroHp = 900;
  static const double heroDamage = 55;
  static const double heroAttackRange = 130;
  static const double heroAttackCooldown = 0.9;
  static const double heroRadius = 22;
  static const double heroMana = 300;
  static const double heroManaRegen = 12;

  static const double towerHp = 2500;
  static const double towerDamage = 90;
  static const double towerAttackRange = 230;
  static const double towerAttackCooldown = 1.0;
  static const double towerRadius = 35;

  static const double respawnDelay = 5.0;

  static const int minionGold = 30;
  static const int minionXp = 40;
  static const int towerGold = 300;
  static const int towerXp = 200;
  static const int heroKillGold = 200;
  static const int heroKillXp = 150;

  static const int maxLevel = 18;
  static const int xpBase = 100;
  static const int xpGrowth = 60;
  static const double hpPerLevel = 80;
  static const double damagePerLevel = 6;
  static const double manaPerLevel = 30;
  static const double xpRadius = 700;

  static const double blueTowerX = 220;
  static const double redTowerX = worldWidth - 220;
  static const double blueBaseX = 200;
  static const double redBaseX = worldWidth - 200;
  static const double blueSpawnX = 360;
  static const double redSpawnX = worldWidth - 360;
  static const double blueMinionX = 320;
  static const double redMinionX = worldWidth - 320;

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
  Lane(this.index);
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
    for (int lane = 0; lane < GameConfig.laneYs.length; lane++) {
      final y = GameConfig.laneYs[lane] + idx * 30.0;
      createMinion(world, Team.blue, Offset(GameConfig.blueMinionX, y), lane);
      createMinion(world, Team.red, Offset(GameConfig.redMinionX, y), lane);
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
        if (world.has<TowerTag>(t)) weight = 2.0;
        final score = d * weight;
        if (score < bestScore) { bestScore = score; targetId = t; }
      }

      if (targetId == null) {
        for (final t in world.query([TowerTag, TeamComp, Position])) {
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
      final lane = world.get<Lane>(id)!.index;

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

      int? enemyTowerId;
      for (final e in world.query([TowerTag, TeamComp, Position, Lane])) {
        if (world.get<TeamComp>(e)!.team != team && world.get<Lane>(e)!.index == lane) {
          enemyTowerId = e;
          break;
        }
      }
      if (enemyTowerId != null) {
        world.get<MoveTarget>(id)!.value = world.get<Position>(enemyTowerId)!.value;
      } else {
        final targetX = team == Team.blue ? GameConfig.redBaseX : GameConfig.blueBaseX;
        world.get<MoveTarget>(id)!.value = Offset(targetX, GameConfig.laneYs[lane]);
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
      } else if (world.has<TowerTag>(id)) {
        final team = world.get<TeamComp>(id)!.team;
        world.destroy(id);
        _checkVictory(world, team);
      } else {
        world.destroy(id);
      }
    }
  }

  void _checkVictory(World world, Team deadTeam) {
    if (world.gameOver) return;
    int remaining = 0;
    for (final e in world.query([TowerTag, TeamComp, Health])) {
      if (world.get<TeamComp>(e)!.team == deadTeam && world.get<Health>(e)!.isAlive) {
        remaining++;
      }
    }
    if (remaining == 0) {
      world.winnerTeam = deadTeam == Team.blue ? Team.red : Team.blue;
      world.gameOver = true;
    }
  }

  int _goldValue(World w, int id) {
    if (w.has<HeroTag>(id)) return GameConfig.heroKillGold;
    if (w.has<TowerTag>(id)) return GameConfig.towerGold;
    if (w.has<MinionTag>(id)) return GameConfig.minionGold;
    return 0;
  }

  int _xpValue(World w, int id) {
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
        pos.value = Offset(team == Team.blue ? GameConfig.blueSpawnX : GameConfig.redSpawnX, GameConfig.laneY);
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

  for (int lane = 0; lane < GameConfig.laneYs.length; lane++) {
    final y = GameConfig.laneYs[lane];
    createTower(world, Team.blue, Offset(GameConfig.blueTowerX, y), lane);
    createTower(world, Team.red, Offset(GameConfig.redTowerX, y), lane);
  }

  world.playerHeroId = createHero(world, Team.blue, Offset(GameConfig.blueSpawnX, GameConfig.laneY), false);
  world.enemyHeroId  = createHero(world, Team.red,  Offset(GameConfig.redSpawnX, GameConfig.laneY), true);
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

  @override
  void paint(Canvas canvas, Size size) {
    camera.viewport = size;

    final bg = Paint()..color = const Color(0xFF1A2A1A);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bg);

    camera.apply(canvas);

    final lanePaint = Paint()..color = const Color(0xFF3A4A2A);
    for (final y in GameConfig.laneYs) {
      canvas.drawRect(
        Rect.fromLTWH(-10000, y - GameConfig.laneHeight / 2, GameConfig.worldWidth + 20000, GameConfig.laneHeight),
        lanePaint,
      );
    }

    final basePaint = Paint();
    basePaint.color = const Color(0xFF1E3F7A);
    canvas.drawCircle(Offset(GameConfig.blueBaseX, GameConfig.laneY), 140, basePaint);
    basePaint.color = const Color(0xFF7A1E1E);
    canvas.drawCircle(Offset(GameConfig.redBaseX, GameConfig.laneY), 140, basePaint);

    final paint = Paint()..style = PaintingStyle.fill;
    for (final id in world.query([Position, Renderable])) {
      if (world.has<DeadTag>(id)) continue;
      final h = world.get<Health>(id);
      if (h != null && !h.isAlive) continue;

      final pos = world.get<Position>(id)!.value;
      final rend = world.get<Renderable>(id)!;

      canvas.save();
      canvas.translate(pos.dx, pos.dy);

      paint.color = rend.color;
      if (rend.isSquare) {
        canvas.drawRect(Rect.fromCircle(center: Offset.zero, radius: rend.radius), paint);
      } else {
        canvas.drawCircle(Offset.zero, rend.radius, paint);
      }

      if (h != null && !world.has<ProjectileTag>(id)) {
        _drawBar(canvas, paint, rend.radius, h);
      }

      canvas.restore();
    }

    camera.restore(canvas);
  }

  void _drawBar(Canvas canvas, Paint paint, double radius, Health h) {
    final w = radius * 2;
    const bh = 5.0;
    final top = -radius - 12;
    paint.color = const Color(0x88000000);
    canvas.drawRect(Rect.fromLTWH(-radius, top, w, bh), paint);
    final frac = (h.current / h.max).clamp(0.0, 1.0);
    paint.color = const Color(0xFF44FF44);
    canvas.drawRect(Rect.fromLTWH(-radius, top, w * frac, bh), paint);
  }

  @override
  bool shouldRepaint(covariant WorldPainter oldDelegate) => false;
}
'@
WriteFile 'client_flutter\lib\game\painter.dart' $paint

# ---------- 7. game_page.dart ----------
$gp = @'
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../engine.dart';
import '../game/abilities.dart';
import '../game/components.dart';
import '../game/config.dart';
import '../game/painter.dart';
import '../game/scene.dart';
import '../game/shop.dart';

class GamePage extends StatefulWidget {
  const GamePage({super.key});
  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> with SingleTickerProviderStateMixin {
  final World _world = World();
  final Camera _camera = Camera();
  final GameLoop _loop = GameLoop();
  final ValueNotifier<int> _repaint = ValueNotifier<int>(0);
  final ValueNotifier<int> _hud = ValueNotifier<int>(0);
  late final Ticker _ticker;
  Duration? _lastElapsed;
  int _hudCounter = 0;
  Offset _joystickDir = Offset.zero;
  bool _joystickActive = false;
  bool _shopOpen = false;

  @override
  void initState() {
    super.initState();
    setupBattle(_world);
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    if (_lastElapsed != null) {
      final raw = (elapsed - _lastElapsed!).inMicroseconds / 1000000.0;
      _loop.tick(raw, _onFixedTick);
    }
    _lastElapsed = elapsed;
    final heroId = _world.playerHeroId;
    if (heroId != null && _world.entities.contains(heroId)) {
      final pos = _world.get<Position>(heroId)?.value;
      if (pos != null) _camera.position = Offset(pos.dx, pos.dy);
    }
    _repaint.value++;
    _hudCounter++;
    if (_hudCounter >= 6) {
      _hudCounter = 0;
      _hud.value++;
    }
  }

  void _onFixedTick(double dt) {
    if (_joystickActive) {
      final heroId = _world.playerHeroId;
      if (heroId != null &&
          _world.entities.contains(heroId) &&
          !_world.has<DeadTag>(heroId)) {
        final pos = _world.get<Position>(heroId)?.value;
        if (pos != null) {
          _world.get<MoveTarget>(heroId)?.value = pos + _joystickDir * 1000;
        }
      }
    }
    _world.update(dt);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    _hud.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _onTap(d, constraints.biggest),
                child: CustomPaint(
                  size: constraints.biggest,
                  painter: WorldPainter(world: _world, camera: _camera, repaint: _repaint),
                ),
              ),
              _Hud(
                world: _world,
                camera: _camera,
                hudNotifier: _hud,
                shopOpen: _shopOpen,
                onToggleShop: () => setState(() => _shopOpen = !_shopOpen),
                onBuy: _buyItem,
              ),
              Positioned(
                left: 24,
                bottom: 24,
                child: SafeArea(
                  child: _Joystick(
                    baseRadius: 70,
                    knobRadius: 28,
                    onMove: _onJoystickMove,
                    onRelease: _onJoystickRelease,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _onTap(TapDownDetails details, Size viewport) {
    if (_world.gameOver) return;
    if (_joystickActive) return;
    if (_shopOpen) return;
    final heroId = _world.playerHeroId;
    if (heroId == null) return;
    if (_world.has<DeadTag>(heroId)) return;
    _camera.viewport = viewport;
    final worldPos = _camera.screenToWorld(details.localPosition);
    _world.get<MoveTarget>(heroId)?.value = worldPos;
  }

  void _onJoystickMove(Offset direction) {
    _joystickDir = direction;
    _joystickActive = true;
  }

  void _onJoystickRelease() {
    _joystickDir = Offset.zero;
    _joystickActive = false;
    final heroId = _world.playerHeroId;
    if (heroId != null && _world.entities.contains(heroId)) {
      _world.get<MoveTarget>(heroId)?.value = null;
    }
  }

  void _buyItem(ItemDef item) {
    final heroId = _world.playerHeroId;
    if (heroId == null) return;
    Shop.buy(_world, heroId, item);
    _hud.value++;
  }
}

class _Joystick extends StatefulWidget {
  final double baseRadius;
  final double knobRadius;
  final ValueChanged<Offset> onMove;
  final VoidCallback onRelease;

  const _Joystick({
    required this.baseRadius,
    required this.knobRadius,
    required this.onMove,
    required this.onRelease,
  });

  @override
  State<_Joystick> createState() => _JoystickState();
}

class _JoystickState extends State<_Joystick> {
  Offset _knob = Offset.zero;
  int? _activePointer;

  void _update(Offset localPos) {
    final center = Offset(widget.baseRadius, widget.baseRadius);
    final delta = localPos - center;
    final maxDist = widget.baseRadius - widget.knobRadius * 0.2;
    final dist = delta.distance;
    final clamped = dist > maxDist ? delta * (maxDist / dist) : delta;
    setState(() => _knob = clamped);
    if (dist > 5) {
      widget.onMove(clamped / maxDist);
    } else {
      widget.onRelease();
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.baseRadius * 2;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        _activePointer = e.pointer;
        _update(e.localPosition);
      },
      onPointerMove: (e) {
        if (e.pointer != _activePointer) return;
        _update(e.localPosition);
      },
      onPointerUp: (e) {
        if (e.pointer != _activePointer) return;
        _activePointer = null;
        setState(() => _knob = Offset.zero);
        widget.onRelease();
      },
      onPointerCancel: (e) {
        if (e.pointer != _activePointer) return;
        _activePointer = null;
        setState(() => _knob = Offset.zero);
        widget.onRelease();
      },
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _JoystickPainter(
            baseRadius: widget.baseRadius,
            knobRadius: widget.knobRadius,
            knobOffset: _knob,
          ),
        ),
      ),
    );
  }
}

class _JoystickPainter extends CustomPainter {
  final double baseRadius;
  final double knobRadius;
  final Offset knobOffset;

  _JoystickPainter({
    required this.baseRadius,
    required this.knobRadius,
    required this.knobOffset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(baseRadius, baseRadius);
    final basePaint = Paint()..color = Colors.white.withOpacity(0.15);
    final borderPaint = Paint()
      ..color = Colors.white.withOpacity(0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(center, baseRadius, basePaint);
    canvas.drawCircle(center, baseRadius, borderPaint);
    final knobPaint = Paint()..color = Colors.white.withOpacity(0.75);
    canvas.drawCircle(center + knobOffset, knobRadius, knobPaint);
  }

  @override
  bool shouldRepaint(covariant _JoystickPainter old) =>
      old.knobOffset != knobOffset ||
      old.baseRadius != baseRadius ||
      old.knobRadius != knobRadius;
}

class _Hud extends StatelessWidget {
  final World world;
  final Camera camera;
  final ValueNotifier<int> hudNotifier;
  final bool shopOpen;
  final VoidCallback onToggleShop;
  final ValueChanged<ItemDef> onBuy;

  const _Hud({
    required this.world,
    required this.camera,
    required this.hudNotifier,
    required this.shopOpen,
    required this.onToggleShop,
    required this.onBuy,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: hudNotifier,
      builder: (context, _, __) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final heroId = world.playerHeroId;
    if (heroId == null || !world.entities.contains(heroId)) return const SizedBox.shrink();
    final health = world.get<Health>(heroId);
    final mana = world.get<Mana>(heroId);
    final tag = world.get<HeroTag>(heroId);
    final abilities = world.get<Abilities>(heroId);
    final inventory = world.get<Inventory>(heroId);
    if (health == null || mana == null || tag == null || abilities == null) return const SizedBox.shrink();

    return Stack(children: [
      Positioned(top: 16, left: 16, child: SafeArea(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.amber.shade800,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Text('LV ${tag.level}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
            ),
            const SizedBox(width: 8),
            _bar('HP', health.current / health.max, Colors.red),
          ]),
          const SizedBox(height: 4),
          Padding(padding: const EdgeInsets.only(left: 68), child: _bar('MP', mana.current / mana.max, Colors.blue)),
          const SizedBox(height: 4),
          Padding(padding: const EdgeInsets.only(left: 68), child: _bar('XP', tag.xp / GameConfig.xpForLevel(tag.level), Colors.purple)),
        ],
      ))),
      Positioned(top: 16, right: 16, child: SafeArea(child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.6),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Colors.amber, width: 1.5),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.monetization_on, color: Colors.amber, size: 18),
            const SizedBox(width: 6),
            Text('${tag.gold}', style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 16)),
          ]),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: onToggleShop,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: shopOpen ? Colors.amber.shade700 : Colors.brown.shade700,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.white, width: 1.5),
            ),
            child: const Text('SHOP', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
          ),
        ),
      ]))),
      if (inventory != null && inventory.itemIds.isNotEmpty)
        Positioned(top: 96, left: 16, child: SafeArea(child: Row(children: [
          for (final id in inventory.itemIds)
            Padding(padding: const EdgeInsets.only(right: 6), child: _itemBadge(Shop.findById(id))),
        ]))),
      Positioned(bottom: 24, right: 24, child: SafeArea(child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (int i = 0; i < abilities.list.length; i++)
          Padding(padding: const EdgeInsets.only(left: 12), child: _abilityButton(heroId, abilities.list[i], i, mana)),
      ]))),
      if (shopOpen)
        Positioned(
          top: 70, right: 16,
          child: SafeArea(child: Container(
            width: 280,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.85),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.amber, width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('SHOP', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                for (final item in shopItems) ...[
                  _shopRow(tag.gold, item),
                  const SizedBox(height: 6),
                ],
              ],
            ),
          )),
        ),
      if (world.gameOver)
        Positioned.fill(child: Container(
          color: Colors.black.withOpacity(0.65),
          alignment: Alignment.center,
          child: Text(
            world.winnerTeam == Team.blue
                ? '\u041F\u041E\u0411\u0415\u0414\u0410 \u0421\u0418\u041D\u0418\u0425'
                : '\u041F\u041E\u0411\u0415\u0414\u0410 \u041A\u0420\u0410\u0421\u041D\u042B\u0425',
            style: const TextStyle(color: Colors.white, fontSize: 48, fontWeight: FontWeight.bold),
          ),
        )),
    ]);
  }

  Widget _itemBadge(ItemDef? item) {
    if (item == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.brown.shade700,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Colors.amber, width: 1),
      ),
      child: Text(item.name, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }

  Widget _shopRow(int gold, ItemDef item) {
    final canBuy = gold >= item.cost;
    return GestureDetector(
      onTap: canBuy ? () => onBuy(item) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: canBuy ? Colors.brown.shade800 : Colors.grey.shade900,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: canBuy ? Colors.amber : Colors.grey, width: 1),
        ),
        child: Row(children: [
          Expanded(child: Text(item.name, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold))),
          Text('${item.cost}g', style: TextStyle(color: canBuy ? Colors.amber : Colors.grey, fontSize: 12, fontWeight: FontWeight.bold)),
        ]),
      ),
    );
  }

  Widget _bar(String label, double frac, Color color) {
    return Row(children: [
      SizedBox(width: 30, child: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))),
      Container(
        width: 160, height: 14,
        decoration: BoxDecoration(color: Colors.black54, border: Border.all(color: Colors.white24)),
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: frac.clamp(0.0, 1.0),
          child: Container(color: color),
        ),
      ),
    ]);
  }

  Widget _abilityButton(int heroId, Ability ab, int i, Mana mana) {
    final ready = ab.ready && mana.current >= ab.manaCost;
    return GestureDetector(
      onTap: ready ? () => useAbility(world, heroId, i) : null,
      child: Container(
        width: 70, height: 70,
        decoration: BoxDecoration(
          color: (ready ? Colors.blue.shade700 : Colors.grey.shade800).withOpacity(0.85),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(ab.name, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
          if (!ab.ready) Text(ab.remaining.toStringAsFixed(1), style: const TextStyle(color: Colors.yellow, fontSize: 12)),
        ])),
      ),
    );
  }
}
'@
WriteFile 'client_flutter\lib\screens\game_page.dart' $gp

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

$files = @(
    @{ rel = 'client_flutter/lib/game/config.dart';      var = $cfg },
    @{ rel = 'client_flutter/lib/game/components.dart';  var = $comp },
    @{ rel = 'client_flutter/lib/game/factories.dart';   var = $fac },
    @{ rel = 'client_flutter/lib/game/systems.dart';     var = $sys },
    @{ rel = 'client_flutter/lib/game/scene.dart';       var = $scene },
    @{ rel = 'client_flutter/lib/game/painter.dart';     var = $paint },
    @{ rel = 'client_flutter/lib/screens/game_page.dart'; var = $gp }
)

foreach ($f in $files) {
    $marker = "W '" + $f.rel + "' @'"
    $c = ReplaceBlock $c $marker $f.var $nl (Split-Path -Leaf $f.rel)
}

[System.IO.File]::WriteAllText($bp, $c, (New-Object System.Text.UTF8Encoding $false))

Write-Host ""
Write-Host "DONE. Phase 4a applied." -ForegroundColor Green
Write-Host ""
Write-Host "Next:" -ForegroundColor Cyan
Write-Host "  git add -A"
Write-Host "  git commit -m 'Phase 4a: 3 lanes, 6 towers, 2D camera'"
Write-Host "  git push"