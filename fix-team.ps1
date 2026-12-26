# fix-team.ps1 - patches bootstrap.ps1 (2 Dart compile errors)
$ErrorActionPreference = 'Stop'
$path = Join-Path (Get-Location) 'bootstrap.ps1'
if (-not (Test-Path $path)) { throw "bootstrap.ps1 not found in current folder" }

$c = [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8)
$nl = if ($c.Contains("`r`n")) { "`r`n" } else { "`n" }
$changed = $false

# 1) Object -> Object? for components map
$o1 = 'final Map<int, Map<Type, Object>> _components = {};'
$n1 = 'final Map<int, Map<Type, Object?>> _components = {};'
if ($c.Contains($o1)) { $c = $c.Replace($o1, $n1); $changed = $true; Write-Host "  fixed: _components map type" }

# 2) Object -> Object? in add<T>
$o2 = 'final map = _components.putIfAbsent(id, () => <Type, Object>{});'
$n2 = 'final map = _components.putIfAbsent(id, () => <Type, Object?>{});'
if ($c.Contains($o2)) { $c = $c.Replace($o2, $n2); $changed = $true; Write-Host "  fixed: add<T> map type" }

# 3) Move Team enum into engine.dart (before class World)
$o3 = "import 'dart:ui';${nl}${nl}class World {"
$n3 = "import 'dart:ui';${nl}${nl}enum Team { blue, red }${nl}${nl}class World {"
if ($c.Contains($o3)) { $c = $c.Replace($o3, $n3); $changed = $true; Write-Host "  fixed: Team enum moved to engine.dart" }

# 4) Remove Team from components.dart, add engine import
$o4 = "import 'dart:ui';${nl}${nl}enum Team { blue, red }${nl}${nl}class Position {"
$n4 = "import 'dart:ui';${nl}import '../engine.dart';${nl}${nl}class Position {"
if ($c.Contains($o4)) { $c = $c.Replace($o4, $n4); $changed = $true; Write-Host "  fixed: components.dart import" }

if (-not $changed) {
    Write-Host "Nothing to patch - bootstrap.ps1 already fixed?" -ForegroundColor Yellow
} else {
    [System.IO.File]::WriteAllText($path, $c, (New-Object System.Text.UTF8Encoding $false))
    Write-Host "bootstrap.ps1 patched." -ForegroundColor Green
}