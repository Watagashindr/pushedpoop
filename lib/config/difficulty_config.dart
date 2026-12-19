/// 難易度テーブル。
///
/// 難易度に関するパラメータはすべてここに集約している。
/// 調整したいときはこのファイルの [kDifficultyTable] だけを書き換えればよい。
class DifficultyConfig {
  const DifficultyConfig({
    required this.level,
    required this.distance,
    required this.maxThrowSpeed,
    required this.minWindSpeed,
    required this.maxWindSpeed,
    required this.hasGust,
    required this.gaugeSpeed,
    required this.centerHardness,
    required this.centerSize,
    required this.centerWeight,
    required this.centerShape,
    required this.statSpread,
  });

  /// レベル(1〜5)
  final int level;

  /// 投げる位置(z=0)から的までの距離 [m]
  final double distance;

  /// パワー100%・重さ補正1.0のときの初速 [m/s]。
  /// 的が遠いレベルほど大きくする(固定だと遠いレベルではそもそも届かない)。
  /// 目安: 標準ステータス・無風・まっすぐなら、パワー約65%で胴体の高さに届く値
  final double maxThrowSpeed;

  /// 風速の下限・上限 [m/s]。ラウンド開始時にこの範囲で一様ランダムに決まる
  final double minWindSpeed;
  final double maxWindSpeed;

  /// 飛行中に突風が吹くか(レベル5のみ)
  final bool hasGust;

  /// パワーゲージの速さ。1秒あたりの「0%→100%→0%」の往復回数
  final double gaugeSpeed;

  /// うんこステータスの中心値(0.0〜1.0)。実際の値は「中心値 ± statSpread」
  final double centerHardness;
  final double centerSize;
  final double centerWeight;
  final double centerShape;

  /// ステータスの振れ幅(中心値からの最大のずれ)
  final double statSpread;
}

/// 難易度テーブル本体(レベル1〜5)
///
/// レベル1は「ゲージ中盤(40〜70%)でまっすぐ投げれば胴体に当たる」ように調整済み。
/// test/physics_test.dart の「レベル1はクリア可能」テストで、振れ幅の端の値も含めて検証している。
/// レベル1の値を変えたら必ず `flutter test` で確認すること。
const List<DifficultyConfig> kDifficultyTable = [
  // Lv1: 近い・ほぼ無風・理想的なステータス付近・ゲージ遅い
  DifficultyConfig(
    level: 1,
    distance: 15,
    maxThrowSpeed: 18.9,
    minWindSpeed: 0,
    maxWindSpeed: 0.3,
    hasGust: false,
    gaugeSpeed: 0.45,
    centerHardness: 0.85,
    centerSize: 0.5,
    centerWeight: 0.5,
    centerShape: 0.0,
    statSpread: 0.07,
  ),
  // Lv2
  DifficultyConfig(
    level: 2,
    distance: 20,
    maxThrowSpeed: 23.5,
    minWindSpeed: 0.3,
    maxWindSpeed: 2,
    hasGust: false,
    gaugeSpeed: 0.6,
    centerHardness: 0.6,
    centerSize: 0.5,
    centerWeight: 0.5,
    centerShape: 0.2,
    statSpread: 0.18,
  ),
  // Lv3
  DifficultyConfig(
    level: 3,
    distance: 30,
    maxThrowSpeed: 29.5,
    minWindSpeed: 1,
    maxWindSpeed: 4,
    hasGust: false,
    gaugeSpeed: 0.8,
    centerHardness: 0.55,
    centerSize: 0.5,
    centerWeight: 0.5,
    centerShape: 0.35,
    statSpread: 0.28,
  ),
  // Lv4
  DifficultyConfig(
    level: 4,
    distance: 40,
    maxThrowSpeed: 35,
    minWindSpeed: 2.5,
    maxWindSpeed: 7,
    hasGust: false,
    gaugeSpeed: 1.05,
    centerHardness: 0.5,
    centerSize: 0.5,
    centerWeight: 0.5,
    centerShape: 0.45,
    statSpread: 0.38,
  ),
  // Lv5: 激ムズ。いびつ・柔らかいものが出やすいよう中心値を寄せている。突風あり
  DifficultyConfig(
    level: 5,
    distance: 55,
    maxThrowSpeed: 42.5,
    minWindSpeed: 4,
    maxWindSpeed: 10,
    hasGust: true,
    gaugeSpeed: 1.4,
    centerHardness: 0.35,
    centerSize: 0.5,
    centerWeight: 0.5,
    centerShape: 0.7,
    statSpread: 0.45,
  ),
];

/// レベル番号から設定を取り出す(範囲外は1〜5に丸める)
DifficultyConfig difficultyFor(int level) =>
    kDifficultyTable[level.clamp(1, kDifficultyTable.length) - 1];
