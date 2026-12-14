import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/ui/track_style.dart';
import '../../game/widgets/player_character.dart';
import '../progress_store.dart';

class Pulse extends StatefulWidget {
  const Pulse({
    super.key,
    this.isAnimating = true,
    this.color = TrackStyle.coral,
    this.size = 240,
    this.trail,
    this.effect,
    this.hat,
    this.characterId = 'character_bloop',
  });

  final bool isAnimating;
  final Color color;
  final double size;
  final CosmeticItem? trail;
  final CosmeticItem? effect;
  final CosmeticItem? hat;
  final String characterId;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    if (widget.isAnimating) _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant Pulse oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.isAnimating && !oldWidget.isAnimating) {
      _controller.repeat();
    } else if (!widget.isAnimating && oldWidget.isAnimating) {
      _controller.stop();
    }
  }

  Widget _buildRing(double delay, bool isAnimating) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final opacityModifier = isAnimating ? 0.8 : 0;
        final progress = (_controller.value + delay) % 1.0;
        final scale = 1.0 + progress * 1.5;
        final opacity = (1.0 - progress) * opacityModifier;

        return Transform.scale(
          scale: scale,
          child: Opacity(opacity: opacity, child: child),
        );
      },
      child: Container(
        key: const ValueKey('menu-pulse-ring'),
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: (widget.effect?.color ?? widget.color).withValues(
              alpha: 0.55,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTrailParticle(int index, CosmeticItem trail, double ballSize) =>
      AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final progress = (_controller.value + index / 6) % 1;
          final particleSize = 11 + progress * 5;
          final center = widget.size / 2;
          final verticalDrift =
              sin((_controller.value + index / 6) * 2 * 3.14159) *
              widget.size *
              0.06;
          return Positioned(
            left:
                center -
                ballSize / 2 -
                particleSize / 2 -
                8 -
                progress * widget.size * 0.28,
            top: center - particleSize / 2 + verticalDrift,
            child: Opacity(
              opacity: (0.82 * (1 - progress)).clamp(0.0, 1.0),
              child: Icon(
                trail.icon,
                key: index == 0 ? ValueKey('menu-trail-${trail.id}') : null,
                color: trail.color,
                size: particleSize,
              ),
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    const ballSize = 46.0;
    final effect = widget.effect;
    final hat = widget.hat;
    final trail = widget.trail;
    final activeTrail =
        trail != null && trail.id != 'trail_none'
            ? trail
            : effect?.id == 'effect_flower'
            ? effect
            : null;
    return Center(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (activeTrail == null) ...[
              _buildRing(0.5, widget.isAnimating),
              _buildRing(1, widget.isAnimating),
            ],
            Hero(
              tag: 'game-pulse',
              child: PlayerBall(
                ballKey: const ValueKey('menu-character'),
                effectKey:
                    effect == null
                        ? null
                        : ValueKey('menu-effect-${effect.id}'),
                size: ballSize,
                characterId: widget.characterId,
                color: widget.color,
                effectIcon: effect?.icon ?? Icons.circle_rounded,
                glowColor: widget.color.withValues(alpha: 0.35),
                glowBlurRadius: 24,
                glowSpreadRadius: 4,
              ),
            ),
            if (activeTrail != null)
              for (var index = 0; index < 6; index++)
                _buildTrailParticle(index, activeTrail, ballSize),
            if (hat != null && hat.id != 'hat_none')
              Positioned(
                left: widget.size / 2 - ballSize / 2 - 2,
                top: widget.size / 2 - ballSize / 2 - 25,
                child: AnimatedBuilder(
                  animation: _controller,
                  builder:
                      (context, child) => CustomPaint(
                        key: ValueKey('menu-hat-${hat.id}'),
                        size: const Size(50, 34),
                        painter: PlayerHatPainter(
                          hatId: hat.id,
                          color: hat.color,
                          phase: _controller.value * 1.8,
                        ),
                      ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
