# phase4b-lolhud.ps1 - minimap top-left, LoL-style HUD bottom-center
# SAVE AS FILE - do not paste into console

$ErrorActionPreference = 'Stop'
$root = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
Set-Location $root

$bp = Join-Path $root 'bootstrap.ps1'
if (-not (Test-Path $bp)) { throw "bootstrap.ps1 not found" }

Write-Host "== Phase 4b: LoL HUD + minimap top-left ==" -ForegroundColor Cyan

function WriteFile([string]$rel, [string]$text) {
    $full = Join-Path $root $rel
    $dir  = Split-Path -Parent $full
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    [System.IO.File]::WriteAllText($full, $text.Trim(), (New-Object System.Text.UTF8Encoding $false))
    Write-Host "  wrote: $rel" -ForegroundColor Green
}

$gp = @'
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../engine.dart';
import '../game/abilities.dart';
import '../game/components.dart';
import '../game/config.dart';
import '../game/minimap.dart';
import '../game/painter.dart';
import '../game/scene.dart';
import '../game/shop.dart';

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

  static const Color _gold = Color(0xFFC8AA6E);
  static const Color _goldBright = Color(0xFFF0E6D2);
  static const Color _panelBg = Color(0xF00A1420);
  static const Color _panelBorder = Color(0xFF785A28);
  static const Color _muted = Color(0xFF808890);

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
    if (health == null || mana == null || tag == null || abilities == null) {
      return const SizedBox.shrink();
    }

    return Stack(children: [
      Positioned(
        top: 12,
        left: 12,
        child: SafeArea(child: Minimap(world: world, camera: camera)),
      ),
      Positioned(
        top: 16,
        right: 16,
        child: SafeArea(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            _goldPanel(tag.gold),
            const SizedBox(width: 8),
            _shopButton(),
          ]),
        ),
      ),
      Positioned(
        bottom: 16,
        left: 0,
        right: 0,
        child: Center(child: _lolPanel(health, mana, tag)),
      ),
      if (inventory != null && inventory.itemIds.isNotEmpty)
        Positioned(
          bottom: 112,
          left: 0,
          right: 0,
          child: Center(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (final id in inventory.itemIds)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _itemBadge(Shop.findById(id)),
                ),
            ]),
          ),
        ),
      Positioned(
        bottom: 24,
        right: 24,
        child: SafeArea(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < abilities.list.length; i++)
                Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: _abilityButton(heroId, abilities.list[i], i, mana),
                ),
            ],
          ),
        ),
      ),
      if (shopOpen)
        Positioned(
          top: 72,
          right: 16,
          child: SafeArea(child: _shopPanel(tag.gold)),
        ),
      if (world.gameOver)
        Positioned.fill(
          child: Container(
            color: Colors.black.withOpacity(0.65),
            alignment: Alignment.center,
            child: Text(
              world.winnerTeam == Team.blue
                  ? '\u041F\u041E\u0411\u0415\u0414\u0410 \u0421\u0418\u041D\u0418\u0425'
                  : '\u041F\u041E\u0411\u0415\u0414\u0410 \u041A\u0420\u0410\u0421\u041D\u042B\u0425',
              style: const TextStyle(color: Colors.white, fontSize: 48, fontWeight: FontWeight.bold),
            ),
          ),
        ),
    ]);
  }

  Widget _goldPanel(int gold) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _panelBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _gold, width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.monetization_on, color: _gold, size: 20),
        const SizedBox(width: 6),
        Text(
          '$gold',
          style: const TextStyle(color: _gold, fontWeight: FontWeight.bold, fontSize: 16),
        ),
      ]),
    );
  }

  Widget _shopButton() {
    return GestureDetector(
      onTap: onToggleShop,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: shopOpen ? _gold : const Color(0xFF1A2634),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _gold, width: 2),
          boxShadow: const [
            BoxShadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2)),
          ],
        ),
        child: Text(
          'SHOP',
          style: TextStyle(
            color: shopOpen ? const Color(0xFF0A1420) : _goldBright,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _lolPanel(Health health, Mana mana, HeroTag tag) {
    return Container(
      decoration: BoxDecoration(
        color: _panelBg,
        border: Border.all(color: _panelBorder, width: 2),
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    colors: [Color(0xFF5CA8FF), Color(0xFF1A3D6B)],
                  ),
                  border: Border.all(color: _gold, width: 3),
                  boxShadow: const [
                    BoxShadow(color: Colors.black54, blurRadius: 4, offset: Offset(0, 2)),
                  ],
                ),
                child: const Center(child: Icon(Icons.shield, color: Colors.white, size: 34)),
              ),
              Positioned(
                bottom: -4,
                right: -4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A1420),
                    border: Border.all(color: _gold, width: 2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${tag.level}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _lolBar(
                width: 210,
                height: 18,
                frac: health.current / health.max,
                color: const Color(0xFF1EB550),
                text: '${health.current.round()} / ${health.max.round()}',
              ),
              const SizedBox(height: 3),
              _lolBar(
                width: 210,
                height: 14,
                frac: mana.current / mana.max,
                color: const Color(0xFF2386D1),
                text: '${mana.current.round()} / ${mana.max.round()}',
              ),
              const SizedBox(height: 3),
              _lolBar(
                width: 210,
                height: 6,
                frac: tag.xp / GameConfig.xpForLevel(tag.level),
                color: const Color(0xFF8A5CE6),
                text: null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _lolBar({
    required double width,
    required double height,
    required double frac,
    required Color color,
    String? text,
  }) {
    final clamped = frac.clamp(0.0, 1.0);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFF0A1420),
        border: Border.all(color: const Color(0xFF3A2C12), width: 1.5),
        borderRadius: BorderRadius.circular(2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(1),
        child: Stack(
          children: [
            FractionallySizedBox(
              widthFactor: clamped,
              alignment: Alignment.centerLeft,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color.withOpacity(0.75), color, color.withOpacity(0.9)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: height * 0.45,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.white.withOpacity(0.25), Colors.transparent],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
            if (text != null)
              Center(
                child: Text(
                  text,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: height * 0.62,
                    fontWeight: FontWeight.bold,
                    shadows: const [
                      Shadow(color: Colors.black, blurRadius: 2, offset: Offset(0, 1)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _shopPanel(int gold) {
    return Container(
      width: 280,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _panelBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _gold, width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'SHOP',
            style: TextStyle(color: _gold, fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 8),
          for (final item in shopItems) ...[
            _shopRow(gold, item),
            const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }

  Widget _shopRow(int gold, ItemDef item) {
    final canBuy = gold >= item.cost;
    return GestureDetector(
      onTap: canBuy ? () => onBuy(item) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: canBuy ? const Color(0xFF1A2634) : const Color(0xFF161C22),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: canBuy ? _gold : const Color(0xFF3A3F44),
            width: 1,
          ),
        ),
        child: Row(children: [
          Expanded(
            child: Text(
              item.name,
              style: TextStyle(
                color: canBuy ? _goldBright : _muted,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Text(
            '${item.cost}g',
            style: TextStyle(
              color: canBuy ? _gold : _muted,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ]),
      ),
    );
  }

  Widget _itemBadge(ItemDef? item) {
    if (item == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _panelBg,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: _gold, width: 1.5),
      ),
      child: Text(
        item.name,
        style: const TextStyle(color: _goldBright, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _abilityButton(int heroId, Ability ab, int i, Mana mana) {
    final ready = ab.ready && mana.current >= ab.manaCost;
    return GestureDetector(
      onTap: ready ? () => useAbility(world, heroId, i) : null,
      child: Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: ready ? const Color(0xFF1A3D6B) : const Color(0xFF1A2229),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: ready ? _gold : const Color(0xFF3A3F44),
            width: 2.5,
          ),
          boxShadow: ready
              ? [
                  BoxShadow(
                    color: const Color(0xFF5CA8FF).withOpacity(0.4),
                    blurRadius: 8,
                  ),
                ]
              : null,
        ),
        child: Stack(
          children: [
            Center(
              child: Text(
                ab.name,
                style: TextStyle(
                  color: ready ? _goldBright : _muted,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (!ab.ready)
              Positioned(
                bottom: 6,
                left: 0,
                right: 0,
                child: Center(
                  child: Text(
                    ab.remaining.toStringAsFixed(1),
                    style: const TextStyle(
                      color: _gold,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
'@

WriteFile 'client_flutter\lib\screens\game_page.dart' $gp

Write-Host "Patching bootstrap.ps1..." -ForegroundColor Cyan
$c = [System.IO.File]::ReadAllText($bp, [System.Text.Encoding]::UTF8)
$nl = if ($c.Contains("`r`n")) { "`r`n" } else { "`n" }

$marker = "W 'client_flutter/lib/screens/game_page.dart' @'"
$idx = $c.IndexOf($marker)
if ($idx -lt 0) { throw "marker not found in bootstrap.ps1: $marker" }
$start = $idx + $marker.Length
$end = $c.IndexOf("'@", $start)
if ($end -lt 0) { throw "end marker not found in bootstrap.ps1" }
$body = $gp.Trim().Replace("`r`n", "`n").Replace("`n", $nl)
$wrapped = $nl + $body + $nl
$c = $c.Substring(0, $start) + $wrapped + $c.Substring($end)

[System.IO.File]::WriteAllText($bp, $c, (New-Object System.Text.UTF8Encoding $false))

Write-Host ""
Write-Host "DONE. LoL HUD applied." -ForegroundColor Green
Write-Host ""
Write-Host "Next:" -ForegroundColor Cyan
Write-Host "  git add -A"
Write-Host "  git commit -m 'Minimap top-left, LoL-style HUD bottom-center'"
Write-Host "  git push"