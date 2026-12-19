import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 画面手前に出る「素手の腕」のポーズ
class ArmPose {
  const ArmPose(this.hand, this.scale, this.grip);

  /// 手のひらの中心(画面座標)
  final Offset hand;

  /// 手の大きさ倍率(手前に引くほど大きい)
  final double scale;

  /// 0=開いた手 〜 1=握った手
  final double grip;
}

/// 投げるモーション全体の長さ [s]
const double kThrowDuration = 0.7;

/// モーションのどこ(0〜1)でうんこが手を離れるか
const double kReleaseAt = 0.72;

/// 腕のアニメーションと描画。画面座標で描く(3D投影はしない)。
///
/// 流れ: つかむ(0〜0.2) → 振りかぶる(〜0.55) → 投げる(〜0.72で離す) → フォロースルー
class ArmPainter {
  const ArmPainter._();

  static const Color _skin = Color(0xFFF0C090);
  static const Color _skinShade = Color(0xFFC98E5E);

  /// 待機中(うんこを手のひらに乗せている)の手の位置
  static Offset restHand(Size size) =>
      Offset(size.width * 0.62, size.height * 0.80);

  /// 手のひらの半径 [px]
  static double palmRadius(Size size, double scale) =>
      size.width / 400 * 26 * scale;

  /// 手のひらに乗せたうんこの中心(手の中心より少し上)
  static Offset heldPoopCenter(ArmPose pose, Size size) =>
      pose.hand.translate(0, -palmRadius(size, pose.scale) * 0.6);

  /// 時刻 t(0〜1、モーション全体に対する割合)のポーズ。
  /// [releasePoint] はうんこが手を離れる位置(投げ出し位置を投影した画面座標)。
  static ArmPose poseAt(double t, Size size, Offset releasePoint) {
    final rest = restHand(size);
    // 離す瞬間にうんこが releasePoint に来るよう、手はその少し下に置く
    final releaseHand = releasePoint.translate(0, palmRadius(size, 0.8) * 0.6);
    final keys = <(double, Offset, double, double)>[
      (0.0, rest, 1.0, 0.0),
      (0.2, rest, 1.0, 1.0), // つかむ
      (0.55, Offset(size.width * 0.86, size.height * 1.0), 1.3, 1.0), // 振りかぶる
      (kReleaseAt, releaseHand, 0.8, 1.0), // 投げる
      (0.85, Offset(size.width * 0.42, size.height * 0.72), 0.75, 0.0),
      (1.0, Offset(size.width * 0.38, size.height * 1.2), 0.75, 0.0),
    ];
    t = t.clamp(0.0, 1.0);
    for (var i = 0; i < keys.length - 1; i++) {
      final a = keys[i];
      final b = keys[i + 1];
      if (t <= b.$1) {
        final local = (t - a.$1) / (b.$1 - a.$1);
        final e = Curves.easeInOut.transform(local);
        return ArmPose(
          Offset.lerp(a.$2, b.$2, e)!,
          a.$3 + (b.$3 - a.$3) * e,
          a.$4 + (b.$4 - a.$4) * e,
        );
      }
    }
    final last = keys.last;
    return ArmPose(last.$2, last.$3, last.$4);
  }

  /// 腕を描く。[drawHeld] は手に持ったうんこを描くコールバック
  /// (指の下に描くために、手のひらと指の間で呼ぶ)
  static void paint(
    Canvas canvas,
    Size size,
    ArmPose pose,
    void Function(Canvas canvas)? drawHeld,
  ) {
    final u = size.width / 400 * pose.scale;
    final shoulder = Offset(size.width * 1.08, size.height * 1.25);
    final hand = pose.hand;

    // ひじの位置: 肩と手の中点から、外側(右下)にずらす
    final mid = (shoulder + hand) / 2;
    final dir = hand - shoulder;
    var normal = Offset(-dir.dy, dir.dx) / (dir.distance + 1e-6);
    if (normal.dx < 0) normal = -normal;
    final elbow = mid + normal * dir.distance * 0.12;

    final outline = Paint()
      ..color = _skinShade
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final fill = Paint()
      ..color = _skin
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // 上腕・前腕(太い線を2回: 縁取り→中身)
    canvas.drawLine(shoulder, elbow, outline..strokeWidth = 64 * u);
    canvas.drawLine(elbow, hand, outline..strokeWidth = 50 * u);
    canvas.drawLine(shoulder, elbow, fill..strokeWidth = 58 * u);
    canvas.drawLine(elbow, hand, fill..strokeWidth = 44 * u);

    // 手のひら
    final r = 26 * u;
    canvas.drawCircle(hand, r + 3 * u, Paint()..color = _skinShade);
    canvas.drawCircle(hand, r, Paint()..color = _skin);

    // 指(開いているときは手のひらの後ろに広げる)
    void fingers() {
      final g = pose.grip;
      for (var i = 0; i < 4; i++) {
        // 開: 上方向に扇状 / 握: 手前に巻き込む(短くなる)
        final angle = -math.pi / 2 + (i - 1.5) * (0.42 - 0.2 * g);
        final len = r * (1.25 - 0.7 * g);
        final base = hand + Offset(math.cos(angle), math.sin(angle)) * r * 0.55;
        final tip = base + Offset(math.cos(angle), math.sin(angle)) * len;
        canvas.drawLine(base, tip, outline..strokeWidth = 17 * u);
        canvas.drawLine(base, tip, fill..strokeWidth = 13 * u);
      }
      // 親指(左側)
      final ta = math.pi * (1.05 - 0.25 * g);
      final tb = hand + Offset(math.cos(ta), math.sin(ta)) * r * 0.6;
      final tt =
          tb + Offset(math.cos(ta - 0.6 * g), math.sin(ta - 0.6 * g)) * r * 0.9;
      canvas.drawLine(tb, tt, outline..strokeWidth = 19 * u);
      canvas.drawLine(tb, tt, fill..strokeWidth = 15 * u);
    }

    if (pose.grip < 0.5) {
      fingers();
      drawHeld?.call(canvas);
    } else {
      drawHeld?.call(canvas);
      fingers();
    }
  }
}
