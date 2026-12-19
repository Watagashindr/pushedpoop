import 'package:flutter/material.dart';

/// Canvas に文字を描く小さなヘルパー。
///
/// [anchor] は文字の箱のどこを [pos] に合わせるか(0〜1)。
///   (0, 0)=左上, (0.5, 0.5)=中央, (1, 0)=右上
/// [strokeColor] を指定すると縁取り付きで描く。
Size drawText(
  Canvas canvas,
  String text,
  Offset pos, {
  double fontSize = 14,
  Color color = Colors.white,
  FontWeight fontWeight = FontWeight.bold,
  Offset anchor = Offset.zero,
  Color? strokeColor,
  double strokeWidth = 3,
  Paint? foreground,
}) {
  TextPainter build(TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.center,
  )..layout();

  final base = TextStyle(fontSize: fontSize, fontWeight: fontWeight);
  final fill = build(
    foreground != null
        ? base.copyWith(foreground: foreground)
        : base.copyWith(color: color),
  );
  final topLeft = pos - Offset(anchor.dx * fill.width, anchor.dy * fill.height);

  if (strokeColor != null) {
    final stroke = build(
      base.copyWith(
        foreground: Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeJoin = StrokeJoin.round
          ..color = strokeColor,
      ),
    );
    stroke.paint(canvas, topLeft);
  }
  fill.paint(canvas, topLeft);
  return fill.size;
}
