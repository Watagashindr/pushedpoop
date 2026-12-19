import 'package:flutter_test/flutter_test.dart';
import 'package:pushedpoop/config/physics_constants.dart';
import 'package:pushedpoop/models/score.dart';

void main() {
  const distance = 15.0;

  test('ヘッドショットは 530,000 点固定', () {
    expect(calculateScore(const ThrowOutcome.head(), distance), 530000);
    expect(calculateScore(const ThrowOutcome.head(), 55), 530000);
  });

  group('胴体命中', () {
    test('足元で 10,000 点、肩で 99,999 点', () {
      expect(calculateScore(const ThrowOutcome.body(0), distance), 10000);
      expect(
        calculateScore(const ThrowOutcome.body(kBodyTop), distance),
        99999,
      );
    });

    test('頭に近いほど高い', () {
      final low = calculateScore(const ThrowOutcome.body(0.5), distance);
      final high = calculateScore(const ThrowOutcome.body(1.2), distance);
      expect(high, greaterThan(low));
    });

    test('範囲外の高さでも上限・下限に収まる', () {
      expect(calculateScore(const ThrowOutcome.body(5), distance), 99999);
      expect(calculateScore(const ThrowOutcome.body(-1), distance), 10000);
    });
  });

  group('ハズレ', () {
    test('的の足元で止まれば 9,999 点', () {
      expect(calculateScore(const ThrowOutcome.miss(0), distance), 9999);
    });

    test('近いほど高く、遠すぎると 0 点', () {
      final near = calculateScore(const ThrowOutcome.miss(1), distance);
      final far = calculateScore(const ThrowOutcome.miss(8), distance);
      expect(near, greaterThan(far));
      expect(calculateScore(const ThrowOutcome.miss(100), distance), 0);
    });
  });

  test('優先順位: どのハズレ < どの胴体命中 < ヘッドショット', () {
    var maxMiss = 0;
    for (var d = 0.0; d <= 30; d += 0.1) {
      final s = calculateScore(ThrowOutcome.miss(d), distance);
      if (s > maxMiss) maxMiss = s;
    }
    var minBody = 1 << 30;
    var maxBody = 0;
    for (var y = 0.0; y <= kBodyTop; y += 0.01) {
      final s = calculateScore(ThrowOutcome.body(y), distance);
      if (s < minBody) minBody = s;
      if (s > maxBody) maxBody = s;
    }
    expect(maxMiss, lessThan(minBody));
    expect(maxBody, lessThan(kHeadshotScore));
  });

  test('3桁区切り', () {
    expect(formatScore(530000), '530,000');
    expect(formatScore(99999), '99,999');
    expect(formatScore(0), '0');
    expect(formatScore(1234567), '1,234,567');
  });
}
