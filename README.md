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