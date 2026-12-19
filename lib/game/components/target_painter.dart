import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../config/physics_constants.dart';
import '../projection.dart';
import '../vec3.dart';

/// 的キャラクター(人型)を描く。
///
/// 足元をワールド座標 (0, 0, targetZ) に置き、その奥行きの「1mあたりのピクセル数」で
/// 拡大して、メートル単位の座標で体を描いている。
/// 体の寸法は physics_constants.dart の当たり判定(kBodyTop など)と揃えてある。
class TargetPainter {
  const TargetPainter._();

  static const Color _skin = Color(0xFFF2C79B);
  static const Color _shirt = Color(0xFFE2463A);
  static const Color _pants = Color(0xFF2F4A6B);

  /// [recoil] のけぞり角 [rad](+で時計回り)、[hitReaction] 0〜1(命中後のリアクションの強さ)
  static void paint(
    Canvas canvas,
    Camera3D cam,
    double targetZ, {
    ui.Image? face,
    double recoil = 0,
    double hitReaction = 0,
  }) {
    final feet = cam.project(Vec3(0, 0, targetZ));
    if (feet == null) return;
    final s = cam.scaleAt(targetZ); // 1m あたりのピクセル数

    // 足元の影(体を回転させる前に描く)
    canvas.drawOval(
      Rect.fromCenter(center: feet, width: 0.8 * s, height: 0.18 * s),
      Paint()..color = Colors.black.withValues(alpha: 0.3),
    );

    canvas.save();
    canvas.translate(feet.dx, feet.dy);
    canvas.rotate(recoil);
    canvas.scale(s, s);
    // ここから先は「メートル単位・足元が原点・上が -y」の座標系

    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.025
      ..color = Colors.black54;

    // 脚
    for (final x in [-0.2, 0.04]) {
      final leg = Rect.fromLTWH(x, -0.85, 0.16, 0.85);
      canvas.drawRect(leg, Paint()..color = _pants);
      canvas.drawRect(leg, outline);
      // 靴
      canvas.drawOval(
        Rect.fromLTWH(x - 0.02, -0.06, 0.2, 0.08),
        Paint()..color = const Color(0xFF222222),
      );
    }

    // 腕(命中するとバンザイしてのけぞる)
    final armPaint = Paint()
      ..strokeWidth = 0.11
      ..strokeCap = StrokeCap.round
      ..color = _skin;
    for (final side in [-1.0, 1.0]) {
      final shoulder = Offset(side * 0.24, -1.38);
      final rest = Offset(side * 0.36, -0.82);
      final up = Offset(side * 0.55, -1.85);
      final hand = Offset.lerp(rest, up, hitReaction)!;
      canvas.drawLine(shoulder, hand, armPaint);
    }

    // 胴体
    final torso = RRect.fromRectAndRadius(
      Rect.fromLTRB(-kBodyHalfWidth, -kBodyTop, kBodyHalfWidth, -0.78),
      const Radius.circular(0.08),
    );
    canvas.drawRRect(torso, Paint()..color = _shirt);
    canvas.drawRRect(torso, outline);

    // 首
    canvas.drawRect(
      const Rect.fromLTWH(-0.06, -kBodyTop - 0.06, 0.12, 0.1),
      Paint()..color = _skin,
    );

    // 頭(当たり判定の球と同じ位置・大きさ)
    const headCenter = Offset(0, -kHeadCenterY);
    if (face != null) {
      paintImageFace(canvas, headCenter, kHeadRadius, face);
    } else {
      paintDefaultFace(
        canvas,
        headCenter,
        kHeadRadius,
        dazed: hitReaction > 0.3,
      );
    }
    canvas.restore();
  }

  /// アップロード画像を円形に切り抜いて描く(中央の正方形を使う)
  static void paintImageFace(
    Canvas canvas,
    Offset center,
    double radius,
    ui.Image image,
  ) {
    final w = image.width.toDouble();
    final h = image.height.toDouble();
    final side = math.min(w, h);
    final src = Rect.fromLTWH((w - side) / 2, (h - side) / 2, side, side);
    final dst = Rect.fromCircle(center: center, radius: radius);

    canvas.save();
    canvas.clipPath(Path()..addOval(dst));
    canvas.drawImageRect(
      image,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.08
        ..color = Colors.white,
    );
  }

  /// 画像が未設定のときのデフォルトの顔
  static void paintDefaultFace(
    Canvas canvas,
    Offset center,
    double radius, {
    bool dazed = false,
  }) {
    final r = radius;
    canvas.drawCircle(center, r, Paint()..color = _skin);
    // 髪
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r),
      math.pi * 1.05,
      math.pi * 0.9,
      true,
      Paint()..color = const Color(0xFF3B2A1E),
    );
    final ink = Paint()
      ..color = const Color(0xFF222222)
      ..strokeWidth = r * 0.09
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final eyeY = center.dy + r * 0.05;
    for (final side in [-1.0, 1.0]) {
      final e = Offset(center.dx + side * r * 0.38, eyeY);
      if (dazed) {
        // × の目
        final d = r * 0.13;
        canvas.drawLine(e + Offset(-d, -d), e + Offset(d, d), ink);
        canvas.drawLine(e + Offset(-d, d), e + Offset(d, -d), ink);
      } else {
        canvas.drawCircle(e, r * 0.1, Paint()..color = const Color(0xFF222222));
      }
    }
    final mouth = Offset(center.dx, center.dy + r * 0.48);
    if (dazed) {
      canvas.drawOval(
        Rect.fromCenter(center: mouth, width: r * 0.3, height: r * 0.35),
        Paint()..color = const Color(0xFF7A2020),
      );
    } else {
      canvas.drawArc(
        Rect.fromCenter(
          center: mouth.translate(0, -r * 0.12),
          width: r * 0.6,
          height: r * 0.3,
        ),
        0.2,
        math.pi - 0.4,
        false,
        ink,
      );
    }
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.06
        ..color = Colors.black54,
    );
  }

  /// デバッグ用: 当たり判定(頭の球・胴体の箱)を描く
  static void paintHitbox(Canvas canvas, Camera3D cam, double targetZ) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Colors.cyanAccent;

    // 胴体の箱: 8つの角を投影して12本の辺を結ぶ
    final xs = [-kBodyHalfWidth, kBodyHalfWidth];
    final ys = [0.0, kBodyTop];
    final zs = [targetZ - kBodyHalfDepth, targetZ + kBodyHalfDepth];
    Offset? c(int i, int j, int k) => cam.project(Vec3(xs[i], ys[j], zs[k]));
    for (var a = 0; a < 2; a++) {
      for (var b = 0; b < 2; b++) {
        final edges = [
          [c(0, a, b), c(1, a, b)],
          [c(a, 0, b), c(a, 1, b)],
          [c(a, b, 0), c(a, b, 1)],
        ];
        for (final e in edges) {
          if (e[0] != null && e[1] != null) canvas.drawLine(e[0]!, e[1]!, p);
        }
      }
    }
    // 頭の球
    final hc = cam.project(Vec3(0, kHeadCenterY, targetZ));
    if (hc != null) {
      canvas.drawCircle(
        hc,
        kHeadRadius * cam.scaleAt(targetZ),
        p..color = Colors.yellowAccent,
      );
    }
  }
}
