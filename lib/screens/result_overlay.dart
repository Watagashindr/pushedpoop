import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/pushed_poop_game.dart';
import '../models/score.dart';

/// リザルト(ゲーム画面の上に重ねて表示)
class ResultOverlay extends StatelessWidget {
  const ResultOverlay({super.key, required this.game, required this.onHome});

  final PushedPoopGame game;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    final outcome = game.outcome!;
    final isHead = outcome.type == HitType.head;
    return Material(
      color: Colors.black.withValues(alpha: isHead ? 0.75 : 0.6),
      child: Stack(
        children: [
          if (isHead) const Positioned.fill(child: _GoldRays()),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Column(
                children: [
                  const Spacer(),
                  if (isHead)
                    _HeadshotScore(score: game.score)
                  else
                    _NormalScore(game: game, outcome: outcome),
                  const Spacer(),
                  _Buttons(onRetry: game.retry, onHome: onHome),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Buttons extends StatelessWidget {
  const _Buttons({required this.onRetry, required this.onHome});

  final VoidCallback onRetry;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.replay),
            label: const Text('もう一回'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              textStyle: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onHome,
            icon: const Icon(Icons.home),
            label: const Text('ホームへ'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white70, width: 2),
              minimumSize: const Size.fromHeight(56),
              textStyle: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// ハズレ・胴体命中のスコア表示
class _NormalScore extends StatelessWidget {
  const _NormalScore({required this.game, required this.outcome});

  final PushedPoopGame game;
  final ThrowOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final isHit = outcome.type == HitType.body;
    final detail = isHit
        ? '命中した高さ ${outcome.hitY.toStringAsFixed(2)} m(頭に近いほど高得点)'
        : '的の足元まで ${outcome.missDistance.toStringAsFixed(1)} m';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          isHit ? '的に命中!' : 'ハズレ…',
          style: TextStyle(
            fontSize: 40,
            fontWeight: FontWeight.w900,
            color: isHit ? const Color(0xFFFF8A65) : Colors.white70,
          ),
        ),
        const SizedBox(height: 16),
        _CountUp(
          score: game.score,
          duration: const Duration(milliseconds: 900),
          style: const TextStyle(
            fontSize: 64,
            fontWeight: FontWeight.w900,
            color: Colors.white,
          ),
        ),
        const Text('点', style: TextStyle(fontSize: 20, color: Colors.white70)),
        const SizedBox(height: 16),
        Text(detail, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 4),
        Text(
          'Lv.${game.level}  パワー ${(game.power * 100).round()}%  方向 ${(game.aimAngle * 180 / math.pi).round()}°',
          style: const TextStyle(color: Colors.white54, fontSize: 12),
        ),
      ],
    );
  }
}

/// スコアのカウントアップ
class _CountUp extends StatelessWidget {
  const _CountUp({
    required this.score,
    required this.duration,
    required this.style,
  });

  final int score;
  final Duration duration;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: score.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(formatScore(v.round()), style: style),
    );
  }
}

/// ヘッドショットの派手なスコア表示:
/// 揺れ+金色フラッシュ+画面いっぱいの「530,000」カウントアップ
class _HeadshotScore extends StatefulWidget {
  const _HeadshotScore({required this.score});

  final int score;

  @override
  State<_HeadshotScore> createState() => _HeadshotScoreState();
}

class _HeadshotScoreState extends State<_HeadshotScore>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static const _gold = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFF7B0), Color(0xFFFFD000), Color(0xFFE09B00)],
  );

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        // 0〜0.65 でカウントアップ、止まった瞬間にドンと拡大
        final count = Curves.easeOutCubic.transform((t / 0.65).clamp(0.0, 1.0));
        final value = (widget.score * count).round();
        final landed = t >= 0.65;
        final bump = landed ? 1 + 0.25 * math.exp(-(t - 0.65) * 18) : 1.0;
        // 揺れ: 最初と、カウントが止まった瞬間に強く
        final shakeAmp =
            10 * math.exp(-t * 6) +
            (landed ? 14 * math.exp(-(t - 0.65) * 10) : 0);
        final shake = Offset(
          math.sin(t * 160) * shakeAmp,
          math.cos(t * 130) * shakeAmp,
        );
        final flash = landed ? (1 - (t - 0.65) * 5).clamp(0.0, 1.0) * 0.6 : 0.0;

        return Transform.translate(
          offset: shake,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Transform.scale(
                    scale: 1 + 0.06 * math.sin(t * 30),
                    child: _goldText('HEADSHOT!!', 56),
                  ),
                  const SizedBox(height: 8),
                  Transform.scale(
                    scale: bump,
                    child: SizedBox(
                      width: double.infinity,
                      child: FittedBox(
                        fit: BoxFit.fitWidth,
                        child: _goldText(formatScore(value), 200),
                      ),
                    ),
                  ),
                  _goldText('点', 36),
                  const SizedBox(height: 8),
                  const Text(
                    '顔面にクリーンヒット!',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              if (flash > 0)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ColoredBox(
                      color: const Color(0xFFFFF3A0).withValues(alpha: flash),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _goldText(String text, double size) {
    final base = TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w900,
      height: 1.05,
    );
    return Stack(
      children: [
        // 縁取り
        Text(
          text,
          style: base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = size * 0.1
              ..color = const Color(0xFF6B3500),
          ),
        ),
        // 金色のグラデーション
        ShaderMask(
          shaderCallback: (r) => _gold.createShader(r),
          blendMode: BlendMode.srcIn,
          child: Text(text, style: base.copyWith(color: Colors.white)),
        ),
      ],
    );
  }
}

/// 背景でゆっくり回る金色の放射線
class _GoldRays extends StatefulWidget {
  const _GoldRays();

  @override
  State<_GoldRays> createState() => _GoldRaysState();
}

class _GoldRaysState extends State<_GoldRays>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) =>
          CustomPaint(painter: _RaysPainter(_c.value * math.pi * 2)),
    );
  }
}

class _RaysPainter extends CustomPainter {
  _RaysPainter(this.angle);

  final double angle;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.42);
    final r = size.longestSide;
    const n = 16;
    final paint = Paint()
      ..color = const Color(0xFFFFC400).withValues(alpha: 0.18);
    for (var i = 0; i < n; i++) {
      final a = angle + i / n * math.pi * 2;
      const w = math.pi / n * 0.6;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..lineTo(c.dx + math.cos(a - w) * r, c.dy + math.sin(a - w) * r)
          ..lineTo(c.dx + math.cos(a + w) * r, c.dy + math.sin(a + w) * r)
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.angle != angle;
}
