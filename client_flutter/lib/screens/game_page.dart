import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../engine.dart';
import '../game/abilities.dart';
import '../game/components.dart';
import '../game/config.dart';
import '../game/painter.dart';
import '../game/scene.dart';

class GamePage extends StatefulWidget {
  const GamePage({super.key});
  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> with SingleTickerProviderStateMixin {
  final World _world = World();
  final Camera _camera = Camera();
  final GameLoop _loop = GameLoop();
  final ValueNotifier<int> _repaint = ValueNotifier<int>(0);
  final ValueNotifier<int> _hud = ValueNotifier<int>(0);

  late final Ticker _ticker;
  Duration? _lastElapsed;
  int _hudCounter = 0;

  @override
  void initState() {
    super.initState();
    setupBattle(_world);
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    if (_lastElapsed != null) {
      final raw = (elapsed - _lastElapsed!).inMicroseconds / 1000000.0;
      _loop.tick(raw, (dt) => _world.update(dt));
    }
    _lastElapsed = elapsed;

    final heroId = _world.playerHeroId;
    if (heroId != null && _world.entities.contains(heroId) && _camera.viewport.width > 0) {
      final pos = _world.get<Position>(heroId)?.value;
      if (pos != null) {
        final halfView = _camera.viewport.width / 2 / _camera.zoom;
        final maxX = GameConfig.worldWidth - halfView;
        var cx = pos.dx;
        if (cx < halfView) cx = halfView;
        if (cx > maxX) cx = maxX;
        _camera.position = Offset(cx, GameConfig.laneY);
      }
    }

    _repaint.value++;
    _hudCounter++;
    if (_hudCounter >= 6) {
      _hudCounter = 0;
      _hud.value++;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    _hud.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            children: [
              GestureDetector(
                onTapDown: (d) => _onTap(d, constraints.biggest),
                child: CustomPaint(
                  size: constraints.biggest,
                  painter: WorldPainter(world: _world, camera: _camera, repaint: _repaint),
                ),
              ),
              _Hud(world: _world, camera: _camera, hudNotifier: _hud),
            ],
          );
        },
      ),
    );
  }

  void _onTap(TapDownDetails details, Size viewport) {
    if (_world.gameOver) return;
    final heroId = _world.playerHeroId;
    if (heroId == null) return;
    if (_world.has<DeadTag>(heroId)) return;

    _camera.viewport = viewport;
    final worldPos = _camera.screenToWorld(details.localPosition);
    _world.get<MoveTarget>(heroId)?.value = Offset(worldPos.dx, GameConfig.laneY);
  }
}

class _Hud extends StatelessWidget {
  final World world;
  final Camera camera;
  final ValueNotifier<int> hudNotifier;

  const _Hud({required this.world, required this.camera, required this.hudNotifier});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: hudNotifier,
      builder: (context, _, __) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final heroId = world.playerHeroId;
    if (heroId == null || !world.entities.contains(heroId)) return const SizedBox.shrink();

    final health = world.get<Health>(heroId);
    final mana = world.get<Mana>(heroId);
    final tag = world.get<HeroTag>(heroId);
    final abilities = world.get<Abilities>(heroId);
    if (health == null || mana == null || tag == null || abilities == null) return const SizedBox.shrink();

    return Stack(children: [
      Positioned(top: 16, left: 16, child: SafeArea(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.amber.shade800,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Text('LV ${tag.level}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
            ),
            const SizedBox(width: 8),
            _bar('HP', health.current / health.max, Colors.red),
          ]),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 68),
            child: _bar('MP', mana.current / mana.max, Colors.blue),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 68),
            child: _bar('XP', tag.xp / GameConfig.xpForLevel(tag.level), Colors.purple),
          ),
        ],
      ))),
      Positioned(top: 16, right: 16, child: SafeArea(child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.6),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.amber, width: 1.5),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.monetization_on, color: Colors.amber, size: 18),
          const SizedBox(width: 6),
          Text('${tag.gold}', style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 16)),
        ]),
      ))),
      Positioned(bottom: 24, right: 24, child: SafeArea(child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < abilities.list.length; i++)
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: _abilityButton(heroId, abilities.list[i], i, mana),
            ),
        ],
      ))),
      if (world.gameOver)
        Positioned.fill(child: Container(
          color: Colors.black.withOpacity(0.65),
          alignment: Alignment.center,
          child: Text(
            world.winnerTeam == Team.blue
                ? '\u041F\u041E\u0411\u0415\u0414\u0410 \u0421\u0418\u041D\u0418\u0425'
                : '\u041F\u041E\u0411\u0415\u0414\u0410 \u041A\u0420\u0410\u0421\u041D\u042B\u0425',
            style: const TextStyle(color: Colors.white, fontSize: 48, fontWeight: FontWeight.bold),
          ),
        )),
    ]);
  }

  Widget _bar(String label, double frac, Color color) {
    return Row(children: [
      SizedBox(width: 30, child: Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12))),
      Container(
        width: 160, height: 14,
        decoration: BoxDecoration(color: Colors.black54, border: Border.all(color: Colors.white24)),
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: frac.clamp(0.0, 1.0),
          child: Container(color: color),
        ),
      ),
    ]);
  }

  Widget _abilityButton(int heroId, Ability ab, int i, Mana mana) {
    final ready = ab.ready && mana.current >= ab.manaCost;
    return GestureDetector(
      onTap: ready ? () => useAbility(world, heroId, i) : null,
      child: Container(
        width: 70, height: 70,
        decoration: BoxDecoration(
          color: (ready ? Colors.blue.shade700 : Colors.grey.shade800).withOpacity(0.85),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
        ),
        child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(ab.name, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
          if (!ab.ready)
            Text(ab.remaining.toStringAsFixed(1), style: const TextStyle(color: Colors.yellow, fontSize: 12)),
        ])),
      ),
    );
  }
}