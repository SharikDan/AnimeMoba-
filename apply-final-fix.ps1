# apply-final-fix.ps1
# Applies 2 remaining patches to bootstrap.ps1:
#   1. remove camera clamp (2 lines)
#   2. register MinionSystem in setupBattle
# ASCII-only. Idempotent.

$ErrorActionPreference = 'Stop'
$root = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$bp = Join-Path $root 'bootstrap.ps1'
if (-not (Test-Path $bp)) { throw "bootstrap.ps1 not found at $bp" }

$c = [System.IO.File]::ReadAllText($bp, [System.Text.Encoding]::UTF8)
$nl = if ($c.Contains("`r`n")) { "`r`n" } else { "`n" }
$changed = 0

if ($c.Contains('if (cx < halfView) cx = halfView;')) {
    $c = $c.Replace('if (cx < halfView) cx = halfView;', '// clamp removed')
    $changed++
    Write-Host "  fixed: camera left clamp"
} else {
    Write-Host "  already: camera left clamp"
}

if ($c.Contains('if (cx > maxX) cx = maxX;')) {
    $c = $c.Replace('if (cx > maxX) cx = maxX;', '// clamp removed')
    $changed++
    Write-Host "  fixed: camera right clamp"
} else {
    Write-Host "  already: camera right clamp"
}

if ($c.Contains('world.addSystem(MinionSystem());')) {
    Write-Host "  already: MinionSystem registered"
} elseif ($c.Contains('  world.addSystem(AISystem());')) {
    $c = $c.Replace(
        '  world.addSystem(AISystem());',
        '  world.addSystem(AISystem());' + $nl + '  world.addSystem(MinionSystem());'
    )
    $changed++
    Write-Host "  fixed: MinionSystem registered"
} else {
    Write-Host "  SKIP: anchor 'world.addSystem(AISystem());' not found" -ForegroundColor Yellow
}

if ($changed -eq 0) {
    Write-Host ""
    Write-Host "Nothing to change." -ForegroundColor Yellow
} else {
    [System.IO.File]::WriteAllText($bp, $c, (New-Object System.Text.UTF8Encoding $false))
    Write-Host ""
    Write-Host "bootstrap.ps1 patched ($changed changes)." -ForegroundColor Green
}