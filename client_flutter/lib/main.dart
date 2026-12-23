import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'ffi/game_bindings.dart';
import 'screens/main_menu.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive);
  GameBindings.instance.initGame();
  runApp(const AnimeMobaApp());
}

class AnimeMobaApp extends StatelessWidget {
  const AnimeMobaApp({Key? key}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Anime MOBA',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.red, brightness: Brightness.dark),
      home: const MainMenu(),
    );
  }
}