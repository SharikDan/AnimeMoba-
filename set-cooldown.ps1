# set-cooldown.ps1 - all abilities cooldown = 1s
$ErrorActionPreference = 'Stop'
$root = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$bp = Join-Path $root 'bootstrap.ps1'
if (-not (Test-Path $bp)) { throw "bootstrap.ps1 not found" }

$c = [System.IO.File]::ReadAllText($bp, [System.Text.Encoding]::UTF8)
$changed = 0

if ($c.Contains('cooldown: 4,')) {
    $c = $c.Replace('cooldown: 4,', 'cooldown: 1,')
    $changed++
    Write-Host "  fixed: Fire cooldown 4 -> 1" -ForegroundColor Green
}
if ($c.Contains('cooldown: 12,')) {
    $c = $c.Replace('cooldown: 12,', 'cooldown: 1,')
    $changed++
    Write-Host "  fixed: Heal cooldown 12 -> 1" -ForegroundColor Green
}

[System.IO.File]::WriteAllText($bp, $c, (New-Object System.Text.UTF8Encoding $false))
Write-Host ""
Write-Host "bootstrap.ps1 patched ($changed changes)." -ForegroundColor Green