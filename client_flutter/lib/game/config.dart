import 'dart:ui';
import '../engine.dart';

class TowerSpawn {
  final Team team;
  final Offset pos;
  final int lane;
  const TowerSpawn(this.team, this.pos, this.lane);
}

class GameConfig {
  static const double worldWidth = 3200;
  static const double worldHeight = 3200;

  static const double laneHeight = 130;
  static const double riverHalfWidth = 120;

  static const Offset blueBase = Offset(260, 2940);
  static const Offset redBase = Offset(2940, 260);
  static const Offset blueSpawn = Offset(420, 2780);
  static const Offset redSpawn = Offset(2780, 420);

  static const List<List<Offset>> lanePaths = [
    [
      Offset(380, 2820),
      Offset(280, 2100),
      Offset(280, 1050),
      Offset(320, 320),
      Offset(1100, 280),
      Offset(2100, 280),
      Offset(2820, 380),
    ],
    [
      Offset(380, 2820),
      Offset(900, 2300),
      Offset(1600, 1600),
      Offset(2300, 900),
      Offset(2820, 380),
    ],
    [
      Offset(380, 2820),
      Offset(950, 2920),
      Offset(2100, 2920),
      Offset(2880, 2880),
      Offset(2920, 2100),
      Offset(2920, 1050),
      Offset(2820, 380),
    ],
  ];

  static const List<TowerSpawn> towers = [
    TowerSpawn(Team.blue, Offset(280, 1950), 0),
    TowerSpawn(Team.blue, Offset(280, 1000), 0),
    TowerSpawn(Team.red, Offset(1200, 280), 0),
    TowerSpawn(Team.red, Offset(2200, 280), 0),

    TowerSpawn(Team.blue, Offset(860, 2340), 1),
    TowerSpawn(Team.blue, Offset(1220, 1980), 1),
    TowerSpawn(Team.red, Offset(1980, 1220), 1),
    TowerSpawn(Team.red, Offset(2340, 860), 1),

    TowerSpawn(Team.blue, Offset(900, 2920), 2),
    TowerSpawn(Team.blue, Offset(1750, 2920), 2),
    TowerSpawn(Team.red, Offset(2920, 1950), 2),
    TowerSpawn(Team.red, Offset(2920, 1000), 2),
  ];

  static const double minionSpawnInterval = 7.0;
  static const double minionSpeed = 68;
  static const double minionHp = 180;
  static const double minionDamage = 18;
  static const double minionAttackRange = 50;
  static const double minionAttackCooldown = 1.1;
  static const double minionRadius = 12;

  static const double heroSpeed = 165;
  static const double heroHp = 900;
  static const double heroDamage = 55;
  static const double heroAttackRange = 135;
  static const double heroAttackCooldown = 0.9;
  static const double heroRadius = 22;
  static const double heroMana = 300;
  static const double heroManaRegen = 12;

  static const double towerHp = 2500;
  static const double towerDamage = 90;
  static const double towerAttackRange = 230;
  static const double towerAttackCooldown = 1.0;
  static const double towerRadius = 32;

  static const double nexusHp = 4500;
  static const double nexusDamage = 120;
  static const double nexusAttackRange = 260;
  static const double nexusAttackCooldown = 1.0;
  static const double nexusRadius = 50;

  static const double respawnDelay = 5.0;

  static const int minionGold = 30;
  static const int minionXp = 40;
  static const int towerGold = 300;
  static const int towerXp = 200;
  static const int heroKillGold = 200;
  static const int heroKillXp = 150;
  static const int nexusGold = 500;
  static const int nexusXp = 300;

  static const int maxLevel = 18;
  static const int xpBase = 100;
  static const int xpGrowth = 60;
  static const double hpPerLevel = 80;
  static const double damagePerLevel = 6;
  static const double manaPerLevel = 30;
  static const double xpRadius = 700;

  static int xpForLevel(int level) => xpBase + (level - 1) * xpGrowth;
}