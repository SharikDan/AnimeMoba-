# apply-phase3.ps1 — patches bootstrap.ps1 to generate shop.dart, new game_page.dart, Inventory
$ErrorActionPreference = 'Stop'
$root = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
Set-Location $root

$bp = Join-Path $root 'bootstrap.ps1'
$shopPath = Join-Path $root 'client_flutter/lib/game/shop.dart'
$gpPath   = Join-Path $root 'client_flutter/lib/screens/game_page.dart'

if (-not (Test-Path $bp))       { throw "bootstrap.ps1 not found" }
if (-not (Test-Path $shopPath)) { throw "shop.dart not found at $shopPath" }
if (-not (Test-Path $gpPath))   { throw "game_page.dart not found at $gpPath" }

$shopCode = [System.IO.File]::ReadAllText($shopPath, [System.Text.Encoding]::UTF8)
$gpCode   = [System.IO.File]::ReadAllText($gpPath,   [System.Text.Encoding]::UTF8)
$c        = [System.IO.File]::ReadAllText($bp,       [System.Text.Encoding]::UTF8)
$nl       = if ($c.Contains("`r`n")) { "`r`n" } else { "`n" }

function ReplaceBlock([string]$content, [string]$marker, [string]$newBody, [string]$label) {
    $idx = $content.IndexOf($marker)
    if ($idx -lt 0) { Write-Host "  SKIP: $label marker not found" -ForegroundColor Yellow; return $content }
    $start = $idx + $marker.Length
    $end = $content.IndexOf("'@", $start)
    if ($end -lt 0) { Write-Host "  SKIP: $label end not found" -ForegroundColor Yellow; return $content }
    $wrapped = $nl + $newBody.Replace("`r`n", "`n").Replace("`n", $nl) + $nl
    Write-Host "  patched: $label" -ForegroundColor Green
    return $content.Substring(0, $start) + $wrapped + $content.Substring($end)
}

function InsertBlock([string]$content, [string]$beforeMarker, [string]$newFileRel, [string]$newBody, [string]$label) {
    $idx = $content.IndexOf($beforeMarker)
    if ($idx -lt 0) { Write-Host "  SKIP: $label anchor not found" -ForegroundColor Yellow; return $content }
    $wrapped = "W '$newFileRel' @'" + $nl + $newBody.Replace("`r`n", "`n").Replace("`n", $nl) + $nl + "'@" + $nl + $nl
    Write-Host "  added: $label" -ForegroundColor Green
    return $content.Substring(0, $idx) + $wrapped + $content.Substring($idx)
}

# 1. Replace game_page.dart block
$c = ReplaceBlock $c "W 'client_flutter/lib/screens/game_page.dart' @'" $gpCode 'game_page.dart'

# 2. Insert shop.dart block before game_page.dart
$c = InsertBlock $c "W 'client_flutter/lib/screens/game_page.dart' @'" 'client_flutter/lib/game/shop.dart' $shopCode 'shop.dart'

# 3. Add Inventory class to components.dart
if ($c.Contains('class AITag {')) {
    $inv = 'class Inventory {' + $nl +
           '  final List<String> itemIds = [];' + $nl +
           '  Inventory();' + $nl +
           '}' + $nl + $nl +
           'class AITag {'
    $c = $c.Replace('class AITag {', $inv)
    Write-Host "  patched: components.dart (Inventory)" -ForegroundColor Green
} else {
    Write-Host "  SKIP: components.dart anchor" -ForegroundColor Yellow
}

# 4. Add Inventory to createHero
if ($c.Contains('if (isBot) world.add(id, AITag());')) {
    $c = $c.Replace(
        'if (isBot) world.add(id, AITag());',
        'world.add(id, Inventory());' + $nl + '  if (isBot) world.add(id, AITag());'
    )
    Write-Host "  patched: factories.dart (Inventory in createHero)" -ForegroundColor Green
} else {
    Write-Host "  SKIP: factories.dart anchor" -ForegroundColor Yellow
}

[System.IO.File]::WriteAllText($bp, $c, (New-Object System.Text.UTF8Encoding $false))
Write-Host ""
Write-Host "DONE. bootstrap.ps1 updated." -ForegroundColor Green