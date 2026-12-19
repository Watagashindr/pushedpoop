import 'dart:math' as math;

import '../config/difficulty_config.dart';

/// うんこのステータス。4種類とも 0.0〜1.0 の連続値(画面表示は ×100)。
class PoopStats {
  const PoopStats({
    required this.hardness,
    required this.size,
    required this.weight,
    required this.shape,
    this.curveDirection = 1,
    this.wobblePhase = 0,
  });

  /// 硬さ: 0=柔らか(着地でべちゃっ) 〜 1=カチカチ(跳ねて転がる)
  final double hardness;

  /// 大きさ: 0=小 〜 1=大(当たり判定・空気抵抗・風の影響が大きい)
  final double size;

  /// 重さ: 0=軽 〜 1=重(風に強いが初速が落ちる)
  final double weight;

  /// 形: 0=きれい 〜 1=いびつ(横に曲がる・揺らぐ)
  final double shape;

  /// カーブの向き。+1=右へ曲がる / -1=左へ曲がる(生成時にランダム)
  final double curveDirection;

  /// 揺らぎの位相(生成時にランダム)
  final double wobblePhase;

  /// 難易度に応じてランダム生成する。値は「中心値 ± 振れ幅」の一様乱数。
  factory PoopStats.random(math.Random rng, DifficultyConfig config) {
    double roll(double center) {
      final v = center + (rng.nextDouble() * 2 - 1) * config.statSpread;
      return v.clamp(0.0, 1.0);
    }

    return PoopStats(
      hardness: roll(config.centerHardness),
      size: roll(config.centerSize),
      weight: roll(config.centerWeight),
      shape: roll(config.centerShape),
      curveDirection: rng.nextBool() ? 1 : -1,
      wobblePhase: rng.nextDouble() * math.pi * 2,
    );
  }
}
