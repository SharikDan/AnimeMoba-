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