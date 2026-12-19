import 'dart:math' as math;

import '../config/physics_constants.dart';

/// 投げた結果の種類
enum HitType {
  miss('ハズレ'),
  body('的に命中'),
  head('ヘッドショット');

  const HitType(this.label);
  final String label;
}

/// 1投の結果(スコア計算の入力)
class ThrowOutcome {
  const ThrowOutcome.miss(this.missDistance) : type = HitType.miss, hitY = 0;
  const ThrowOutcome.body(this.hitY) : type = HitType.body, missDistance = 0;
  const ThrowOutcome.head()
    : type = HitType.head,
      hitY = kHeadCenterY,
      missDistance = 0;

  final HitType type;

  /// 胴体命中時の命中位置の高さ [m](0=足元 〜 kBodyTop=肩)
  final double hitY;

  /// ハズレ時の停止位置と的の足元との水平距離 [m]
  final double missDistance;
}

/// ヘッドショットの固定スコア
const int kHeadshotScore = 530000;

/// 胴体命中の最低点・最高点
const int kBodyScoreMin = 10000;
const int kBodyScoreMax = 99999;

/// ハズレの最高点(命中の最低点より必ず低い)
const int kMissScoreMax = 9999;

/// スコア計算(純粋関数)
///
/// 優先順位: ヘッドショット > 胴体命中 > ハズレ。
/// どのハズレも胴体命中(10,000点〜)より低く、どの胴体命中もヘッドショットより低い。
int calculateScore(ThrowOutcome outcome, double targetDistance) {
  switch (outcome.type) {
    case HitType.head:
      return kHeadshotScore;
    case HitType.body:
      // 命中位置が高い(頭に近い)ほど高得点。足元=10,000、肩=99,999
      final ratio = (outcome.hitY / kBodyTop).clamp(0.0, 1.0);
      final score =
          kBodyScoreMin + ((kBodyScoreMax - kBodyScoreMin) * ratio).round();
      return math.min(score, kBodyScoreMax);
    case HitType.miss:
      // 的の足元に近いほど高得点。距離0で9,999、「的までの距離」以上離れたら0
      final ratio = (1 - outcome.missDistance / targetDistance).clamp(0.0, 1.0);
      return math.min((kMissScoreMax * ratio).round(), kMissScoreMax);
  }
}

/// 3桁区切りの文字列にする(530000 → "530,000")
String formatScore(int score) {
  final s = score.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return buf.toString();
}
