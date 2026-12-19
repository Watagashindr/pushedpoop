import 'dart:math' as math;

/// 3次元ベクトル(不変)。
///
/// 座標系:
///   x = 左右(右が +)
///   y = 高さ(上が +、地面が 0)
///   z = 奥行き(投げる位置が 0、的の方向が +)
class Vec3 {
  const Vec3(this.x, this.y, this.z);

  static const Vec3 zero = Vec3(0, 0, 0);

  final double x;
  final double y;
  final double z;

  Vec3 operator +(Vec3 o) => Vec3(x + o.x, y + o.y, z + o.z);
  Vec3 operator -(Vec3 o) => Vec3(x - o.x, y - o.y, z - o.z);
  Vec3 operator *(double k) => Vec3(x * k, y * k, z * k);

  double get length => math.sqrt(x * x + y * y + z * z);

  /// 水平面(x-z)での長さ
  double get horizontalLength => math.sqrt(x * x + z * z);

  /// 線形補間: t=0 で this、t=1 で o
  Vec3 lerp(Vec3 o, double t) =>
      Vec3(x + (o.x - x) * t, y + (o.y - y) * t, z + (o.z - z) * t);

  Vec3 withY(double ny) => Vec3(x, ny, z);

  @override
  String toString() =>
      'Vec3(${x.toStringAsFixed(2)}, ${y.toStringAsFixed(2)}, ${z.toStringAsFixed(2)})';
}
