# ============================================================
#  AnimeMoba - custom ECS engine, zero deps
#  Run: powershell -ExecutionPolicy Bypass -File .\bootstrap.ps1
# ============================================================
$ErrorActionPreference = 'Stop'
$root = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
Set-Location $root

function W([string]$rel, [string]$text) {
    $full = Join-Path $root $rel
    $dir  = Split-Path -Parent $full
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding $false))
    Write-Host "  + $rel" -ForegroundColor DarkGray
}

$hasFlutter = [bool](Get-Command flutter -ErrorAction SilentlyContinue)
$srcMissing = -not (Test-Path 'client_flutter/lib/engine.dart')

Write-Host "== AnimeMoba Engine Bootstrap ==" -ForegroundColor Cyan
Write-Host "Flutter in PATH: $hasFlutter"

if ($hasFlutter) {
    if (-not (Test-Path 'client_flutter/android')) {
        if (-not (Test-Path 'client_flutter')) {
            flutter create --platforms=android --project-name anime_moba --org com.animemoba client_flutter 2>&1 | Out-Null
        } else {
            Push-Location client_flutter
            flutter create --platforms=android --project-name anime_moba --org com.animemoba . 2>&1 | Out-Null
            Pop-Location
        }
    }
}

if ($hasFlutter -or $srcMissing) {
    if (Test-Path 'client_flutter/lib') { Remove-Item 'client_flutter/lib' -Recurse -Force }
    Write-Host "Writing engine + game source..." -ForegroundColor Green

    W 'client_flutter/lib/engine.dart' @'
import 'dart:ui';

enum Team { blue, red }

class World {
  int _nextId = 0;
  final Set<int> entities = {};
  final Map<int, Map<Type, Object?>> _components = {};

  int create() {
    final id = _nextId++;
    entities.add(id);
    return id;
  }

  void destroy(int id) {
    entities.remove(id);
    _components.remove(id);
  }

  void add<T>(int id, T c) {
    final map = _components.putIfAbsent(id, () => <Type, Object?>{});
    map[T] = c;
  }

  T? get<T>(int id) => _components[id]?[T] as T?;

  bool has<T>(int id) => _components[id]?.containsKey(T) ?? false;

  void remove<T>(int id) => _components[id]?.remove(T);

  Iterable<int> query(List<Type> types) sync* {
    for (final id in entities.toList()) {
      final comps = _components[id];
      if (comps == null) continue;
      var ok = true;
      for (final t in types) {
        if (!comps.containsKey(t)) { ok = false; break; }
      }
      if (ok) yield id;
    }
  }
}

abstract class System {
  void update(World world, double dt);
}

class GameLoop {
  static const double fixedDt = 1.0 / 60.0;
  static const double maxFrame = 0.25;
  double _acc = 0;

  void tick(double frameDt, void Function(double dt) update) {
    _acc += frameDt.clamp(0.0, maxFrame);
    while (_acc >= fixedDt) {
      update(fixedDt);
      _acc -= fixedDt;
    }
  }
}

class Camera {
  Offset position = Offset.zero;
  double zoom = 0.75;
  Size viewport = Size.zero;

  void apply(Canvas canvas) {
    canvas.save();
    canvas.translate(viewport.width / 2, viewport.height / 2);
    canvas.scale(zoom);
    canvas.translate(-position.dx, -position.dy);
  }

  void restore(Canvas canvas) => canvas.restore();

  Offset screenToWorld(Offset s) {
    final c = Offset(viewport.width / 2, viewport.height / 2);
    return (s - c) / zoom + position;
  }
}

bool circleOverlap(Offset a, double ra, Offset b, double rb) {
  final dx = a.dx - b.dx;
  final dy = a.dy - b.dy;
  final r = ra + rb;
  return dx * dx + dy * dy <= r * r;
}
'@

    W 'client_flutter/lib/game/config.dart' @'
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

    W 'client_flutter/lib/game/components.dart' @'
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

    W 'client_flutter/lib/game/factories.dart' @'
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

    W 'client_flutter/lib/game/abilities.dart' @'
import 'dart:ui';
import '../engine.dart';
import 'components.dart';

void useAbility(World world, int heroId, int index) {
  if (!world.has<Abilities>(heroId)) return;
  if (!world.has<Mana>(heroId)) return;
  if (!world.has<Position>(heroId)) return;
  if (!world.has<TeamComp>(heroId)) return;

  final abilities = world.get<Abilities>(heroId)!;
  if (index < 0 || index >= abilities.list.length) return;
  final ab = abilities.list[index];
  if (!ab.ready) return;

  final mana = world.get<Mana>(heroId)!;
  if (mana.current < ab.manaCost) return;

  final pos = world.get<Position>(heroId)!.value;
  final team = world.get<TeamComp>(heroId)!.team;

  if (ab.type == 'projectile') {
    int? targetId;
    double bestDist = double.infinity;
    for (final e in world.query([Position, TeamComp, Health])) {
      final t = world.get<TeamComp>(e)!.team;
      if (t == team) continue;
      if (!world.get<Health>(e)!.isAlive) continue;
      if (world.has<DeadTag>(e)) continue;
      if (world.has<ProjectileTag>(e)) continue;
      final d = (world.get<Position>(e)!.value - pos).distance;
      if (d <= 900 && d < bestDist) {
        bestDist = d;
        targetId = e;
      }
    }
    if (targetId == null) return;
    final targetPos = world.get<Position>(targetId)!.value;
    final dir = targetPos - pos;
    final len = dir.distance;
    if (len < 0.01) return;
    final velocity = (dir / len) * 600;

    final proj = world.create();
    world.add(proj, Position(pos + (dir / len) * 30));
    world.add(proj, Renderable(radius: 9, color: const Color(0xFF00FFFF)));
    world.add(proj, TeamComp(team));
    world.add(proj, ProjectileTag(velocity: velocity, damage: ab.damage, team: team, casterId: heroId));
  } else if (ab.type == 'self_heal') {
    final health = world.get<Health>(heroId);
    if (health != null) health.heal(ab.damage);
  }

  mana.current -= ab.manaCost;
  ab.remaining = ab.cooldown;
}
'@

    W 'client_flutter/lib/game/systems.dart' @'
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

    W 'client_flutter/lib/game/scene.dart' @'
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

    W 'client_flutter/lib/game/painter.dart' @'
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

    W 'client_flutter/lib/game/minimap.dart' @'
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

W 'client_flutter/lib/game/shop.dart' @'
import '../engine.dart';
import 'components.dart';

class ItemDef {
  final String id;
  final String name;
  final int cost;
  final double bonusDamage;
  final double bonusHp;
  final double bonusMana;
  final double bonusSpeed;

  const ItemDef({
    required this.id,
    required this.name,
    required this.cost,
    this.bonusDamage = 0,
    this.bonusHp = 0,
    this.bonusMana = 0,
    this.bonusSpeed = 0,
  });
}

const List<ItemDef> shopItems = [
  ItemDef(id: 'sword',  name: '\u041C\u0435\u0447',     cost: 300, bonusDamage: 15),
  ItemDef(id: 'shield', name: '\u0429\u0438\u0442',     cost: 350, bonusHp: 200),
  ItemDef(id: 'boots',  name: '\u0421\u0430\u043F\u043E\u0433\u0438', cost: 250, bonusSpeed: 20),
  ItemDef(id: 'staff',  name: '\u041F\u043E\u0441\u043E\u0445', cost: 400, bonusDamage: 10, bonusMana: 100),
];

class Shop {
  static ItemDef? findById(String id) {
    for (final it in shopItems) {
      if (it.id == id) return it;
    }
    return null;
  }

  static bool buy(World world, int heroId, ItemDef item) {
    if (!world.has<HeroTag>(heroId)) return false;
    if (!world.has<Inventory>(heroId)) return false;
    final tag = world.get<HeroTag>(heroId)!;
    if (tag.gold < item.cost) return false;
    tag.gold -= item.cost;

    world.get<Inventory>(heroId)!.itemIds.add(item.id);

    if (item.bonusDamage > 0) {
      final atk = world.get<Attack>(heroId);
      if (atk != null) atk.damage += item.bonusDamage;
    }
    if (item.bonusHp > 0) {
      final h = world.get<Health>(heroId);
      if (h != null) {
        h.max += item.bonusHp;
        h.current = (h.current + item.bonusHp).clamp(0.0, h.max);
      }
    }
    if (item.bonusMana > 0) {
      final m = world.get<Mana>(heroId);
      if (m != null) {
        m.max += item.bonusMana;
        m.current = (m.current + item.bonusMana).clamp(0.0, m.max);
      }
    }
    if (item.bonusSpeed > 0) {
      final ms = world.get<MoveSpeed>(heroId);
      if (ms != null) {
        world.remove<MoveSpeed>(heroId);
        world.add<MoveSpeed>(heroId, MoveSpeed(ms.value + item.bonusSpeed));
      }
    }
    return true;
  }
}
'@

W 'client_flutter/lib/screens/game_page.dart' @'
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../engine.dart';
import '../game/abilities.dart';
import '../game/components.dart';
import '../game/config.dart';
import '../game/minimap.dart';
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
    _camera.zoom = 0.6;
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

  static const Color _gold = Color(0xFFC8AA6E);
  static const Color _goldBright = Color(0xFFF0E6D2);
  static const Color _panelBg = Color(0xF00A1420);
  static const Color _panelBorder = Color(0xFF785A28);
  static const Color _muted = Color(0xFF808890);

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
    if (health == null || mana == null || tag == null || abilities == null) {
      return const SizedBox.shrink();
    }

    return Stack(children: [
      Positioned(
        top: 12,
        left: 12,
        child: SafeArea(child: Minimap(world: world, camera: camera)),
      ),
      Positioned(
        top: 16,
        right: 16,
        child: SafeArea(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _goldPanel(tag.gold),
            const SizedBox(width: 8),
            _shopButton(),
          ]),
        ),
      ),
      Positioned(
        bottom: 16,
        left: 0,
        right: 0,
        child: Center(child: _lolPanel(health, mana, tag)),
      ),
      if (inventory != null && inventory.itemIds.isNotEmpty)
        Positioned(
          bottom: 112,
          left: 0,
          right: 0,
          child: Center(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (final id in inventory.itemIds)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _itemBadge(Shop.findById(id)),
                ),
            ]),
          ),
        ),
      Positioned(
        bottom: 24,
        right: 24,
        child: SafeArea(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < abilities.list.length; i++)
                Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: _abilityButton(heroId, abilities.list[i], i, mana),
                ),
            ],
          ),
        ),
      ),
      if (shopOpen)
        Positioned(
          top: 72,
          right: 16,
          child: SafeArea(child: _shopPanel(tag.gold)),
        ),
      if (world.gameOver)
        Positioned.fill(
          child: Container(
            color: Colors.black.withOpacity(0.65),
            alignment: Alignment.center,
            child: Text(
              world.winnerTeam == Team.blue
                  ? '\u041F\u041E\u0411\u0415\u0414\u0410 \u0421\u0418\u041D\u0418\u0425'
                  : '\u041F\u041E\u0411\u0415\u0414\u0410 \u041A\u0420\u0410\u0421\u041D\u042B\u0425',
              style: const TextStyle(color: Colors.white, fontSize: 48, fontWeight: FontWeight.bold),
            ),
          ),
        ),
    ]);
  }

  Widget _goldPanel(int gold) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _panelBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _gold, width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.monetization_on, color: _gold, size: 20),
        const SizedBox(width: 6),
        Text(
          '$gold',
          style: const TextStyle(color: _gold, fontWeight: FontWeight.bold, fontSize: 16),
        ),
      ]),
    );
  }

  Widget _shopButton() {
    return GestureDetector(
      onTap: onToggleShop,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: shopOpen ? _gold : const Color(0xFF1A2634),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _gold, width: 2),
          boxShadow: const [
            BoxShadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2)),
          ],
        ),
        child: Text(
          'SHOP',
          style: TextStyle(
            color: shopOpen ? const Color(0xFF0A1420) : _goldBright,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _lolPanel(Health health, Mana mana, HeroTag tag) {
    return Container(
      decoration: BoxDecoration(
        color: _panelBg,
        border: Border.all(color: _panelBorder, width: 2),
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    colors: [Color(0xFF5CA8FF), Color(0xFF1A3D6B)],
                  ),
                  border: Border.all(color: _gold, width: 3),
                  boxShadow: const [
                    BoxShadow(color: Colors.black54, blurRadius: 4, offset: Offset(0, 2)),
                  ],
                ),
                child: const Center(child: Icon(Icons.shield, color: Colors.white, size: 34)),
              ),
              Positioned(
                bottom: -4,
                right: -4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A1420),
                    border: Border.all(color: _gold, width: 2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${tag.level}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _lolBar(
                width: 210,
                height: 18,
                frac: health.current / health.max,
                color: const Color(0xFF1EB550),
                text: '${health.current.round()} / ${health.max.round()}',
              ),
              const SizedBox(height: 3),
              _lolBar(
                width: 210,
                height: 14,
                frac: mana.current / mana.max,
                color: const Color(0xFF2386D1),
                text: '${mana.current.round()} / ${mana.max.round()}',
              ),
              const SizedBox(height: 3),
              _lolBar(
                width: 210,
                height: 6,
                frac: tag.xp / GameConfig.xpForLevel(tag.level),
                color: const Color(0xFF8A5CE6),
                text: null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _lolBar({
    required double width,
    required double height,
    required double frac,
    required Color color,
    String? text,
  }) {
    final clamped = frac.clamp(0.0, 1.0);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFF0A1420),
        border: Border.all(color: const Color(0xFF3A2C12), width: 1.5),
        borderRadius: BorderRadius.circular(2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(1),
        child: Stack(
          children: [
            FractionallySizedBox(
              widthFactor: clamped,
              alignment: Alignment.centerLeft,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color.withOpacity(0.75), color, color.withOpacity(0.9)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: height * 0.45,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.white.withOpacity(0.25), Colors.transparent],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
            if (text != null)
              Center(
                child: Text(
                  text,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: height * 0.62,
                    fontWeight: FontWeight.bold,
                    shadows: const [
                      Shadow(color: Colors.black, blurRadius: 2, offset: Offset(0, 1)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _shopPanel(int gold) {
    return Container(
      width: 280,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _panelBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _gold, width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'SHOP',
            style: TextStyle(color: _gold, fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 8),
          for (final item in shopItems) ...[
            _shopRow(gold, item),
            const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }

  Widget _shopRow(int gold, ItemDef item) {
    final canBuy = gold >= item.cost;
    return GestureDetector(
      onTap: canBuy ? () => onBuy(item) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: canBuy ? const Color(0xFF1A2634) : const Color(0xFF161C22),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: canBuy ? _gold : const Color(0xFF3A3F44),
            width: 1,
          ),
        ),
        child: Row(children: [
          Expanded(
            child: Text(
              item.name,
              style: TextStyle(
                color: canBuy ? _goldBright : _muted,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Text(
            '${item.cost}g',
            style: TextStyle(
              color: canBuy ? _gold : _muted,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ]),
      ),
    );
  }

  Widget _itemBadge(ItemDef? item) {
    if (item == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _panelBg,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: _gold, width: 1.5),
      ),
      child: Text(
        item.name,
        style: const TextStyle(color: _goldBright, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _abilityButton(int heroId, Ability ab, int i, Mana mana) {
    final ready = ab.ready && mana.current >= ab.manaCost;
    return GestureDetector(
      onTap: ready ? () => useAbility(world, heroId, i) : null,
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: ready ? const Color(0xFF1A3D6B) : const Color(0xFF1A2229),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: ready ? _gold : const Color(0xFF3A3F44),
            width: 2.5,
          ),
          boxShadow: ready
              ? [
                  BoxShadow(
                    color: const Color(0xFF5CA8FF).withOpacity(0.4),
                    blurRadius: 8,
                  ),
                ]
              : null,
        ),
        child: Stack(
          children: [
            Center(
              child: Text(
                ab.name,
                style: TextStyle(
                  color: ready ? _goldBright : _muted,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (!ab.ready)
              Positioned(
                bottom: 6,
                left: 0,
                right: 0,
                child: Center(
                  child: Text(
                    ab.remaining.toStringAsFixed(1),
                    style: const TextStyle(
                      color: _gold,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
'@

    W 'client_flutter/lib/main.dart' @'
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/game_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const AnimeMobaApp());
}

class AnimeMobaApp extends StatelessWidget {
  const AnimeMobaApp({super.key});
  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: GamePage(),
    );
  }
}
'@
}

# Add system management to World via extension on engine.dart
$enginePath = Join-Path $root 'client_flutter/lib/engine.dart'
if (Test-Path $enginePath) {
    $c = [System.IO.File]::ReadAllText($enginePath, [System.Text.Encoding]::UTF8)
    if ($c -notmatch 'addSystem') {
        $ext = @'

extension WorldSystems on World {
  static final Map<World, List<System>> _systems = {};

  void addSystem(System s) {
    _systems.putIfAbsent(this, () => []).add(s);
  }

  void update(double dt) {
    final list = _systems[this];
    if (list == null) return;
    for (final s in list) s.update(this, dt);
  }
}

extension WorldFields on World {
  static final Map<World, _Fields> _fields = {};

  _Fields get _f => _fields.putIfAbsent(this, () => _Fields());
  int? get playerHeroId => _f.playerHeroId;
  set playerHeroId(int? v) => _f.playerHeroId = v;
  int? get enemyHeroId => _f.enemyHeroId;
  set enemyHeroId(int? v) => _f.enemyHeroId = v;
  int? get blueTowerId => _f.blueTowerId;
  set blueTowerId(int? v) => _f.blueTowerId = v;
  int? get redTowerId => _f.redTowerId;
  set redTowerId(int? v) => _f.redTowerId = v;
  bool get gameOver => _f.gameOver;
  set gameOver(bool v) => _f.gameOver = v;
  Team? get winnerTeam => _f.winnerTeam;
  set winnerTeam(Team? v) => _f.winnerTeam = v;
}

class _Fields {
  int? playerHeroId;
  int? enemyHeroId;
  int? blueTowerId;
  int? redTowerId;
  bool gameOver = false;
  dynamic winnerTeam;
}
'@
        $c = $c + $ext
        [System.IO.File]::WriteAllText($enginePath, $c, (New-Object System.Text.UTF8Encoding $false))
        Write-Host "  ~ engine.dart (extensions appended)" -ForegroundColor DarkGray
    }
}

W 'client_flutter/pubspec.yaml' @'
name: anime_moba
description: Anime MOBA - custom ECS engine on Flutter
publish_to: 'none'
version: 0.4.0+1

environment:
  sdk: '>=3.0.0 <4.0.0'

dependencies:
  flutter:
    sdk: flutter

flutter:
  uses-material-design: true
'@

W '.github/workflows/build.yml' @'
name: Build Android APK

on:
  push:
    branches: [main, master]
  workflow_dispatch:

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Setup Java 17
        uses: actions/setup-java@v4
        with:
          distribution: zulu
          java-version: '17'

      - name: Setup Flutter
        uses: subosito/flutter-action@v2
        with:
          flutter-version: '3.19.0'
          channel: stable

      - name: Bootstrap
        shell: pwsh
        run: ./bootstrap.ps1

      - name: Build release APK
        run: |
          cd client_flutter
          flutter build apk --release

      - name: Upload APK
        uses: actions/upload-artifact@v4
        with:
          name: AnimeMoba-APK
          path: client_flutter/build/app/outputs/flutter-apk/app-release.apk
'@

if ($hasFlutter) {
    Write-Host "Running flutter pub get..." -ForegroundColor Green
    Push-Location client_flutter
    flutter pub get 2>&1 | Out-Null
    Pop-Location
}

Write-Host ""
Write-Host "DONE." -ForegroundColor Green
Write-Host ""
Write-Host "Commit and push:" -ForegroundColor Cyan
Write-Host "  git add -A"
Write-Host "  git commit -m 'Custom ECS engine, rebuild MOBA on it'"
Write-Host "  git push"
Write-Host ""
if (-not $hasFlutter) {
    Write-Host "Flutter not in PATH - CI will build. Push and watch Actions." -ForegroundColor Yellow
}