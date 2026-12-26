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