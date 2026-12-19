import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/poop_stats.dart';

/// うんこの見た目を描く。
///
/// 画像に差し替えたいときは [paint] の中身を drawImageRect に置き換えればよい
/// (中心 [center]・半径 [radius] の円に収まるように描く約束)。
///
/// ステータスと見た目の対応:
///   形   : 0付近=定番の渦巻き(3段重ね) / 1に近いほど いびつ・細長い塊
///   大きさ: 呼び出し側が [radius] で反映する
///   硬さ : 柔らかい=明るい茶色+ツヤ / 硬い=濃い茶色+ひび割れ
class PoopPainter {
  const PoopPainter._();

  static const Color _soft = Color(0xFFB97A3C);
  static const Color _hard = Color(0xFF5A3417);

  /// 硬さから本体の色を決める
  static Color bodyColor(double hardness) =>
      Color.lerp(_soft, _hard, hardness)!;

  /// [rotation] 回転 [rad]、[squash] 0〜1(1で地面にべちゃっと潰れた形)
  static void paint(
    Canvas canvas,
    Offset center,
    double radius,
    PoopStats stats, {
    double rotation = 0,
    double squash = 0,
  }) {
    if (radius < 0.5) return;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    // 潰れ: 横に広く、縦に低く
    canvas.scale(radius * (1 + squash * 0.7), radius * (1 - squash * 0.6));

    final color = bodyColor(stats.hardness);
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.07
      ..color = Color.lerp(color, Colors.black, 0.45)!;
    final fill = Paint()..color = color;

    if (stats.shape < 0.5) {
      _paintSwirl(canvas, stats, fill, outline, color);
    } else {
      _paintLump(canvas, stats, fill, outline, color);
    }

    // 柔らかい → ツヤ(白いハイライト)
    final gloss = (1 - stats.hardness) * 0.6;
    if (gloss > 0.02) {
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(-0.32, -0.05),
          width: 0.35,
          height: 0.18,
        ),
        Paint()..color = Colors.white.withValues(alpha: gloss),
      );
      canvas.drawCircle(
        const Offset(-0.05, -0.42),
        0.07,
        Paint()..color = Colors.white.withValues(alpha: gloss * 0.8),
      );
    }

    // 硬い → ひび割れ
    final crack = ((stats.hardness - 0.45) / 0.55).clamp(0.0, 1.0);
    if (crack > 0) {
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.05
        ..strokeCap = StrokeCap.round
        ..color = Colors.black.withValues(alpha: 0.55 * crack);
      canvas.drawPath(
        Path()
          ..moveTo(-0.6, 0.35)
          ..lineTo(-0.4, 0.25)
          ..lineTo(-0.3, 0.38)
          ..lineTo(-0.1, 0.3),
        p,
      );
      canvas.drawPath(
        Path()
          ..moveTo(0.2, -0.05)
          ..lineTo(0.35, 0.05)
          ..lineTo(0.3, 0.18),
        p,
      );
      canvas.drawPath(
        Path()
          ..moveTo(0.45, 0.45)
          ..lineTo(0.6, 0.35),
        p,
      );
    }
    canvas.restore();
  }

  /// 渦巻き型(3段重ね)。shape が 0→0.5 に近づくほど段がずれて崩れる
  static void _paintSwirl(
    Canvas canvas,
    PoopStats s,
    Paint fill,
    Paint outline,
    Color color,
  ) {
    final d = (s.shape * 2).clamp(0.0, 1.0); // 崩れ具合
    final ph = s.wobblePhase;
    // 段ごとの横ずれ
    double off(int i) => math.sin(ph + i * 2.1) * 0.18 * d;

    final highlight = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.06
      ..strokeCap = StrokeCap.round
      ..color = Color.lerp(color, Colors.white, 0.3)!;

    final tiers = <Rect>[
      Rect.fromCenter(center: Offset(off(0), 0.5), width: 2.0, height: 0.85),
      Rect.fromCenter(center: Offset(off(1), 0.08), width: 1.5, height: 0.72),
      Rect.fromCenter(center: Offset(off(2), -0.3), width: 1.0, height: 0.58),
    ];
    for (final r in tiers) {
      canvas.drawOval(r, fill);
      canvas.drawOval(r, outline);
      // 段の上側に明るい線を入れて立体感を出す
      canvas.drawArc(
        r.deflate(0.08),
        math.pi * 1.15,
        math.pi * 0.5,
        false,
        highlight,
      );
    }
    // てっぺんのとんがり
    final tx = off(3);
    final tip = Path()
      ..moveTo(-0.22 + tx, -0.45)
      ..quadraticBezierTo(0.0 + tx, -0.62, 0.12 + tx + 0.2 * d, -0.95)
      ..quadraticBezierTo(0.25 + tx, -0.6, 0.22 + tx, -0.45)
      ..close();
    canvas.drawPath(tip, fill);
    canvas.drawPath(tip, outline);
  }

  /// いびつな塊。shape が 0.5→1 に近づくほど細長く、でこぼこになる
  static void _paintLump(
    Canvas canvas,
    PoopStats s,
    Paint fill,
    Paint outline,
    Color color,
  ) {
    final e = ((s.shape - 0.5) * 2).clamp(0.0, 1.0);
    final rx = 1.0 + 0.3 * e;
    final ry = 0.7 - 0.2 * e;
    final bump = 0.1 + 0.18 * e;
    const n = 14;
    final pts = <Offset>[];
    for (var i = 0; i < n; i++) {
      final a = i / n * math.pi * 2;
      final k =
          1 +
          bump *
              (math.sin(a * 3 + s.wobblePhase) * 0.6 +
                  math.sin(a * 5 + s.wobblePhase * 2) * 0.4);
      pts.add(Offset(math.cos(a) * rx * k, math.sin(a) * ry * k + 0.15));
    }
    // 頂点どうしの中点を通る2次ベジェ曲線でなめらかにつなぐ
    final path = Path();
    Offset mid(int i) => (pts[i % n] + pts[(i + 1) % n]) / 2;
    path.moveTo(mid(0).dx, mid(0).dy);
    for (var i = 1; i <= n; i++) {
      final c = pts[i % n];
      final m = mid(i);
      path.quadraticBezierTo(c.dx, c.dy, m.dx, m.dy);
    }
    path.close();
    canvas.drawPath(path, fill);
    canvas.drawPath(path, outline);
    // くびれ線(塊感)
    canvas.drawArc(
      Rect.fromCenter(center: Offset(-0.25 * rx, 0.1), width: 0.7, height: 0.9),
      -0.8,
      1.6,
      false,
      outline,
    );
  }

  /// 地面の影(高さ [height] m が高いほど薄く小さく)
  static void paintShadow(
    Canvas canvas,
    Offset groundPoint,
    double radiusPx,
    double height,
  ) {
    final k = 1 / (1 + height * 0.35);
    final w = radiusPx * 2.2 * (0.6 + 0.4 * k);
    canvas.drawOval(
      Rect.fromCenter(center: groundPoint, width: w, height: w * 0.3),
      Paint()..color = Colors.black.withValues(alpha: 0.35 * k),
    );
  }
}
