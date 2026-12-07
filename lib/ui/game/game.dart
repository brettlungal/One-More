import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../services/ads_service.dart';
import '../core/ui/track_style.dart';
import '../home/progress_store.dart';
import 'models/obstacle.dart';
import 'models/pickup.dart';
import 'models/run_difficulty.dart';
import 'widgets/world_backdrop.dart';

enum _GamePhase { ready, running, paused, crashed, finished }

class RunResult {
  const RunResult({
    required this.score,
    required this.distanceMeters,
    required this.jumps,
    required this.perfectJumps,
    required this.powerupsCollected,
    required this.pickupCoins,
    required this.contract,
    required this.doubleRunCoins,
  });

  final int score;
  final int distanceMeters;
  final int jumps;
  final int perfectJumps;
  final int powerupsCollected;
  final int pickupCoins;
  final RunContract contract;
  final bool doubleRunCoins;
}

class Game extends StatefulWidget {
  const Game({
    super.key,
    required this.progress,
    required this.challenge,
    required this.contract,
    required this.mode,
  });

  final PlayerProgress progress;
  final DailyChallenge challenge;
  final RunContract contract;
  final RunMode mode;

  @override
  State<Game> createState() => _GameState();
}

class _GameState extends State<Game> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final List<Obstacle> _obstacles = [];
  final List<Pickup> _pickups = [];
  final List<_TrailParticle> _trailParticles = [];
  final Random _random = Random();

  Duration _lastElapsed = Duration.zero;
  _GamePhase _phase = _GamePhase.ready;
  double _spawnAccumulator = 0;
  double _screenWidth = 0;
  double _screenHeight = 0;
  double _trailEmitAccumulator = 0;
  double _swipeDistance = 0;
  double _playerLift = 0;
  double _playerVelocity = 0;
  double _pendingJumpVelocity = 0;
  double _jumpAnticipation = 0;
  double _landingSquashTime = 0;
  double _perfectFeedbackTime = 0;
  double _invulnerabilityTime = 0;
  double _runElapsed = 0;
  double _distanceTravelled = 0;
  double _jumpRecoveryTime = 0;
  int _score = 0;
  int _jumps = 0;
  int _perfectJumps = 0;
  int _combo = 0;
  int _powerupsCollected = 0;
  int _pickupCoins = 0;
  int _shieldCharges = 0;
  int _slamCharges = 0;
  int _spawnCount = 0;
  bool _rewardedAdReady = false;
  bool _showingRewardedAd = false;
  bool _doubleRunCoins = false;
  bool _reviveAvailable = true;
  bool _isSlamming = false;

  static const double _playerSize = 46;
  static const double _gravity = 1620;
  static const double _minimumSwipeDistance = 24;
  static const double _maximumSwipeDistance = 140;
  static const double _minimumJumpVelocity = 520;
  static const double _maximumJumpVelocity = 780;
  static const double _jumpAnticipationDuration = 0.075;
  static const double _landingSquashDuration = 0.18;

  int get _distanceMeters => _distanceTravelled.floor();
  int get _baseRunCoins => _distanceMeters ~/ 30 + _pickupCoins;
  int get _coinsEarned => _baseRunCoins * (_doubleRunCoins ? 2 : 1);
  RunDifficulty get _difficulty =>
      RunDifficulty(mode: widget.mode, elapsed: _runElapsed);
  int get _level => _difficulty.level;
  int get _secondsRemaining => max(0, 60 - _runElapsed.ceil());
  bool get _sprintFinished =>
      widget.mode == RunMode.sprint && _runElapsed >= 60;
  double get _worldScrollSpeed => _difficulty.speed;
  int get _challengeProgress => widget.challenge.progressFor(
    score: _score,
    jumps: _jumps,
    distanceMeters: _distanceMeters,
  );
  bool get _dailyChallengeComplete => widget.challenge.isComplete(
    score: _score,
    jumps: _jumps,
    distanceMeters: _distanceMeters,
  );
  bool get _dailyChallengeBonusAvailable =>
      widget.progress.lastDailyChallengeDate != widget.challenge.dateKey;
  int get _contractProgress => widget.contract.progressFor(
    perfectJumps: _perfectJumps,
    powerups: _powerupsCollected,
  );
  bool get _contractComplete => widget.contract.isComplete(
    perfectJumps: _perfectJumps,
    powerups: _powerupsCollected,
  );

  (double, double) get _playerShapeScale {
    if (_jumpAnticipation > 0) {
      final progress = 1 - _jumpAnticipation / _jumpAnticipationDuration;
      final squash = Curves.easeOutCubic.transform(progress);
      return (1 + 0.26 * squash, 1 - 0.3 * squash);
    }

    if (_landingSquashTime > 0) {
      final impact = _landingSquashTime / _landingSquashDuration;
      return (1 + 0.3 * impact, 1 - 0.26 * impact);
    }

    if (_playerLift > 0 || _playerVelocity > 0) {
      if (_playerVelocity >= 0) {
        final stretch = (_playerVelocity / _maximumJumpVelocity).clamp(
          0.0,
          1.0,
        );
        return (1 - 0.1 * stretch, 1 + 0.18 * stretch);
      }
      final fall = (-_playerVelocity / _maximumJumpVelocity).clamp(0.0, 0.65);
      return (1 + 0.08 * fall, 1 - 0.1 * fall);
    }

    final breathe = sin(_runElapsed * 3.2) * 0.018;
    return (1 - breathe, 1 + breathe);
  }

  PlayerSkin get _skin => widget.progress.equippedSkin;
  CosmeticItem get _trail => CosmeticItem.byId(widget.progress.equippedTrailId);
  CosmeticItem get _effect =>
      CosmeticItem.byId(widget.progress.equippedEffectId);
  CosmeticItem get _obstacleStyle =>
      CosmeticItem.byId(widget.progress.equippedObstacleId);
  CosmeticItem get _world => CosmeticItem.byId(widget.progress.equippedWorldId);

  double _pickupSize(PickupType type) =>
      type == PickupType.shield || type == PickupType.groundSlam ? 30 : 20;

  Color _pickupColor(PickupType type) => switch (type) {
    PickupType.coin => const Color(0xFFFFC857),
    PickupType.bonusCoin => const Color(0xFFFF8A4C),
    PickupType.shield => const Color(0xFF61DDF5),
    PickupType.groundSlam => const Color(0xFFB88CFF),
  };

  IconData _pickupIcon(PickupType type) => switch (type) {
    PickupType.coin || PickupType.bonusCoin => Icons.monetization_on_rounded,
    PickupType.shield => Icons.shield_rounded,
    PickupType.groundSlam => Icons.south_rounded,
  };

  @override
  void initState() {
    super.initState();
    _rewardedAdReady = AdsService.instance.rewardedAdReady.value;
    AdsService.instance.rewardedAdReady.addListener(_onRewardedAdReadyChanged);
    _ticker = createTicker(_onTick)..start();
  }

  void _onRewardedAdReadyChanged() {
    if (!mounted) return;
    setState(() {
      _rewardedAdReady = AdsService.instance.rewardedAdReady.value;
    });
  }

  Future<void> _watchAdToDoubleCoins() async {
    if (_showingRewardedAd || _doubleRunCoins) return;
    setState(() => _showingRewardedAd = true);
    final earned = await AdsService.instance.showRewardedAd();
    if (!mounted) return;
    setState(() {
      _showingRewardedAd = false;
      _doubleRunCoins = earned;
    });
    if (!earned) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'The ad was not completed. Your run rewards are unchanged.',
          ),
        ),
      );
    }
  }

  Future<void> _watchAdToRevive() async {
    if (_showingRewardedAd ||
        !_reviveAvailable ||
        _phase != _GamePhase.crashed) {
      return;
    }
    setState(() => _showingRewardedAd = true);
    final earned = await AdsService.instance.showRewardedAd();
    if (!mounted) return;
    if (earned && _phase == _GamePhase.crashed) {
      final playerX = _screenWidth * 0.24;
      setState(() {
        _showingRewardedAd = false;
        _reviveAvailable = false;
        _obstacles.removeWhere(
          (obstacle) =>
              obstacle.x < playerX + _playerSize &&
              obstacle.x + obstacle.width > playerX,
        );
        _playerLift = 0;
        _playerVelocity = 0;
        _jumpAnticipation = 0;
        _isSlamming = false;
        _trailParticles.clear();
        _trailEmitAccumulator = 0;
        _invulnerabilityTime = 1.2;
        _combo = 0;
        _phase = _GamePhase.running;
      });
      HapticFeedback.mediumImpact();
      return;
    }
    setState(() => _showingRewardedAd = false);
    if (!earned) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('The ad was not completed. Your run has ended.'),
        ),
      );
    }
  }

  void _finishRun() {
    setState(() => _phase = _GamePhase.finished);
    HapticFeedback.heavyImpact();
  }

  void _onTick(Duration elapsed) {
    final dt = min((elapsed - _lastElapsed).inMicroseconds / 1000000.0, 0.05);
    _lastElapsed = elapsed;
    if (_phase != _GamePhase.running || _screenHeight <= 0) return;

    final floorY = _screenHeight - 102;
    final playerX = _screenWidth * 0.24;

    setState(() {
      _runElapsed += dt;
      final difficulty = _difficulty;
      final speed = difficulty.speed;
      _distanceTravelled += speed * dt / 10;
      _jumpRecoveryTime = max(0, _jumpRecoveryTime - dt);
      _perfectFeedbackTime = max(0, _perfectFeedbackTime - dt);
      _invulnerabilityTime = max(0, _invulnerabilityTime - dt);

      for (final particle in _trailParticles) {
        particle.age += dt;
        particle.x -= speed * dt;
      }
      _trailParticles.removeWhere(
        (particle) => particle.age >= particle.lifetime,
      );

      if (_jumpAnticipation > 0) {
        _jumpAnticipation = max(0, _jumpAnticipation - dt);
        if (_jumpAnticipation == 0 && _phase == _GamePhase.running) {
          _playerVelocity = _pendingJumpVelocity;
        }
      } else if (_playerLift > 0 || _playerVelocity > 0) {
        final wasAirborne = _playerLift > 0;
        final gravity = _playerVelocity > 0 ? _gravity : _gravity * 1.32;
        _playerLift += _playerVelocity * dt;
        _playerVelocity -= gravity * dt;
        if (_playerLift <= 0) {
          _playerLift = 0;
          if (_isSlamming) {
            _isSlamming = false;
            _playerLift = 1;
            _playerVelocity = 250;
            _landingSquashTime = _landingSquashDuration;
          } else {
            _playerVelocity = 0;
          }
          if (wasAirborne && !_isSlamming) {
            _landingSquashTime = _landingSquashDuration;
            _jumpRecoveryTime = difficulty.jumpRecovery;
            HapticFeedback.selectionClick();
          }
        }
      }
      _landingSquashTime = max(0, _landingSquashTime - dt);

      _spawnAccumulator += dt;
      while (_spawnAccumulator >= difficulty.spawnInterval) {
        _spawnAccumulator -= difficulty.spawnInterval;
        _spawnObstacle();
      }

      if (_trail.id != 'trail_none' &&
          (_playerLift > 0 || _playerVelocity > 0)) {
        _trailEmitAccumulator += dt;
        while (_trailEmitAccumulator >= 0.035) {
          _trailEmitAccumulator -= 0.035;
          final lifetime =
              _trail.id == 'trail_aurora'
                  ? 0.52
                  : _trail.id == 'trail_pixel'
                  ? 0.42
                  : 0.34;
          _trailParticles.add(
            _TrailParticle(
              x: playerX + 5,
              y: floorY - _playerSize / 2 - _playerLift,
              size: 3 + _random.nextDouble() * 2,
              lifetime: lifetime,
            ),
          );
        }
      } else {
        _trailEmitAccumulator = 0;
      }

      for (final obstacle in List<Obstacle>.of(_obstacles)) {
        obstacle.x -= speed * dt;
      }
      for (final pickup in _pickups) {
        pickup.x -= speed * dt;
      }

      final playerTop = floorY - _playerSize - _playerLift;
      final playerBottom = playerTop + _playerSize;
      final playerCenter = Offset(
        playerX + _playerSize / 2,
        floorY - _playerLift - _playerSize / 2,
      );
      final playerRadius = _playerSize / 2;
      for (final obstacle in List<Obstacle>.of(_obstacles)) {
        final overlapsHorizontally =
            obstacle.x < playerX + _playerSize &&
            obstacle.x + obstacle.width > playerX;
        final obstacleTop = floorY - obstacle.height;
        final crossesObstacleTop =
            playerBottom > obstacleTop && playerTop < obstacleTop;
        final overlapsObstacle =
            obstacle.type == ObstacleType.spike
                ? _circleOverlapsSpike(
                  obstacle,
                  playerCenter,
                  playerRadius,
                  floorY,
                )
                : _circleOverlapsObstacle(
                  playerCenter,
                  playerRadius,
                  obstacle,
                  obstacleTop,
                );
        if (overlapsHorizontally &&
            (overlapsObstacle ||
                _isSlamming &&
                    obstacle.type == ObstacleType.block &&
                    crossesObstacleTop)) {
          if (_isSlamming &&
              _playerVelocity <= 0 &&
              obstacle.type == ObstacleType.block &&
              crossesObstacleTop) {
            _obstacles.remove(obstacle);
            _isSlamming = false;
            _playerLift = obstacle.height;
            _playerVelocity = 250;
            _score += 2;
            _pickupCoins += 3;
            _landingSquashTime = _landingSquashDuration;
            HapticFeedback.mediumImpact();
            break;
          }
          if (_isSlamming && obstacle.type == ObstacleType.spike) {
            _isSlamming = false;
            _phase =
                _reviveAvailable ? _GamePhase.crashed : _GamePhase.finished;
            HapticFeedback.heavyImpact();
            break;
          }
          if (_invulnerabilityTime > 0) continue;
          if (_shieldCharges > 0) {
            _shieldCharges--;
            _invulnerabilityTime = 0.85;
            _combo = 0;
            HapticFeedback.heavyImpact();
          } else {
            _phase =
                _reviveAvailable ? _GamePhase.crashed : _GamePhase.finished;
            HapticFeedback.heavyImpact();
            break;
          }
        }

        if (!obstacle.scored && obstacle.x + obstacle.width < playerX) {
          obstacle.scored = true;
          if (obstacle.perfectlyJumped) {
            _perfectJumps++;
            _combo++;
            if (_combo % 3 == 0) HapticFeedback.mediumImpact();
          } else {
            _combo = 0;
          }
          _score += 1 + min(2, _combo ~/ 3);
        }
      }

      if (_phase == _GamePhase.running) {
        for (final pickup in _pickups) {
          if (pickup.collected) continue;
          final size = _pickupSize(pickup.type);
          final playerRectLeft = playerX;
          final playerRectRight = playerX + _playerSize;
          final playerRectTop = playerTop;
          final playerRectBottom = playerBottom;
          final pickupLeft = pickup.x - size / 2;
          final pickupRight = pickup.x + size / 2;
          final pickupTop = pickup.y - size / 2;
          final pickupBottom = pickup.y + size / 2;
          if (playerRectRight > pickupLeft &&
              playerRectLeft < pickupRight &&
              playerRectBottom > pickupTop &&
              playerRectTop < pickupBottom) {
            pickup.collected = true;
            if (pickup.type == PickupType.coin) {
              _pickupCoins += 2;
              HapticFeedback.selectionClick();
            } else if (pickup.type == PickupType.bonusCoin) {
              _pickupCoins += 5;
              HapticFeedback.selectionClick();
            } else if (pickup.type == PickupType.shield) {
              _powerupsCollected++;
              _shieldCharges = 1;
              HapticFeedback.mediumImpact();
            } else {
              _powerupsCollected++;
              _slamCharges = 1;
              HapticFeedback.mediumImpact();
            }
          }
        }
      }

      _obstacles.removeWhere((obstacle) => obstacle.x + obstacle.width < 0);
      _pickups.removeWhere((pickup) => pickup.collected || pickup.x < -32);
      if (_phase == _GamePhase.running && _sprintFinished) {
        _phase = _GamePhase.finished;
        HapticFeedback.mediumImpact();
      }
    });
  }

  void _spawnObstacle() {
    if (_screenWidth <= 0) return;
    final progress = _difficulty.progress;
    final type = _randomObstacleType(progress);
    final height = _randomObstacleHeight(type, progress);
    final x = _screenWidth + 24;
    final width = _randomObstacleWidth(type);
    _obstacles.add(
      Obstacle(x: x, y: 0, type: type, height: height, width: width),
    );
    _spawnCount++;

    final floorY = _screenHeight - 102;
    if (_random.nextDouble() < 0.32 + progress * 0.25) {
      for (var index = 0; index < 3; index++) {
        final arc = sin(index / 2 * pi);
        final isBonus = _random.nextDouble() < _difficulty.bonusCoinChance;
        _pickups.add(
          Pickup(
            x: x + width / 2 + index * 30,
            y: floorY - max(105.0, height + 48) - arc * 24,
            type: isBonus ? PickupType.bonusCoin : PickupType.coin,
          ),
        );
      }
    }

    if (_spawnCount % 6 == 0) {
      _pickups.add(
        Pickup(
          x: x + width + 34,
          y: floorY - max(140.0, height + 58),
          type: PickupType.groundSlam,
        ),
      );
    } else if (_spawnCount % 5 == 0) {
      _pickups.add(
        Pickup(
          x: x + width + 34,
          y: floorY - max(140.0, height + 58),
          type: PickupType.shield,
        ),
      );
    }

    final patternRoll = _random.nextDouble();
    if (_score >= 5 &&
        patternRoll <
            _difficulty.obstaclePairChance + _difficulty.obstacleTripleChance) {
      final secondType = _randomObstacleType(progress);
      final secondHeight = _randomObstacleHeight(secondType, progress);
      final secondWidth = _randomObstacleWidth(secondType);
      final secondX = x + width + 60 + _random.nextDouble() * 18;
      _obstacles.add(
        Obstacle(
          x: secondX,
          y: 0,
          type: secondType,
          height: secondHeight,
          width: secondWidth,
        ),
      );
      if (patternRoll < _difficulty.obstacleTripleChance) {
        final thirdType = _randomObstacleType(progress);
        _obstacles.add(
          Obstacle(
            x: secondX + secondWidth + 62 + _random.nextDouble() * 18,
            y: 0,
            type: thirdType,
            height: _randomObstacleHeight(thirdType, progress),
            width: _randomObstacleWidth(thirdType),
          ),
        );
      }
    }
  }

  ObstacleType _randomObstacleType(double progress) {
    final choice = _random.nextDouble();
    final blockChance = 0.55 - progress * 0.1;
    if (choice < blockChance) return ObstacleType.block;
    if (choice < 0.82 - progress * 0.04) return ObstacleType.spike;
    return ObstacleType.pillar;
  }

  double _randomObstacleHeight(ObstacleType type, double progress) {
    final (minimum, maximum) = switch (type) {
      ObstacleType.block => (38.0, 58.0 + progress * 22),
      ObstacleType.spike => (42.0, 62.0 + progress * 32),
      ObstacleType.pillar => (50.0, 72.0 + progress * 40),
    };
    return minimum + _random.nextDouble() * (maximum - minimum);
  }

  double _randomObstacleWidth(ObstacleType type) => switch (type) {
    ObstacleType.block => 26 + _random.nextDouble() * 16,
    ObstacleType.spike => 38 + _random.nextDouble() * 14,
    ObstacleType.pillar => 25 + _random.nextDouble() * 12,
  };

  bool _circleOverlapsObstacle(
    Offset center,
    double radius,
    Obstacle obstacle,
    double obstacleTop,
  ) {
    final rect = Rect.fromLTWH(
      obstacle.x,
      obstacleTop,
      obstacle.width,
      obstacle.height,
    );
    final cleanEdges = _obstacleStyle.id == 'obstacle_gilded';
    final cornerRadius = cleanEdges ? 3.0 : 8.0;
    final shape = switch (obstacle.type) {
      ObstacleType.block => RRect.fromRectAndRadius(
        rect,
        Radius.circular(cleanEdges ? 3 : 9),
      ),
      ObstacleType.pillar => RRect.fromRectAndCorners(
        rect,
        topLeft: Radius.circular(cornerRadius),
        topRight: Radius.circular(cornerRadius),
      ),
      ObstacleType.spike =>
        throw StateError('Triangle collisions use their own hit test.'),
    };
    return shape.inflate(radius).contains(center);
  }

  bool _circleOverlapsSpike(
    Obstacle obstacle,
    Offset center,
    double radius,
    double floorY,
  ) {
    final left = Offset(obstacle.x, floorY);
    final apex = Offset(
      obstacle.x + obstacle.width / 2,
      floorY - obstacle.height,
    );
    final right = Offset(obstacle.x + obstacle.width, floorY);
    final first = _cross(center, left, apex);
    final second = _cross(center, apex, right);
    final third = _cross(center, right, left);
    final inside =
        (first >= 0 && second >= 0 && third >= 0) ||
        (first <= 0 && second <= 0 && third <= 0);
    if (inside) return true;
    final radiusSquared = radius * radius;
    return _distanceSquaredToSegment(center, left, apex) <= radiusSquared ||
        _distanceSquaredToSegment(center, apex, right) <= radiusSquared ||
        _distanceSquaredToSegment(center, right, left) <= radiusSquared;
  }

  double _cross(Offset point, Offset start, Offset end) =>
      (point.dx - end.dx) * (start.dy - end.dy) -
      (start.dx - end.dx) * (point.dy - end.dy);

  double _distanceSquaredToSegment(Offset point, Offset start, Offset end) {
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    final lengthSquared = dx * dx + dy * dy;
    final progress =
        lengthSquared == 0
            ? 0.0
            : (((point.dx - start.dx) * dx + (point.dy - start.dy) * dy) /
                    lengthSquared)
                .clamp(0.0, 1.0)
                .toDouble();
    final closestX = start.dx + progress * dx;
    final closestY = start.dy + progress * dy;
    final offsetX = point.dx - closestX;
    final offsetY = point.dy - closestY;
    return offsetX * offsetX + offsetY * offsetY;
  }

  void _start() {
    setState(() => _phase = _GamePhase.running);
  }

  void _onSwipeStart(DragStartDetails details) {
    _swipeDistance = 0;
  }

  void _onSwipeUpdate(DragUpdateDetails details) {
    _swipeDistance -= details.delta.dy;
  }

  void _onSwipeEnd(DragEndDetails details) {
    final swipeDistance = _swipeDistance;
    _swipeDistance = 0;
    if (swipeDistance >= _minimumSwipeDistance) {
      _jump(swipeDistance);
    } else if (swipeDistance <= -_minimumSwipeDistance) {
      _groundSlam();
    }
  }

  void _jump(double swipeDistance) {
    if (_phase == _GamePhase.ready) _start();
    if (_phase != _GamePhase.running ||
        _playerLift > 0 ||
        _jumpAnticipation > 0 ||
        _jumpRecoveryTime > 0) {
      return;
    }
    final jumpStrength = ((swipeDistance - _minimumSwipeDistance) /
            (_maximumSwipeDistance - _minimumSwipeDistance))
        .clamp(0.0, 1.0);
    _pendingJumpVelocity =
        _minimumJumpVelocity +
        (_maximumJumpVelocity - _minimumJumpVelocity) * jumpStrength;
    final speed = _worldScrollSpeed;
    final playerX = _screenWidth * 0.24;
    final upcoming = _obstacles
        .where(
          (obstacle) =>
              !obstacle.scored &&
              !obstacle.perfectlyJumped &&
              obstacle.x + obstacle.width > playerX,
        )
        .fold<Obstacle?>(
          null,
          (nearest, obstacle) =>
              nearest == null || obstacle.x < nearest.x ? obstacle : nearest,
        );
    final distance =
        upcoming == null
            ? double.infinity
            : upcoming.x - (playerX + _playerSize);
    final secondsToObstacle = distance / speed;
    final isPerfect = secondsToObstacle >= 0.22 && secondsToObstacle <= 0.62;
    if (isPerfect) {
      upcoming!.perfectlyJumped = true;
      _perfectFeedbackTime = 0.8;
      HapticFeedback.selectionClick();
    } else {
      HapticFeedback.lightImpact();
    }
    setState(() {
      _jumpAnticipation = _jumpAnticipationDuration;
      _landingSquashTime = 0;
      _jumps++;
    });
  }

  void _groundSlam() {
    if (_phase == _GamePhase.running &&
        _slamCharges > 0 &&
        _playerLift > 0 &&
        !_isSlamming) {
      setState(() {
        _slamCharges--;
        _isSlamming = true;
        _jumpAnticipation = 0;
        _playerVelocity = -max(1100.0, _worldScrollSpeed * 3);
      });
      HapticFeedback.mediumImpact();
    }
  }

  void _restart() {
    setState(() {
      _obstacles.clear();
      _pickups.clear();
      _spawnAccumulator = 0;
      _playerLift = 0;
      _playerVelocity = 0;
      _trailParticles.clear();
      _trailEmitAccumulator = 0;
      _pendingJumpVelocity = 0;
      _swipeDistance = 0;
      _jumpAnticipation = 0;
      _landingSquashTime = 0;
      _perfectFeedbackTime = 0;
      _invulnerabilityTime = 0;
      _runElapsed = 0;
      _distanceTravelled = 0;
      _jumpRecoveryTime = 0;
      _score = 0;
      _jumps = 0;
      _perfectJumps = 0;
      _combo = 0;
      _powerupsCollected = 0;
      _pickupCoins = 0;
      _shieldCharges = 0;
      _slamCharges = 0;
      _spawnCount = 0;
      _doubleRunCoins = false;
      _reviveAvailable = true;
      _isSlamming = false;
      _phase = _GamePhase.running;
    });
  }

  @override
  void dispose() {
    AdsService.instance.rewardedAdReady.removeListener(
      _onRewardedAdReadyChanged,
    );
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skinColor = _skin.color;
    final isNewBest =
        _distanceMeters > 0 &&
        _distanceMeters > widget.progress.bestDistanceMeters;
    return Scaffold(
      backgroundColor: TrackStyle.ink,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            _screenWidth = constraints.maxWidth;
            _screenHeight = constraints.maxHeight;
            final floorY = constraints.maxHeight - 102;
            final playerX = constraints.maxWidth * 0.24;
            final playerTop = floorY - _playerSize - _playerLift;
            final shapeScale = _playerShapeScale;
            final groundProximity = (1 - _playerLift / 150).clamp(0.12, 1.0);
            final shadowWidth = 18 + 24 * groundProximity;

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragStart: _onSwipeStart,
              onVerticalDragUpdate: _onSwipeUpdate,
              onVerticalDragEnd: _onSwipeEnd,
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      key: const ValueKey('game-world-backdrop'),
                      painter: WorldBackdropPainter(
                        worldId: _world.id,
                        elapsed: _runElapsed,
                        speed: _worldScrollSpeed,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                  Positioned(
                    top: 18,
                    left: 20,
                    right: 20,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _IconButton(
                          icon: Icons.arrow_back_rounded,
                          label: 'Back to menu',
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        Column(
                          children: [
                            Text(
                              widget.mode == RunMode.sprint
                                  ? 'SPRINT · ${_secondsRemaining}s'
                                  : 'LEVEL $_level',
                              style: TrackStyle.label.copyWith(
                                color: TrackStyle.muted,
                                fontSize: 12,
                                letterSpacing: 1.4,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$_distanceMeters m',
                              style: TrackStyle.metric.copyWith(
                                color: TrackStyle.chalk,
                                fontSize: 28,
                              ),
                            ),
                            Text(
                              '$_score OBSTACLES',
                              style: TrackStyle.label.copyWith(
                                color: TrackStyle.muted,
                                fontSize: 10,
                                letterSpacing: 1,
                              ),
                            ),
                          ],
                        ),
                        if (_phase == _GamePhase.running ||
                            _phase == _GamePhase.paused)
                          _IconButton(
                            icon:
                                _phase == _GamePhase.paused
                                    ? Icons.play_arrow_rounded
                                    : Icons.pause_rounded,
                            label:
                                _phase == _GamePhase.paused
                                    ? 'Resume'
                                    : 'Pause',
                            onPressed: () {
                              if (_phase == _GamePhase.running) {
                                setState(() => _phase = _GamePhase.paused);
                              } else {
                                setState(() => _phase = _GamePhase.running);
                              }
                            },
                          )
                        else
                          const SizedBox(width: 44),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 106,
                    left: 20,
                    child: _StatusPill(
                      icon: Icons.bolt_rounded,
                      label:
                          '${(_difficulty.progress * 100).round()}% DIFFICULTY',
                      color: skinColor,
                    ),
                  ),
                  Positioned(
                    top: 112,
                    right: 20,
                    child: const _StatusPill(
                      icon: Icons.north_rounded,
                      label: 'UP JUMP · SLAM WHEN READY',
                      color: Color(0xFF9BA7C0),
                    ),
                  ),
                  Positioned(
                    top: 150,
                    right: 20,
                    child: _StatusPill(
                      icon:
                          _contractComplete
                              ? Icons.check_circle_rounded
                              : Icons.flag_rounded,
                      label:
                          '${widget.contract.title.toUpperCase()} '
                          '$_contractProgress/${widget.contract.target}',
                      color:
                          _contractComplete
                              ? const Color(0xFF68E0B2)
                              : const Color(0xFFB88CFF),
                    ),
                  ),
                  if (_shieldCharges > 0 || _slamCharges > 0)
                    Positioned(
                      top: 190,
                      left: 20,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_shieldCharges > 0)
                            const _StatusPill(
                              icon: Icons.shield_rounded,
                              label: 'SHIELD READY',
                              color: TrackStyle.cyan,
                            ),
                          if (_shieldCharges > 0 && _slamCharges > 0)
                            const SizedBox(height: 4),
                          if (_slamCharges > 0)
                            const _StatusPill(
                              icon: Icons.south_rounded,
                              label: 'SLAM READY',
                              color: TrackStyle.violet,
                            ),
                        ],
                      ),
                    ),
                  if (_combo > 1)
                    Positioned(
                      top: 190,
                      right: 20,
                      child: _StatusPill(
                        icon: Icons.local_fire_department_rounded,
                        label: '$_combo COMBO',
                        color: const Color(0xFFFF8A4C),
                      ),
                    ),
                  if (_perfectFeedbackTime > 0)
                    const Positioned(
                      top: 270,
                      left: 20,
                      child: _StatusPill(
                        icon: Icons.auto_awesome_rounded,
                        label: 'PERFECT!',
                        color: Color(0xFFFFC857),
                      ),
                    ),
                  Positioned(
                    top: floorY,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 2,
                      color: _world.color.withValues(alpha: 0.65),
                    ),
                  ),
                  for (final obstacle in _obstacles)
                    Positioned(
                      left: obstacle.x,
                      top: floorY - obstacle.height,
                      child: Container(
                        width: obstacle.width,
                        height: obstacle.height,
                        decoration: BoxDecoration(
                          boxShadow: [
                            BoxShadow(
                              color: _obstacleStyle.color.withValues(
                                alpha: 0.27,
                              ),
                              blurRadius: 18,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: CustomPaint(
                          key: ValueKey('game-obstacle-${obstacle.type.name}'),
                          painter: _ObstaclePainter(
                            type: obstacle.type,
                            color: _obstacleStyle.color,
                            cleanEdges: _obstacleStyle.id == 'obstacle_gilded',
                          ),
                        ),
                      ),
                    ),
                  for (final pickup in _pickups)
                    if (!pickup.collected)
                      Positioned(
                        left: pickup.x - _pickupSize(pickup.type) / 2,
                        top: pickup.y - _pickupSize(pickup.type) / 2,
                        child: Container(
                          width: _pickupSize(pickup.type),
                          height: _pickupSize(pickup.type),
                          decoration: BoxDecoration(
                            color: _pickupColor(
                              pickup.type,
                            ).withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _pickupColor(pickup.type),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _pickupColor(
                                  pickup.type,
                                ).withValues(alpha: 0.45),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                          child: Icon(
                            _pickupIcon(pickup.type),
                            size: _pickupSize(pickup.type) * 0.63,
                            color: _pickupColor(pickup.type),
                          ),
                        ),
                      ),
                  if (_trail.id != 'trail_none')
                    for (final particle in _trailParticles)
                      Positioned(
                        left: particle.x - particle.size * 2,
                        top: particle.y - particle.size,
                        child: _JumpTrailParticle(
                          key: ValueKey('jump-trail-${_trail.id}'),
                          styleId: _trail.id,
                          color: _trail.color,
                          size: particle.size * 2,
                          opacity: particle.opacity,
                        ),
                      ),
                  Positioned(
                    left: playerX + (_playerSize - shadowWidth) / 2,
                    top: floorY - 3,
                    child: Container(
                      key: const ValueKey('game-player-shadow'),
                      width: shadowWidth,
                      height: 6,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(
                          alpha: 0.32 * groundProximity,
                        ),
                        borderRadius: BorderRadius.circular(100),
                        boxShadow: [
                          BoxShadow(
                            color: _world.color.withValues(
                              alpha: 0.14 * groundProximity,
                            ),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: playerX,
                    top: playerTop,
                    child: Transform.scale(
                      key: const ValueKey('game-player-shape'),
                      scaleX: shapeScale.$1,
                      scaleY: shapeScale.$2,
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        key: const ValueKey('game-player'),
                        width: _playerSize,
                        height: _playerSize,
                        decoration: BoxDecoration(
                          color: skinColor,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color:
                                  _invulnerabilityTime > 0
                                      ? const Color(
                                        0xFF61DDF5,
                                      ).withValues(alpha: 0.7)
                                      : skinColor.withValues(alpha: 0.35),
                              blurRadius: 24,
                              spreadRadius: 4,
                            ),
                          ],
                        ),
                        child: Icon(
                          _effect.icon,
                          color: const Color(0xFF111421),
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 150,
                    left: 20,
                    child: _StatusPill(
                      icon:
                          _dailyChallengeComplete
                              ? Icons.check_circle_rounded
                              : Icons.today_rounded,
                      label:
                          _dailyChallengeComplete
                              ? _dailyChallengeBonusAvailable
                                  ? 'DAILY COMPLETE'
                                  : 'DAILY DONE'
                              : 'DAILY $_challengeProgress'
                                  '${widget.challenge.goal == ChallengeGoal.distance ? 'm' : ''}/'
                                  '${widget.challenge.target}'
                                  '${widget.challenge.goal == ChallengeGoal.distance ? 'm' : ''}',
                      color: const Color(0xFFFFC857),
                    ),
                  ),
                  if (_phase == _GamePhase.ready)
                    _OverlayCard(
                      eyebrow: 'YOUR NEXT RUN STARTS HERE',
                      title: 'ONE MORE.',
                      description:
                          '${widget.challenge.title}: '
                          '${widget.challenge.description}\n'
                          '${widget.mode == RunMode.sprint ? '60-second sprint. ' : 'Endless run. '}'
                          'Contract: ${widget.contract.title} · '
                          '${widget.contract.description}',
                      accent: skinColor,
                      primaryLabel: 'START RUN',
                      onPrimary: _start,
                      footer: 'UP TO JUMP · DOWN TO SLAM AFTER A SLAM PICKUP',
                    ),
                  if (_phase == _GamePhase.paused)
                    _OverlayCard(
                      eyebrow: 'TAKE YOUR TIME',
                      title: 'PAUSED',
                      description:
                          'Your run is waiting right where you left it.',
                      accent: skinColor,
                      primaryLabel: 'RESUME RUN',
                      onPrimary:
                          () => setState(() => _phase = _GamePhase.running),
                      footer: 'PRESS PLAY WHEN YOU’RE READY',
                    ),
                  if (_phase == _GamePhase.crashed)
                    _OverlayCard(
                      eyebrow: 'ONE MORE CHANCE',
                      title: 'REVIVE?',
                      description:
                          'Watch a short ad to get back in the run. '
                          'You can revive once per run.',
                      accent: const Color(0xFF61DDF5),
                      primaryLabel:
                          _showingRewardedAd
                              ? 'LOADING REVIVE…'
                              : _rewardedAdReady
                              ? 'WATCH AD · REVIVE'
                              : 'REVIVE AD LOADING…',
                      primaryEnabled:
                          _rewardedAdReady &&
                          !_showingRewardedAd &&
                          _reviveAvailable,
                      onPrimary: _watchAdToRevive,
                      secondaryLabel: 'END RUN',
                      onSecondary: _finishRun,
                      footer: 'OPTIONAL · ONE REVIVE PER RUN',
                    ),
                  if (_phase == _GamePhase.finished)
                    _OverlayCard(
                      eyebrow:
                          isNewBest
                              ? 'PERSONAL DISTANCE RECORD'
                              : _sprintFinished
                              ? 'TIME ATTACK COMPLETE'
                              : 'THAT WAS A GOOD RUN',
                      title: _sprintFinished ? 'TIME UP' : 'RUN OVER',
                      highlight:
                          isNewBest ? 'NEW BEST · $_distanceMeters M' : null,
                      description:
                          '$_distanceMeters m travelled · $_score obstacles · '
                          '$_perfectJumps perfect jumps · '
                          '$_powerupsCollected power-ups',
                      accent: isNewBest ? TrackStyle.amber : skinColor,
                      reward:
                          '+$_coinsEarned COINS'
                          '${_dailyChallengeComplete && _dailyChallengeBonusAvailable ? ' +${widget.challenge.reward} DAILY' : ''}'
                          '${_contractComplete ? ' +${widget.contract.reward} CONTRACT' : ''}',
                      primaryLabel: 'RUN IT BACK',
                      onPrimary: _restart,
                      secondaryLabel: 'COLLECT REWARDS',
                      rewardedLabel:
                          _doubleRunCoins
                              ? 'AD REWARD EARNED · RUN COINS DOUBLED'
                              : _showingRewardedAd
                              ? 'LOADING REWARD…'
                              : _rewardedAdReady
                              ? 'WATCH AD · DOUBLE +$_baseRunCoins RUN COINS'
                              : null,
                      rewardedComplete: _doubleRunCoins,
                      onRewarded:
                          _rewardedAdReady && !_showingRewardedAd
                              ? _watchAdToDoubleCoins
                              : null,
                      onSecondary:
                          () => Navigator.of(context).pop(
                            RunResult(
                              score: _score,
                              distanceMeters: _distanceMeters,
                              jumps: _jumps,
                              perfectJumps: _perfectJumps,
                              powerupsCollected: _powerupsCollected,
                              pickupCoins: _pickupCoins,
                              contract: widget.contract,
                              doubleRunCoins: _doubleRunCoins,
                            ),
                          ),
                      footer:
                          _dailyChallengeComplete &&
                                  _dailyChallengeBonusAvailable
                              ? 'DAILY GOAL COMPLETE · YOUR BONUS IS READY'
                              : _dailyChallengeComplete
                              ? 'DAILY GOAL ALREADY COLLECTED · NICE RUN'
                              : '$_challengeProgress/${widget.challenge.target} '
                                  'DAILY GOAL · TRY AGAIN ANYTIME',
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: TrackStyle.label.copyWith(
            color: color,
            fontSize: 14,
            letterSpacing: 1,
          ),
        ),
      ],
    ),
  );
}

class _OverlayCard extends StatelessWidget {
  const _OverlayCard({
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.accent,
    required this.primaryLabel,
    required this.onPrimary,
    required this.footer,
    this.highlight,
    this.reward,
    this.secondaryLabel,
    this.onSecondary,
    this.rewardedLabel,
    this.onRewarded,
    this.rewardedComplete = false,
    this.primaryEnabled = true,
  });

  final String eyebrow;
  final String title;
  final String description;
  final Color accent;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String footer;
  final String? highlight;
  final String? reward;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final String? rewardedLabel;
  final VoidCallback? onRewarded;
  final bool rewardedComplete;
  final bool primaryEnabled;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: Stack(
      children: [
        const Positioned.fill(
          child: IgnorePointer(child: ColoredBox(color: Color(0x99070A12))),
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 390),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 22,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 42,
                      height: 3,
                      child: ColoredBox(color: accent),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      eyebrow,
                      textAlign: TextAlign.center,
                      style: TrackStyle.label.copyWith(
                        color: accent,
                        fontSize: 13,
                        letterSpacing: 1.8,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: TrackStyle.display.copyWith(fontSize: 48),
                    ),
                    if (highlight != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        highlight!,
                        textAlign: TextAlign.center,
                        style: TrackStyle.display.copyWith(
                          color: TrackStyle.amber,
                          fontSize: 26,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      description,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: TrackStyle.muted,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                    if (reward != null) ...[
                      const SizedBox(height: 20),
                      _StatusPill(
                        icon: Icons.monetization_on_rounded,
                        label: reward!,
                        color: const Color(0xFFFFC857),
                      ),
                    ],
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: primaryEnabled ? onPrimary : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: TrackStyle.ink,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        child: Text(
                          primaryLabel,
                          style: TrackStyle.label.copyWith(fontSize: 16),
                        ),
                      ),
                    ),
                    if (rewardedLabel != null) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: onRewarded,
                          icon:
                              rewardedComplete
                                  ? const Icon(Icons.check_circle_rounded)
                                  : const Icon(
                                    Icons.play_circle_outline_rounded,
                                  ),
                          label: Text(
                            rewardedLabel!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12,
                              fontFamily: 'BarlowCondensed',
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: TrackStyle.cyan,
                            side: const BorderSide(color: TrackStyle.cyan),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 10,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (secondaryLabel != null) ...[
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: onSecondary,
                        child: Text(
                          secondaryLabel!,
                          style: TrackStyle.label.copyWith(
                            color: TrackStyle.chalk,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      footer,
                      textAlign: TextAlign.center,
                      style: TrackStyle.label.copyWith(
                        color: TrackStyle.quiet,
                        fontSize: 10,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _IconButton extends StatelessWidget {
  const _IconButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      foregroundColor: Colors.white,
      backgroundColor: const Color(0xFF192238),
      fixedSize: const Size(44, 44),
    ),
    icon: Icon(icon),
  );
}

class _TrailParticle {
  _TrailParticle({
    required this.x,
    required this.y,
    required this.size,
    required this.lifetime,
  });

  double x;
  final double y;
  final double size;
  final double lifetime;
  double age = 0;

  double get opacity => (1 - age / lifetime).clamp(0.0, 1.0).toDouble();
}

class _JumpTrailParticle extends StatelessWidget {
  const _JumpTrailParticle({
    super.key,
    required this.styleId,
    required this.color,
    required this.size,
    required this.opacity,
  });

  final String styleId;
  final Color color;
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _JumpTrailPainter(
      styleId: styleId,
      color: color,
      opacity: opacity,
    ),
  );
}

class _JumpTrailPainter extends CustomPainter {
  const _JumpTrailPainter({
    required this.styleId,
    required this.color,
    required this.opacity,
  });

  final String styleId;
  final Color color;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final width = size.width;
    final height = size.height;
    final centerY = height / 2;
    final alpha = opacity.clamp(0.0, 1.0).toDouble();

    if (styleId == 'trail_pixel') {
      final paint = Paint()..color = color.withValues(alpha: 0.9 * alpha);
      canvas
        ..drawRect(Rect.fromLTWH(width * 0.12, height * 0.56, 3, 3), paint)
        ..drawRect(Rect.fromLTWH(width * 0.37, height * 0.27, 4, 4), paint)
        ..drawRect(Rect.fromLTWH(width * 0.62, height * 0.64, 3, 3), paint)
        ..drawRect(Rect.fromLTWH(width * 0.76, height * 0.37, 2, 2), paint);
      return;
    }

    if (styleId == 'trail_aurora') {
      for (var band = 0; band < 2; band++) {
        final y = centerY + (band == 0 ? -1.5 : 2);
        final ribbon =
            Path()
              ..moveTo(0, y + 2)
              ..quadraticBezierTo(width * 0.35, y - 5, width * 0.64, y)
              ..quadraticBezierTo(width * 0.82, y + 3, width, y - 1);
        canvas.drawPath(
          ribbon,
          Paint()
            ..color = color.withValues(alpha: (band == 0 ? 0.42 : 0.72) * alpha)
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = band == 0 ? 3.2 : 1.6
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
        );
      }
      return;
    }

    if (styleId == 'trail_streakfire' || styleId.startsWith('streak_trail_')) {
      final flame =
          Path()
            ..moveTo(0, centerY + height * 0.28)
            ..quadraticBezierTo(
              width * 0.24,
              centerY - height * 0.12,
              width * 0.47,
              centerY - height * 0.5,
            )
            ..quadraticBezierTo(
              width * 0.44,
              centerY + height * 0.02,
              width,
              centerY - height * 0.08,
            )
            ..quadraticBezierTo(
              width * 0.56,
              centerY + height * 0.43,
              0,
              centerY + height * 0.28,
            )
            ..close();
      canvas.drawPath(
        flame,
        Paint()..color = color.withValues(alpha: 0.82 * alpha),
      );
      return;
    }

    final glow =
        Paint()
          ..color = color.withValues(alpha: 0.32 * alpha)
          ..strokeCap = StrokeCap.round
          ..strokeWidth = height * 0.52
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    final streak =
        Paint()
          ..color = color.withValues(alpha: 0.92 * alpha)
          ..strokeCap = StrokeCap.round
          ..strokeWidth = height * 0.25;
    canvas
      ..drawLine(
        Offset(0, centerY + height * 0.18),
        Offset(width, centerY - height * 0.12),
        glow,
      )
      ..drawLine(
        Offset(0, centerY + height * 0.18),
        Offset(width, centerY - height * 0.12),
        streak,
      )
      ..drawCircle(
        Offset(width * 0.8, centerY - height * 0.06),
        height * 0.16,
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
  }

  @override
  bool shouldRepaint(covariant _JumpTrailPainter oldDelegate) =>
      styleId != oldDelegate.styleId ||
      color != oldDelegate.color ||
      opacity != oldDelegate.opacity;
}

class _ObstaclePainter extends CustomPainter {
  const _ObstaclePainter({
    required this.type,
    required this.color,
    required this.cleanEdges,
  });

  final ObstacleType type;
  final Color color;
  final bool cleanEdges;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    switch (type) {
      case ObstacleType.block:
        final radius = cleanEdges ? 3.0 : 9.0;
        canvas.drawRRect(
          RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
          paint,
        );
      case ObstacleType.spike:
        final spike =
            Path()
              ..moveTo(0, size.height)
              ..lineTo(size.width / 2, 0)
              ..lineTo(size.width, size.height)
              ..close();
        canvas.drawPath(spike, paint);
        canvas.drawLine(
          Offset(size.width / 2, size.height * 0.22),
          Offset(size.width / 2, size.height * 0.72),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.24)
            ..strokeWidth = 2,
        );
      case ObstacleType.pillar:
        final radius = cleanEdges ? 3.0 : 8.0;
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Offset.zero & size,
            topLeft: Radius.circular(radius),
            topRight: Radius.circular(radius),
          ),
          paint,
        );
        canvas.drawRect(
          Rect.fromLTWH(0, size.height * 0.12, size.width, 3),
          Paint()..color = Colors.white.withValues(alpha: 0.24),
        );
    }
  }

  @override
  bool shouldRepaint(covariant _ObstaclePainter oldDelegate) =>
      type != oldDelegate.type ||
      color != oldDelegate.color ||
      cleanEdges != oldDelegate.cleanEdges;
}
