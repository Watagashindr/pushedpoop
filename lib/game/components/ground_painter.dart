import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/wind.dart';
import '../projection.dart';
import '../vec3.dart';
import 'text_util.dart';

/// 空・地面・フェアウェイ・距離マーカー・旗・方向ガイドを描く。
///
/// 地面はすべて y=0 の平面上の点として3D座標で定義し、投影して描いている。
/// 奥ほど縞の間隔が詰まって見えるので、それだけで奥行き感が出る。
class GroundPainter {
  const GroundPainter._();

  /// フェアウェイの幅(片側)[m]
  static const double fairwayHalfWidth = 5;

  /// 縞模様の間隔 [m]
  static const double stripe = 5;

  static void paint(Canvas canvas, Size size, Camera3D cam, double targetZ) {
    final horizon = cam.horizonY;

    // 空(上ほど濃い青)
    final skyRect = Rect.fromLTWH(0, 0, size.width, horizon);
    canvas.drawRect(
      skyRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5FB3E8), Color(0xFFD4EEFB)],
        ).createShader(skyRect),
    );

    // 遠くの山(地平線にかぶせる飾り)
    final hills = Path()..moveTo(0, horizon);
    for (var x = 0.0; x <= size.width; x += 8) {
      final h = 18 + 12 * math.sin(x / 60) + 8 * math.sin(x / 23 + 1);
      hills.lineTo(x, horizon - h);
    }
    hills
      ..lineTo(size.width, horizon)
      ..close();
    canvas.drawPath(hills, Paint()..color = const Color(0xFF8DBF8A));

    // ラフ(フェアウェイの外の草地)
    canvas.drawRect(
      Rect.fromLTRB(0, horizon, size.width, size.height),
      Paint()..color = const Color(0xFF4E9A3C),
    );

    // フェアウェイの縞模様(芝刈りの縞)
    final farZ = targetZ + 60;
    final nearZ = cam.position.z + kNearClip;
    final light = Paint()..color = const Color(0xFF7CC75B);
    final dark = Paint()..color = const Color(0xFF6CB84D);
    for (var z0 = -10.0; z0 < farZ; z0 += stripe) {
      final z1 = z0 + stripe;
      if (z1 <= nearZ) continue; // カメラより後ろは描かない
      final path = Path()
        ..addPolygon([
          cam.projectClamped(Vec3(-fairwayHalfWidth, 0, z0)),
          cam.projectClamped(Vec3(fairwayHalfWidth, 0, z0)),
          cam.projectClamped(Vec3(fairwayHalfWidth, 0, z1)),
          cam.projectClamped(Vec3(-fairwayHalfWidth, 0, z1)),
        ], true);
      canvas.drawPath(path, ((z0 / stripe).round().isEven) ? light : dark);
    }

    // 的の周りの丸いグリーン
    _paintGroundCircle(
      canvas,
      cam,
      Vec3(0, 0, targetZ),
      2.2,
      Paint()..color = const Color(0xFF93D86F),
    );
    _paintGroundCircle(
      canvas,
      cam,
      Vec3(0, 0, targetZ),
      2.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: 0.6),
    );

    // 距離マーカー: 5mごとに線、10mごとに数字
    final linePaint = Paint()
      ..strokeWidth = 1.5
      ..color = Colors.white.withValues(alpha: 0.55);
    for (var z = 5.0; z < farZ; z += 5) {
      final a = cam.project(Vec3(-fairwayHalfWidth, 0, z));
      final b = cam.project(Vec3(fairwayHalfWidth, 0, z));
      if (a == null || b == null) continue;
      canvas.drawLine(a, b, linePaint);
      if (z % 10 == 0) {
        final fs = (cam.scaleAt(z) * 0.55).clamp(7.0, 22.0);
        // 遠すぎて文字が重なるもの(小さすぎるもの)と、近すぎるものは描かない
        if (cam.depthOf(z) > 1.5 && cam.scaleAt(z) * 0.55 >= 9) {
          drawText(
            canvas,
            '${z.toInt()}m',
            a.translate(-4, 0),
            fontSize: fs,
            anchor: const Offset(1, 0.5),
            strokeColor: Colors.black45,
            strokeWidth: 2,
          );
        }
      }
    }
  }

  /// 地面に水平な円(画面では楕円に見える)
  static void _paintGroundCircle(
    Canvas canvas,
    Camera3D cam,
    Vec3 c,
    double r,
    Paint paint,
  ) {
    const n = 32;
    final pts = <Offset>[];
    for (var i = 0; i < n; i++) {
      final a = i / n * math.pi * 2;
      final p = cam.project(
        Vec3(c.x + math.cos(a) * r, 0, c.z + math.sin(a) * r),
      );
      if (p == null) return;
      pts.add(p);
    }
    canvas.drawPath(Path()..addPolygon(pts, true), paint);
  }

  /// 的の横の旗。風向きにたなびく(風の向きが分かる演出)
  static void paintFlag(
    Canvas canvas,
    Camera3D cam,
    double targetZ,
    Wind wind,
    double windSpeedNow,
    double time,
  ) {
    const poleX = -1.6;
    const top = 2.8;
    final base = cam.project(Vec3(poleX, 0, targetZ));
    final head = cam.project(Vec3(poleX, top, targetZ));
    if (base == null || head == null) return;
    final s = cam.scaleAt(targetZ);
    canvas.drawLine(
      base,
      head,
      Paint()
        ..strokeWidth = math.max(1, 0.05 * s)
        ..color = Colors.white,
    );

    // 風が強いほど水平に、弱いほど垂れ下がる
    final strength = (windSpeedNow / 4).clamp(0.08, 1.0);
    final flap = math.sin(time * (4 + windSpeedNow)) * 0.08;
    final dx = math.sin(wind.direction) * 0.9 * strength;
    final dz = math.cos(wind.direction) * 0.9 * strength;
    final droop = 0.7 * (1 - strength);
    final tip = cam.project(
      Vec3(poleX + dx, top - 0.2 - droop + flap, targetZ + dz),
    );
    final low = cam.project(Vec3(poleX, top - 0.45, targetZ));
    if (tip == null || low == null) return;
    canvas.drawPath(
      Path()..addPolygon([head, tip, low], true),
      Paint()..color = const Color(0xFFFFD93B),
    );
  }

  /// 方向ガイド: 地面上の点線と矢印
  static void paintAimGuide(Canvas canvas, Camera3D cam, double aimAngle) {
    final dirX = math.sin(aimAngle);
    final dirZ = math.cos(aimAngle);
    final dot = Paint()..color = Colors.white.withValues(alpha: 0.85);
    for (var d = 1.0; d <= 12; d += 0.8) {
      final p = cam.project(Vec3(dirX * d, 0.02, dirZ * d));
      if (p == null) continue;
      canvas.drawCircle(p, math.max(1.5, 0.07 * cam.scaleAt(dirZ * d)), dot);
    }
    // 矢印の先端(地面上の三角形)
    const d = 13.0;
    final tip = cam.project(Vec3(dirX * (d + 1.2), 0.02, dirZ * (d + 1.2)));
    final l = cam.project(
      Vec3(dirX * d - dirZ * 0.5, 0.02, dirZ * d + dirX * 0.5),
    );
    final r = cam.project(
      Vec3(dirX * d + dirZ * 0.5, 0.02, dirZ * d - dirX * 0.5),
    );
    if (tip != null && l != null && r != null) {
      canvas.drawPath(Path()..addPolygon([tip, l, r], true), dot);
    }
  }
}

/// 風の流れを表す白い線(パーティクル)。
/// ワールド空間に浮かべて風と一緒に流すので、遠近感つきで風向きが分かる。
class WindStreaks {
  WindStreaks(this._rng);

  final math.Random _rng;
  final List<_Streak> _streaks = [];

  static const int _maxCount = 45;

  void update(double dt, Wind wind, double speedNow, Vec3 cam) {
    final count = speedNow < 0.05
        ? 0
        : (8 + speedNow * 4).clamp(0, _maxCount).round();
    while (_streaks.length < count) {
      _streaks.add(_spawn(cam, randomAge: true));
    }
    while (_streaks.length > count) {
      _streaks.removeLast();
    }
    final vx = math.sin(wind.direction) * (1.5 + speedNow * 1.2);
    final vz = math.cos(wind.direction) * (1.5 + speedNow * 1.2);
    for (var i = 0; i < _streaks.length; i++) {
      final s = _streaks[i];
      s.age += dt;
      s.pos = s.pos + Vec3(vx * dt, 0, vz * dt);
      if (s.age > s.life) _streaks[i] = _spawn(cam);
    }
  }

  _Streak _spawn(Vec3 cam, {bool randomAge = false}) {
    final life = 1.0 + _rng.nextDouble() * 1.2;
    return _Streak(
      Vec3(
        cam.x + (_rng.nextDouble() * 2 - 1) * 8,
        0.3 + _rng.nextDouble() * 4,
        cam.z + 3 + _rng.nextDouble() * 35,
      ),
      life,
    )..age = randomAge ? _rng.nextDouble() * life : 0;
  }

  void paint(Canvas canvas, Camera3D cam, Wind wind, double speedNow) {
    final len = 0.5 + speedNow * 0.15;
    final dx = math.sin(wind.direction) * len;
    final dz = math.cos(wind.direction) * len;
    for (final s in _streaks) {
      final a = cam.project(s.pos);
      final b = cam.project(s.pos - Vec3(dx, 0, dz));
      if (a == null || b == null) continue;
      final fade = math.sin(s.age / s.life * math.pi);
      canvas.drawLine(
        a,
        b,
        Paint()
          ..strokeWidth = math.max(1, 0.03 * cam.scaleAt(s.pos.z))
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.55 * fade),
      );
    }
  }
}

class _Streak {
  _Streak(this.pos, this.life);
  Vec3 pos;
  final double life;
  double age = 0;
}
