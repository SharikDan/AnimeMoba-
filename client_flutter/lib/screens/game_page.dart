import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../engine.dart';
import '../game/abilities.dart';
import '../game/components.dart';
import '../game/config.dart';
import '../game/painter.dart';
import '../game/scene.dart';
import '../game/shop.dart';
import '../game/minimap.dart';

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
  Offset _joystickDir = Offset.zero;
  bool _joystickActive = false;
  bool _shopOpen = false;

  @override
  void initState() {
    super.initState();
    setupBattle(_world);
    _camera.zoom = 0.6;
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    if (_lastElapsed != null) {
      final raw = (elapsed - _lastElapsed!).inMicroseconds / 1000000.0;
      _loop.tick(raw, _onFixedTick);
    }
    _lastElapsed = elapsed;
    final heroId = _world.playerHeroId;
    if (heroId != null && _world.entities.contains(heroId)) {
      final pos = _world.get<Position>(heroId)?.value;
      if (pos != null) _camera.position = Offset(pos.dx, pos.dy);
    }
    _repaint.value++;
    _hudCounter++;
    if (_hudCounter >= 6) {
      _hudCounter = 0;
      _hud.value++;
    }
  }

  void _onFixedTick(double dt) {
    if (_joystickActive) {
      final heroId = _world.playerHeroId;
      if (heroId != null &&
          _world.entities.contains(heroId) &&
          !_world.has<DeadTag>(heroId)) {
        final pos = _world.get<Position>(heroId)?.value;
        if (pos != null) {
          _world.get<MoveTarget>(heroId)?.value = pos + _joystickDir * 1000;
        }
      }
    }
    _world.update(dt);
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
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _onTap(d, constraints.biggest),
                child: CustomPaint(
                  size: constraints.biggest,
                  painter: WorldPainter(world: _world, camera: _camera, repaint: _repaint),
                ),
              ),
              _Hud(
                world: _world,
                camera: _camera,
                hudNotifier: _hud,
                shopOpen: _shopOpen,
                onToggleShop: () => setState(() => _shopOpen = !_shopOpen),
                onBuy: _buyItem,
              ),
              Positioned(
                left: 24,
                bottom: 24,
                child: SafeArea(
                  child: _Joystick(
                    baseRadius: 70,
                    knobRadius: 28,
                    onMove: _onJoystickMove,
                    onRelease: _onJoystickRelease,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _onTap(TapDownDetails details, Size viewport) {
    if (_world.gameOver) return;
    if (_joystickActive) return;
    if (_shopOpen) return;
    final heroId = _world.playerHeroId;
    if (heroId == null) return;
    if (_world.has<DeadTag>(heroId)) return;
    _camera.viewport = viewport;
    final worldPos = _camera.screenToWorld(details.localPosition);
    _world.get<MoveTarget>(heroId)?.value = worldPos;
  }

  void _onJoystickMove(Offset direction) {
    _joystickDir = direction;
    _joystickActive = true;
  }

  void _onJoystickRelease() {
    _joystickDir = Offset.zero;
    _joystickActive = false;
    final heroId = _world.playerHeroId;
    if (heroId != null && _world.entities.contains(heroId)) {
      _world.get<MoveTarget>(heroId)?.value = null;
    }
  }

  void _buyItem(ItemDef item) {
    final heroId = _world.playerHeroId;
    if (heroId == null) return;
    Shop.buy(_world, heroId, item);
    _hud.value++;
  }
}

class _Joystick extends StatefulWidget {
  final double baseRadius;
  final double knobRadius;
  final ValueChanged<Offset> onMove;
  final VoidCallback onRelease;

  const _Joystick({
    required this.baseRadius,
    required this.knobRadius,
    required this.onMove,
    required this.onRelease,
  });

  @override
  State<_Joystick> createState() => _JoystickState();
}

class _JoystickState extends State<_Joystick> {
  Offset _knob = Offset.zero;
  int? _activePointer;

  void _update(Offset localPos) {
    final center = Offset(widget.baseRadius, widget.baseRadius);
    final delta = localPos - center;
    final maxDist = widget.baseRadius - widget.knobRadius * 0.2;
    final dist = delta.distance;
    final clamped = dist > maxDist ? delta * (maxDist / dist) : delta;
    setState(() => _knob = clamped);
    if (dist > 5) {
      widget.onMove(clamped / maxDist);
    } else {
      widget.onRelease();
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.baseRadius * 2;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        _activePointer = e.pointer;
        _update(e.localPosition);
      },
      onPointerMove: (e) {
        if (e.pointer != _activePointer) return;
        _update(e.localPosition);
      },
      onPointerUp: (e) {
        if (e.pointer != _activePointer) return;
        _activePointer = null;
        setState(() => _knob = Offset.zero);
        widget.onRelease();
      },
      onPointerCancel: (e) {
        if (e.pointer != _activePointer) return;
        _activePointer = null;
        setState(() => _knob = Offset.zero);
        widget.onRelease();
      },
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _JoystickPainter(
            baseRadius: widget.baseRadius,
            knobRadius: widget.knobRadius,
            knobOffset: _knob,
          ),
        ),
      ),
    );
  }
}

class _JoystickPainter extends CustomPainter {
  final double baseRadius;
  final double knobRadius;
  final Offset knobOffset;

  _JoystickPainter({
    required this.baseRadius,
    required this.knobRadius,
    required this.knobOffset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(baseRadius, baseRadius);
    final basePaint = Paint()..color = Colors.white.withOpacity(0.15);
    final borderPaint = Paint()
      ..color = Colors.white.withOpacity(0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(center, baseRadius, basePaint);
    canvas.drawCircle(center, baseRadius, borderPaint);
    final knobPaint = Paint()..color = Colors.white.withOpacity(0.75);
    canvas.drawCircle(center + knobOffset, knobRadius, knobPaint);
  }

  @override
  bool shouldRepaint(covariant _JoystickPainter old) =>
      old.knobOffset != knobOffset ||
      old.baseRadius != baseRadius ||
      old.knobRadius != knobRadius;
}

class _Hud extends StatelessWidget {
  final World world;
  final Camera camera;
  final ValueNotifier<int> hudNotifier;
  final bool shopOpen;
  final VoidCallback onToggleShop;
  final ValueChanged<ItemDef> onBuy;

  const _Hud({
    required this.world,
    required this.camera,
    required this.hudNotifier,
    required this.shopOpen,
    required this.onToggleShop,
    required this.onBuy,
  });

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
    final inventory = world.get<Inventory>(heroId);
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
          Padding(padding: const EdgeInsets.only(left: 68), child: _bar('MP', mana.current / mana.max, Colors.blue)),
          const SizedBox(height: 4),
          Padding(padding: const EdgeInsets.only(left: 68), child: _bar('XP', tag.xp / GameConfig.xpForLevel(tag.level), Colors.purple)),
        ],
      ))),
      Positioned(top: 16, right: 16, child: SafeArea(child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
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
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: onToggleShop,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: shopOpen ? Colors.amber.shade700 : Colors.brown.shade700,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.white, width: 1.5),
            ),
            child: const Text('SHOP', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
          ),
        ),
      ]))),
      if (inventory != null && inventory.itemIds.isNotEmpty)
        Positioned(top: 96, left: 16, child: SafeArea(child: Row(children: [
          for (final id in inventory.itemIds)
            Padding(padding: const EdgeInsets.only(right: 6), child: _itemBadge(Shop.findById(id))),
        ]))),
      Positioned(bottom: 24, right: 24, child: SafeArea(child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (int i = 0; i < abilities.list.length; i++)
          Padding(padding: const EdgeInsets.only(left: 12), child: _abilityButton(heroId, abilities.list[i], i, mana)),
      ]))),
      if (shopOpen)
        Positioned(
          top: 70, right: 16,
          child: SafeArea(child: Container(
            width: 280,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.85),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.amber, width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('SHOP', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                for (final item in shopItems) ...[
                  _shopRow(tag.gold, item),
                  const SizedBox(height: 6),
                ],
              ],
            ),
          )),
        ),
      Positioned(top: 16, left: 0, right: 0, child: Center(child: SafeArea(child: Minimap(world: world, camera: camera)))),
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

  Widget _itemBadge(ItemDef? item) {
    if (item == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.brown.shade700,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Colors.amber, width: 1),
      ),
      child: Text(item.name, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }

  Widget _shopRow(int gold, ItemDef item) {
    final canBuy = gold >= item.cost;
    return GestureDetector(
      onTap: canBuy ? () => onBuy(item) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: canBuy ? Colors.brown.shade800 : Colors.grey.shade900,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: canBuy ? Colors.amber : Colors.grey, width: 1),
        ),
        child: Row(children: [
          Expanded(child: Text(item.name, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold))),
          Text('${item.cost}g', style: TextStyle(color: canBuy ? Colors.amber : Colors.grey, fontSize: 12, fontWeight: FontWeight.bold)),
        ]),
      ),
    );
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
          if (!ab.ready) Text(ab.remaining.toStringAsFixed(1), style: const TextStyle(color: Colors.yellow, fontSize: 12)),
        ])),
      ),
    );
  }
}