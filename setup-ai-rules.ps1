# setup-ai-rules.ps1 - compact, ASCII-only
# Writes README.md, AGENTS.md, and per-tool AI alias files.
# Run: powershell -ExecutionPolicy Bypass -File .\setup-ai-rules.ps1

$ErrorActionPreference = 'Stop'
$root = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }

function Write-Utf8([string]$rel, [string]$text) {
    $full = Join-Path $root $rel
    $dir  = Split-Path -Parent $full
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding $false))
    Write-Host "  + $rel"
}

Write-Host "== setup-ai-rules ==" -ForegroundColor Cyan

$agents = @'
# AGENTS.md

Rules for AI coding agents. Read before changing anything.

## Project

Anime-themed mobile MOBA. Flutter + Flame client, C++17 core (stub).
Phase 1 done: 1 lane, hero + bot, minions, towers, 2 abilities, respawn, win screen.

## Hard rules

1. Do not switch engines. Flutter + Flame forever.
2. Do not move game logic to C++ before Phase 5.
3. Do not add networking before Phase 5.
4. Do not add state managers (Provider, Riverpod, Bloc, GetX, MobX).
   FlameGame owns state.
5. Do not add pub dependencies without approval. Allowed: flame, flutter.
6. Do not rewrite project structure. See File Map.
7. Do not remove bootstrap.ps1 or setup-ai-rules.ps1. CI needs them.
8. Do not touch .github/workflows/build.yml unless explicitly asked.
9. Do not commit build/, .dart_tool/, *.apk.
10. Do not add sound before Phase 6.
11. Do not rename or remove the Russian UI strings in lib/game/hero.dart
    (ability names) and lib/screens/game_page.dart (victory text). They are
    intentional. Code, comments, commits, docs stay in English.

## Roadmap

| Phase | Status | Scope |
|-------|--------|-------|
| 1 | DONE | 1 lane, hero+bot, minions, towers, 2 abilities |
| 2 | NEXT | Gold, XP, levels |
| 3 |      | Items, shop, builds |
| 4 |      | 3 lanes, jungle, river, fog of war |
| 5 |      | Network multiplayer |
| 6 |      | Sprites, sound, meta |

If asked for something in a later phase, tell the user and ask confirmation.

## Conventions

Dart: 2-space indent, const where possible, snake_case.dart, PascalCase classes.
C++: 4-space indent, C++17, extern "C" for FFI exports.
Balance: all tunables live in lib/game/game_config.dart. Never hardcode.

## Allowed tasks

- Add ability: append to Hero.abilities in hero.dart, wire useAbility switch.
- Add unit type: extend Unit, add to MobaGame.units.
- Tune balance: edit GameConfig only.
- Add HUD widget: extend _Hud in game_page.dart.
- Update docs: edit README.md.

## Forbidden

- Replace Flame with another framework.
- Rewrite MobaGame.update into a fixed-timestep loop (Phase 5 only).
- Add dart:io or dart:html for networking.
- Change worldWidth=3200, laneY=400, Team.blue, Team.red.
- Delete setup-ai-rules.ps1 or bootstrap.ps1.
- Add flutter_test wiring unless asked.

## Verify before done

- flutter analyze in client_flutter/ -> 0 errors.
- cmake build of core_cpp/ if touched.
- No new pubspec.yaml deps unless asked.

## File map

client_flutter/lib/
  main.dart
  screens/game_page.dart
  game/game_config.dart
  game/moba_game.dart
  game/unit.dart
  game/hero.dart
  game/minion.dart
  game/tower.dart
  game/ability.dart
  game/projectile.dart
core_cpp/src/
  game_logic.cpp
  network.cpp
.github/workflows/build.yml
bootstrap.ps1
setup-ai-rules.ps1

## Communicate

If request is out of phase or conflicts with a rule, say so and ask confirmation.
Do not scope-creep. If unclear, ask.
'@

$readme = @'
# Anime MOBA

Mobile anime MOBA. Flutter + Flame client, C++17 core (stub for future netcode).

## Build

Local (Flutter in PATH):

    cd client_flutter
    flutter pub get
    flutter run

CI: push to main -> GitHub Actions builds APK to Actions artifacts.
Full rebuild from scratch (needs Flutter):

    .\bootstrap.ps1

## Gameplay (Phase 1)

1 lane, hero + bot, minion wave every 7s, 2 towers.
Tap to move, auto-attack nearest enemy, 2 abilities (bottom-right):
Fire (projectile, 150 dmg, 4s CD, 50 mana), Heal (+300 HP, 12s CD, 80 mana).
Hero respawns in 5s. Destroy enemy tower to win.
The UI contains Russian strings - intentional, keep them.

## Architecture

All Phase 1-4 logic lives in Dart (lib/game/). C++ core only holds
calculate_damage() and is unused by client until Phase 5. Do not move logic
to C++ before Phase 5 - it slows iteration.

## Roadmap

Phase 1: DONE  - 1 lane, hero+bot, minions, towers, 2 abilities
Phase 2: NEXT  - Gold, XP, levels
Phase 3:       - Items, shop
Phase 4:       - 3 lanes, jungle, river, fog of war
Phase 5:       - Network multiplayer
Phase 6:       - Sprites, sound, meta

## For AI agents

Read AGENTS.md first. It is the source of truth.
Per-tool entrypoints: CLAUDE.md, GEMINI.md, .cursorrules, .cursor/rules/main.mdc,
.github/copilot-instructions.md, .windsurfrules, CONVENTIONS.md, .aider.conf.yml
'@

Write-Utf8 'AGENTS.md' $agents
Write-Utf8 'README.md' $readme

Write-Utf8 'CLAUDE.md' "@AGENTS.md`n"
Write-Utf8 'GEMINI.md' $agents
Write-Utf8 '.cursorrules' $agents
Write-Utf8 '.github/copilot-instructions.md' $agents
Write-Utf8 '.windsurfrules' $agents
Write-Utf8 'CONVENTIONS.md' $agents

$mdc = "---`ndescription: Project-wide rules`nglobs:`n  - '**/*'`nalwaysApply: true`n---`n`n" + $agents
Write-Utf8 '.cursor/rules/main.mdc' $mdc

Write-Utf8 '.aider.conf.yml' "read:`n  - AGENTS.md`n  - CONVENTIONS.md`n"

Write-Host ""
Write-Host "DONE." -ForegroundColor Green
Write-Host "Next:" -ForegroundColor Cyan
Write-Host "  git add README.md AGENTS.md CLAUDE.md GEMINI.md .cursorrules .cursor .github .windsurfrules CONVENTIONS.md .aider.conf.yml"
Write-Host "  git commit -m 'Add README and AI agent rules'"
Write-Host "  git push"