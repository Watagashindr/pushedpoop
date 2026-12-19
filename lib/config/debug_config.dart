/// デバッグ表示の ON/OFF。リリース前は false に戻すこと。
library;

/// 当たり判定(頭の球・胴体の箱・うんこの半径)を表示する
const bool kDebugShowHitbox = false;

/// 方向決め・パワー決め中に予測軌道を表示する
/// (パワー決め中は今のゲージ値で予測する)
const bool kDebugShowTrajectory = false;
