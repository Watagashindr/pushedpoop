import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'text_util.dart';

/// 命中時の「べちゃっ」・画面フラッシュ・大きな文字などの演出
class EffectsPainter {
  const EffectsPainter._();

  /// 命中箇所の「べちゃっ」。[center] 画面座標、[radius] 基準の大きさ [px]、
  /// [t] 命中からの経過秒数
  static void paintSplat(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double t,
    int seed,
  ) {
    // 最初の0.15秒でぱっと広がる
    final grow = Curves.easeOutBack.transform((t / 0.15).clamp(0.0, 1.0));
    final r = radius * grow;
    if (r < 0.5) return;
    final rng = math.Random(seed);
    final paint = Paint()..color = color;

    // 本体: でこぼこの円
    const n = 12;
    final path = Path();
    for (var i = 0; i <= n; i++) {
      final a = i / n * math.pi * 2;
      final k = 0.75 + rng.nextDouble() * 0.45;
      final p = center + Offset(math.cos(a), math.sin(a)) * r * k;
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);

    // 飛び散ったしぶき
    for (var i = 0; i < 9; i++) {
      final a = rng.nextDouble() * math.pi * 2;
      final dist = r * (1.2 + rng.nextDouble() * 0.9) * (0.6 + 0.4 * grow);
      canvas.drawCircle(
        center + Offset(math.cos(a), math.sin(a)) * dist,
        r * (0.1 + rng.nextDouble() * 0.15),
        paint,
      );
    }
    // 垂れ(時間とともに伸びる)
    final drip = (t * 0.6).clamp(0.0, 1.0) * r;
    for (final dx in [-0.4, 0.15, 0.5]) {
      final x = center.dx + dx * r;
      canvas.drawLine(
        Offset(x, center.dy),
        Offset(x, center.dy + r * 0.7 + drip),
        paint
          ..strokeWidth = r * 0.16
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  /// 「べちゃっ!」の文字(命中箇所の上にポップ)
  static void paintSplatText(Canvas canvas, Offset at, double t) {
    if (t > 1.6) return;
    final pop = Curves.elasticOut.transform((t / 0.5).clamp(0.0, 1.0));
    final alpha = t < 1.2 ? 1.0 : (1.6 - t) / 0.4;
    drawText(
      canvas,
      'べちゃっ!',
      at.translate(0, -30 - 20 * pop),
      fontSize: 18 + 8 * pop,
      anchor: const Offset(0.5, 1),
      color: const Color(0xFFFFF3C4).withValues(alpha: alpha),
      strokeColor: const Color(0xFF5A3417).withValues(alpha: alpha),
      strokeWidth: 5,
    );
  }

  /// 画面全体のフラッシュ
  static void paintFlash(Canvas canvas, Size size, Color color, double alpha) {
    if (alpha <= 0) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = color.withValues(alpha: alpha.clamp(0.0, 1.0)),
    );
  }

  /// 「HEADSHOT!!」などの大きな文字。[t] 表示開始からの秒数
  static void paintBigText(
    Canvas canvas,
    Size size,
    String text,
    double t, {
    required bool gold,
  }) {
    final pop = Curves.elasticOut.transform((t / 0.6).clamp(0.0, 1.0));
    final base = gold ? size.width * 0.15 : size.width * 0.12;
    final fontSize = base * (0.4 + 0.6 * pop);
    final center = Offset(size.width / 2, size.height * 0.33);

    Paint? fg;
    if (gold) {
      final rect = Rect.fromCenter(
        center: center,
        width: size.width,
        height: fontSize * 1.4,
      );
      fg = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF6A8), Color(0xFFFFC400), Color(0xFFB8860B)],
        ).createShader(rect);
    }
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(gold ? math.sin(t * 10) * 0.04 : 0);
    drawText(
      canvas,
      text,
      Offset.zero,
      fontSize: fontSize,
      fontWeight: FontWeight.w900,
      anchor: const Offset(0.5, 0.5),
      color: Colors.white,
      foreground: fg,
      strokeColor: gold ? const Color(0xFF7A3E00) : Colors.black87,
      strokeWidth: fontSize * 0.12,
    );
    canvas.restore();
  }
}
