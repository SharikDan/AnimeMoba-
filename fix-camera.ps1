# fix-camera-2.ps1 - applies 2 skipped patches (camera + minion registration)
# Handles CRLF/LF properly. Idempotent.

$ErrorActionPreference = 'Stop'
$root = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$bp = Join-Path $root 'bootstrap.ps1'
if (-not (Test-Path $bp)) { throw "bootstrap.ps1 not found at $bp" }

$c = [System.IO.File]::ReadAllText($bp, [System.Text.Encoding]::UTF8)
$nl = if ($c.Contains("`r`n")) { "`r`n" } else { "`n" }
$cLF = $c.Replace("`r`n", "`n").Replace("`r", "`n")

function Rep([string]$text, [string]$oldLF, [string]$newLF, [string]$label) {
    $oldN = $oldLF.Replace("`r`n", "`n").Replace("`r", "`n")
    $newN = $newLF.Replace("`r`n", "`n").Replace("`r", "`n")
    if ($text.Contains($oldN)) {
        Write-Host "  fixed: $label" -ForegroundColor Green
        return $text.Replace($oldN, $newN)
    } elseif ($text.Contains($newN)) {
        Write-Host "  already: $label" -ForegroundColor DarkGray
        return $text
    } else {
        Write-Host "  SKIP: $label" -ForegroundColor Yellow
        return $text
    }
}

# 1. Camera: remove clamp, center on hero
$cLF = Rep $cLF @'
        final halfView = _camera.viewport.width / 2 / _camera.zoom;
        final maxX = GameConfig.worldWidth - halfView;
        var cx = pos.dx;
        if (cx < halfView) cx = halfView;
        if (cx > maxX) cx = maxX;
        _camera.position = Offset(cx, GameConfig.laneY);
'@ @'
        _camera.position = Offset(pos.dx, GameConfig.laneY);
'@ 'camera centering'

# 2. Register MinionSystem in setupBattle
$cLF = Rep $cLF @'
  world.addSystem(AISystem());
  world.addSystem(MovementSystem());
'@ @'
  world.addSystem(AISystem());
  world.addSystem(MinionSystem());
  world.addSystem(MovementSystem());
'@ 'register MinionSystem'

$result = if ($nl -eq "`r`n") { $cLF.Replace("`n", "`r`n") } else { $cLF }
[System.IO.File]::WriteAllText($bp, $result, (New-Object System.Text.UTF8Encoding $false))
Write-Host ""
Write-Host "bootstrap.ps1 patched." -ForegroundColor Green