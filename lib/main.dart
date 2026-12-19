import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 画面は縦向き固定
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const PushedPoopApp());
}

class PushedPoopApp extends StatelessWidget {
  const PushedPoopApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'pushedpoop',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF8B5A2B)),
      ),
      home: const HomeScreen(),
    );
  }
}
