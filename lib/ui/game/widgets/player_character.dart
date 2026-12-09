import 'dart:math';

import 'package:flutter/material.dart';

class PlayerBall extends StatelessWidget {
  const PlayerBall({
    super.key,
    required this.size,
    required this.color,
    required this.effectIcon,
    required this.glowColor,
    required this.glowBlurRadius,
    required this.glowSpreadRadius,
    this.ballKey,
    this.effectKey,
  });

  final double size;
  final Color color;
  final IconData effectIcon;
  final Color glowColor;
  final double glowBlurRadius;
  final double glowSpreadRadius;
  final Key? ballKey;
  final Key? effectKey;

  @override
  Widget build(BuildContext context) => Container(
    key: ballKey,
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      boxShadow: [
        BoxShadow(
          color: glowColor,
          blurRadius: glowBlurRadius,
          spreadRadius: glowSpreadRadius,
        ),
      ],
    ),
    child: Icon(
      effectIcon,
      key: effectKey,
      color: const Color(0xFF111421),
      size: size * 28 / 46,
    ),
  );
}

class PlayerHatPainter extends CustomPainter {
  const PlayerHatPainter({
    required this.hatId,
    required this.color,
    required this.phase,
  });

  final String hatId;
  final Color color;
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final brim = Rect.fromLTWH(7, 24, 36, 7);
    canvas.drawOval(brim, paint);

    if (hatId == 'hat_party') {
      final cone =
          Path()
            ..moveTo(13, 25)
            ..lineTo(25, 2)
            ..lineTo(37, 25)
            ..close();
      canvas.drawPath(cone, paint);
      canvas.drawCircle(const Offset(25, 2), 3, Paint()..color = Colors.white);
    } else if (hatId == 'hat_crown') {
      final crown =
          Path()
            ..moveTo(13, 23)
            ..lineTo(10, 7)
            ..lineTo(19, 14)
            ..lineTo(25, 4)
            ..lineTo(31, 14)
            ..lineTo(40, 7)
            ..lineTo(37, 23)
            ..close();
      canvas.drawPath(crown, paint);
    } else if (hatId == 'hat_mushroom') {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(21, 17, 8, 10),
          const Radius.circular(3),
        ),
        Paint()..color = Colors.white,
      );
      canvas.drawArc(const Rect.fromLTWH(10, 2, 30, 25), pi, pi, true, paint);
      canvas
        ..drawCircle(const Offset(20, 12), 2, Paint()..color = Colors.white)
        ..drawCircle(const Offset(30, 8), 2, Paint()..color = Colors.white)
        ..drawCircle(const Offset(34, 17), 1.5, Paint()..color = Colors.white);
    } else {
      final bob = sin(phase * 11) * 1.5;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(14, 14 + bob, 22, 12),
          const Radius.circular(7),
        ),
        paint,
      );
      canvas.save();
      canvas.translate(25, 11 + bob);
      canvas.rotate(sin(phase * 20) * 0.6);
      canvas.drawLine(
        const Offset(-10, 0),
        const Offset(10, 0),
        Paint()
          ..color = Colors.white
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant PlayerHatPainter oldDelegate) =>
      hatId != oldDelegate.hatId ||
      color != oldDelegate.color ||
      phase != oldDelegate.phase;
}
