enum ObstacleType { block, spike, pillar }

class Obstacle {
  Obstacle({
    required this.x,
    required this.y,
    this.type = ObstacleType.block,
    this.width = 24,
    this.height = 80,
    this.scored = false,
    this.perfectlyJumped = false,
  });

  double x;
  final double y;
  final ObstacleType type;
  final double width;
  final double height;
  bool scored;
  bool perfectlyJumped;
}
