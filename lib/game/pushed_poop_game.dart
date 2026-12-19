import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../config/debug_config.dart';
import '../config/difficulty_config.dart';
import '../config/physics_constants.dart';
import '../models/poop_stats.dart';
import '../models/score.dart';
import '../models/wind.dart';
import 'components/arm_painter.dart';
import 'components/effects_painter.dart';
import 'components/ground_painter.dart';
import 'components/hud_painter.dart';
import 'components/poop_painter.dart';
import 'components/target_painter.dart';
import 'physics.dart';
import 'projection.dart';
import 'vec3.dart';

/// ゲームの進行段階
enum GamePhase {
  /// 方向決め(左右スワイプ)
  aiming,

  /// パワー決め(ゲージをタップ)
  power,

  /// 投げるモーション中
  throwing,

  /// うんこが飛んでいる・転がっている
  flying,

  /// 結果が出た(演出 → リザルト表示)
  finished,
}

/// ゲーム本体。1ラウンド = 1投。
///
/// 描画はすべてこのクラスの [render] から components/ の各 Painter を呼んで行う。
/// 3D の物体は z の遠い順に並べ替えてから描く(手前のものが奥のものを隠すように)。
class PushedPoopGame extends FlameGame with TapCallbacks, DragCallbacks {
  PushedPoopGame({required this.level, this.faceBytes})
    : config = difficultyFor(level);

  /// リザルト画面のオーバーレイ名
  static const String resultOverlay = 'result';

  final int level;
  final Uint8List? faceBytes;
  final DifficultyConfig config;

  final math.Random _rng = math.Random();
  late final WindStreaks _streaks = WindStreaks(_rng);
  ui.Image? _face;

  // --- ラウンドの条件 -------------------------------------------------------
  late PoopStats stats;
  late PoopParams _params;
  late Wind wind;

  // --- 進行状態 -------------------------------------------------------------
  GamePhase phase = GamePhase.aiming;
  double _clock = 0; // ゲーム開始からの秒数(アニメ用)
  double aimAngle = 0; // 投げる方向 [rad](+で右)
  bool _dragged = false;
  double _gaugeTime = 0;
  double power = 0;
  double _throwTime = 0; // 投げモーション開始からの秒数
  PoopState? _poop; // 投げた後のうんこ(投げる前は null)
  double _accumulator = 0; // 固定タイムステップ用の時間の貯金
  double _spin = 0; // うんこの見た目の回転角
  Vec3 _cam = const Vec3(0, kAimCamY, kAimCamZ);

  // --- 結果 -----------------------------------------------------------------
  TargetHit? hit;
  ThrowOutcome? outcome;
  int score = 0;
  double _finishTime = 0;
  bool _resultShown = false;
  int _splatSeed = 0;

  double get targetZ => config.distance;

  /// ゲージの現在値(0〜1を往復する三角波)
  double get gaugeValue {
    final ph = (_gaugeTime * config.gaugeSpeed) % 1.0;
    return ph < 0.5 ? ph * 2 : 2 - ph * 2;
  }

  /// 今の風速(突風を含む)。風の時刻はうんこを投げてからの秒数
  double get windSpeedNow => wind.speedAt(_poop?.time ?? 0);

  bool get _gusting =>
      phase == GamePhase.flying && wind.isGusting(_poop?.time ?? 0);

  @override
  Color backgroundColor() => const Color(0xFF000000);

  @override
  Future<void> onLoad() async {
    final bytes = faceBytes;
    if (bytes != null) {
      try {
        _face = await decodeImageFromList(bytes);
      } catch (_) {
        _face = null; // 読めない画像ならデフォルトの顔を使う
      }
    }
    newRound();
  }

  /// 新しいラウンドを始める(うんこと風を作り直す)
  void newRound() {
    stats = PoopStats.random(_rng, config);
    _params = PoopParams.fromStats(stats);
    wind = Wind.random(_rng, config);
    phase = GamePhase.aiming;
    aimAngle = 0;
    _dragged = false;
    _gaugeTime = 0;
    power = 0;
    _throwTime = 0;
    _poop = null;
    _accumulator = 0;
    _spin = 0;
    _cam = const Vec3(0, kAimCamY, kAimCamZ);
    hit = null;
    outcome = null;
    score = 0;
    _finishTime = 0;
    _resultShown = false;
    overlays.remove(resultOverlay);
  }

  /// リザルトの「もう一回」(同じ難易度で再挑戦)
  void retry() => newRound();

  /// 疑似3Dカメラ。focal は画面サイズから決める
  Camera3D get _camera => Camera3D(
    position: _cam,
    focal: math.min(size.x * 2.2, size.y * 1.05),
    centerX: size.x / 2,
    horizonY: size.y * 0.45,
  );

  // ===========================================================================
  // 入力
  // ===========================================================================

  @override
  void onDragUpdate(DragUpdateEvent event) {
    super.onDragUpdate(event);
    if (phase != GamePhase.aiming) return;
    final maxAim = kMaxAimDeg * math.pi / 180;
    // 画面幅の70%ぶんスワイプすると、左端(-30°)から右端(+30°)まで動く
    final delta = event.canvasDelta.x / (size.x * 0.7) * (2 * maxAim);
    aimAngle = (aimAngle + delta).clamp(-maxAim, maxAim);
    _dragged = true;
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    // 指を離したら方向を確定して、パワー決めへ
    if (phase == GamePhase.aiming && _dragged) {
      phase = GamePhase.power;
      _gaugeTime = 0;
    }
  }

  @override
  void onTapDown(TapDownEvent event) {
    // タップした瞬間のゲージ値をパワーとして確定し、投げるモーションへ
    if (phase == GamePhase.power) {
      power = gaugeValue;
      phase = GamePhase.throwing;
      _throwTime = 0;
    }
  }

  // ===========================================================================
  // 更新
  // ===========================================================================

  @override
  void update(double dt) {
    super.update(dt);
    // アプリ復帰直後などの巨大な dt で物理が暴れないよう上限を付ける
    dt = math.min(dt, 0.1);
    _clock += dt;
    _streaks.update(dt, wind, windSpeedNow, _cam);

    switch (phase) {
      case GamePhase.aiming:
        break;
      case GamePhase.power:
        _gaugeTime += dt;
      case GamePhase.throwing:
        _throwTime += dt;
        if (_throwTime >= kThrowDuration * kReleaseAt) _release();
      case GamePhase.flying:
        _throwTime += dt;
        _updateFlight(dt);
      case GamePhase.finished:
        _throwTime += dt;
        _finishTime += dt;
        if (!_resultShown && _finishTime >= _resultDelay) {
          _resultShown = true;
          overlays.add(resultOverlay);
        }
    }
    _updateCamera(dt);
  }

  /// うんこが手を離れる瞬間: 初速を与えて物理計算を開始
  void _release() {
    _poop = PoopState(
      pos: kLaunchPosition,
      vel: launchVelocity(
        power: power,
        aimAngle: aimAngle,
        stats: stats,
        maxSpeed: config.maxThrowSpeed,
      ),
    );
    _accumulator = 0;
    phase = GamePhase.flying;
  }

  /// 飛行中の更新。
  ///
  /// 固定タイムステップ: 描画の dt(端末によって 1/60 や 1/120 などバラバラ)を
  /// 「貯金」して、kPhysicsDt ずつ取り出して物理を進める。
  /// こうすると、どの端末でも同じ入力なら同じ軌道になる。
  void _updateFlight(double dt) {
    var p = _poop!;
    // 転がり中は早送り(貯金を多めに入れるだけなので、軌道そのものは変わらない)
    if (p.phase == MotionPhase.rolling) dt *= kRollFastForward;
    _accumulator += dt;
    while (_accumulator >= kPhysicsDt) {
      _accumulator -= kPhysicsDt;
      p = stepPoop(p, _params, wind, kPhysicsDt);
      final h = checkTargetHit(p.pos, _params.radius, targetZ);
      if (h != null) {
        _poop = p;
        _finish(h);
        return;
      }
      if (p.phase == MotionPhase.stopped || p.time > kMaxSimTime) {
        _poop = p;
        _finish(null);
        return;
      }
    }
    _poop = p;

    // 見た目の回転(飛行中はくるくる、転がり中は転がる速さに合わせる)
    if (p.phase == MotionPhase.flying) {
      _spin += dt * (5 + 8 * stats.shape) * stats.curveDirection;
    } else if (p.phase == MotionPhase.rolling) {
      _spin += dt * p.vel.horizontalLength / _params.radius * 0.5;
    }
  }

  /// 結果確定
  void _finish(TargetHit? h) {
    hit = h;
    final p = _poop!;
    if (h == null) {
      outcome = ThrowOutcome.miss(missDistanceFrom(p.pos, targetZ));
    } else if (h.type == HitType.head) {
      outcome = const ThrowOutcome.head();
    } else {
      outcome = ThrowOutcome.body(h.point.y);
    }
    score = calculateScore(outcome!, targetZ);
    phase = GamePhase.finished;
    _finishTime = 0;
    _splatSeed = _rng.nextInt(1 << 30);
  }

  /// 結果が出てからリザルトを表示するまでの秒数(演出を見せる時間)
  double get _resultDelay => switch (outcome?.type) {
    HitType.head => 1.8,
    HitType.body => 1.4,
    _ => 1.1,
  };

  /// カメラの追従。目標位置に向かって毎フレーム少しずつ近づける(線形補間)。
  /// k = 1 - e^(-速さ×dt) にすると、フレームレートが違っても同じ速さで追従する。
  void _updateCamera(double dt) {
    final p = _poop;
    final Vec3 desired;
    if (p == null) {
      desired = const Vec3(0, kAimCamY, kAimCamZ);
    } else if (hit != null) {
      // 命中: 的の少し手前から命中箇所を見る
      desired = Vec3(hit!.point.x * 0.4, 1.9, targetZ - 4.2);
    } else {
      // うんこの後方(後ろに下がりすぎないよう kAimCamZ で止める)
      desired = Vec3(
        p.pos.x * 0.9,
        kFollowBaseY + kFollowHeightRatio * p.pos.y,
        math.max(kAimCamZ, p.pos.z - kFollowBack),
      );
    }
    final k = 1 - math.exp(-kCameraLerpSpeed * dt);
    _cam = _cam.lerp(desired, k);
  }

  // ===========================================================================
  // 演出用の値
  // ===========================================================================

  /// 画面揺れの強さ [px]
  double get _shake {
    if (phase != GamePhase.finished || hit == null) return 0;
    final a = hit!.type == HitType.head ? 18.0 : 7.0;
    return a * math.exp(-_finishTime * 3.5);
  }

  /// 命中後のリアクション(0→1)
  double get _hitReaction => hit == null ? 0 : 1 - math.exp(-_finishTime * 14);

  /// 的キャラののけぞり角
  double get _recoil {
    final h = hit;
    if (h == null) return 0;
    final side = h.point.x >= 0 ? -1.0 : 1.0; // 当たった側と反対へ傾く
    final amp = h.type == HitType.head ? 0.5 : 0.28;
    final wobble =
        math.sin(_finishTime * 12) * math.exp(-_finishTime * 3) * 0.2;
    return side *
        amp *
        (_hitReaction * (0.6 + 0.4 * math.exp(-_finishTime * 2.5)) + wobble);
  }

  // ===========================================================================
  // 描画
  // ===========================================================================

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final sz = Size(size.x, size.y);
    final cam = _camera;
    final p = _poop;

    canvas.save();
    final shake = _shake;
    if (shake > 0) {
      canvas.translate(
        math.sin(_clock * 53) * shake,
        math.cos(_clock * 47) * shake,
      );
    }

    // 1. 背景(空・地面)と風の線
    GroundPainter.paint(canvas, sz, cam, targetZ);
    _streaks.paint(canvas, cam, wind, windSpeedNow);
    if (phase == GamePhase.aiming || phase == GamePhase.power) {
      GroundPainter.paintAimGuide(canvas, cam, aimAngle);
    }

    // 2. うんこの影(地面に貼り付くので、立っている物より先に描く)
    if (p != null && hit == null) {
      final g = cam.project(Vec3(p.pos.x, 0, p.pos.z));
      if (g != null) {
        PoopPainter.paintShadow(
          canvas,
          g,
          _params.radius * cam.scaleAt(p.pos.z),
          p.pos.y - _params.radius,
        );
      }
    }

    // 3. 立体物を z の遠い順に並べ替えて描く
    final items = <(double, void Function())>[
      (
        targetZ,
        () => TargetPainter.paint(
          canvas,
          cam,
          targetZ,
          face: _face,
          recoil: _recoil,
          hitReaction: _hitReaction,
        ),
      ),
      (
        targetZ + 0.01,
        () => GroundPainter.paintFlag(
          canvas,
          cam,
          targetZ,
          wind,
          windSpeedNow,
          _clock,
        ),
      ),
      if (p != null && hit == null)
        (p.pos.z, () => _paintWorldPoop(canvas, cam, p)),
      if (hit != null)
        (
          targetZ - kBodyHalfDepth - 0.05,
          () => _paintTargetSplat(canvas, cam, hit!),
        ),
    ];
    items.sort((a, b) => b.$1.compareTo(a.$1));
    for (final item in items) {
      item.$2();
    }

    // 4. デバッグ表示
    if (kDebugShowHitbox) {
      TargetPainter.paintHitbox(canvas, cam, targetZ);
      if (p != null) {
        final c = cam.project(p.pos);
        if (c != null) {
          canvas.drawCircle(
            c,
            _params.radius * cam.scaleAt(p.pos.z),
            Paint()
              ..style = PaintingStyle.stroke
              ..color = Colors.cyanAccent,
          );
        }
      }
    }
    if (kDebugShowTrajectory &&
        (phase == GamePhase.aiming || phase == GamePhase.power)) {
      _paintPrediction(canvas, cam);
    }

    // 5. 手前の腕(画面座標で描く)
    _paintArm(canvas, sz, cam);
    canvas.restore();

    // 6. 演出(フラッシュ・大きな文字)
    _paintFinishEffects(canvas, sz);

    // 7. HUD・ゲージ・操作説明
    HudPainter.paint(
      canvas,
      sz,
      level: level,
      wind: wind,
      windSpeedNow: windSpeedNow,
      gusting: _gusting,
      stats: stats,
      targetDistance: targetZ,
      flightDistance: p?.pos.horizontalLength,
    );
    switch (phase) {
      case GamePhase.aiming:
        final deg = (aimAngle * 180 / math.pi).round();
        final dirText = deg == 0
            ? 'まっすぐ'
            : (deg > 0 ? '右 $deg°' : '左 ${-deg}°');
        HudPainter.paintHint(
          canvas,
          Size(sz.width, sz.height * 0.95),
          '方向: $dirText',
        );
        HudPainter.paintHint(canvas, sz, '← 左右にスワイプして方向を決める →');
      case GamePhase.power:
        HudPainter.paintGauge(canvas, sz, gaugeValue);
        HudPainter.paintHint(canvas, sz, 'タップでパワー決定!');
      case GamePhase.throwing:
      case GamePhase.flying:
      case GamePhase.finished:
        break;
    }
  }

  /// 飛んでいるうんこ
  void _paintWorldPoop(Canvas canvas, Camera3D cam, PoopState p) {
    final r = _params.radius * cam.scaleAt(p.pos.z);
    if (p.splatted) {
      // 地面でべちゃっと潰れた
      final c = cam.project(p.pos.withY(_params.radius * 0.4));
      if (c != null) PoopPainter.paint(canvas, c, r, stats, squash: 1);
      return;
    }
    final c = cam.project(p.pos);
    if (c != null) PoopPainter.paint(canvas, c, r, stats, rotation: _spin);
  }

  /// 的に命中した「べちゃっ」。キャラののけぞりに合わせて一緒に回す
  void _paintTargetSplat(Canvas canvas, Camera3D cam, TargetHit h) {
    final feet = cam.project(Vec3(0, 0, targetZ));
    final at = cam.project(
      Vec3(h.point.x, h.point.y, targetZ - kBodyHalfDepth),
    );
    if (feet == null || at == null) return;
    // 足元を中心に recoil だけ回転させた位置
    final rel = at - feet;
    final c = math.cos(_recoil);
    final s = math.sin(_recoil);
    final pos = feet + Offset(rel.dx * c - rel.dy * s, rel.dx * s + rel.dy * c);
    final size =
        (h.type == HitType.head ? 0.13 : 0.17) *
        (0.7 + stats.size * 0.6) *
        cam.scaleAt(targetZ);
    EffectsPainter.paintSplat(
      canvas,
      pos,
      size,
      PoopPainter.bodyColor(stats.hardness),
      _finishTime,
      _splatSeed,
    );
    EffectsPainter.paintSplatText(canvas, pos, _finishTime);
  }

  /// 手前の腕。投げる前はうんこを手のひらに乗せ、モーション中は持ったまま振る
  void _paintArm(Canvas canvas, Size sz, Camera3D cam) {
    final releasePoint =
        cam.project(kLaunchPosition) ?? Offset(sz.width / 2, sz.height / 2);
    final ArmPose pose;
    final bool holding;
    switch (phase) {
      case GamePhase.aiming:
      case GamePhase.power:
        pose = ArmPainter.poseAt(0, sz, releasePoint);
        holding = true;
      case GamePhase.throwing:
        pose = ArmPainter.poseAt(_throwTime / kThrowDuration, sz, releasePoint);
        holding = true;
      case GamePhase.flying:
      case GamePhase.finished:
        if (_throwTime >= kThrowDuration) return;
        pose = ArmPainter.poseAt(_throwTime / kThrowDuration, sz, releasePoint);
        holding = false;
    }
    // 手に持っているときの見た目の半径(手前ほど大きい)
    final heldR = _params.radius * (cam.focal / -kAimCamZ) * (pose.scale / 0.8);
    ArmPainter.paint(
      canvas,
      sz,
      pose,
      holding
          ? (c) => PoopPainter.paint(
              c,
              ArmPainter.heldPoopCenter(pose, sz),
              heldR,
              stats,
              rotation: -0.15,
            )
          : null,
    );
  }

  /// デバッグ: 今の方向・パワーで投げたときの予測軌道
  void _paintPrediction(Canvas canvas, Camera3D cam) {
    final sim = simulateThrow(
      stats: stats,
      wind: wind,
      power: phase == GamePhase.power ? gaugeValue : 0.55,
      aimAngle: aimAngle,
      targetZ: targetZ,
      maxSpeed: config.maxThrowSpeed,
    );
    final dot = Paint()..color = Colors.yellowAccent;
    for (var i = 0; i < sim.path.length; i += 6) {
      final c = cam.project(sim.path[i]);
      if (c != null) canvas.drawCircle(c, 2.5, dot);
    }
  }

  /// 結果が出た直後の演出
  void _paintFinishEffects(Canvas canvas, Size sz) {
    if (phase != GamePhase.finished || outcome == null) return;
    final t = _finishTime;
    switch (outcome!.type) {
      case HitType.head:
        // 白 → 金色に変わりながら消えるフラッシュ
        final flashColor = Color.lerp(
          Colors.white,
          const Color(0xFFFFD700),
          (t * 5).clamp(0.0, 1.0),
        )!;
        EffectsPainter.paintFlash(canvas, sz, flashColor, 0.9 - t * 1.6);
        EffectsPainter.paintBigText(canvas, sz, 'HEADSHOT!!', t, gold: true);
      case HitType.body:
        EffectsPainter.paintFlash(canvas, sz, Colors.white, 0.35 - t * 1.4);
        if (!_resultShown) {
          EffectsPainter.paintBigText(canvas, sz, '命中!', t, gold: false);
        }
      case HitType.miss:
        if (!_resultShown) {
          final text = (_poop?.splatted ?? false) ? 'べちゃっ…' : 'ハズレ…';
          EffectsPainter.paintBigText(canvas, sz, text, t, gold: false);
        }
    }
  }
}
