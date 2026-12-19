import 'dart:typed_data';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../game/pushed_poop_game.dart';
import 'result_overlay.dart';

/// ゲーム画面。Flame のゲームと、リザルトのオーバーレイを載せる
class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.level, this.faceBytes});

  final int level;
  final Uint8List? faceBytes;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  // build のたびに作り直さないよう State に持つ
  late final PushedPoopGame _game = PushedPoopGame(
    level: widget.level,
    faceBytes: widget.faceBytes,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: GameWidget<PushedPoopGame>(
          game: _game,
          overlayBuilderMap: {
            PushedPoopGame.resultOverlay: (context, game) => ResultOverlay(
              game: game,
              onHome: () => Navigator.of(context).pop(),
            ),
          },
        ),
      ),
    );
  }
}
