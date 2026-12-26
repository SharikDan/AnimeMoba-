# apply-phase2.ps1 - gold, XP, levels (ASCII-only)
# Run from project root: powershell -ExecutionPolicy Bypass -File .\apply-phase2.ps1
$ErrorActionPreference = 'Stop'
$root = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$lib  = Join-Path $root 'client_flutter\lib'

function W([string]$rel, [string]$text) {
    $full = Join-Path $root $rel
    $dir  = Split-Path -Parent $full
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding $false))
    Write-Host "  + $rel"
}

Write-Host "== apply-phase2 ==" -ForegroundColor Cyan

# ---------- game_config.dart ----------
W 'client_flutter/lib/game/game_config.dart' @'
class GameConfig {
  static const double worldWidth = 3200;
  static const double laneY = 400;

  static const double minionSpawnInterval = 7.0;
  static const double minionSpeed = 55;

  static const double heroSpeed = 150;
  static const double heroAttackRange = 130;
  static const double heroAttackCooldown = 0.9;

  static const double minionAttackRange = 45;
  static const double minionAttackCooldown = 1.2;

  static const double towerAttackRange = 230;
  static const double towerAttackCooldown = 1.0;

  static const double respawnDelay = 5.0;

  // Phase 2: progression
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

  static int xpForLevel(int level) => xpBase + (level - 1) * xpGrowth;
}
'@

# ---------- unit.dart ----------
W 'client_flutter/lib/game/unit.dart' @'
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'moba_game.dart';

enum Team { blue, red }

abstract class Unit extends PositionComponent with HasGameRef<MobaGame> {
  final Team team;
  double maxHp;
  double hp;
  double attackDamage;
  final double attackRange;
  final double attackCooldownMax;
  double attackCooldown = 0;
  final double moveSpeed;
  final double radius;
  final int goldValue;
  final int xpValue;
  Unit? lastAttacker;

  Unit({
    required this.team,
    required Vector2 position,
    required this.maxHp,
    required this.attackDamage,
    required this.attackRange,
    required this.attackCooldownMax,
    required this.moveSpeed,
    required this.radius,
    this.goldValue = 0,
    this.xpValue = 0,
  })  : hp = maxHp,
        super(
          position: position.clone(),
          size: Vector2.all(radius * 2),
          anchor: Anchor.center,
        );

  bool get isAlive => hp > 0;

  void takeDamage(double amount, [Unit? source]) {
    if (!isAlive) return;
    if (source != null) lastAttacker = source;
    hp = (hp - amount).clamp(0.0, maxHp);
    if (hp <= 0) {
      onDeath();
      gameRef.onUnitDied(this);
    }
  }

  void onDeath() {}

  Unit? findNearestEnemyInRange([double? range]) {
    final r = range ?? attackRange;
    Unit? best;
    double bestDist = double.infinity;
    for (final u in gameRef.units) {
      if (u.team == team || !u.isAlive) continue;
      final d = position.distanceTo(u.position);
      if (d <= r && d < bestDist) {
        bestDist = d;
        best = u;
      }
    }
    return best;
  }

  void tryAttack(Unit target, double dt) {
    if (attackCooldown > 0 || !target.isAlive) return;
    attackCooldown = attackCooldownMax;
    target.takeDamage(attackDamage, this);
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (attackCooldown > 0) attackCooldown -= dt;
  }

  @override
  void render(Canvas canvas) {
    if (!isAlive) return;
    canvas.drawCircle(
      Offset(radius, radius),
      radius,
      Paint()..color = team == Team.blue ? Colors.blue : Colors.red,
    );
    const barH = 6.0;
    final top = -12.0;
    final w = size.x;
    canvas.drawRect(
      Rect.fromLTWH(0, top, w, barH),
      Paint()..color = Colors.black54,
    );
    final frac = (hp / maxHp).clamp(0.0, 1.0);
    canvas.drawRect(
      Rect.fromLTWH(0, top, w * frac, barH),
      Paint()..color = team == Team.blue ? Colors.cyanAccent : Colors.redAccent,
    );
  }
}
'@

# ---------- hero.dart (Cyrillic via \u escapes) ----------
W 'client_flutter/lib/game/hero.dart' @'
import 'package:flame/components.dart';
import 'ability.dart';
import 'game_config.dart';
import 'moba_game.dart';
import 'unit.dart';

class Hero extends Unit {
  Vector2? moveTarget;
  late List<Ability> abilities;
  double mana = 300;
  double maxMana = 300;
  final double manaRegen = 12;
  final bool isBot;
  double _aiThinkTimer = 0;

  int level = 1;
  int xp = 0;
  int gold = 0;

  Hero({required Team team, required Vector2 position, this.isBot = false})
      : super(
          team: team,
          position: position,
          maxHp: 900,
          attackDamage: 55,
          attackRange: GameConfig.heroAttackRange,
          attackCooldownMax: GameConfig.heroAttackCooldown,
          moveSpeed: GameConfig.heroSpeed,
          radius: 22,
          goldValue: GameConfig.heroKillGold,
          xpValue: GameConfig.heroKillXp,
        ) {
    abilities = [
      Ability(name: '\u041E\u0433\u043E\u043D\u044C', cooldown: 4, manaCost: 50, type: 'projectile', damage: 150),
      Ability(name: '\u0425\u0438\u043B', cooldown: 12, manaCost: 80, type: 'self_heal', damage: 300),
    ];
  }

  void gainGold(int amount) { gold += amount; }

  void gainXp(int amount) {
    if (level >= GameConfig.maxLevel) return;
    xp += amount;
    while (level < GameConfig.maxLevel) {
      final needed = GameConfig.xpForLevel(level);
      if (xp < needed) break;
      xp -= needed;
      _levelUp();
    }
  }

  void _levelUp() {
    level++;
    maxHp += GameConfig.hpPerLevel;
    hp = maxHp;
    attackDamage += GameConfig.damagePerLevel;
    maxMana += GameConfig.manaPerLevel;
    mana = maxMana;
  }

  void useAbility(int index) {
    if (index < 0 || index >= abilities.length) return;
    final ab = abilities[index];
    if (!ab.isReady || mana < ab.manaCost) return;

    if (ab.type == 'projectile') {
      final target = findNearestEnemyInRange(900);
      if (target == null) return;
      final dir = (target.position - position).normalized();
      gameRef.spawnProjectile(this, ab, dir * 600);
    } else if (ab.type == 'self_heal') {
      hp = (hp + ab.damage).clamp(0.0, maxHp);
    }
    mana -= ab.manaCost;
    ab.trigger();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!isAlive) return;

    mana = (mana + manaRegen * dt).clamp(0.0, maxMana);
    for (final ab in abilities) ab.update(dt);

    if (isBot) {
      _updateBot(dt);
    } else {
      _updatePlayer(dt);
    }
  }

  void _updatePlayer(double dt) {
    final target = findNearestEnemyInRange();
    if (target != null) {
      tryAttack(target, dt);
      return;
    }
    if (moveTarget != null) {
      final dir = moveTarget! - position;
      if (dir.length < 6) {
        moveTarget = null;
      } else {
        position += dir.normalized() * moveSpeed * dt;
      }
    }
  }

  void _updateBot(double dt) {
    _aiThinkTimer += dt;
    if (_aiThinkTimer < 0.2) return;
    _aiThinkTimer = 0;

    final priority = _findPriority();
    if (priority == null) {
      final enemyTower = gameRef.towerFor(team == Team.blue ? Team.red : Team.blue);
      if (enemyTower != null && enemyTower.isAlive) {
        _moveToward(enemyTower.position, dt, 0.9);
      }
      return;
    }

    final dist = position.distanceTo(priority.position);
    if (dist <= attackRange) {
      tryAttack(priority, dt);
      for (int i = 0; i < abilities.length; i++) {
        final ab = abilities[i];
        if (!ab.isReady || mana < ab.manaCost) continue;
        if (ab.type == 'self_heal' && hp < maxHp * 0.5) {
          useAbility(i);
        } else if (ab.type == 'projectile' && dist < 700) {
          useAbility(i);
        }
      }
    } else {
      position += (priority.position - position).normalized() * moveSpeed * dt;
    }
  }

  Unit? _findPriority() {
    Unit? best;
    double bestScore = double.infinity;
    for (final u in gameRef.units) {
      if (u.team == team || !u.isAlive) continue;
      final d = position.distanceTo(u.position);
      double weight = 1.0;
      if (u is Hero) weight = 0.5;
      if (u.runtimeType.toString() == 'Tower') weight = 2.0;
      final score = d * weight;
      if (score < bestScore) {
        bestScore = score;
        best = u;
      }
    }
    return best;
  }

  void _moveToward(Vector2 target, double dt, double stopFrac) {
    final dir = target - position;
    if (dir.length > attackRange * stopFrac) {
      position += dir.normalized() * moveSpeed * dt;
    }
  }

  @override
  void onDeath() { gameRef.onHeroDeath(this); }
}
'@

# ---------- minion.dart ----------
W 'client_flutter/lib/game/minion.dart' @'
import 'package:flame/components.dart';
import 'game_config.dart';
import 'moba_game.dart';
import 'unit.dart';

class Minion extends Unit {
  Minion({required Team team, required Vector2 position})
      : super(
          team: team,
          position: position,
          maxHp: 180,
          attackDamage: 18,
          attackRange: GameConfig.minionAttackRange,
          attackCooldownMax: GameConfig.minionAttackCooldown,
          moveSpeed: GameConfig.minionSpeed,
          radius: 12,
          goldValue: GameConfig.minionGold,
          xpValue: GameConfig.minionXp,
        );

  @override
  void update(double dt) {
    super.update(dt);
    if (!isAlive) return;

    final target = findNearestEnemyInRange();
    if (target != null) {
      tryAttack(target, dt);
      return;
    }

    final enemyTower = gameRef.towerFor(team == Team.blue ? Team.red : Team.blue);
    if (enemyTower != null && enemyTower.isAlive) {
      final dir = enemyTower.position - position;
      if (dir.length > attackRange * 0.9) {
        position += dir.normalized() * moveSpeed * dt;
      }
    }
  }

  @override
  void onDeath() {}
}
'@

# ---------- tower.dart ----------
W 'client_flutter/lib/game/tower.dart' @'
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'game_config.dart';
import 'moba_game.dart';
import 'unit.dart';

class Tower extends Unit {
  Tower({required Team team, required Vector2 position})
      : super(
          team: team,
          position: position,
          maxHp: 2500,
          attackDamage: 90,
          attackRange: GameConfig.towerAttackRange,
          attackCooldownMax: GameConfig.towerAttackCooldown,
          moveSpeed: 0,
          radius: 35,
          goldValue: GameConfig.towerGold,
          xpValue: GameConfig.towerXp,
        );

  @override
  void update(double dt) {
    super.update(dt);
    if (!isAlive) return;
    final target = findNearestEnemyInRange();
    if (target != null) tryAttack(target, dt);
  }

  @override
  void onDeath() { gameRef.onTowerDeath(this); }

  @override
  void render(Canvas canvas) {
    if (!isAlive) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, size.x, size.y),
        Paint()..color = Colors.grey.shade800,
      );
      return;
    }
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.x, size.y),
      Paint()..color = team == Team.blue ? Colors.blue.shade800 : Colors.red.shade800,
    );
    super.render(canvas);
  }
}
'@

# ---------- projectile.dart (adds caster) ----------
W 'client_flutter/lib/game/projectile.dart' @'
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'moba_game.dart';
import 'unit.dart';

class Projectile extends PositionComponent with HasGameRef<MobaGame> {
  final Team team;
  final Vector2 velocity;
  final double damage;
  final Unit? caster;
  final double radius = 9;
  double age = 0;
  final double life = 2.5;
  bool dead = false;

  Projectile({
    required this.team,
    required Vector2 position,
    required this.velocity,
    required this.damage,
    this.caster,
  }) : super(position: position.clone(), size: Vector2.all(radius * 2), anchor: Anchor.center);

  @override
  void update(double dt) {
    super.update(dt);
    if (dead) return;
    age += dt;
    if (age > life) { dead = true; return; }
    position += velocity * dt;
    for (final u in gameRef.units) {
      if (u.team == team || !u.isAlive) continue;
      if (position.distanceTo(u.position) < radius + u.radius) {
        u.takeDamage(damage, caster);
        dead = true;
        return;
      }
    }
  }

  @override
  void render(Canvas canvas) {
    if (dead) return;
    canvas.drawCircle(
      Offset(radius, radius),
      radius,
      Paint()..color = team == Team.blue ? Colors.cyanAccent : Colors.orangeAccent,
    );
  }
}
'@

# ---------- moba_game.dart ----------
W 'client_flutter/lib/game/moba_game.dart' @'
import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'ability.dart';
import 'game_config.dart';
import 'hero.dart';
import 'minion.dart';
import 'projectile.dart';
import 'tower.dart';
import 'unit.dart';

class MobaGame extends FlameGame with TapCallbacks {
  final List<Unit> units = [];
  final List<Projectile> projectiles = [];
  Hero? playerHero;
  Hero? enemyHero;
  Tower? blueTower;
  Tower? redTower;
  double _spawnTimer = 0;
  int _waveCount = 0;
  bool gameOver = false;
  Team? winner;
  final Map<Hero, double> _respawnTimers = {};

  @override
  Color backgroundColor() => const Color(0xFF0F1A0F);

  @override
  Future<void> onLoad() async {
    add(RectangleComponent(
      size: Vector2(GameConfig.worldWidth, 160),
      position: Vector2(0, GameConfig.laneY - 80),
      paint: Paint()..color = const Color(0xFF2F3F1F),
    ));

    blueTower  = Tower(team: Team.blue, position: Vector2(220, GameConfig.laneY));
    redTower   = Tower(team: Team.red,  position: Vector2(GameConfig.worldWidth - 220, GameConfig.laneY));
    playerHero = Hero(team: Team.blue, position: Vector2(360, GameConfig.laneY));
    enemyHero  = Hero(team: Team.red,  position: Vector2(GameConfig.worldWidth - 360, GameConfig.laneY), isBot: true);

    add(blueTower!);
    add(redTower!);
    add(playerHero!);
    add(enemyHero!);
    units.addAll([blueTower!, redTower!, playerHero!, enemyHero!]);

    camera.viewfinder.position = Vector2(playerHero!.position.x, GameConfig.laneY);
    camera.viewfinder.zoom = 0.75;
  }

  Tower? towerFor(Team t) => t == Team.blue ? blueTower : redTower;

  void addUnit(Unit u) { units.add(u); add(u); }

  void spawnProjectile(Hero caster, Ability ab, Vector2 velocity) {
    final p = Projectile(
      team: caster.team,
      position: caster.position + velocity.normalized() * 30,
      velocity: velocity,
      damage: ab.damage,
      caster: caster,
    );
    projectiles.add(p);
    add(p);
  }

  void onUnitDied(Unit killed) {
    final killer = killed.lastAttacker;

    if (killer is Hero && killer.isAlive) {
      killer.gainGold(killed.goldValue);
    }

    final radius = GameConfig.xpRadius;
    for (final u in units) {
      if (u is Hero && u.isAlive && u.position.distanceTo(killed.position) <= radius) {
        u.gainXp(killed.xpValue);
      }
    }
  }

  @override
  void update(double dt) {
    if (gameOver) return;
    super.update(dt);

    _spawnTimer += dt;
    if (_spawnTimer >= GameConfig.minionSpawnInterval) {
      _spawnTimer = 0;
      _waveCount++;
      final idx = (_waveCount % 3) - 1;
      addUnit(Minion(team: Team.blue, position: Vector2(320, GameConfig.laneY + idx * 30.0)));
      addUnit(Minion(team: Team.red,  position: Vector2(GameConfig.worldWidth - 320, GameConfig.laneY + idx * 30.0)));
    }

    final toRespawn = <Hero>[];
    _respawnTimers.forEach((hero, t) {
      _respawnTimers[hero] = t - dt;
      if (_respawnTimers[hero]! <= 0) toRespawn.add(hero);
    });
    for (final h in toRespawn) {
      _respawnTimers.remove(h);
      h.hp = h.maxHp;
      h.mana = h.maxMana;
      h.position = Vector2(h.team == Team.blue ? 360 : GameConfig.worldWidth - 360, GameConfig.laneY);
      h.moveTarget = null;
    }

    final deadMinions = units.where((u) => u is Minion && !u.isAlive).toList();
    for (final m in deadMinions) {
      units.remove(m);
      m.removeFromParent();
    }

    final deadProjectiles = projectiles.where((p) => p.dead).toList();
    for (final p in deadProjectiles) {
      projectiles.remove(p);
      p.removeFromParent();
    }

    if (playerHero != null && playerHero!.isAlive) {
      final zoom = camera.viewfinder.zoom;
      final halfView = size.x / 2 / zoom;
      final targetX = playerHero!.position.x.clamp(halfView, GameConfig.worldWidth - halfView);
      camera.viewfinder.position = Vector2(targetX, GameConfig.laneY);
    }
  }

  @override
  void onTapDown(TapDownEvent event) {
    if (gameOver) return;
    final hero = playerHero;
    if (hero == null || !hero.isAlive) return;
    final zoom = camera.viewfinder.zoom;
    final camPos = camera.viewfinder.position;
    final world = Vector2(
      camPos.x + (event.canvasPosition.x - size.x / 2) / zoom,
      GameConfig.laneY,
    );
    hero.moveTarget = world;
  }

  void onHeroDeath(Hero h) { _respawnTimers[h] = GameConfig.respawnDelay; }

  void onTowerDeath(Tower t) {
    winner = t.team == Team.blue ? Team.red : Team.blue;
    gameOver = true;
  }
}
'@

# ---------- game_page.dart ----------
W 'client_flutter/lib/screens/game_page.dart' @'
import 'dart:async';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import '../game/game_config.dart';
import '../game/hero.dart';
import '../game/moba_game.dart';
import '../game/unit.dart';

class GamePage extends StatefulWidget {
  const GamePage({super.key});
  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  late final MobaGame _game;
  @override
  void initState() { super.initState(); _game = MobaGame(); }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(children: [
        GameWidget<MobaGame>(game: _game),
        _Hud(game: _game),
      ]),
    );
  }
}

class _Hud extends StatefulWidget {
  final MobaGame game;
  const _Hud({required this.game});
  @override
  State<_Hud> createState() => _HudState();
}

class _HudState extends State<_Hud> {
  Timer? _timer;
  Timer? _levelUpTimer;
  int? _lastLevel;
  bool _showLevelUp = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted) return;
      final hero = widget.game.playerHero;
      if (hero != null && _lastLevel != null && hero.level > _lastLevel!) {
        _showLevelUp = true;
        _levelUpTimer?.cancel();
        _levelUpTimer = Timer(const Duration(milliseconds: 1200), () {
          if (mounted) setState(() => _showLevelUp = false);
        });
      }
      _lastLevel = hero?.level;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _levelUpTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hero = widget.game.playerHero;
    if (hero == null) return const SizedBox.shrink();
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
              child: Text('LV ${hero.level}', style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
            ),
            const SizedBox(width: 8),
            _bar('HP', hero.hp / hero.maxHp, Colors.red),
          ]),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 68),
            child: _bar('MP', hero.mana / hero.maxMana, Colors.blue),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 68),
            child: _bar('XP', hero.xp / GameConfig.xpForLevel(hero.level), Colors.purple),
          ),
        ],
      ))),
      Positioned(top: 16, right: 16, child: SafeArea(child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.6),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.amber, width: 1.5),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.monetization_on, color: Colors.amber, size: 18),
          const SizedBox(width: 6),
          Text('${hero.gold}', style: const TextStyle(
            color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 16)),
        ]),
      ))),
      Positioned(bottom: 24, right: 24, child: SafeArea(child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < hero.abilities.length; i++)
            Padding(padding: const EdgeInsets.only(left: 12), child: _abilityButton(hero, i)),
        ],
      ))),
      if (_showLevelUp)
        Center(child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.amber.withOpacity(0.85),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text('LEVEL UP!  LV ${hero.level}', style: const TextStyle(
            color: Colors.black, fontWeight: FontWeight.bold, fontSize: 22)),
        )),
      if (widget.game.gameOver) _gameOverOverlay(widget.game.winner),
    ]);
  }

  Widget _bar(String label, double frac, Color color) {
    return Row(children: [
      SizedBox(width: 30, child: Text(label, style: const TextStyle(
        color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))),
      Container(
        width: 160, height: 14,
        decoration: BoxDecoration(
          color: Colors.black54,
          border: Border.all(color: Colors.white24),
        ),
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: frac.clamp(0.0, 1.0),
          child: Container(color: color),
        ),
      ),
    ]);
  }

  Widget _abilityButton(Hero hero, int i) {
    final ab = hero.abilities[i];
    final ready = ab.isReady && hero.mana >= ab.manaCost;
    return GestureDetector(
      onTap: ready ? () => hero.useAbility(i) : null,
      child: Container(
        width: 70, height: 70,
        decoration: BoxDecoration(
          color: (ready ? Colors.blue.shade700 : Colors.grey.shade800).withOpacity(0.85),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(ab.name, style: const TextStyle(
            color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
          if (!ab.isReady)
            Text(ab.cooldownRemaining.toStringAsFixed(1), style: const TextStyle(
              color: Colors.yellow, fontSize: 12)),
        ])),
      ),
    );
  }

  Widget _gameOverOverlay(Team? winner) {
    final text = winner == Team.blue
        ? '\u041F\u041E\u0411\u0415\u0414\u0410 \u0421\u0418\u041D\u0418\u0425'
        : '\u041F\u041E\u0411\u0415\u0414\u0410 \u041A\u0420\u0410\u0421\u041D\u042B\u0425';
    return Positioned.fill(child: Container(
      color: Colors.black.withOpacity(0.65),
      alignment: Alignment.center,
      child: Text(text, style: const TextStyle(
        color: Colors.white, fontSize: 48, fontWeight: FontWeight.bold)),
    ));
  }
}
'@

# ---------- README roadmap update (optional) ----------
$readme = Join-Path $root 'README.md'
if (Test-Path $readme) {
    $r = [System.IO.File]::ReadAllText($readme, [System.Text.Encoding]::UTF8)
    $r = $r -replace 'Phase 2: NEXT\s+-\s+Gold, XP, levels', 'Phase 2: DONE  - Gold, XP, levels'
    $r = $r -replace 'Phase 3:\s+-\s+Items, shop', 'Phase 3: NEXT  - Items, shop'
    [System.IO.File]::WriteAllText($readme, $r, (New-Object System.Text.UTF8Encoding $false))
    Write-Host "  ~ README.md (roadmap updated)"
}

Write-Host ""
Write-Host "DONE. Phase 2 applied." -ForegroundColor Green
Write-Host "Next: commit & push; then update build.yml (see chat)."