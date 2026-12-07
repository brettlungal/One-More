import '../../home/progress_store.dart';

class RunDifficulty {
  const RunDifficulty({required this.mode, required this.elapsed});

  final RunMode mode;
  final double elapsed;

  double get progress {
    final rampDuration = mode == RunMode.sprint ? 60.0 : 120.0;
    return (elapsed / rampDuration).clamp(0.0, 1.0).toDouble();
  }

  double get speed =>
      mode == RunMode.sprint ? 275 + 115 * progress : 255 + 105 * progress;

  double get spawnInterval =>
      mode == RunMode.sprint ? 1.15 - 0.23 * progress : 1.35 - 0.30 * progress;

  double get obstaclePairChance => 0.12 + 0.12 * progress;

  int get level => 1 + (progress * 4).floor();
}
