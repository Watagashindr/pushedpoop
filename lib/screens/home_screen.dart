import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../config/difficulty_config.dart';
import '../game/components/poop_painter.dart';
import '../game/components/target_painter.dart';
import '../models/poop_stats.dart';
import '../services/face_image_store.dart';
import 'game_screen.dart';

/// ホーム画面: タイトル・難易度選択・スタート・顔画像アップロード
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _level = 1;
  Uint8List? _face;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    FaceImageStore.load().then((bytes) {
      if (mounted) setState(() => _face = bytes);
    });
  }

  Future<void> _pickFace() async {
    setState(() => _busy = true);
    try {
      final bytes = await FaceImageStore.pickAndSave();
      if (bytes != null && mounted) setState(() => _face = bytes);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('画像を読み込めませんでした: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _clearFace() async {
    await FaceImageStore.delete();
    if (mounted) setState(() => _face = null);
  }

  void _start() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(level: _level, faceBytes: _face),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = difficultyFor(_level);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF7EC8F0), Color(0xFFDDF2FB), Color(0xFF7CC75B)],
            stops: [0, 0.55, 1],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: Column(
                children: [
                  const SizedBox(
                    width: 120,
                    height: 120,
                    child: CustomPaint(painter: _PoopIconPainter()),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'pushedpoop',
                    style: TextStyle(
                      fontSize: 44,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF5A3417),
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 28),

                  // --- 難易度 ---
                  const Text(
                    '難易度',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<int>(
                    segments: [
                      for (var lv = 1; lv <= 5; lv++)
                        ButtonSegment(value: lv, label: Text('$lv')),
                    ],
                    selected: {_level},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) => setState(() => _level = s.first),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '的まで ${config.distance.toStringAsFixed(0)} m / 風 最大 ${config.maxWindSpeed.toStringAsFixed(1)} m/s'
                    '${config.hasGust ? ' + 突風' : ''}',
                    style: const TextStyle(color: Colors.black54),
                  ),
                  const SizedBox(height: 24),

                  // --- スタート ---
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _start,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF8B5A2B),
                        minimumSize: const Size.fromHeight(64),
                        textStyle: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      child: const Text('スタート'),
                    ),
                  ),
                  const SizedBox(height: 28),

                  // --- 的の顔画像 ---
                  _FacePreview(face: _face),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _pickFace,
                      icon: const Icon(Icons.photo_library),
                      label: const Text('的の顔画像をアップロード'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        backgroundColor: Colors.white70,
                      ),
                    ),
                  ),
                  if (_face != null)
                    TextButton(
                      onPressed: _busy ? null : _clearFace,
                      child: const Text('デフォルトの顔に戻す'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 選択済みの顔画像を丸く切り抜いたプレビュー(未設定ならデフォルトの顔)
class _FacePreview extends StatelessWidget {
  const _FacePreview({required this.face});

  final Uint8List? face;

  @override
  Widget build(BuildContext context) {
    const size = 96.0;
    final f = face;
    return Column(
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8)],
          ),
          child: ClipOval(
            child: f != null
                ? Image.memory(f, fit: BoxFit.cover, gaplessPlayback: true)
                : const CustomPaint(painter: _DefaultFacePainter()),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          f != null ? '的の顔(設定済み)' : '的の顔(未設定: デフォルト)',
          style: const TextStyle(fontSize: 12, color: Colors.black54),
        ),
      ],
    );
  }
}

class _DefaultFacePainter extends CustomPainter {
  const _DefaultFacePainter();

  @override
  void paint(Canvas canvas, Size size) {
    TargetPainter.paintDefaultFace(
      canvas,
      size.center(Offset.zero),
      size.shortestSide / 2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// タイトルのうんこアイコン(ゲームと同じ描画処理を使う)
class _PoopIconPainter extends CustomPainter {
  const _PoopIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    PoopPainter.paint(
      canvas,
      size.center(Offset.zero),
      size.shortestSide * 0.42,
      const PoopStats(hardness: 0.55, size: 0.5, weight: 0.5, shape: 0),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
