import 'package:flutter/material.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Anime MOBA',
      theme: ThemeData(primarySwatch: Colors.red, brightness: Brightness.dark),
      home: Scaffold(
        appBar: AppBar(title: const Text('Anime MOBA')),
        body: const Center(
          child: Text(
            '🔥 Привет, SharikDan! Игра успешно собрана!', 
            style: TextStyle(fontSize: 24, color: Colors.white),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
