import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:pushedpoop/config/difficulty_config.dart';
import 'package:pushedpoop/config/physics_constants.dart';
import 'package:pushedpoop/game/physics.dart';
import 'package:pushedpoop/game/projection.dart';
import 'package:pushedpoop/game/vec3.dart';
import 'package:pushedpoop/models/poop_stats.dart';
import 'package:pushedpoop/models/score.dart';
import 'package:pushedpoop/models/wind.dart';

/// レベルに依存しないテストで使う最大速度
const double _maxSpeed = 18.9;

const _normal = PoopStats(hardness: 0.6, size: 0.5, weight: 0.5, shape: 0);

/// まっすぐ・無風で投げて、最終位置を返す
Vec3 _landing(PoopStats stats, double power, {Wind wind = Wind.calm}) {
  return simulateThrow(
    stats: stats,
    wind: wind,
    power: power,
    aimAngle: 0,
    targetZ: 1000, // 的に当たらないよう遠くに置く
    maxSpeed: _maxSpeed,
  ).path.last;
}

void main() {
  group('初速', () {
    test('パワーが大きいほど初速が大きい', () {
      final a = launchVelocity(
        power: 0.3,
        aimAngle: 0,
        stats: _normal,
        maxSpeed: _maxSpeed,
      );
      final b = launchVelocity(
        power: 0.8,
        aimAngle: 0,
        stats: _normal,
        maxSpeed: _maxSpeed,
      );
      expect(b.length, greaterThan(a.length));
    });

    test('重いほど同じパワーでも初速が小さい', () {
      final light = launchVelocity(
        power: 0.5,
        aimAngle: 0,
        maxSpeed: _maxSpeed,
        stats: const PoopStats(hardness: 0.5, size: 0.5, weight: 0, shape: 0),
      );
      final heavy = launchVelocity(
        power: 0.5,
        aimAngle: 0,
        maxSpeed: _maxSpeed,
        stats: const PoopStats(hardness: 0.5, size: 0.5, weight: 1, shape: 0),
      );
      expect(heavy.length, lessThan(light.length));
    });

    test('水平角がプラスなら右(+x)へ飛ぶ', () {
      final v = launchVelocity(
        power: 0.5,
        aimAngle: 20 * math.pi / 180,
        maxSpeed: _maxSpeed,
        stats: _normal,
      );
      expect(v.x, greaterThan(0));
      expect(v.z, greaterThan(0));
    });
  });

  group('飛行', () {
    test('無風・きれいな形ならまっすぐ飛ぶ', () {
      final end = _landing(_normal, 0.5);
      expect(end.x.abs(), lessThan(1e-9));
      expect(end.z, greaterThan(3));
    });

    test('横風で流される(大きくて軽いほど流される)', () {
      const wind = Wind(direction: math.pi / 2, speed: 5); // 右向きの風
      final bigLight = _landing(
        const PoopStats(hardness: 0.6, size: 1, weight: 0, shape: 0),
        0.5,
        wind: wind,
      );
      final smallHeavy = _landing(
        const PoopStats(hardness: 0.6, size: 0, weight: 1, shape: 0),
        0.5,
        wind: wind,
      );
      expect(bigLight.x, greaterThan(0));
      expect(smallHeavy.x, greaterThan(0));
      expect(bigLight.x, greaterThan(smallHeavy.x));
    });

    test('いびつな形はカーブの向きに曲がる', () {
      final right = _landing(
        const PoopStats(
          hardness: 0.6,
          size: 0.5,
          weight: 0.5,
          shape: 1,
          curveDirection: 1,
        ),
        0.6,
      );
      final left = _landing(
        const PoopStats(
          hardness: 0.6,
          size: 0.5,
          weight: 0.5,
          shape: 1,
          curveDirection: -1,
        ),
        0.6,
      );
      expect(right.x, greaterThan(0.5));
      expect(left.x, lessThan(-0.5));
    });

    test('柔らかいと着地で止まり(べちゃっ)、硬いと転がって遠くまで行く', () {
      const soft = PoopStats(hardness: 0.1, size: 0.5, weight: 0.5, shape: 0);
      const hard = PoopStats(hardness: 0.9, size: 0.5, weight: 0.5, shape: 0);
      final softSim = simulateThrow(
        stats: soft,
        wind: Wind.calm,
        power: 0.5,
        aimAngle: 0,
        targetZ: 1000,
        maxSpeed: _maxSpeed,
      );
      final hardEnd = _landing(hard, 0.5);
      expect(softSim.path.last.z, lessThan(hardEnd.z));

      // 柔らかいうんこは最初に地面に触れた位置で止まっている
      final params = PoopParams.fromStats(soft);
      final firstTouch = softSim.path.indexWhere((p) => p.y <= params.radius);
      expect(firstTouch, softSim.path.length - 1);
    });

    test('固定タイムステップ: 同じ入力なら必ず同じ結果', () {
      final a = _landing(_normal, 0.55);
      final b = _landing(_normal, 0.55);
      expect(a.x, b.x);
      expect(a.z, b.z);
    });

    test('突風中は風速が上がる', () {
      const wind = Wind(direction: 0, speed: 5, gustStart: 0.5);
      expect(wind.speedAt(0.2), 5);
      expect(wind.speedAt(0.5 + kGustDuration / 2), greaterThan(5));
      expect(wind.speedAt(0.5 + kGustDuration + 0.1), 5);
    });
  });

  group('当たり判定', () {
    const z = 15.0;
    const r = 0.1;

    test('頭の中心はヘッドショット', () {
      expect(checkTargetHit(headCenter(z), r, z)?.type, HitType.head);
    });

    test('胴体の中心は胴体命中', () {
      final hit = checkTargetHit(const Vec3(0, 1.0, z), r, z);
      expect(hit?.type, HitType.body);
      expect(hit!.point.y, closeTo(1.0, 1e-9));
    });

    test('うんこの半径ぶん離れていても当たる', () {
      const pos = Vec3(kBodyHalfWidth + r * 0.9, 1.0, z);
      expect(checkTargetHit(pos, r, z)?.type, HitType.body);
    });

    test('遠く離れていれば当たらない', () {
      expect(checkTargetHit(const Vec3(2, 1, z), r, z), isNull);
      expect(checkTargetHit(const Vec3(0, 3, z), r, z), isNull);
      expect(checkTargetHit(const Vec3(0, 1, z - 2), r, z), isNull);
    });
  });

  group('疑似3D投影', () {
    const cam = Camera3D(
      position: Vec3(0, 2, -3),
      focal: 600,
      centerX: 200,
      horizonY: 300,
    );

    test('カメラと同じ高さ・正面の点は画面中央の地平線上に来る', () {
      final p = cam.project(const Vec3(0, 2, 10))!;
      expect(p.dx, closeTo(200, 1e-9));
      expect(p.dy, closeTo(300, 1e-9));
    });

    test('遠いものほど小さく、地平線に近づく', () {
      final near = cam.project(const Vec3(1, 0, 5))!;
      final far = cam.project(const Vec3(1, 0, 50))!;
      expect(cam.scaleAt(50), lessThan(cam.scaleAt(5)));
      expect((far.dy - 300).abs(), lessThan((near.dy - 300).abs()));
      expect((far.dx - 200).abs(), lessThan((near.dx - 200).abs()));
    });

    test('カメラより後ろの点は投影しない', () {
      expect(cam.project(const Vec3(0, 0, -5)), isNull);
    });
  });

  group('レベル1はクリア可能', () {
    // ゲージ 40〜70% でまっすぐ投げれば、ステータス・風がどんな値でも
    // 胴体以上に命中することを確認する。
    final c = difficultyFor(1);
    final s = c.statSpread;
    double cl(double v) => v.clamp(0.0, 1.0);

    test('振れ幅の端の値の全組み合わせ × 最大風速8方向で命中する', () {
      for (var p100 = 40; p100 <= 70; p100 += 2) {
        for (final h in [cl(c.centerHardness - s), cl(c.centerHardness + s)]) {
          for (final size in [cl(c.centerSize - s), cl(c.centerSize + s)]) {
            for (final w in [cl(c.centerWeight - s), cl(c.centerWeight + s)]) {
              for (final shape in [
                cl(c.centerShape - s),
                cl(c.centerShape + s),
              ]) {
                for (final dir in [1.0, -1.0]) {
                  for (var wd = 0; wd < 8; wd++) {
                    final stats = PoopStats(
                      hardness: h,
                      size: size,
                      weight: w,
                      shape: shape,
                      curveDirection: dir,
                    );
                    final wind = Wind(
                      direction: wd * math.pi / 4,
                      speed: c.maxWindSpeed,
                    );
                    final sim = simulateThrow(
                      stats: stats,
                      wind: wind,
                      power: p100 / 100,
                      aimAngle: 0,
                      targetZ: c.distance,
                      maxSpeed: c.maxThrowSpeed,
                    );
                    expect(
                      sim.outcome.type,
                      isNot(HitType.miss),
                      reason:
                          'power=$p100% h=$h size=$size w=$w '
                          'shape=$shape wind=${wd * 45}°',
                    );
                  }
                }
              }
            }
          }
        }
      }
    });

    test('ランダム生成したラウンドでも 40〜70% で命中する', () {
      final rng = math.Random(530);
      for (var i = 0; i < 300; i++) {
        final stats = PoopStats.random(rng, c);
        final wind = Wind.random(rng, c);
        final power = 0.4 + rng.nextDouble() * 0.3;
        final sim = simulateThrow(
          stats: stats,
          wind: wind,
          power: power,
          aimAngle: 0,
          targetZ: c.distance,
          maxSpeed: c.maxThrowSpeed,
        );
        expect(sim.outcome.type, isNot(HitType.miss), reason: 'power=$power');
      }
    });
  });

  group('全レベルで的まで届く', () {
    // 最悪条件(最大の向かい風+突風、重い/軽いうんこ×大きいうんこ)でも、
    // パワー100%なら空中で的の位置まで届くこと。
    for (final c in kDifficultyTable) {
      test('Lv${c.level}(${c.distance.toInt()}m)', () {
        double cl(double v) => v.clamp(0.0, 1.0);
        final headwind = Wind(
          direction: math.pi, // 的から手前に向かって吹く
          speed: c.maxWindSpeed,
          gustStart: c.hasGust ? 0.3 : null,
        );
        for (final w in [
          cl(c.centerWeight - c.statSpread),
          cl(c.centerWeight + c.statSpread),
        ]) {
          final stats = PoopStats(
            hardness: 0.6,
            size: cl(c.centerSize + c.statSpread),
            weight: w,
            shape: 0,
          );
          final sim = simulateThrow(
            stats: stats,
            wind: headwind,
            power: 1.0,
            aimAngle: 0,
            targetZ: 10000, // 的に当てずに軌道だけ見る
            maxSpeed: c.maxThrowSpeed,
          );
          final reached = sim.path.any((p) => p.z >= c.distance && p.y > 0.2);
          expect(reached, isTrue, reason: 'weight=$w');
        }
      });
    }
  });
}
