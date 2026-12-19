/// 物理計算・当たり判定・カメラの係数をすべてここにまとめている。
/// 飛び方を調整したいときは、まずこのファイルの値をいじること。
///
/// 単位: 長さ [m]、時間 [s]、速度 [m/s]、加速度 [m/s²]
library;

// ---------------------------------------------------------------------------
// 基本
// ---------------------------------------------------------------------------

/// 重力加速度
const double kGravity = 9.8;

/// 物理計算の固定タイムステップ(1/120秒)。
/// 描画のフレームレートに関係なく、常にこの刻みで計算する。
const double kPhysicsDt = 1 / 120;

/// シミュレーションを打ち切る最大時間(念のための安全装置)
const double kMaxSimTime = 15;

// ---------------------------------------------------------------------------
// 投げる
// ---------------------------------------------------------------------------

/// 打ち出しの仰角 [度](固定)
const double kLaunchAngleDeg = 32;

/// 投げ出す位置の高さ(手の高さ)
const double kLaunchHeight = 1.5;

// ※ パワー100%のときの初速(最大速度)は距離に合わせてレベルごとに変えるので、
//   difficulty_config.dart の maxThrowSpeed にある。

/// 投げる方向(水平角)の最大値 [度]。±この値の範囲で選べる
const double kMaxAimDeg = 30;

/// 重さによる初速補正: 補正 = kWeightSpeedBase - kWeightSpeedPenalty × 重さ
/// (重さ0 → 1.15倍、重さ0.5 → 1.0倍、重さ1 → 0.85倍)
const double kWeightSpeedBase = 1.15;
const double kWeightSpeedPenalty = 0.3;

// ---------------------------------------------------------------------------
// うんこの大きさ・空気抵抗・風
// ---------------------------------------------------------------------------

/// 半径 = kPoopRadiusMin + kPoopRadiusRange × 大きさ
const double kPoopRadiusMin = 0.08;
const double kPoopRadiusRange = 0.10;

/// 「大きさ係数」= kSizeFactorBase + kSizeFactorRange × 大きさ (0.6〜1.4)
const double kSizeFactorBase = 0.6;
const double kSizeFactorRange = 0.8;

/// 「質量係数」= kMassFactorBase + kMassFactorRange × 重さ (0.6〜1.4)
const double kMassFactorBase = 0.6;
const double kMassFactorRange = 0.8;

/// 空気抵抗の係数。抵抗加速度 = -kDragCoef × 大きさ係数 × |v| × v
const double kDragCoef = 0.006;

/// 風の係数。風による加速度 = kWindCoef × (大きさ係数 ÷ 質量係数) × 風ベクトル
const double kWindCoef = 0.3;

/// 突風のときに風速が何倍になるか(レベル5)
const double kGustFactor = 2.0;

/// 突風の継続時間 [s]
const double kGustDuration = 0.8;

// ---------------------------------------------------------------------------
// 形(いびつさ)によるカーブと揺らぎ
// ---------------------------------------------------------------------------

/// 形がこの値以下の「きれいなうんこ」は曲がらない(まっすぐ飛ぶ)。
/// 実効いびつさ = (形 - kShapeDeadZone) ÷ (1 - kShapeDeadZone)(0未満は0)
const double kShapeDeadZone = 0.1;

/// カーブの横加速度 = kCurveAccel × 実効いびつさ × カーブの向き(±1)
const double kCurveAccel = 2.5;

/// 揺らぎの横加速度の振幅 = kWobbleAccel × 実効いびつさ
const double kWobbleAccel = 1.5;

/// 揺らぎの角周波数 [rad/s]
const double kWobbleFreq = 9;

// ---------------------------------------------------------------------------
// 着地(硬さ)
// ---------------------------------------------------------------------------

/// 硬さがこの値未満だと着地した瞬間に「べちゃっ」と止まる
const double kSplatHardness = 0.3;

/// 反発係数(上下方向)= kRestitutionMax × 硬さ
const double kRestitutionMax = 0.5;

/// 跳ねたときに水平速度がどれだけ残るか: 柔らかい→Min, 硬い→Max
const double kBounceKeepMin = 0.4;
const double kBounceKeepMax = 0.92;

/// 転がり摩擦係数: 柔らかい→Soft, 硬い→Hard(大きいほどすぐ止まる)
/// 摩擦 = Hard + (Soft - Hard) × (1 - 硬さ)²
/// 2乗にしているので、硬さが 0.8 を超えるあたりから急によく転がるようになる
const double kRollFrictionSoft = 0.8;
const double kRollFrictionHard = 0.04;

/// 着地時の上向き速度がこれより小さければ、跳ねずに転がりに移る
const double kMinBounceSpeed = 1.0;

/// 転がり速度がこれより小さくなったら停止とみなす
const double kStopSpeed = 0.15;

// ---------------------------------------------------------------------------
// 的キャラクターの当たり判定(的の足元を (0, 0, 距離) とする)
// ---------------------------------------------------------------------------

/// 頭(球)の中心の高さと半径
const double kHeadCenterY = 1.65;
const double kHeadRadius = 0.2;

/// 胴体(箱)。足元(y=0)から肩(kBodyTop)までを胴体として扱う
const double kBodyHalfWidth = 0.25;
const double kBodyTop = 1.45;
const double kBodyHalfDepth = 0.15;

// ---------------------------------------------------------------------------
// カメラ
// ---------------------------------------------------------------------------

/// 方向決め・パワー決め中のカメラ位置(投げる人の目線)
const double kAimCamY = 2.0;
const double kAimCamZ = -3.0;

/// 飛行中、うんこの何m後方にカメラを置くか
const double kFollowBack = 5.5;

/// 飛行中のカメラの高さ = kFollowBaseY + kFollowHeightRatio × うんこの高さ
/// (このカメラは下を向けないので、うんこと同じ高さまで上がると
///  地面の影が画面の下にはみ出してしまう。半分くらいだけ追いかける)
const double kFollowBaseY = 1.5;
const double kFollowHeightRatio = 0.45;

/// カメラ追従の速さ(大きいほどきびきび追う)
const double kCameraLerpSpeed = 5.0;

/// 転がり中の早送り倍率(表示上の速さだけ。物理の結果は変わらない)。
/// 硬いうんこはゆっくり長く転がるので、待ち時間を短くするため
const double kRollFastForward = 2.5;
