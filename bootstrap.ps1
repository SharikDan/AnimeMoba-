# ============================================================
#  AnimeMoba MVP - полный bootstrap проекта
#  Требуется: Flutter SDK в PATH (любой 3.x)
#  Запуск:    powershell -ExecutionPolicy Bypass -File bootstrap.ps1
# ============================================================
$ErrorActionPreference = 'Stop'

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    Write-Host "ERROR: 'flutter' не найден в PATH. Установи Flutter SDK." -ForegroundColor Red
    exit 1
}

$root = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$clientDir = Join-Path $root 'client_flutter'
$coreDir   = Join-Path $root 'core_cpp'

Write-Host "== AnimeMoba MVP Bootstrap ==" -ForegroundColor Cyan
Write-Host "root: $root" -ForegroundColor DarkGray

# 1. Очистка
foreach ($d in @($clientDir, $coreDir)) {
    if (Test-Path $d) {
        Write-Host "Удаляю старую папку: $d" -ForegroundColor Yellow
        Remove-Item -Recurse -Force $d
    }
}

# 2. Каркас Flutter + Android
Write-Host "Создаю Flutter-проект (Android)..." -ForegroundColor Green
Push-Location $root
flutter create --platforms=android --project-name anime_moba --org com.animemoba client_flutter | Out-Null
Pop-Location

# 3. Утилита для записи файлов (UTF-8 без BOM)
function Write-File([string]$relPath, [string]$content) {
    $full = Join-Path $root $relPath
    $dir  = Split-Path -Parent $full
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    [System.IO.File]::WriteAllText($full, $content, (New-Object System.Text.UTF8Encoding $false))
    Write-Host "  + $relPath" -ForegroundColor DarkGray
}

# ============================================================
#  pubspec.yaml
# ============================================================
Write-File 'client_flutter/pubspec.yaml' @'
name: anime_moba
description: Anime MOBA MVP
publish_to: 'none'
version: 0.1.0+1

environment:
  sdk: '>=2.19.0 <4.0.0'

dependencies:
  flutter:
    sdk: flutter
  flame: ^1.6.0

flutter:
  uses-material-design: true
'@

# ============================================================
#  lib/main.dart
# ============================================================
Write-File 'client_flutter/lib/main.dart' @'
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

# ============================================================
#  lib/game/game_config.dart
# ============================================================
Write-File 'client_flutter/lib/game/game_config.dart' @'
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
}
'@

# ============================================================
#  lib/game/unit.dart
# ============================================================
Write-File 'client_flutter/lib/game/unit.dart' @'
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'moba_game.dart';

enum Team { blue, red }

abstract class Unit extends PositionComponent with HasGameRef<MobaGame> {
  final Team team;
  final double maxHp;
  double hp;
  final double attackDamage;
  final double attackRange;
  final double attackCooldownMax;
  double attackCooldown = 0;
  final double moveSpeed;
  final double radius;

  Unit({
    required this.team,
    required Vector2 position,
    required this.maxHp,
    required this.attackDamage,
    required this.attackRange,
    required this.attackCooldownMax,
    required this.moveSpeed,
    required this.radius,
  })  : hp = maxHp,
        super(
          position: position.clone(),
          size: Vector2.all(radius * 2),
          anchor: Anchor.center,
        );

  bool get isAlive => hp > 0;

  void takeDamage(double amount) {
    if (!isAlive) return;
    hp = (hp - amount).clamp(0.0, maxHp);
    if (hp <= 0) onDeath();
  }

  void onDeath();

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
    target.takeDamage(attackDamage);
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

# ============================================================
#  lib/game/ability.dart
# ============================================================
Write-File 'client_flutter/lib/game/ability.dart' @'
class Ability {
  final String name;
  final double cooldown;
  final double manaCost;
  final String type; // 'projectile' | 'self_heal'
  final double damage;
  double cooldownRemaining = 0;

  Ability({
    required this.name,
    required this.cooldown,
    required this.manaCost,
    required this.type,
    this.damage = 0,
  });

  bool get isReady => cooldownRemaining <= 0;

  void update(double dt) {
    if (cooldownRemaining > 0) cooldownRemaining -= dt;
  }

  void trigger() {
    cooldownRemaining = cooldown;
  }
}
'@

# ============================================================
#  lib/game/projectile.dart
# ============================================================
Write-File 'client_flutter/lib/game/projectile.dart' @'
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'moba_game.dart';
import 'unit.dart';

class Projectile extends PositionComponent with HasGameRef<MobaGame> {
  final Team team;
  final Vector2 velocity;
  final double damage;
  final double radius = 9;
  double age = 0;
  final double life = 2.5;
  bool dead = false;

  Projectile({
    required this.team,
    required Vector2 position,
    required this.velocity,
    required this.damage,
  }) : super(position: position.clone(), size: Vector2.all(radius * 2), anchor: Anchor.center);

  @override
  void update(double dt) {
    super.update(dt);
    if (dead) return;
    age += dt;
    if (age > life) {
      dead = true;
      return;
    }
    position += velocity * dt;
    for (final u in gameRef.units) {
      if (u.team == team || !u.isAlive) continue;
      if (position.distanceTo(u.position) < radius + u.radius) {
        u.takeDamage(damage);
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

# ============================================================
#  lib/game/hero.dart
# ============================================================
Write-File 'client_flutter/lib/game/hero.dart' @'
import 'package:flame/components.dart';
import 'ability.dart';
import 'game_config.dart';
import 'moba_game.dart';
import 'unit.dart';

class Hero extends Unit {
  Vector2? moveTarget;
  late List<Ability> abilities;
  double mana = 300;
  final double maxMana = 300;
  final double manaRegen = 12;
  final bool isBot;
  double _aiThinkTimer = 0;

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
        ) {
    abilities = [
      Ability(name: 'Огонь', cooldown: 4, manaCost: 50, type: 'projectile', damage: 150),
      Ability(name: 'Хил',  cooldown: 12, manaCost: 80, type: 'self_heal', damage: 300),
    ];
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
  void onDeath() {
    gameRef.onHeroDeath(this);
  }
}
'@

# ============================================================
#  lib/game/minion.dart
# ============================================================
Write-File 'client_flutter/lib/game/minion.dart' @'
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
  void onDeath() {
    // Уборка произойдёт в MobaGame.update
  }
}
'@

# ============================================================
#  lib/game/tower.dart
# ============================================================
Write-File 'client_flutter/lib/game/tower.dart' @'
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
        );

  @override
  void update(double dt) {
    super.update(dt);
    if (!isAlive) return;
    final target = findNearestEnemyInRange();
    if (target != null) tryAttack(target, dt);
  }

  @override
  void onDeath() {
    gameRef.onTowerDeath(this);
  }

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

# ============================================================
#  lib/game/moba_game.dart
# ============================================================
Write-File 'client_flutter/lib/game/moba_game.dart' @'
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

  void addUnit(Unit u) {
    units.add(u);
    add(u);
  }

  void spawnProjectile(Hero caster, Ability ab, Vector2 velocity) {
    final p = Projectile(
      team: caster.team,
      position: caster.position + velocity.normalized() * 30,
      velocity: velocity,
      damage: ab.damage,
    );
    projectiles.add(p);
    add(p);
  }

  @override
  void update(double dt) {
    if (gameOver) return;
    super.update(dt);

    // Спавн крипов
    _spawnTimer += dt;
    if (_spawnTimer >= GameConfig.minionSpawnInterval) {
      _spawnTimer = 0;
      _waveCount++;
      final idx = (_waveCount % 3) - 1;
      addUnit(Minion(team: Team.blue, position: Vector2(320, GameConfig.laneY + idx * 30.0)));
      addUnit(Minion(team: Team.red,  position: Vector2(GameConfig.worldWidth - 320, GameConfig.laneY + idx * 30.0)));
    }

    // Респавн героев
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

    // Уборка мёртвых крипов
    final deadMinions = units.where((u) => u is Minion && !u.isAlive).toList();
    for (final m in deadMinions) {
      units.remove(m);
      m.removeFromParent();
    }

    // Уборка отработавших снарядов
    final deadProjectiles = projectiles.where((p) => p.dead).toList();
    for (final p in deadProjectiles) {
      projectiles.remove(p);
      p.removeFromParent();
    }

    // Камера за игроком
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

  void onHeroDeath(Hero h) {
    _respawnTimers[h] = GameConfig.respawnDelay;
  }

  void onTowerDeath(Tower t) {
    winner = t.team == Team.blue ? Team.red : Team.blue;
    gameOver = true;
  }
}
'@

# ============================================================
#  lib/screens/game_page.dart
# ============================================================
Write-File 'client_flutter/lib/screens/game_page.dart' @'
import 'dart:async';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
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
  void initState() {
    super.initState();
    _game = MobaGame();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          GameWidget<MobaGame>(game: _game),
          _Hud(game: _game),
        ],
      ),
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

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hero = widget.game.playerHero;
    if (hero == null) return const SizedBox.shrink();

    return Stack(
      children: [
        Positioned(
          top: 16,
          left: 16,
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _bar('HP', hero.hp / hero.maxHp, Colors.red),
                const SizedBox(height: 4),
                _bar('MP', hero.mana / hero.maxMana, Colors.blue),
              ],
            ),
          ),
        ),
        Positioned(
          bottom: 24,
          right: 24,
          child: SafeArea(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 0; i < hero.abilities.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: _abilityButton(hero, i),
                  ),
              ],
            ),
          ),
        ),
        if (widget.game.gameOver) _gameOverOverlay(widget.game.winner),
      ],
    );
  }

  Widget _bar(String label, double frac, Color color) {
    return Row(
      children: [
        SizedBox(
          width: 30,
          child: Text(
            label,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
        Container(
          width: 180,
          height: 14,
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
      ],
    );
  }

  Widget _abilityButton(Hero hero, int i) {
    final ab = hero.abilities[i];
    final ready = ab.isReady && hero.mana >= ab.manaCost;
    return GestureDetector(
      onTap: ready ? () => hero.useAbility(i) : null,
      child: Container(
        width: 70,
        height: 70,
        decoration: BoxDecoration(
          color: (ready ? Colors.blue.shade700 : Colors.grey.shade800).withOpacity(0.85),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                ab.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (!ab.isReady)
                Text(
                  ab.cooldownRemaining.toStringAsFixed(1),
                  style: const TextStyle(color: Colors.yellow, fontSize: 12),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _gameOverOverlay(Team? winner) {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withOpacity(0.65),
        alignment: Alignment.center,
        child: Text(
          winner == Team.blue ? 'ПОБЕДА СИНИХ' : 'ПОБЕДА КРАСНЫХ',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 48,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
'@

# ============================================================
#  core_cpp/CMakeLists.txt
# ============================================================
Write-File 'core_cpp/CMakeLists.txt' @'
cmake_minimum_required(VERSION 3.10)
project(anime_moba_core LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

add_library(anime_moba_core SHARED
    src/game_logic.cpp
    src/network.cpp
)

if(WIN32)
    set_target_properties(anime_moba_core PROPERTIES WINDOWS_EXPORT_ALL_SYMBOLS ON)
endif()
'@

# ============================================================
#  core_cpp/src/game_logic.cpp
# ============================================================
Write-File 'core_cpp/src/game_logic.cpp' @'
#include <cstdint>
#include <cmath>

extern "C" {

// Классическая формула снижения урона от брони (как в Dota)
int32_t calculate_damage(int32_t base_damage, int32_t armor) {
    const double k = 0.06;
    const double a = static_cast<double>(armor);
    const double reduction = (a * k) / (1.0 + k * std::fabs(a));
    const double result = static_cast<double>(base_damage) * (1.0 - reduction);
    return static_cast<int32_t>(result);
}

// Заглушка для будущего переноса игрового тика в C++
void init_game() {
    // TODO: перенос детерминированной логики сюда, когда дойдём до сети
}

}
'@

# ============================================================
#  core_cpp/src/network.cpp
# ============================================================
Write-File 'core_cpp/src/network.cpp' @'
#include <cstdint>

extern "C" {

// Заглушка: сюда позже переедет сетевой слой (сервер + клиентский prediction)
void network_tick(double dt) {
    (void)dt;
}

}
'@

# ============================================================
#  README.md
# ============================================================
Write-File 'README.md' @'
# Anime MOBA — MVP

Каркас мобильной MOBA на Flutter + Flame. Включает: героя под управлением игрока,
бота-противника, крипов, две башни, два скилла с кулдаунами, ману, респавн и
экран победы.

## Запуск

    cd client_flutter
    flutter pub get
    flutter run

## Управление

- **Тап по экрану** — герой идёт в точку (по линии).
- Автоатака ближайшего врага в радиусе.
- **Кнопки скиллов** внизу справа:
  - «Огонь» — снаряд в ближайшего врага (КД 4с, 50 маны).
  - «Хил»  — восстановление 300 HP (КД 12с, 80 маны).

## Что дальше (roadmap)

1. Золото и уровни за убийства.
2. Магазин предметов и сборки.
3. 3 линии + джунгли + река.
4. Сетевой мультиплеер (сервер на Go/Node/C++).
5. Спрайты и звук (заменить кружки на чиби-персонажей).

## Архитектура

- `client_flutter/` — клиент (Flutter + Flame). Игровая логика пока на Dart.
- `core_cpp/` — C++ ядро с формулой урона. Подключается через FFI на фазе
  сетевой игры, когда понадобится детерминированный тик на сервере и клиенте.
'@

# 4. Зависимости
Write-Host "Устанавливаю зависимости (flutter pub get)..." -ForegroundColor Green
Push-Location $clientDir
flutter pub get | Out-Null
Pop-Location

Write-Host ""
Write-Host "ГОТОВО." -ForegroundColor Green
Write-Host "Запуск:" -ForegroundColor Cyan
Write-Host "  cd $clientDir" -ForegroundColor White
Write-Host "  flutter run" -ForegroundColor White