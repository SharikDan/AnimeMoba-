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