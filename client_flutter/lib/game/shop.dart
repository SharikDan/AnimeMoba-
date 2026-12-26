import '../engine.dart';
import 'components.dart';

class ItemDef {
  final String id;
  final String name;
  final int cost;
  final double bonusDamage;
  final double bonusHp;
  final double bonusMana;
  final double bonusSpeed;

  const ItemDef({
    required this.id,
    required this.name,
    required this.cost,
    this.bonusDamage = 0,
    this.bonusHp = 0,
    this.bonusMana = 0,
    this.bonusSpeed = 0,
  });
}

final List<ItemDef> shopItems = [
  const ItemDef(id: 'sword',  name: '\u041C\u0435\u0447',     cost: 300, bonusDamage: 15),
  const ItemDef(id: 'shield', name: '\u0429\u0438\u0442',     cost: 350, bonusHp: 200),
  const ItemDef(id: 'boots',  name: '\u0421\u0430\u043F\u043E\u0433\u0438', cost: 250, bonusSpeed: 20),
  const ItemDef(id: 'staff',  name: '\u041F\u043E\u0441\u043E\u0445', cost: 400, bonusDamage: 10, bonusMana: 100),
];

class Shop {
  static ItemDef? findById(String id) {
    for (final it in shopItems) {
      if (it.id == id) return it;
    }
    return null;
  }

  static bool buy(World world, int heroId, ItemDef item) {
    if (!world.has<HeroTag>(heroId)) return false;
    if (!world.has<Inventory>(heroId)) return false;
    final tag = world.get<HeroTag>(heroId)!;
    if (tag.gold < item.cost) return false;
    tag.gold -= item.cost;

    world.get<Inventory>(heroId)!.itemIds.add(item.id);

    if (item.bonusDamage > 0) {
      final atk = world.get<Attack>(heroId);
      if (atk != null) atk.damage += item.bonusDamage;
    }
    if (item.bonusHp > 0) {
      final h = world.get<Health>(heroId);
      if (h != null) {
        h.max += item.bonusHp;
        h.current = (h.current + item.bonusHp).clamp(0.0, h.max);
      }
    }
    if (item.bonusMana > 0) {
      final m = world.get<Mana>(heroId);
      if (m != null) {
        m.max += item.bonusMana;
        m.current = (m.current + item.bonusMana).clamp(0.0, m.max);
      }
    }
    if (item.bonusSpeed > 0) {
      final ms = world.get<MoveSpeed>(heroId);
      if (ms != null) {
        world.remove<MoveSpeed>(heroId);
        world.add<MoveSpeed>(heroId, MoveSpeed(ms.value + item.bonusSpeed));
      }
    }
    return true;
  }
}