class GameConfig {
  static const double worldWidth = 3200;
  static const double worldHeight = 3200;
  static const double laneY = 1600;
  static const double laneHeight = 140;
  static const List<double> laneYs = [400, 1600, 2800];

  static const double minionSpawnInterval = 7.0;
  static const double minionSpeed = 55;
  static const double minionHp = 180;
  static const double minionDamage = 18;
  static const double minionAttackRange = 45;
  static const double minionAttackCooldown = 1.2;
  static const double minionRadius = 12;

  static const double heroSpeed = 150;
  static const double heroHp = 900;
  static const double heroDamage = 55;
  static const double heroAttackRange = 130;
  static const double heroAttackCooldown = 0.9;
  static const double heroRadius = 22;
  static const double heroMana = 300;
  static const double heroManaRegen = 12;

  static const double towerHp = 2500;
  static const double towerDamage = 90;
  static const double towerAttackRange = 230;
  static const double towerAttackCooldown = 1.0;
  static const double towerRadius = 35;

  static const double respawnDelay = 5.0;

  static const int minionGold = 30;
  static const int minionXp = 40;
  static const int towerGold = 300;
  static const int towerXp = 200;
  static const int heroKillGold = 200;
  static const int heroKillXp = 150;

  static const int maxLevel = 18;
  static const int xpBase = 100;
  static const int xpGrowth = 60;
  static const double hpPerLevel = 80;
  static const double damagePerLevel = 6;
  static const double manaPerLevel = 30;
  static const double xpRadius = 700;

  static const double blueTowerX = 220;
  static const double redTowerX = worldWidth - 220;
  static const double blueBaseX = 200;
  static const double redBaseX = worldWidth - 200;
  static const double blueSpawnX = 360;
  static const double redSpawnX = worldWidth - 360;
  static const double blueMinionX = 320;
  static const double redMinionX = worldWidth - 320;

  static int xpForLevel(int level) => xpBase + (level - 1) * xpGrowth;
}