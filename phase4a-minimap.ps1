# phase4a-minimap.ps1 - adds minimap so player sees all 3 lanes
# SAVE AS FILE - do not paste into console

$ErrorActionPreference = 'Stop'
$root = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
Set-Location $root

$bp = Join-Path $root 'bootstrap.ps1'
if (-not (Test-Path $bp)) { throw "bootstrap.ps1 not found" }

Write-Host "== Phase 4a: minimap ==" -ForegroundColor Cyan

function WriteFile([string]$rel, [string]$text) {
    $full = Join-Path $root $rel
    $dir  = Split-Path -Parent $full
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    [System.IO.File]::WriteAllText($full, $text.Trim(), (New-Object System.Text.UTF8Encoding $false))
    Write-Host "  wrote: $rel" -ForegroundColor Green
}

# ---------- 1. minimap.dart ----------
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
        color: Colors.black.withOpacity(0.7),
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

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / GameConfig.worldWidth;
    final sy = size.height / GameConfig.worldHeight;

    final lanePaint = Paint()..color = const Color(0xFF3A4A2A);
    for (final y in GameConfig.laneYs) {
      canvas.drawRect(
        Rect.fromLTWH(0, y * sy - 4, size.width, 8),
        lanePaint,
      );
    }

    final labelStyle = TextStyle(
      color: Colors.white.withOpacity(0.7),
      fontSize: 9,
      fontWeight: FontWeight.bold,
    );
    final labels = ['TOP', 'MID', 'BOT'];
    for (int i = 0; i < GameConfig.laneYs.length; i++) {
      final tp = TextPainter(
        text: TextSpan(text: labels[i], style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(4, GameConfig.laneYs[i] * sy - tp.height / 2));
    }

    final baseBlue = Paint()..color = const Color(0xFF1E3F7A);
    final baseRed = Paint()..color = const Color(0xFF7A1E1E);
    canvas.drawCircle(Offset(GameConfig.blueBaseX * sx, GameConfig.laneY * sy), 8, baseBlue);
    canvas.drawCircle(Offset(GameConfig.redBaseX * sx, GameConfig.laneY * sy), 8, baseRed);

    for (final id in world.query([TowerTag, Position, TeamComp, Health]).toList()) {
      if (!world.get<Health>(id)!.isAlive) continue;
      if (world.has<DeadTag>(id)) continue;
      final pos = world.get<Position>(id)!.value;
      final team = world.get<TeamComp>(id)!.team;
      final p = Paint()..color = team == Team.blue ? const Color(0xFF4488FF) : const Color(0xFFFF4444);
      canvas.drawRect(
        Rect.fromCenter(center: Offset(pos.dx * sx, pos.dy * sy), width: 7, height: 7),
        p,
      );
    }

    for (final id in world.query([HeroTag, Position, Health]).toList()) {
      if (!world.get<Health>(id)!.isAlive) continue;
      if (world.has<DeadTag>(id)) continue;
      final pos = world.get<Position>(id)!.value;
      final isPlayer = id == world.playerHeroId;
      final p = Paint()..color = isPlayer ? Colors.yellow : Colors.orange;
      canvas.drawCircle(Offset(pos.dx * sx, pos.dy * sy), isPlayer ? 5 : 4, p);
      if (isPlayer) {
        p.style = PaintingStyle.stroke;
        p.strokeWidth = 1.5;
        p.color = Colors.white;
        canvas.drawCircle(Offset(pos.dx * sx, pos.dy * sy), 6, p);
      }
    }

    if (camera.viewport.width > 0) {
      final viewW = camera.viewport.width / camera.zoom;
      final viewH = camera.viewport.height / camera.zoom;
      final viewRect = Rect.fromCenter(
        center: Offset(camera.position.dx * sx, camera.position.dy * sy),
        width: viewW * sx,
        height: viewH * sy,
      );
      final vp = Paint()
        ..color = Colors.white.withOpacity(0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      canvas.drawRect(viewRect, vp);
    }
  }

  @override
  bool shouldRepaint(covariant _MinimapPainter old) => true;
}
'@
WriteFile 'client_flutter\lib\game\minimap.dart' $minimap

# ---------- 2. Patch game_page.dart to include minimap ----------
$gpPath = Join-Path $root 'client_flutter\lib\screens\game_page.dart'
if (-not (Test-Path $gpPath)) { throw "game_page.dart not found at $gpPath" }
$gp = [System.IO.File]::ReadAllText($gpPath, [System.Text.Encoding]::UTF8)
$nlGP = if ($gp.Contains("`r`n")) { "`r`n" } else { "`n" }

$gpLF = $gp.Replace("`r`n", "`n").Replace("`r", "`n")

# Add import
if (-not $gpLF.Contains("import '../game/minimap.dart';")) {
    $gpLF = $gpLF.Replace(
        "import '../game/shop.dart';",
        "import '../game/shop.dart';`nimport '../game/minimap.dart';"
    )
    Write-Host "  patched: minimap import" -ForegroundColor Green
} else {
    Write-Host "  already: minimap import" -ForegroundColor DarkGray
}

# Add minimap widget to HUD, right after the Positioned with gold/shop block
$anchor = "if (world.gameOver)"
if ($gpLF.Contains($anchor) -and -not $gpLF.Contains("Minimap(world: world, camera: camera)")) {
    $minimapBlock = @'
Positioned(top: 16, left: 0, right: 0, child: Center(child: SafeArea(child: Minimap(world: world, camera: camera)))),
      if (world.gameOver)
'@
    $minimapBlockLF = $minimapBlock.Replace("`r`n", "`n").TrimEnd()
    $gpLF = $gpLF.Replace($anchor, $minimapBlockLF)
    Write-Host "  patched: minimap widget in HUD" -ForegroundColor Green
} else {
    if ($gpLF.Contains("Minimap(world: world, camera: camera)")) {
        Write-Host "  already: minimap widget in HUD" -ForegroundColor DarkGray
    } else {
        Write-Host "  SKIP: gameOver anchor not found" -ForegroundColor Yellow
    }
}

$gpResult = if ($nlGP -eq "`r`n") { $gpLF.Replace("`n", "`r`n") } else { $gpLF }
WriteFile 'client_flutter\lib\screens\game_page.dart' $gpResult

# ---------- 3. Patch bootstrap.ps1 ----------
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

function InsertMinimapBlock([string]$content, [string]$anchor, [string]$newBody, [string]$nlStr) {
    if ($content.Contains("W 'client_flutter/lib/game/minimap.dart'")) {
        Write-Host "  already: minimap.dart block" -ForegroundColor DarkGray
        return $content
    }
    $idx = $content.IndexOf($anchor)
    if ($idx -lt 0) { Write-Host "  SKIP: minimap anchor not found" -ForegroundColor Yellow; return $content }
    $body = $newBody.Trim().Replace("`r`n", "`n").Replace("`n", $nlStr)
    $block = "W 'client_flutter/lib/game/minimap.dart' @'" + $nlStr + $body + $nlStr + "'@" + $nlStr + $nlStr
    Write-Host "  added: minimap.dart block" -ForegroundColor Green
    return $content.Substring(0, $idx) + $block + $content.Substring($idx)
}

$c = InsertMinimapBlock $c "W 'client_flutter/lib/game/shop.dart' @'" $minimap $nl
$c = ReplaceBlock $c "W 'client_flutter/lib/screens/game_page.dart' @'" $gpResult $nl 'game_page.dart'

[System.IO.File]::WriteAllText($bp, $c, (New-Object System.Text.UTF8Encoding $false))

Write-Host ""
Write-Host "DONE. Minimap added." -ForegroundColor Green
Write-Host ""
Write-Host "Next:" -ForegroundColor Cyan
Write-Host "  git add -A"
Write-Host "  git commit -m 'Add minimap showing all 3 lanes'"
Write-Host "  git push"