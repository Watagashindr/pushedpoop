import 'dart:math' as math;

import '../config/physics_constants.dart';
import '../models/poop_stats.dart';
import '../models/score.dart';
import '../models/wind.dart';
import 'vec3.dart';

// =============================================================================
// うんこの物理計算
//
// 全体の流れ:
//   1. ステータス(0〜1)を、物理で使う具体的な係数 [PoopParams] に変換する
//   2. [launchVelocity] で初速ベクトルを作る
//   3. [stepPoop] を固定タイムステップ(kPhysicsDt)で何度も呼んで状態を進める
//   4. 毎ステップ [checkTargetHit] で的との当たり判定をする
//
// どれも「入力 → 出力」だけの純粋関数なので、テストやデバッグ用の予測軌道にも
// そのまま使える。
// =============================================================================

/// うんこの運動状態
enum MotionPhase {
  /// 空中を飛んでいる(または跳ねている)
  flying,

  /// 地面を転がっている
  rolling,

  /// 止まった
  stopped,
}

/// ステータスから計算した、物理用の係数
class PoopParams {
  const PoopParams({
    required this.radius,
    required this.drag,
    required this.windResponse,
    required this.curveAccel,
    required this.wobbleAccel,
    required this.wobblePhase,
    required this.restitution,
    required this.bounceKeep,
    required this.rollFriction,
    required this.splatOnLanding,
  });

  /// 当たり判定の半径 [m]
  final double radius;

  /// 空気抵抗の係数(大きいほど減速しやすい)
  final double drag;

  /// 風に対する感度(大きさ÷質量に比例)
  final double windResponse;

  /// いびつさによる横方向のカーブ加速度(符号付き、+で右へ)
  final double curveAccel;

  /// いびつさによる揺らぎの振幅
  final double wobbleAccel;
  final double wobblePhase;

  /// 反発係数(上下方向)
  final double restitution;

  /// 跳ねたとき水平速度が何割残るか
  final double bounceKeep;

  /// 転がり摩擦係数
  final double rollFriction;

  /// 着地した瞬間に止まる(柔らかいうんこ)
  final bool splatOnLanding;

  factory PoopParams.fromStats(PoopStats s) {
    final h = s.hardness;
    final distortion = effectiveDistortion(s.shape);
    return PoopParams(
      radius: poopRadius(s.size),
      // 空気抵抗は大きさに比例
      drag: kDragCoef * sizeFactor(s.size),
      // 風の影響は「大きさ ÷ 質量」に比例(大きくて軽いほど流される)
      windResponse: kWindCoef * sizeFactor(s.size) / massFactor(s.weight),
      curveAccel: kCurveAccel * distortion * s.curveDirection,
      wobbleAccel: kWobbleAccel * distortion,
      wobblePhase: s.wobblePhase,
      restitution: kRestitutionMax * h,
      bounceKeep: _lerp(kBounceKeepMin, kBounceKeepMax, h),
      rollFriction:
          kRollFrictionHard +
          (kRollFrictionSoft - kRollFrictionHard) * (1 - h) * (1 - h),
      splatOnLanding: h < kSplatHardness,
    );
  }
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

/// 大きさ → 半径 [m]
double poopRadius(double size) => kPoopRadiusMin + kPoopRadiusRange * size;

/// 大きさ → 大きさ係数(0.6〜1.4)
double sizeFactor(double size) => kSizeFactorBase + kSizeFactorRange * size;

/// 重さ → 質量係数(0.6〜1.4)
double massFactor(double weight) => kMassFactorBase + kMassFactorRange * weight;

/// 形 → 実効いびつさ(0〜1)。きれいな形(kShapeDeadZone 以下)は 0 = 曲がらない
double effectiveDistortion(double shape) =>
    ((shape - kShapeDeadZone) / (1 - kShapeDeadZone)).clamp(0.0, 1.0);

/// 重さ → 初速の補正倍率(重いほど小さい)
double weightSpeedFactor(double weight) =>
    kWeightSpeedBase - kWeightSpeedPenalty * weight;

/// うんこの状態(位置・速度・経過時間・運動状態)
class PoopState {
  const PoopState({
    required this.pos,
    required this.vel,
    this.time = 0,
    this.phase = MotionPhase.flying,
    this.splatted = false,
  });

  final Vec3 pos;
  final Vec3 vel;

  /// 投げてからの経過時間 [s]
  final double time;
  final MotionPhase phase;

  /// 着地で「べちゃっ」と潰れて止まったか
  final bool splatted;
}

/// 投げる位置(手の位置)
const Vec3 kLaunchPosition = Vec3(0, kLaunchHeight, 0);

/// 初速ベクトルを計算する。
///
/// [power] 0〜1(ゲージの値)、[aimAngle] 水平角 [rad](+で右、0がまっすぐ)、
/// [maxSpeed] パワー100%のときの初速(難易度ごとの値 DifficultyConfig.maxThrowSpeed)
///
///   初速の大きさ = パワー × 最大速度 × 重さ補正
///
/// それを「仰角(固定)」と「水平角」で3成分に分ける:
///   水平成分 = 速さ × cos(仰角)   → さらに x = 水平×sin(水平角), z = 水平×cos(水平角)
///   上下成分 = 速さ × sin(仰角)
Vec3 launchVelocity({
  required double power,
  required double aimAngle,
  required PoopStats stats,
  required double maxSpeed,
}) {
  final speed = power * maxSpeed * weightSpeedFactor(stats.weight);
  final elevation = kLaunchAngleDeg * math.pi / 180;
  final horizontal = speed * math.cos(elevation);
  return Vec3(
    horizontal * math.sin(aimAngle),
    speed * math.sin(elevation),
    horizontal * math.cos(aimAngle),
  );
}

/// 物理を dt 秒だけ進める(純粋関数: 新しい状態を返す)。
PoopState stepPoop(PoopState s, PoopParams p, Wind wind, double dt) {
  switch (s.phase) {
    case MotionPhase.stopped:
      return s;
    case MotionPhase.flying:
      return _stepFlying(s, p, wind, dt);
    case MotionPhase.rolling:
      return _stepRolling(s, p, dt);
  }
}

/// 飛行中の1ステップ
PoopState _stepFlying(PoopState s, PoopParams p, Wind wind, double dt) {
  final v = s.vel;

  // --- 加速度を足し合わせる ------------------------------------------------
  // (1) 重力: 下向きに一定
  var a = const Vec3(0, -kGravity, 0);

  // (2) 空気抵抗: 速度と逆向き。大きさは「係数 × 速さ²」(速いほど強く効く)
  //     ベクトルで書くと -drag × |v| × v
  a = a + v * (-p.drag * v.length);

  // (3) 風: 風ベクトルの向きに押される。大きくて軽いうんこほど強く押される
  a = a + wind.vectorAt(s.time) * p.windResponse;

  // (4) いびつさによるカーブ+揺らぎ
  //     進行方向(水平)に対して真横の方向に加速度を加える。
  //     水平の進行方向 (vx, vz) を右に90°回すと (vz, -vx) になる。
  //     例: まっすぐ奥 (0, 1) → 右 (1, 0)
  final hLen = v.horizontalLength;
  if (hLen > 1e-6) {
    final rightX = v.z / hLen;
    final rightZ = -v.x / hLen;
    final lateral =
        p.curveAccel +
        p.wobbleAccel * math.sin(s.time * kWobbleFreq + p.wobblePhase);
    a = a + Vec3(rightX * lateral, 0, rightZ * lateral);
  }

  // --- 速度と位置を更新(半陰的オイラー法) ---------------------------------
  // 先に速度を更新し、その新しい速度で位置を進める。
  // 単純なオイラー法より安定する、ゲームでよく使われる方法。
  final newVel = v + a * dt;
  final newPos = s.pos + newVel * dt;
  final t = s.time + dt;

  // --- 地面との接触 ---------------------------------------------------------
  // うんこは球として扱うので、中心の高さが半径以下になったら接地
  if (newPos.y <= p.radius && newVel.y < 0) {
    final grounded = newPos.withY(p.radius);

    // 柔らかいうんこは着地した瞬間に「べちゃっ」と止まる
    if (p.splatOnLanding) {
      return PoopState(
        pos: grounded,
        vel: Vec3.zero,
        time: t,
        phase: MotionPhase.stopped,
        splatted: true,
      );
    }

    // 跳ね返り: 上下は反発係数で反転、水平は一部が失われる
    final bounceVy = -newVel.y * p.restitution;
    final keptVel = Vec3(newVel.x * p.bounceKeep, 0, newVel.z * p.bounceKeep);

    // 跳ねる勢いが小さければ、転がりに移る
    if (bounceVy < kMinBounceSpeed) {
      return PoopState(
        pos: grounded,
        vel: keptVel,
        time: t,
        phase: MotionPhase.rolling,
      );
    }
    return PoopState(pos: grounded, vel: keptVel.withY(bounceVy), time: t);
  }

  return PoopState(pos: newPos, vel: newVel, time: t);
}

/// 転がり中の1ステップ。
/// 摩擦で一定の割合ずつ減速する(減速度 = 摩擦係数 × 重力)。風は無視する。
PoopState _stepRolling(PoopState s, PoopParams p, double dt) {
  final speed = s.vel.horizontalLength;
  final decel = p.rollFriction * kGravity * dt;
  final t = s.time + dt;
  if (speed <= decel || speed < kStopSpeed) {
    return PoopState(
      pos: s.pos,
      vel: Vec3.zero,
      time: t,
      phase: MotionPhase.stopped,
    );
  }
  // 向きはそのまま、速さだけ decel 減らす
  final newVel = s.vel * ((speed - decel) / speed);
  return PoopState(
    pos: (s.pos + newVel * dt).withY(p.radius),
    vel: newVel,
    time: t,
    phase: MotionPhase.rolling,
  );
}

// =============================================================================
// 当たり判定
// =============================================================================

/// 的への命中情報
class TargetHit {
  const TargetHit(this.type, this.point);

  /// head か body
  final HitType type;

  /// 命中位置(エフェクトを出す場所)
  final Vec3 point;
}

/// 頭(球)の中心
Vec3 headCenter(double targetZ) => Vec3(0, kHeadCenterY, targetZ);

/// うんこ(中心 [pos]・半径 [radius])が的に当たっているか調べる。
/// 頭を優先して判定する。当たっていなければ null。
TargetHit? checkTargetHit(Vec3 pos, double radius, double targetZ) {
  // --- 頭: 球と球の判定 ---------------------------------------------------
  // 中心どうしの距離が「半径の和」以下なら当たり
  final toHead = pos - headCenter(targetZ);
  if (toHead.length <= kHeadRadius + radius) {
    return TargetHit(HitType.head, pos);
  }

  // --- 胴体: 球と箱の判定 -------------------------------------------------
  // 箱の中で球の中心にいちばん近い点を求め(各軸で箱の範囲に clamp)、
  // その点と球の中心の距離が半径以下なら当たり
  final nearest = Vec3(
    pos.x.clamp(-kBodyHalfWidth, kBodyHalfWidth),
    pos.y.clamp(0.0, kBodyTop),
    pos.z.clamp(targetZ - kBodyHalfDepth, targetZ + kBodyHalfDepth),
  );
  if ((pos - nearest).length <= radius) {
    return TargetHit(HitType.body, nearest);
  }
  return null;
}

// =============================================================================
// まとめてシミュレーション(テスト・予測軌道用)
// =============================================================================

class ThrowSimulation {
  const ThrowSimulation(this.path, this.outcome, this.hit);

  /// 通過した位置の列(kPhysicsDt ごと)
  final List<Vec3> path;
  final ThrowOutcome outcome;
  final TargetHit? hit;
}

/// 投げてから止まる(または当たる)までを一気に計算する
ThrowSimulation simulateThrow({
  required PoopStats stats,
  required Wind wind,
  required double power,
  required double aimAngle,
  required double targetZ,
  required double maxSpeed,
}) {
  final params = PoopParams.fromStats(stats);
  var state = PoopState(
    pos: kLaunchPosition,
    vel: launchVelocity(
      power: power,
      aimAngle: aimAngle,
      stats: stats,
      maxSpeed: maxSpeed,
    ),
  );
  final path = <Vec3>[state.pos];
  while (state.phase != MotionPhase.stopped && state.time < kMaxSimTime) {
    state = stepPoop(state, params, wind, kPhysicsDt);
    path.add(state.pos);
    final hit = checkTargetHit(state.pos, params.radius, targetZ);
    if (hit != null) {
      final outcome = hit.type == HitType.head
          ? const ThrowOutcome.head()
          : ThrowOutcome.body(hit.point.y);
      return ThrowSimulation(path, outcome, hit);
    }
  }
  return ThrowSimulation(
    path,
    ThrowOutcome.miss(missDistanceFrom(state.pos, targetZ)),
    null,
  );
}

/// 停止位置と的の足元 (0, 0, targetZ) との水平距離
double missDistanceFrom(Vec3 pos, double targetZ) {
  final dx = pos.x;
  final dz = pos.z - targetZ;
  return math.sqrt(dx * dx + dz * dz);
}
