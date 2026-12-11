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
      mode == RunMode.sprint ? 280 + 150 * progress : 230 + 190 * progress;

  double get spawnInterval =>
      mode == RunMode.sprint ? 1.15 - 0.30 * progress : 1.45 - 0.55 * progress;

  double get bonusCoinChance => 0.08 + 0.32 * progress;

  double get jumpRecovery =>
      mode == RunMode.sprint ? 0.10 + 0.22 * progress : 0.08 + 0.28 * progress;

  bool get slidesUnlocked => elapsed >= (mode == RunMode.sprint ? 8 : 18);

  double get patternProgress =>
      ((elapsed - (mode == RunMode.sprint ? 8 : 18)) /
              (mode == RunMode.sprint ? 52 : 162))
          .clamp(0.0, 1.0)
          .toDouble();

  int get level => 1 + (progress * 4).floor();
}
