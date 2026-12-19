import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pushedpoop/main.dart';

void main() {
  testWidgets('ホーム画面にタイトル・難易度・スタート・アップロードが表示される', (tester) async {
    await tester.pumpWidget(const PushedPoopApp());
    await tester.pump();

    expect(find.text('pushedpoop'), findsOneWidget);
    expect(find.text('スタート'), findsOneWidget);
    expect(find.text('的の顔画像をアップロード'), findsOneWidget);
    expect(find.byType(SegmentedButton<int>), findsOneWidget);

    // スタートボタンがアップロードボタンより上にある
    final start = tester.getCenter(find.text('スタート'));
    final upload = tester.getCenter(find.text('的の顔画像をアップロード'));
    expect(start.dy, lessThan(upload.dy));
  });
}
