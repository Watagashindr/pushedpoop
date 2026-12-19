import 'dart:ui';

import 'vec3.dart';

// =============================================================================
// 疑似3D投影
//
// 本物の3Dエンジンは使わず、「透視投影」の式だけで3D座標を2D画面に変換する。
//
// カメラは常に +z 方向(的の方向)を水平にまっすぐ見ている、と決めておく。
// (回転を入れないので式がとても簡単になる)
//
//            画面
//             |      ・ 物体 (x, y, z)
//             |    /
//             |  /
//   カメラ ●--+----------------→ z(奥)
//          ←focal→
//
// 物体がカメラから奥へ d = (z - camZ) 離れているとき、
// 画面上ではカメラの正面から「ずれ × focal / d」だけ離れて見える(相似な三角形)。
//
//   screenX = centerX  + (x - camX) * focal / d
//   screenY = horizonY - (y - camY) * focal / d    ← 画面のyは下向きなのでマイナス
//
// - centerX : 画面の横中央(カメラの真正面)
// - horizonY: 地平線の高さ。カメラと同じ高さの物体は、どんなに遠くてもここに来る
// - focal   : 焦点距離(ピクセル)。大きいほど望遠(ズーム)になる
//
// 大きさも同じ倍率 focal / d で縮むので、1m の物体は画面上で focal / d ピクセルになる。
// d が大きい(遠い)ほど小さく、地平線に近づいて見える = 奥行き感が出る。
// =============================================================================

/// これより近い(またはカメラより後ろの)点は投影しない。
/// d → 0 で割り算が爆発するのを防ぐため。
const double kNearClip = 0.3;

class Camera3D {
  const Camera3D({
    required this.position,
    required this.focal,
    required this.centerX,
    required this.horizonY,
  });

  /// カメラの位置(ワールド座標)
  final Vec3 position;

  /// 焦点距離 [px]
  final double focal;

  /// 画面の横中央 [px]
  final double centerX;

  /// 地平線の y [px]
  final double horizonY;

  /// カメラからの奥行き距離 d = z - camZ
  double depthOf(double z) => z - position.z;

  /// 奥行き z にある物体の「1m あたりのピクセル数」= focal / d
  double scaleAt(double z) => focal / depthOf(z);

  /// ワールド座標 → 画面座標。カメラより手前(d < kNearClip)なら null。
  Offset? project(Vec3 p) {
    final d = depthOf(p.z);
    if (d < kNearClip) return null;
    final s = focal / d;
    return Offset(
      centerX + (p.x - position.x) * s,
      horizonY - (p.y - position.y) * s,
    );
  }

  /// [project] と同じだが、手前すぎる点は kNearClip の位置まで押し出して投影する。
  /// 地面の四角形など「一部が画面の手前にはみ出す図形」を描くときに使う。
  Offset projectClamped(Vec3 p) {
    // 奥行きを kNearClip 以上に制限してから投影する
    // (z を書き換える方式だと浮動小数点の誤差で kNearClip をわずかに下回ることがあるので、
    //  奥行き d を直接 clamp する)
    final d = depthOf(p.z) < kNearClip ? kNearClip : depthOf(p.z);
    final s = focal / d;
    return Offset(
      centerX + (p.x - position.x) * s,
      horizonY - (p.y - position.y) * s,
    );
  }

  Camera3D copyWith({Vec3? position}) => Camera3D(
    position: position ?? this.position,
    focal: focal,
    centerX: centerX,
    horizonY: horizonY,
  );
}
