import 'package:flutter/material.dart';
import '../ffi/game_bindings.dart';

class MainMenu extends StatelessWidget {
  const MainMenu({Key? key}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    final bindings = GameBindings.instance;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1a0033), Color(0xFF330066)]),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('ANIME MOBA', style: TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.redAccent)),
              const SizedBox(height: 40),
              ElevatedButton(
                onPressed: () {
                  final dmg = bindings.testDamage(100, 50);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('C++ Test: Damage 100 vs 50 armor = $dmg')));
                },
                child: const Text('TEST C++ CORE'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}