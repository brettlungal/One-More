import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/obstacle.dart';

class ObstacleCharacterPainter extends CustomPainter {
  const ObstacleCharacterPainter({
    required this.type,
    required this.color,
    required this.cleanEdges,
    required this.elapsed,
  });

  final ObstacleType type;
  final Color color;
  final bool cleanEdges;
  final double elapsed;

  static const _ink = Color(0xFF151322);

  @override
  void paint(Canvas canvas, Size size) {
    if (type == ObstacleType.overhead) {
      _paintSlideMonster(canvas, size);
      return;
    }

    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final skin = Paint()..color = color;
    final shade = Paint()..color = Color.lerp(color, _ink, 0.45)!;
    final outline =
        Paint()
          ..color = _ink.withValues(alpha: 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = cleanEdges ? 3 : 4;

    switch (type) {
      case ObstacleType.block:
        final arms = Paint()..color = Color.lerp(color, _ink, 0.25)!;
        canvas.drawOval(const Rect.fromLTRB(2, 45, 28, 79), arms);
        canvas.drawOval(const Rect.fromLTRB(72, 45, 98, 79), arms);
        canvas.drawOval(const Rect.fromLTRB(18, 82, 44, 99), shade);
        canvas.drawOval(const Rect.fromLTRB(56, 82, 82, 99), shade);
        final horns =
            Path()
              ..moveTo(18, 30)
              ..lineTo(17, 3)
              ..lineTo(39, 20)
              ..lineTo(61, 20)
              ..lineTo(83, 3)
              ..lineTo(82, 30)
              ..close();
        canvas.drawPath(horns, skin);
        canvas.drawPath(horns, outline);
        final body = RRect.fromRectAndRadius(
          const Rect.fromLTRB(15, 20, 85, 91),
          Radius.circular(cleanEdges ? 14 : 27),
        );
        canvas.drawRRect(body, skin);
        canvas.drawRRect(body, outline);
        final clawLift = math.sin(elapsed * 5) * 4;
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(12, 70 + clawLift),
            width: 21,
            height: 22,
          ),
          shade,
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(88, 70 - clawLift),
            width: 21,
            height: 22,
          ),
          shade,
        );
        _eye(canvas, const Offset(50, 43), 23, 21);
        _mouth(canvas, const Rect.fromLTRB(36, 61, 64, 77), fangs: true);
        canvas.drawLine(const Offset(38, 28), const Offset(61, 25), outline);
      case ObstacleType.spike:
        final body =
            Path()
              ..moveTo(2, 98)
              ..lineTo(20, 62)
              ..lineTo(28, 70)
              ..lineTo(50, 3)
              ..lineTo(72, 70)
              ..lineTo(80, 62)
              ..lineTo(98, 98)
              ..close();
        canvas.drawPath(body, skin);
        canvas.drawPath(body, outline);
        canvas.drawOval(const Rect.fromLTRB(24, 66, 76, 98), shade);
        _eye(canvas, const Offset(38, 75), 15, 12);
        _eye(canvas, const Offset(62, 75), 15, 12);
        _mouth(canvas, const Rect.fromLTRB(40, 85, 60, 94), fangs: true);
        for (final x in [20.0, 30.0, 70.0, 80.0]) {
          canvas.drawLine(Offset(x, 92), Offset(x - 3, 98), outline);
        }
      case ObstacleType.pillar:
        final sway = math.sin(elapsed * 3) * 4;
        for (final segment in [88.0, 72.0, 56.0, 40.0]) {
          final x = 50 + (segment == 72 || segment == 40 ? sway : -sway);
          final ring = Rect.fromCenter(
            center: Offset(x, segment),
            width: 66,
            height: 25,
          );
          canvas.drawOval(ring, skin);
          canvas.drawOval(ring, outline);
        }
        canvas.drawLine(const Offset(37, 17), const Offset(29, 4), outline);
        canvas.drawLine(const Offset(63, 17), const Offset(71, 4), outline);
        canvas.drawCircle(const Offset(29, 4), 4, skin);
        canvas.drawCircle(const Offset(71, 4), 4, skin);
        final head = RRect.fromRectAndRadius(
          const Rect.fromLTRB(9, 13, 91, 48),
          const Radius.circular(18),
        );
        canvas.drawRRect(head, skin);
        canvas.drawRRect(head, outline);
        _eye(canvas, const Offset(33, 27), 19, 14);
        _eye(canvas, const Offset(67, 27), 19, 14);
        _mouth(canvas, const Rect.fromLTRB(40, 37, 60, 44), fangs: false);
      case ObstacleType.overhead:
        break;
    }
    canvas.restore();
  }

  void _eye(Canvas canvas, Offset center, double width, double height) {
    final blink = math.sin(elapsed * 2.3) > 0.97;
    canvas.drawOval(
      Rect.fromCenter(
        center: center,
        width: width,
        height: blink ? 2.5 : height,
      ),
      Paint()..color = Colors.white,
    );
    if (!blink) {
      canvas.drawCircle(
        center + Offset(-width * 0.12, height * 0.05),
        width * 0.18,
        Paint()..color = _ink,
      );
    }
  }

  void _mouth(Canvas canvas, Rect rect, {required bool fangs}) {
    canvas.drawOval(rect, Paint()..color = _ink);
    if (fangs) {
      for (final x in [
        rect.left + rect.width * 0.28,
        rect.right - rect.width * 0.28,
      ]) {
        final tooth =
            Path()
              ..moveTo(x - 3, rect.top + 2)
              ..lineTo(x + 3, rect.top + 2)
              ..lineTo(x, rect.center.dy + 2)
              ..close();
        canvas.drawPath(tooth, Paint()..color = Colors.white);
      }
    }
  }

  void _paintSlideMonster(Canvas canvas, Size size) {
    final cyan = Color.lerp(color, const Color(0xFF44DDEA), 0.75)!;
    final fieldBottom = size.height - 38;
    final field = Rect.fromLTWH(0, 0, size.width, fieldBottom);
    canvas.drawRect(field, Paint()..color = cyan.withValues(alpha: 0.18));
    final rail =
        Paint()
          ..color = const Color(0xFF8CFAFF).withValues(alpha: 0.85)
          ..strokeWidth = 2;
    canvas.drawLine(Offset.zero, Offset(0, fieldBottom), rail);
    canvas.drawLine(
      Offset(size.width, 0),
      Offset(size.width, fieldBottom),
      rail,
    );

    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(2, size.height - 99, size.width - 4, 95),
      Radius.circular(size.width * 0.36),
    );
    canvas.drawRRect(body, Paint()..color = cyan);
    canvas.drawRRect(
      body,
      Paint()
        ..color = _ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    canvas.save();
    canvas.translate(0, size.height - 99);
    canvas.scale(size.width / 100, 0.95);
    _eye(canvas, const Offset(25, 33), 17, 16);
    _eye(canvas, const Offset(50, 25), 21, 20);
    _eye(canvas, const Offset(75, 33), 17, 16);
    _mouth(canvas, const Rect.fromLTRB(27, 55, 73, 78), fangs: true);
    canvas.restore();

    final mouthEdge =
        Paint()
          ..color = const Color(0xFFB7FFFF)
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round;
    for (final x in [size.width * 0.28, size.width * 0.72]) {
      final y = size.height - 13 + math.sin(elapsed * 5) * 2;
      canvas.drawLine(Offset(x - 5, y - 5), Offset(x, y), mouthEdge);
      canvas.drawLine(Offset(x, y), Offset(x + 5, y - 5), mouthEdge);
    }
  }

  @override
  bool shouldRepaint(covariant ObstacleCharacterPainter oldDelegate) =>
      type != oldDelegate.type ||
      color != oldDelegate.color ||
      cleanEdges != oldDelegate.cleanEdges ||
      elapsed != oldDelegate.elapsed;
}
