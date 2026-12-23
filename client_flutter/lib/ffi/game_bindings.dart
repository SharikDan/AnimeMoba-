import 'dart:ffi';
import 'dart:io' show Platform;

typedef CalculateDamageC = Int32 Function(Int32, Int32);
typedef CalculateDamageDart = int Function(int, int);
typedef InitGameC = Void Function();
typedef InitGameDart = void Function();

class GameBindings {
  static final GameBindings instance = GameBindings._();
  GameBindings._();
  late final DynamicLibrary _lib;
  late final CalculateDamageDart calculateDamage;
  late final InitGameDart initGame;
  
  void _loadLibrary() {
    if (Platform.isWindows) {
      _lib = DynamicLibrary.open('anime_moba_core.dll');
    } else if (Platform.isAndroid) {
      _lib = DynamicLibrary.open('libanime_moba_core.so');
    } else {
      throw UnsupportedError('Platform not supported');
    }
    calculateDamage = _lib.lookup<NativeFunction<CalculateDamageC>>('calculate_damage').asFunction();
    initGame = _lib.lookup<NativeFunction<InitGameC>>('init_game').asFunction();
  }
  
  int testDamage(int baseDmg, int armor) {
    try { return calculateDamage(baseDmg, armor); } 
    catch (e) { _loadLibrary(); return calculateDamage(baseDmg, armor); }
  }
}