import 'dart:ui';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'anime_moba_game.dart';

class HUD extends PositionComponent {
  int _kills = 0;
  late TextComponent _killsText;
  late TextComponent _hpText;

  HUD() : super(position: Vector2.zero(), size: Vector2.zero(), anchor: Anchor.topLeft);

  @override
  Future<void> onLoad() async {
    final game = parent as AnimeMobaGame;
    
    _killsText = TextComponent(
      text: 'KILLS: 0',
      textRenderer: TextPaint(
        style: const TextStyle(
          color: Color(0xFFFF0066),
          fontSize: 28,
          fontWeight: FontWeight.bold,
          shadows: [Shadow(color: Color(0xFFFF0066), blurRadius: 10)],
        ),
      ),
      position: Vector2(20, 20),
    );
    add(_killsText);

    _hpText = TextComponent(
      text: 'HP: 100',
      textRenderer: TextPaint(
        style: const TextStyle(
          color: Color(0xFF00FF99),
          fontSize: 28,
          fontWeight: FontWeight.bold,
          shadows: [Shadow(color: Color(0xFF00FF99), blurRadius: 10)],
        ),
      ),
      position: Vector2(20, 60),
    );
    add(_hpText);
  }

  void updateKills(int kills) {
    _kills = kills;
    _killsText.text = 'KILLS: $kills';
  }

  @override
  void update(double dt) {
    super.update(dt);
    final game = parent as AnimeMobaGame;
    final hp = game.hero.hp.toInt();
    _hpText.text = 'HP: $hp';
    if (hp < 30) {
      _hpText.textRenderer = TextPaint(
        style: const TextStyle(
          color: Color(0xFFFF0000),
          fontSize: 28,
          fontWeight: FontWeight.bold,
          shadows: [Shadow(color: Color(0xFFFF0000), blurRadius: 15)],
        ),
      );
    }
  }
}
