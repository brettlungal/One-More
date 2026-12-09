enum PickupType { coin, bonusCoin, shield, groundSlam, mushroom }

class Pickup {
  Pickup({required this.x, required this.y, required this.type});

  double x;
  final double y;
  final PickupType type;
  bool collected = false;
}
