import 'dart:ui';

class World {
  int _nextId = 0;
  final Set<int> entities = {};
  final Map<int, Map<Type, Object>> _components = {};

  int create() {
    final id = _nextId++;
    entities.add(id);
    return id;
  }

  void destroy(int id) {
    entities.remove(id);
    _components.remove(id);
  }

  void add<T>(int id, T c) {
    final map = _components.putIfAbsent(id, () => <Type, Object>{});
    map[T] = c;
  }

  T? get<T>(int id) => _components[id]?[T] as T?;

  bool has<T>(int id) => _components[id]?.containsKey(T) ?? false;

  void remove<T>(int id) => _components[id]?.remove(T);

  Iterable<int> query(List<Type> types) sync* {
    for (final id in entities.toList()) {
      final comps = _components[id];
      if (comps == null) continue;
      var ok = true;
      for (final t in types) {
        if (!comps.containsKey(t)) { ok = false; break; }
      }
      if (ok) yield id;
    }
  }
}

abstract class System {
  void update(World world, double dt);
}

class GameLoop {
  static const double fixedDt = 1.0 / 60.0;
  static const double maxFrame = 0.25;
  double _acc = 0;

  void tick(double frameDt, void Function(double dt) update) {
    _acc += frameDt.clamp(0.0, maxFrame);
    while (_acc >= fixedDt) {
      update(fixedDt);
      _acc -= fixedDt;
    }
  }
}

class Camera {
  Offset position = Offset.zero;
  double zoom = 0.75;
  Size viewport = Size.zero;

  void apply(Canvas canvas) {
    canvas.save();
    canvas.translate(viewport.width / 2, viewport.height / 2);
    canvas.scale(zoom);
    canvas.translate(-position.dx, -position.dy);
  }

  void restore(Canvas canvas) => canvas.restore();

  Offset screenToWorld(Offset s) {
    final c = Offset(viewport.width / 2, viewport.height / 2);
    return (s - c) / zoom + position;
  }
}

bool circleOverlap(Offset a, double ra, Offset b, double rb) {
  final dx = a.dx - b.dx;
  final dy = a.dy - b.dy;
  final r = ra + rb;
  return dx * dx + dy * dy <= r * r;
}
extension WorldSystems on World {
  static final Map<World, List<System>> _systems = {};

  void addSystem(System s) {
    _systems.putIfAbsent(this, () => []).add(s);
  }

  void update(double dt) {
    final list = _systems[this];
    if (list == null) return;
    for (final s in list) s.update(this, dt);
  }
}

extension WorldFields on World {
  static final Map<World, _Fields> _fields = {};

  _Fields get _f => _fields.putIfAbsent(this, () => _Fields());
  int? get playerHeroId => _f.playerHeroId;
  set playerHeroId(int? v) => _f.playerHeroId = v;
  int? get enemyHeroId => _f.enemyHeroId;
  set enemyHeroId(int? v) => _f.enemyHeroId = v;
  int? get blueTowerId => _f.blueTowerId;
  set blueTowerId(int? v) => _f.blueTowerId = v;
  int? get redTowerId => _f.redTowerId;
  set redTowerId(int? v) => _f.redTowerId = v;
  bool get gameOver => _f.gameOver;
  set gameOver(bool v) => _f.gameOver = v;
  Team? get winnerTeam => _f.winnerTeam;
  set winnerTeam(Team? v) => _f.winnerTeam = v;
}

class _Fields {
  int? playerHeroId;
  int? enemyHeroId;
  int? blueTowerId;
  int? redTowerId;
  bool gameOver = false;
  dynamic winnerTeam;
}