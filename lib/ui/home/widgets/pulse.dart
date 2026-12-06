import 'package:flutter/material.dart';

class Pulse extends StatefulWidget {
  const Pulse({
    super.key,
    this.isAnimating = true,
    this.color = const Color(0xFFFF5C67),
    this.size = 240,
  });

  final bool isAnimating;
  final Color color;
  final double size;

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
        final scale = 1.0 + progress * 3.5;
        final opacity = (1.0 - progress) * opacityModifier;

        return Transform.scale(
          scale: scale,
          child: Opacity(opacity: opacity, child: child),
        );
      },
      child: Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: widget.color, width: 2),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final diameter = widget.size * 0.21;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          _buildRing(0.5, widget.isAnimating),
          _buildRing(1, widget.isAnimating),
          Hero(
            tag: 'game-pulse',
            child: Container(
              width: diameter,
              height: diameter,
              decoration: BoxDecoration(
                color: widget.color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: widget.color.withValues(alpha: 0.33),
                    blurRadius: 20,
                    spreadRadius: 4,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
