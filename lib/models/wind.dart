import 'dart:math' as math;

import '../config/difficulty_config.dart';
import '../config/physics_constants.dart';
import '../game/vec3.dart';

/// 風。ラウンド開始時に向きと風速が決まる。
///
/// 向き [direction] は水平面上の角度 [rad]。
///   0 = 追い風(+z 方向、的に向かって吹く)
///   π/2 = 右向き(+x 方向)
///   π = 向かい風
class Wind {
  const Wind({required this.direction, required this.speed, this.gustStart});

  /// 無風
  static const Wind calm = Wind(direction: 0, speed: 0);

  final double direction;

  /// 基本の風速 [m/s]
  final double speed;

  /// 突風が始まる時刻(飛行開始からの秒数)。null なら突風なし
  final double? gustStart;

  bool get hasGust => gustStart != null;

  /// 難易度に応じてランダム生成
  factory Wind.random(math.Random rng, DifficultyConfig config) {
    final speed =
        config.minWindSpeed +
        rng.nextDouble() * (config.maxWindSpeed - config.minWindSpeed);
    return Wind(
      direction: rng.nextDouble() * math.pi * 2,
      speed: speed,
      // 突風は飛行開始 0.3〜1.3 秒後のどこかで吹く
      gustStart: config.hasGust ? 0.3 + rng.nextDouble() : null,
    );
  }

  /// 時刻 t(飛行開始からの秒数)での風速 [m/s]。突風中は一時的に強くなる
  double speedAt(double t) {
    final g = gustStart;
    if (g == null || t < g || t > g + kGustDuration) return speed;
    // 突風の強さを sin の山なりで変化させる(急に強くなって急に止むと不自然なので)
    final k = math.sin((t - g) / kGustDuration * math.pi);
    return speed * (1 + (kGustFactor - 1) * k);
  }

  /// 突風中かどうか(演出用)
  bool isGusting(double t) {
    final g = gustStart;
    return g != null && t >= g && t <= g + kGustDuration;
  }

  /// 時刻 t での風ベクトル(水平のみ、y=0)
  Vec3 vectorAt(double t) {
    final s = speedAt(t);
    return Vec3(math.sin(direction) * s, 0, math.cos(direction) * s);
  }
}
