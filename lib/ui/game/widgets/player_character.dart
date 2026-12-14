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
    this.characterId = 'character_bloop',
    this.meltProgress = 0,
    this.ballKey,
    this.effectKey,
  });

  final double size;
  final Color color;
  final IconData effectIcon;
  final Color glowColor;
  final double glowBlurRadius;
  final double glowSpreadRadius;
  final String characterId;
  final double meltProgress;
  final Key? ballKey;
  final Key? effectKey;

  @override
  Widget build(BuildContext context) => SizedBox(
    key: ballKey,
    width: size,
    height: size,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _CharacterPainter(
              color: color,
              glowColor: glowColor,
              glowBlurRadius: glowBlurRadius,
              glowSpreadRadius: glowSpreadRadius,
              characterId: characterId,
              melt: meltProgress,
            ),
          ),
        ),
        Positioned(
          left: size * (0.17 - 0.18 * meltProgress),
          top: size * (0.6 + 0.18 * meltProgress),
          child: Icon(
            effectIcon,
            key: effectKey,
            color: const Color(0xFF111421),
            size: size * (0.24 - 0.07 * meltProgress),
          ),
        ),
      ],
    ),
  );
}

class _CharacterPainter extends CustomPainter {
  const _CharacterPainter({
    required this.color,
    required this.glowColor,
    required this.glowBlurRadius,
    required this.glowSpreadRadius,
    required this.characterId,
    required this.melt,
  });

  final Color color;
  final Color glowColor;
  final double glowBlurRadius;
  final double glowSpreadRadius;
  final String characterId;
  final double melt;

  double _between(double circle, double puddle) =>
      circle + (puddle - circle) * melt;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    if (characterId == 'character_ziggy') {
      canvas.save();
      canvas.translate(0, 58 * melt);
      canvas.scale(1, 1 - 0.55 * melt);
      final ears =
          Path()
            ..moveTo(13, 30)
            ..lineTo(8, 3)
            ..lineTo(35, 18)
            ..moveTo(65, 18)
            ..lineTo(92, 3)
            ..lineTo(87, 30);
      canvas.drawPath(ears, Paint()..color = color);
      canvas.restore();
    } else if (characterId == 'character_orbit') {
      canvas.save();
      canvas.translate(0, 58 * melt);
      canvas.scale(1, 1 - 0.55 * melt);
      final trim = Paint()..color = const Color(0xFF3B607B);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-4, 36, 16, 25),
          const Radius.circular(6),
        ),
        trim,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(88, 36, 16, 25),
          const Radius.circular(6),
        ),
        trim,
      );
      canvas.drawLine(
        const Offset(50, 14),
        const Offset(50, -3),
        Paint()
          ..color = const Color(0xFFB4FAF6)
          ..strokeWidth = 3,
      );
      canvas.drawCircle(
        const Offset(50, -4),
        4,
        Paint()..color = const Color(0xFFFFC857),
      );
      canvas.restore();
    }

    final body =
        Path()
          ..moveTo(_between(50, 50), _between(2, 58))
          ..cubicTo(
            _between(77, 75),
            _between(2, 50),
            _between(98, 102),
            _between(23, 60),
            _between(98, 104),
            _between(50, 77),
          )
          ..cubicTo(
            _between(98, 109),
            _between(77, 94),
            _between(77, 90),
            _between(98, 100),
            _between(50, 58),
            _between(98, 94),
          )
          ..cubicTo(
            _between(23, 30),
            _between(98, 88),
            _between(2, -30),
            _between(77, 101),
            _between(2, -32),
            _between(50, 90),
          )
          ..cubicTo(
            _between(2, -36),
            _between(23, 75),
            _between(23, 17),
            _between(2, 79),
            _between(50, 50),
            _between(2, 58),
          )
          ..close();
    if (glowBlurRadius > 0 || glowSpreadRadius > 0) {
      final glow = Paint()..color = glowColor;
      if (glowBlurRadius > 0) {
        glow.maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          glowBlurRadius * 50 / size.width,
        );
      }
      canvas.drawPath(body, glow);
      if (glowSpreadRadius > 0) {
        glow
          ..style = PaintingStyle.stroke
          ..strokeWidth = glowSpreadRadius * 200 / size.width;
        canvas.drawPath(body, glow);
      }
    }
    canvas.drawPath(body, Paint()..color = color);
    canvas.drawPath(
      body,
      Paint()
        ..color = const Color(0x99FFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final eyeY = _between(37, 71);
    final eyeHeight = _between(16, 11);
    final eyeX = _between(59, 70);
    if (characterId == 'character_orbit') {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(eyeX - 6, eyeY - 2, 29, eyeHeight + 4),
          const Radius.circular(7),
        ),
        Paint()..color = const Color(0xFF152438),
      );
      final eyes = Paint()..color = const Color(0xFFB4FAF6);
      canvas.drawCircle(Offset(eyeX + 1, eyeY + eyeHeight / 2), 3, eyes);
      canvas.drawCircle(Offset(eyeX + 14, eyeY + eyeHeight / 2), 3, eyes);
    } else {
      final eyes = Paint()..color = const Color(0xFF171421);
      for (var index = 0; index < 2; index++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(eyeX + 14 * index, eyeY, 7, eyeHeight),
            const Radius.circular(4),
          ),
          eyes,
        );
      }
      if (characterId == 'character_ziggy') {
        canvas.drawLine(
          Offset(eyeX - 2, eyeY - 4),
          Offset(eyeX + 7, eyeY - 1),
          Paint()
            ..color = const Color(0xFF171421)
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round,
        );
      }
      canvas.drawArc(
        Rect.fromLTWH(eyeX + 6, eyeY + eyeHeight + 2, 9, 4),
        0,
        pi,
        false,
        Paint()
          ..color = const Color(0xFF171421)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawOval(
      Rect.fromLTWH(_between(24, 40), _between(12, 63), 17, 5),
      Paint()..color = const Color(0x99FFFFFF),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CharacterPainter oldDelegate) =>
      color != oldDelegate.color ||
      glowColor != oldDelegate.glowColor ||
      glowBlurRadius != oldDelegate.glowBlurRadius ||
      glowSpreadRadius != oldDelegate.glowSpreadRadius ||
      characterId != oldDelegate.characterId ||
      melt != oldDelegate.melt;
}

class ShieldAuraPainter extends CustomPainter {
  const ShieldAuraPainter({required this.elapsed});

  final double elapsed;

  static final _field =
      Path()
        ..moveTo(40, 4)
        ..lineTo(59, 11)
        ..lineTo(72, 25)
        ..lineTo(72, 49)
        ..lineTo(62, 63)
        ..lineTo(40, 75)
        ..lineTo(18, 63)
        ..lineTo(8, 49)
        ..lineTo(8, 25)
        ..lineTo(21, 11)
        ..close();
  static final _facets =
      Path()
        ..moveTo(21, 11)
        ..lineTo(26, 16)
        ..moveTo(59, 11)
        ..lineTo(54, 16)
        ..moveTo(18, 63)
        ..lineTo(25, 59)
        ..moveTo(62, 63)
        ..lineTo(55, 59);
  static final _shard =
      Path()
        ..moveTo(40, 2)
        ..lineTo(43, 6)
        ..lineTo(40, 10)
        ..lineTo(37, 6)
        ..close();
  static final _fieldFill = Paint()..color = const Color(0x30245288);
  static final _outerGlow =
      Paint()
        ..color = const Color(0x664751A9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeJoin = StrokeJoin.round;
  static final _outline =
      Paint()
        ..color = const Color(0xFF8DEBEA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round;
  static final _facetPaint =
      Paint()
        ..color = const Color(0xFFDBC9FF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
  static final _energyPaint =
      Paint()
        ..color = const Color(0xFFBC9CFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round;
  static final _highlightPaint =
      Paint()
        ..color = const Color(0xFFFFE6A2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
  static final _shardPaint = Paint()..color = const Color(0xFFFFE6A2);
  static const _orbit = Rect.fromLTWH(-30, -30, 60, 60);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 80, size.height / 80);
    canvas.drawPath(_field, _fieldFill);
    canvas.drawPath(_field, _outerGlow);
    canvas.drawPath(_field, _outline);
    canvas.drawPath(_facets, _facetPaint);
    canvas.save();
    canvas.translate(40, 40);
    canvas.rotate(elapsed * 0.9);
    canvas.drawArc(_orbit, 0, pi / 3, false, _energyPaint);
    canvas.drawArc(_orbit, pi, pi / 3, false, _energyPaint);
    canvas.drawArc(_orbit, pi / 2, pi / 5, false, _highlightPaint);
    canvas.drawArc(_orbit, 3 * pi / 2, pi / 5, false, _highlightPaint);
    canvas.restore();
    canvas.translate(40, 40);
    canvas.rotate(-elapsed * 0.65);
    canvas.translate(-40, -40);
    for (var index = 0; index < 3; index++) {
      canvas.drawPath(_shard, _shardPaint);
      canvas.translate(40, 40);
      canvas.rotate(2 * pi / 3);
      canvas.translate(-40, -40);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ShieldAuraPainter oldDelegate) =>
      elapsed != oldDelegate.elapsed;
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
