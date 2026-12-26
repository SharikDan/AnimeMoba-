# phase4a-visual.ps1 - MOBA-like visuals: jungle, paths, base platforms, outlines
# SAVE AS FILE - do not paste into console

$ErrorActionPreference = 'Stop'
$root = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
Set-Location $root

$bp = Join-Path $root 'bootstrap.ps1'
if (-not (Test-Path $bp)) { throw "bootstrap.ps1 not found" }

Write-Host "== Phase 4a: visual overhaul ==" -ForegroundColor Cyan

function WriteFile([string]$rel, [string]$text) {
    $full = Join-Path $root $rel
    $dir  = Split-Path -Parent $full
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    [System.IO.File]::WriteAllText($full, $text.Trim(), (New-Object System.Text.UTF8Encoding $false))
    Write-Host "  wrote: $rel" -ForegroundColor Green
}

# ---------- 1. config.dart (laneHeight 160 -> 140) ----------
$cfg = @'
class GameConfig {
  static const double worldWidth = 3200;
  static const double worldHeight = 3200;
  static const double laneY = 1600;
  static const double laneHeight = 140;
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

# ---------- 2. painter.dart (new visuals) ----------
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
  static final List<double> _treeRadii = _genTreeRadii();

  static List<Offset> _genTrees() {
    final list = <Offset>[];
    int seed = 12345;
    int next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed;
    }
    for (int i = 0; i < 420; i++) {
      final x = (next() % 3200).toDouble();
      final y = (next() % 3200).toDouble();
      bool inLane = false;
      for (final ly in GameConfig.laneYs) {
        if ((y - ly).abs() < GameConfig.laneHeight / 2 + 40) { inLane = true; break; }
      }
      if (inLane) continue;
      if (x < 260 || x > 2940) continue;
      list.add(Offset(x, y));
    }
    return list;
  }

  static List<double> _genTreeRadii() {
    final list = <double>[];
    int seed = 54321;
    int next() {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      return seed;
    }
    for (int i = 0; i < _trees.length; i++) {
      list.add(10 + (next() % 9).toDouble());
    }
    return list;
  }

  @override
  void paint(Canvas canvas, Size size) {
    camera.viewport = size;

    final bg = Paint()..color = const Color(0xFF142016);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bg);

    camera.apply(canvas);

    // Jungle trees
    final treeDark = Paint()..color = const Color(0xFF0E1C12);
    final treeLight = Paint()..color = const Color(0xFF1D3622);
    for (int i = 0; i < _trees.length; i++) {
      final p = _trees[i];
      final r = _treeRadii[i];
      canvas.drawCircle(p, r + 3, treeDark);
      canvas.drawCircle(p, r, treeLight);
    }

    // Lanes
    final laneOuter = Paint()..color = const Color(0xFF2B3A1F);
    final laneInner = Paint()..color = const Color(0xFF56643F);
    for (final y in GameConfig.laneYs) {
      canvas.drawRect(
        Rect.fromLTWH(-10000, y - GameConfig.laneHeight / 2 - 10, GameConfig.worldWidth + 20000, GameConfig.laneHeight + 20),
        laneOuter,
      );
      canvas.drawRect(
        Rect.fromLTWH(-10000, y - GameConfig.laneHeight / 2, GameConfig.worldWidth + 20000, GameConfig.laneHeight),
        laneInner,
      );
    }

    // Bases
    _drawBase(canvas, Team.blue);
    _drawBase(canvas, Team.red);

    // Units
    final paint = Paint()..style = PaintingStyle.fill;
    final stroke = Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5;

    for (final id in world.query([Position, Renderable])) {
      if (world.has<DeadTag>(id)) continue;
      final h = world.get<Health>(id);
      if (h != null && !h.isAlive) continue;

      final pos = world.get<Position>(id)!.value;
      final rend = world.get<Renderable>(id)!;
      final isHero = world.has<HeroTag>(id);
      final isProj = world.has<ProjectileTag>(id);
      final teamComp = world.get<TeamComp>(id);

      canvas.save();
      canvas.translate(pos.dx, pos.dy);

      paint.color = rend.color;
      if (rend.isSquare) {
        final r = Rect.fromCircle(center: Offset.zero, radius: rend.radius);
        canvas.drawRect(r, paint);
        stroke.color = Colors.white.withOpacity(0.85);
        canvas.drawRect(r, stroke);
        paint.color = Colors.black.withOpacity(0.25);
        canvas.drawRect(Rect.fromCircle(center: Offset.zero, radius: rend.radius * 0.45), paint);
      } else {
        canvas.drawCircle(Offset.zero, rend.radius, paint);
        if (isHero) {
          stroke.color = id == world.playerHeroId ? Colors.white : const Color(0xFFFFD54F);
          canvas.drawCircle(Offset.zero, rend.radius, stroke);
        }
      }

      if (h != null && !isProj) {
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

  void _drawBase(Canvas canvas, Team team) {
    final isBlue = team == Team.blue;
    final rect = isBlue
        ? const Rect.fromLTWH(-100, 1320, 300, 560)
        : Rect.fromLTWH(GameConfig.worldWidth - 200, 1320, 300, 560);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(40));
    canvas.drawRRect(rrect, Paint()..color = isBlue ? const Color(0xFF1D3160) : const Color(0xFF5A1D1D));
    canvas.drawRRect(rrect, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = isBlue ? const Color(0xFF4A7BD0) : const Color(0xFFD04A4A));

    final nexus = isBlue ? const Offset(110, 1600) : Offset(GameConfig.worldWidth - 110, 1600);
    canvas.drawCircle(nexus, 46, Paint()..color = isBlue ? const Color(0xFF2E4F9E) : const Color(0xFF9E2E2E));
    canvas.drawCircle(nexus, 46, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = Colors.white.withOpacity(0.5));
    canvas.drawCircle(nexus, 22, Paint()..color = isBlue ? const Color(0xFF7FB2FF) : const Color(0xFFFF8A8A));
  }

  void _drawBar(Canvas canvas, Paint paint, double radius, Health h, Color color) {
    final w = radius * 2;
    const bh = 5.0;
    final top = -radius - 12;
    paint.color = const Color(0x88000000);
    canvas.drawRect(Rect.fromLTWH(-radius, top, w, bh), paint);
    final frac = (h.current / h.max).clamp(0.0, 1.0);
    paint.color = color;
    canvas.drawRect(Rect.fromLTWH(-radius, top, w * frac, bh), paint);
  }

  @override
  bool shouldRepaint(covariant WorldPainter oldDelegate) => false;
}
'@
WriteFile 'client_flutter\lib\game\painter.dart' $paint

# ---------- 3. Patch game_page.dart: zoom 0.6 ----------
$gpPath = Join-Path $root 'client_flutter\lib\screens\game_page.dart'
if (-not (Test-Path $gpPath)) { throw "game_page.dart not found" }
$gp = [System.IO.File]::ReadAllText($gpPath, [System.Text.Encoding]::UTF8)
$nlGP = if ($gp.Contains("`r`n")) { "`r`n" } else { "`n" }

if ($gp.Contains('_camera.zoom = 0.6')) {
    Write-Host "  already: zoom 0.6 in game_page" -ForegroundColor DarkGray
} elseif ($gp.Contains('setupBattle(_world);')) {
    $gp = $gp.Replace(
        'setupBattle(_world);',
        'setupBattle(_world);' + $nlGP + '    _camera.zoom = 0.6;'
    )
    Write-Host "  patched: zoom 0.6 in game_page" -ForegroundColor Green
} else {
    Write-Host "  SKIP: setupBattle anchor not found" -ForegroundColor Yellow
}

[System.IO.File]::WriteAllText($gpPath, $gp, (New-Object System.Text.UTF8Encoding $false))

# ---------- 4. Patch bootstrap.ps1 ----------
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
$c = ReplaceBlock $c "W 'client_flutter/lib/game/painter.dart' @'" $paint $nl 'painter.dart'

if ($c.Contains('_camera.zoom = 0.6')) {
    Write-Host "  already: zoom 0.6 in bootstrap" -ForegroundColor DarkGray
} elseif ($c.Contains('setupBattle(_world);')) {
    $c = $c.Replace(
        'setupBattle(_world);',
        'setupBattle(_world);' + $nl + '    _camera.zoom = 0.6;'
    )
    Write-Host "  patched: zoom 0.6 in bootstrap game_page" -ForegroundColor Green
} else {
    Write-Host "  SKIP: setupBattle anchor in bootstrap" -ForegroundColor Yellow
}

[System.IO.File]::WriteAllText($bp, $c, (New-Object System.Text.UTF8Encoding $false))

Write-Host ""
Write-Host "DONE. Visual overhaul applied." -ForegroundColor Green
Write-Host ""
Write-Host "Next:" -ForegroundColor Cyan
Write-Host "  git add -A"
Write-Host "  git commit -m 'Visual overhaul: jungle, lane paths, base platforms, outlines'"
Write-Host "  git push"