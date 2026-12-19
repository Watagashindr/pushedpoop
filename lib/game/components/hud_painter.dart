import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/poop_stats.dart';
import '../../models/wind.dart';
import 'text_util.dart';

/// 画面上部の HUD(風・ステータス・距離)とパワーゲージ
class HudPainter {
  const HudPainter._();

  static const double panelHeight = 112;

  static void paint(
    Canvas canvas,
    Size size, {
    required int level,
    required Wind wind,
    required double windSpeedNow,
    required bool gusting,
    required PoopStats stats,
    required double targetDistance,
    double? flightDistance,
  }) {
    final w = size.width;
    final panel = RRect.fromRectAndRadius(
      Rect.fromLTWH(8, 8, w - 16, panelHeight),
      const Radius.circular(14),
    );
    canvas.drawRRect(
      panel,
      Paint()..color = Colors.black.withValues(alpha: 0.45),
    );

    // --- 風: 矢印(上が的の方向=追い風)と風速 -----------------------------
    const c = Offset(52, 50);
    const r = 30.0;
    canvas.drawCircle(
      c,
      r,
      Paint()..color = Colors.white.withValues(alpha: 0.12),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white54,
    );
    drawText(
      canvas,
      '的',
      c.translate(0, -r - 1),
      fontSize: 9,
      anchor: const Offset(0.5, 1),
      color: Colors.white70,
    );
    if (wind.speed > 0.01) {
      // 画面上では z(奥)が「上」なので、風ベクトル (sinθ, cosθ) → 画面 (sinθ, -cosθ)
      final d = Offset(math.sin(wind.direction), -math.cos(wind.direction));
      final arrowLen = r * (0.45 + 0.5 * (wind.speed / 10).clamp(0.0, 1.0));
      final from = c - d * arrowLen;
      final to = c + d * arrowLen;
      final color = gusting ? Colors.redAccent : const Color(0xFF7FDBFF);
      final p = Paint()
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = color;
      canvas.drawLine(from, to, p);
      final side = Offset(-d.dy, d.dx);
      canvas.drawPath(
        Path()..addPolygon([
          to + d * 6,
          to - d * 6 + side * 7,
          to - d * 6 - side * 7,
        ], true),
        Paint()..color = color,
      );
    }
    drawText(
      canvas,
      '風 ${windSpeedNow.toStringAsFixed(1)} m/s',
      c.translate(0, r + 6),
      fontSize: 12,
      anchor: const Offset(0.5, 0),
      color: gusting ? Colors.redAccent : Colors.white,
    );
    if (gusting) {
      drawText(
        canvas,
        '突風!',
        c.translate(0, r + 22),
        fontSize: 12,
        anchor: const Offset(0.5, 0),
        color: Colors.redAccent,
      );
    }

    // --- ステータス4種: バー+数値 -------------------------------------------
    const left = 100.0;
    final barLeft = left + 40;
    final barRight = w - 16 - 34;
    final rows = [
      ('硬さ', stats.hardness, const Color(0xFFC08040)),
      ('大きさ', stats.size, const Color(0xFFF5A623)),
      ('重さ', stats.weight, const Color(0xFF8FA3B8)),
      ('形', stats.shape, const Color(0xFFB57EDC)),
    ];
    for (var i = 0; i < rows.length; i++) {
      final (label, value, color) = rows[i];
      final y = 20.0 + i * 22;
      drawText(
        canvas,
        label,
        Offset(left, y),
        fontSize: 12,
        anchor: const Offset(0, 0.5),
      );
      final bg = RRect.fromLTRBR(
        barLeft,
        y - 5,
        barRight,
        y + 5,
        const Radius.circular(5),
      );
      canvas.drawRRect(bg, Paint()..color = Colors.white24);
      final fg = RRect.fromLTRBR(
        barLeft,
        y - 5,
        barLeft + (barRight - barLeft) * value,
        y + 5,
        const Radius.circular(5),
      );
      canvas.drawRRect(fg, Paint()..color = color);
      drawText(
        canvas,
        '${(value * 100).round()}',
        Offset(w - 18, y),
        fontSize: 12,
        anchor: const Offset(1, 0.5),
      );
    }

    // --- 距離 ---------------------------------------------------------------
    final info = flightDistance == null
        ? 'Lv.$level   的まで ${targetDistance.toStringAsFixed(0)} m'
        : 'Lv.$level   的まで ${targetDistance.toStringAsFixed(0)} m   飛距離 ${flightDistance.toStringAsFixed(1)} m';
    drawText(
      canvas,
      info,
      Offset(left, 8 + panelHeight - 14),
      fontSize: 12,
      anchor: const Offset(0, 0.5),
      color: const Color(0xFFFFE08A),
    );
  }

  /// 縦のパワーゲージ
  static void paintGauge(Canvas canvas, Size size, double value) {
    final rect = Rect.fromLTWH(
      size.width - 50,
      size.height * 0.40,
      28,
      size.height * 0.38,
    );
    final rr = RRect.fromRectAndRadius(rect, const Radius.circular(10));
    canvas.drawRRect(
      rr.inflate(3),
      Paint()..color = Colors.black.withValues(alpha: 0.5),
    );
    canvas.drawRRect(rr, Paint()..color = Colors.white24);

    // 下から value の割合だけ塗る(緑→黄→赤のグラデーション)
    final filled = Rect.fromLTRB(
      rect.left,
      rect.bottom - rect.height * value,
      rect.right,
      rect.bottom,
    );
    canvas.save();
    canvas.clipRRect(rr);
    canvas.drawRect(
      filled,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Color(0xFF4CD964), Color(0xFFFFCC00), Color(0xFFFF3B30)],
        ).createShader(rect),
    );
    canvas.restore();
    // 現在値の線
    final y = rect.bottom - rect.height * value;
    canvas.drawLine(
      Offset(rect.left - 6, y),
      Offset(rect.right + 6, y),
      Paint()
        ..strokeWidth = 3
        ..color = Colors.white,
    );
    drawText(
      canvas,
      'POWER',
      rect.topCenter.translate(0, -24),
      fontSize: 11,
      anchor: const Offset(0.5, 1),
    );
    drawText(
      canvas,
      '${(value * 100).round()}%',
      rect.topCenter.translate(0, -6),
      fontSize: 15,
      anchor: const Offset(0.5, 1),
      strokeColor: Colors.black54,
    );
  }

  /// 画面下の操作説明
  static void paintHint(Canvas canvas, Size size, String text) {
    drawText(
      canvas,
      text,
      Offset(size.width / 2, size.height * 0.95),
      fontSize: 17,
      anchor: const Offset(0.5, 0.5),
      strokeColor: Colors.black87,
      strokeWidth: 4,
    );
  }
}
