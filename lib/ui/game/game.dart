import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../services/ads_service.dart';
import '../../services/game_audio.dart';
import '../core/ui/track_style.dart';
import '../home/progress_store.dart';
import 'models/game_config.dart';
import 'models/obstacle.dart';
import 'models/obstacle_patterns.dart';
import 'models/obstacle_spacing.dart';
import 'models/pickup.dart';
import 'models/run_difficulty.dart';
import 'widgets/obstacle_character.dart';
import 'widgets/player_character.dart';
import 'widgets/world_backdrop.dart';

enum _GamePhase { ready, running, paused, crashed, finished }

class RunResult {
  const RunResult({
    required this.score,
    required this.distanceMeters,
    required this.jumps,
    required this.pickupCoins,
    required this.doubleRunCoins,
  });

  final int score;
  final int distanceMeters;
  final int jumps;
  final int pickupCoins;
  final bool doubleRunCoins;
}

class Game extends StatefulWidget {
  const Game({
    super.key,
    required this.progress,
    required this.challenge,
    this.random,
  });

  final PlayerProgress progress;
  final DailyChallenge challenge;
  @visibleForTesting
  final Random? random;

  @override
  State<Game> createState() => _GameState();
}

class _GameState extends State<Game> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final List<Obstacle> _obstacles = [];
  final List<Pickup> _pickups = [];
  final List<_TrailParticle> _trailParticles = [];
  final List<_JumpLaunchEffect> _launchEffects = [];
  late final Random _random = widget.random ?? Random();
  final GameAudio _audio = GameAudio();
  final ObstacleSpacing _spacing = ObstacleSpacing();
  late ObstaclePatterns _patterns = ObstaclePatterns(_random);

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
  double _bufferedJumpDistance = 0;
  double _jumpBufferTime = 0;
  double _slideBufferTime = 0;
  double _jumpAnticipation = 0;
  double _landingSquashTime = 0;
  double _perfectFeedbackTime = 0;
  double _invulnerabilityTime = 0;
  double _mushroomTime = 0;
  double _mushroomFlashTime = 0;
  double _runElapsed = 0;
  double _distanceTravelled = 0;
  double _jumpRecoveryTime = 0;
  double _slideTime = 0;
  double _impactFeedbackTime = 0;
  int _score = 0;
  int _jumps = 0;
  int _perfectJumps = 0;
  int _combo = 0;
  int _powerupsCollected = 0;
  int _pickupCoins = 0;
  int _shieldCharges = 0;
  int _slamCharges = 0;
  int _spawnCount = 0;
  RewardedAdStatus _rewardedAdStatus = RewardedAdStatus.unavailable;
  bool _showingRewardedAd = false;
  bool _doubleRunCoins = false;
  bool _reviveAvailable = true;
  bool _isSlamming = false;
  bool _swipeActionTriggered = false;
  bool _slideIntroduced = false;
  Obstacle? _slideTutorialObstacle;
  String _impactFeedback = '';
  IconData _impactFeedbackIcon = Icons.warning_amber_rounded;
  Color _impactFeedbackColor = TrackStyle.amber;

  static const double _playerSize = GameConfig.playerSize;
  static const double _gravity = GameConfig.gravity;
  static const double _minimumSwipeDistance = GameConfig.minimumSwipeDistance;
  static const double _maximumSwipeDistance = GameConfig.maximumSwipeDistance;
  static const double _minimumJumpVelocity = GameConfig.minimumJumpVelocity;
  static const double _maximumJumpVelocity = GameConfig.maximumJumpVelocity;
  static const double _jumpAnticipationDuration =
      GameConfig.jumpAnticipationDuration;
  static const double _landingSquashDuration = GameConfig.landingSquashDuration;
  static const double _slideDuration = GameConfig.slideDuration;
  static const double _slideHeight = GameConfig.slideHeight;
  static const double _mushroomDuration = 5;
  static const double _mushroomFlashDuration = 0.45;

  int get _distanceMeters => _distanceTravelled.floor();
  int get _baseRunCoins => _distanceMeters ~/ 30 + _pickupCoins;
  int get _coinsEarned => _baseRunCoins * (_doubleRunCoins ? 2 : 1);
  RunDifficulty get _difficulty => RunDifficulty(elapsed: _runElapsed);
  int get _level => _difficulty.level;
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
  double get _slideMelt {
    if (_slideTime <= 0) return 0;
    final entering = ((_slideDuration - _slideTime) /
            GameConfig.slideMeltInDuration)
        .clamp(0.0, 1.0);
    final leaving = (_slideTime / GameConfig.slideMeltOutDuration).clamp(
      0.0,
      1.0,
    );
    return min(entering, leaving);
  }

  (double, double) get _playerShapeScale {
    if (_slideTime > 0) return (1, 1);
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
  CosmeticItem get _hat => CosmeticItem.byId(widget.progress.equippedHatId);

  double _pickupSize(PickupType type) =>
      type == PickupType.shield ||
              type == PickupType.groundSlam ||
              type == PickupType.mushroom
          ? 30
          : 20;

  Color _pickupColor(PickupType type) => switch (type) {
    PickupType.coin => const Color(0xFFFFC857),
    PickupType.bonusCoin => const Color(0xFFFF8A4C),
    PickupType.shield => const Color(0xFF61DDF5),
    PickupType.groundSlam => const Color(0xFFB88CFF),
    PickupType.mushroom => const Color(0xFF68E0B2),
  };

  IconData _pickupIcon(PickupType type) => switch (type) {
    PickupType.coin || PickupType.bonusCoin => Icons.monetization_on_rounded,
    PickupType.shield => Icons.shield_rounded,
    PickupType.groundSlam => Icons.south_rounded,
    PickupType.mushroom => Icons.eco_rounded,
  };

  @override
  void initState() {
    super.initState();
    unawaited(_audio.preload());
    _rewardedAdStatus = AdsService.instance.rewardedAdStatus.value;
    AdsService.instance.rewardedAdStatus.addListener(
      _onRewardedAdStatusChanged,
    );
    _ticker = createTicker(_onTick)..start();
  }

  void _onRewardedAdStatusChanged() {
    if (!mounted) return;
    setState(() {
      _rewardedAdStatus = AdsService.instance.rewardedAdStatus.value;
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
        if (!_obstacles.contains(_slideTutorialObstacle)) {
          _slideTutorialObstacle = null;
        }
        _playerLift = 0;
        _playerVelocity = 0;
        _jumpAnticipation = 0;
        _jumpBufferTime = 0;
        _slideBufferTime = 0;
        _slideTime = 0;
        _isSlamming = false;
        _trailParticles.clear();
        _launchEffects.clear();
        _trailEmitAccumulator = 0;
        _invulnerabilityTime = 1.2;
        _combo = 0;
        _phase = _GamePhase.running;
      });
      unawaited(_audio.resumeMusic());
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
    unawaited(_audio.pauseMusic());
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
      _jumpBufferTime = max(0, _jumpBufferTime - dt);
      _slideBufferTime = max(0, _slideBufferTime - dt);
      _slideTime = max(0, _slideTime - dt);
      _impactFeedbackTime = max(0, _impactFeedbackTime - dt);
      _perfectFeedbackTime = max(0, _perfectFeedbackTime - dt);
      _invulnerabilityTime = max(0, _invulnerabilityTime - dt);
      _mushroomTime = max(0, _mushroomTime - dt);
      _mushroomFlashTime = max(0, _mushroomFlashTime - dt);

      for (final particle in _trailParticles) {
        particle.age += dt;
        particle.x -= speed * dt;
      }
      _trailParticles.removeWhere(
        (particle) => particle.age >= particle.lifetime,
      );
      for (final effect in _launchEffects) {
        effect.age += dt;
        effect.x -= speed * dt;
      }
      _launchEffects.removeWhere(
        (effect) => effect.age >= _JumpLaunchEffect.lifetime,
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
            unawaited(_audio.playLand());
            HapticFeedback.selectionClick();
          }
          if (_playerLift == 0 && _jumpBufferTime > 0) {
            _jumpRecoveryTime = 0;
            _beginJump(_bufferedJumpDistance);
            _jumpAnticipation = 0;
            _playerVelocity = _pendingJumpVelocity;
          } else if (_playerLift == 0 && _slideBufferTime > 0) {
            _beginSlide();
          }
        }
      }
      if (_jumpBufferTime > 0 &&
          _playerLift == 0 &&
          _playerVelocity == 0 &&
          _jumpAnticipation == 0 &&
          _slideTime == 0 &&
          _jumpRecoveryTime == 0) {
        _beginJump(_bufferedJumpDistance);
      }
      _landingSquashTime = max(0, _landingSquashTime - dt);

      _spawnAccumulator += dt;
      while (_spawnAccumulator >= difficulty.spawnInterval) {
        if (!_spawnObstacle()) {
          _spawnAccumulator = difficulty.spawnInterval;
          break;
        }
        _spawnAccumulator -= difficulty.spawnInterval;
      }

      if ((_trail.id != 'trail_none' || _effect.id == 'effect_flower') &&
          (_playerLift > 0 || _playerVelocity > 0)) {
        _trailEmitAccumulator += dt;
        final styleId = _trail.id == 'trail_none' ? _effect.id : _trail.id;
        final interval = styleId == 'trail_bloom' ? 0.075 : 0.035;
        while (_trailEmitAccumulator >= interval) {
          _trailEmitAccumulator -= interval;
          final lifetime = switch (styleId) {
            'trail_aurora' || 'trail_bloom' || 'effect_flower' => 0.56,
            'trail_pixel' => 0.42,
            _ => 0.34,
          };
          _trailParticles.add(
            _TrailParticle(
              x: playerX + _playerSize / 2,
              y: floorY - _playerSize / 2 - _playerLift,
              size:
                  styleId == 'trail_bloom' || styleId == 'effect_flower'
                      ? 8 + _random.nextDouble() * 2
                      : 3 + _random.nextDouble() * 2,
              lifetime: lifetime,
              styleId: styleId,
              effectId: _effect.id,
              color: _trail.id == 'trail_none' ? _effect.color : _trail.color,
            ),
          );
        }
      } else {
        _trailEmitAccumulator = 0;
      }

      for (final obstacle in _obstacles) {
        obstacle.x -= speed * dt;
      }
      for (final pickup in _pickups) {
        pickup.x -= speed * dt;
      }

      final playerHeight = _slideTime > 0 ? _slideHeight : _playerSize;
      final playerTop = floorY - playerHeight - _playerLift;
      final playerBottom = playerTop + playerHeight;
      final playerRect = Rect.fromLTWH(
        playerX,
        playerTop,
        _playerSize,
        playerHeight,
      );
      final playerCenter = Offset(
        playerX + _playerSize / 2,
        floorY - _playerLift - _playerSize / 2,
      );
      final playerRadius = _playerSize / 2;
      for (final obstacle in _obstacles) {
        final overlapsHorizontally =
            obstacle.x < playerX + _playerSize &&
            obstacle.x + obstacle.width > playerX;
        if (!obstacle.scored && obstacle.x + obstacle.width < playerX) {
          obstacle.scored = true;
          if (!obstacle.hitPlayer) {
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
        if (!overlapsHorizontally) continue;
        final obstacleHeight = obstacle.heightAt(_runElapsed);
        final obstacleRect = obstacle.hitBoundsAt(floorY, _runElapsed);
        final obstacleTop = obstacleRect.top;
        final crossesObstacleTop =
            playerBottom > obstacleTop && playerTop < obstacleTop;
        final overlapsObstacle =
            obstacle.type == ObstacleType.overhead || _slideTime > 0
                ? playerRect.overlaps(obstacleRect)
                : obstacle.type == ObstacleType.spike
                ? _circleOverlapsSpike(obstacleRect, playerCenter, playerRadius)
                : _circleOverlapsObstacle(
                  playerCenter,
                  playerRadius,
                  obstacle,
                  obstacleRect,
                );
        if (overlapsObstacle ||
            _isSlamming &&
                obstacle.type == ObstacleType.block &&
                crossesObstacleTop) {
          if (obstacle.type == ObstacleType.overhead && !obstacle.hitPlayer) {
            obstacle.hitPlayer = true;
            _combo = 0;
            if (_mushroomTime > 0) {
              _mushroomTime = max(0, _mushroomTime - 1.5);
              _invulnerabilityTime = max(0.85, _mushroomTime);
              _showImpactFeedback('MISSED SLIDE · MUSHROOM TIME LOST');
            } else if (_invulnerabilityTime > 0) {
              _showImpactFeedback('MISSED SLIDE · NO POINTS');
            }
          }
          if (_isSlamming &&
              _playerVelocity <= 0 &&
              obstacle.type == ObstacleType.block &&
              crossesObstacleTop) {
            _obstacles.remove(obstacle);
            _isSlamming = false;
            _playerLift = obstacleHeight;
            _playerVelocity = 250;
            _score += 2;
            _pickupCoins += 3;
            _landingSquashTime = _landingSquashDuration;
            HapticFeedback.mediumImpact();
            break;
          }
          if (_invulnerabilityTime > 0) continue;
          if (_isSlamming && obstacle.type == ObstacleType.spike) {
            _isSlamming = false;
            _phase =
                _reviveAvailable ? _GamePhase.crashed : _GamePhase.finished;
            HapticFeedback.heavyImpact();
            break;
          }
          if (_shieldCharges > 0) {
            _shieldCharges--;
            _invulnerabilityTime = 0.85;
            _combo = 0;
            _showImpactFeedback(
              obstacle.type == ObstacleType.overhead
                  ? 'MISSED SLIDE · SHIELD BROKEN'
                  : 'SHIELD BROKEN · HIT BLOCKED',
              icon: Icons.shield_rounded,
              color: TrackStyle.cyan,
            );
            HapticFeedback.heavyImpact();
          } else {
            _phase =
                _reviveAvailable ? _GamePhase.crashed : _GamePhase.finished;
            HapticFeedback.heavyImpact();
            break;
          }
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
              unawaited(_audio.playCoin());
              HapticFeedback.lightImpact();
            } else if (pickup.type == PickupType.bonusCoin) {
              _pickupCoins += 5;
              unawaited(_audio.playCoin());
              HapticFeedback.mediumImpact();
            } else if (pickup.type == PickupType.shield) {
              _powerupsCollected++;
              _shieldCharges = 1;
              _showImpactFeedback(
                'SHIELD APPLIED · BLOCKS ONE HIT',
                icon: Icons.shield_rounded,
                color: TrackStyle.cyan,
              );
              HapticFeedback.mediumImpact();
            } else if (pickup.type == PickupType.groundSlam) {
              _powerupsCollected++;
              _slamCharges = 1;
              HapticFeedback.mediumImpact();
            } else {
              _powerupsCollected++;
              _mushroomTime = _mushroomDuration;
              _mushroomFlashTime = _mushroomFlashDuration;
              _invulnerabilityTime = _mushroomDuration;
              HapticFeedback.mediumImpact();
              unawaited(
                Future<void>.delayed(
                  const Duration(milliseconds: 110),
                  HapticFeedback.selectionClick,
                ),
              );
            }
          }
        }
      }

      _obstacles.removeWhere((obstacle) => obstacle.x + obstacle.width < 0);
      final tutorialObstacle = _slideTutorialObstacle;
      if (tutorialObstacle != null &&
          tutorialObstacle.x + tutorialObstacle.width < playerX) {
        _slideTutorialObstacle = null;
      }
      _pickups.removeWhere((pickup) => pickup.collected || pickup.x < -32);
    });
    if (_phase != _GamePhase.running) unawaited(_audio.pauseMusic());
  }

  void _showImpactFeedback(
    String message, {
    IconData icon = Icons.warning_amber_rounded,
    Color color = TrackStyle.amber,
  }) {
    _impactFeedback = message;
    _impactFeedbackIcon = icon;
    _impactFeedbackColor = color;
    _impactFeedbackTime = 2;
  }

  bool _spawnObstacle() {
    if (_screenWidth <= 0) return false;
    final difficulty = _difficulty;
    final x = _screenWidth + 24;
    final scrollDistance = _distanceTravelled * 10;
    final arrivalDistance = max(0.0, x - (_screenWidth * 0.24 + _playerSize));
    final spacingSpeed = difficulty.speedAfterDistance(arrivalDistance);
    final requiredGap = ObstacleSpacing.actionGap(
      speed: spacingSpeed,
      maximumJumpVelocity: _maximumJumpVelocity,
      gravity: _gravity,
      maximumRecovery: 0.36,
      jumpAnticipation: _jumpAnticipationDuration,
      slideDuration: _slideDuration,
      playerSize: _playerSize,
      recovery: _patterns.recoveryDue,
    );
    if (!_spacing.canSpawn(
      scrollDistance: scrollDistance,
      spawnX: x,
      requiredGap: requiredGap,
    )) {
      return false;
    }

    final progress = difficulty.progress;
    final action = _patterns.next(difficulty);
    final type =
        action == ObstacleAction.slide
            ? ObstacleType.overhead
            : _randomObstacleType(progress);
    final height = _randomObstacleHeight(type, progress);
    final width = _randomObstacleWidth(type);
    final obstacle = Obstacle(
      x: x,
      y: 0,
      type: type,
      height: height,
      width: width,
      animationPhase: _random.nextDouble() * 2 * pi,
    );
    _obstacles.add(obstacle);
    _spacing.recordSpawn(
      scrollDistance: scrollDistance,
      spawnX: x,
      width: width,
    );
    _spawnCount++;
    if (type == ObstacleType.overhead && !_slideIntroduced) {
      _slideIntroduced = true;
      _slideTutorialObstacle = obstacle;
    }

    final floorY = _screenHeight - 102;
    if (type != ObstacleType.overhead &&
        _random.nextDouble() < 0.32 + progress * 0.25) {
      for (var index = 0; index < 3; index++) {
        final arc = sin(index / 2 * pi);
        final isBonus = _random.nextDouble() < _difficulty.bonusCoinChance;
        final riskyBonus =
            isBonus && index == 1 && _difficulty.patternProgress >= 0.25;
        _pickups.add(
          Pickup(
            x: x + width / 2 + index * 30,
            y:
                floorY -
                Pickup.coinHeight(
                  obstacleHeight: height,
                  arc: arc,
                  risky: riskyBonus,
                ),
            type: isBonus ? PickupType.bonusCoin : PickupType.coin,
          ),
        );
      }
    }
    if (_patterns.recoveryDue) {
      _pickups.addAll(
        Pickup.recoveryTrail(
          obstacleEnd: x + width,
          floorY: floorY,
          includeBonus: type != ObstacleType.overhead,
        ),
      );
    }

    final powerupY =
        type == ObstacleType.overhead
            ? floorY - 20
            : floorY - max(140.0, height + 58);
    final powerup = Pickup.powerupForObstacle(
      obstacleNumber: _spawnCount,
      shieldActive: _shieldCharges > 0,
    );
    if (powerup != null) {
      _pickups.add(Pickup(x: x + width + 34, y: powerupY, type: powerup));
    }
    return true;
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
      ObstacleType.overhead => (240.0, 240.0),
    };
    return minimum + _random.nextDouble() * (maximum - minimum);
  }

  double _randomObstacleWidth(ObstacleType type) => switch (type) {
    ObstacleType.block => 42 + _random.nextDouble() * 16,
    ObstacleType.spike => 46 + _random.nextDouble() * 14,
    ObstacleType.pillar => 38 + _random.nextDouble() * 12,
    ObstacleType.overhead => 76 + _random.nextDouble() * 16,
  };

  bool _circleOverlapsObstacle(
    Offset center,
    double radius,
    Obstacle obstacle,
    Rect rect,
  ) {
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
      ObstacleType.overhead =>
        throw StateError('Overhead collisions use a rectangular hit test.'),
    };
    return shape.inflate(radius).contains(center);
  }

  bool _circleOverlapsSpike(Rect bounds, Offset center, double radius) {
    final left = bounds.bottomLeft;
    final apex = bounds.topCenter;
    final right = bounds.bottomRight;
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
    AdsService.instance.retryAds();
    setState(() => _phase = _GamePhase.running);
    unawaited(_audio.startMusic());
  }

  void _onSwipeStart(DragStartDetails details) {
    _swipeDistance = 0;
    _swipeActionTriggered = false;
  }

  void _onSwipeUpdate(DragUpdateDetails details) {
    _swipeDistance -= details.delta.dy;
    if (!_swipeActionTriggered && _swipeDistance <= -_minimumSwipeDistance) {
      _swipeActionTriggered = true;
      _downwardAction();
    }
  }

  void _onSwipeEnd(DragEndDetails details) {
    final swipeDistance = _swipeDistance;
    _swipeDistance = 0;
    if (_swipeActionTriggered) return;
    if (swipeDistance >= _minimumSwipeDistance) {
      _jump(swipeDistance);
    } else if (swipeDistance <= -_minimumSwipeDistance) {
      _downwardAction();
    }
  }

  void _downwardAction() {
    if (_phase != _GamePhase.running) return;
    if (_playerLift > 0) {
      if (_slamCharges > 0) {
        _groundSlam();
      } else if (!_isSlamming) {
        setState(() {
          _jumpBufferTime = 0;
          _slideBufferTime = GameConfig.inputBufferDuration;
          _playerVelocity = min(_playerVelocity, -GameConfig.fastFallVelocity);
        });
        HapticFeedback.lightImpact();
      }
    } else {
      _slide();
    }
  }

  void _jump(double swipeDistance) {
    if (_phase == _GamePhase.ready) _start();
    if (_phase != _GamePhase.running) return;
    if (_playerLift > 0 ||
        _playerVelocity > 0 ||
        _jumpAnticipation > 0 ||
        _slideTime > 0 ||
        _jumpRecoveryTime > 0) {
      if (!_isSlamming && _jumpAnticipation == 0 && _slideTime == 0) {
        _bufferedJumpDistance = swipeDistance;
        _slideBufferTime = 0;
        _jumpBufferTime = GameConfig.inputBufferDuration;
      }
      return;
    }
    setState(() => _beginJump(swipeDistance));
  }

  void _beginJump(double swipeDistance) {
    _jumpBufferTime = 0;
    _slideBufferTime = 0;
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
    final isPerfect =
        upcoming?.type != ObstacleType.overhead &&
        secondsToObstacle >= 0.22 &&
        secondsToObstacle <= 0.62;
    if (isPerfect) {
      upcoming!.perfectlyJumped = true;
      _perfectFeedbackTime = 0.8;
      HapticFeedback.selectionClick();
    } else {
      HapticFeedback.lightImpact();
    }
    _jumpAnticipation = _jumpAnticipationDuration;
    _landingSquashTime = 0;
    _jumps++;
    _launchEffects.add(
      _JumpLaunchEffect(
        x: playerX + _playerSize / 2 - 54,
        y: _screenHeight - 140,
        effectId: _effect.id,
        trailId: _trail.id,
        color:
            _trail.id == 'trail_none'
                ? _effect.color
                : Color.lerp(_trail.color, _effect.color, 0.25)!,
      ),
    );
    unawaited(_audio.playJump());
  }

  void _slide() {
    if (_phase != _GamePhase.running) return;
    setState(_beginSlide);
  }

  void _beginSlide() {
    _jumpBufferTime = 0;
    _slideBufferTime = 0;
    _slideTime = _slideDuration;
    _jumpAnticipation = 0;
    _playerVelocity = 0;
    _landingSquashTime = 0;
    HapticFeedback.lightImpact();
  }

  void _groundSlam() {
    if (_phase == _GamePhase.running &&
        _slamCharges > 0 &&
        _playerLift > 0 &&
        !_isSlamming) {
      setState(() {
        _jumpBufferTime = 0;
        _slideBufferTime = 0;
        _slamCharges--;
        _isSlamming = true;
        _jumpAnticipation = 0;
        _playerVelocity =
            -max(
              GameConfig.slamVelocity,
              _worldScrollSpeed * GameConfig.slamSpeedMultiplier,
            );
      });
      HapticFeedback.mediumImpact();
      unawaited(_audio.playSlam());
    }
  }

  void _restart() {
    AdsService.instance.retryAds();
    setState(() {
      _obstacles.clear();
      _pickups.clear();
      _spawnAccumulator = 0;
      _spacing.reset();
      _playerLift = 0;
      _playerVelocity = 0;
      _trailParticles.clear();
      _launchEffects.clear();
      _trailEmitAccumulator = 0;
      _pendingJumpVelocity = 0;
      _bufferedJumpDistance = 0;
      _jumpBufferTime = 0;
      _slideBufferTime = 0;
      _swipeDistance = 0;
      _swipeActionTriggered = false;
      _jumpAnticipation = 0;
      _landingSquashTime = 0;
      _perfectFeedbackTime = 0;
      _invulnerabilityTime = 0;
      _mushroomTime = 0;
      _mushroomFlashTime = 0;
      _runElapsed = 0;
      _distanceTravelled = 0;
      _jumpRecoveryTime = 0;
      _slideTime = 0;
      _impactFeedbackTime = 0;
      _impactFeedback = '';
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
      _slideIntroduced = false;
      _slideTutorialObstacle = null;
      _patterns = ObstaclePatterns(_random);
      _phase = _GamePhase.running;
    });
    unawaited(_audio.startMusic());
  }

  @override
  void dispose() {
    AdsService.instance.rewardedAdStatus.removeListener(
      _onRewardedAdStatusChanged,
    );
    unawaited(_audio.dispose());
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
            final slideMelt = _slideMelt;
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
                  if (_mushroomTime > 0)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: ColoredBox(
                          color: const Color(0xFFFFC857).withValues(
                            alpha:
                                0.045 +
                                0.055 * sin(_runElapsed * 9).abs() +
                                0.18 *
                                    (_mushroomFlashTime /
                                        _mushroomFlashDuration),
                          ),
                        ),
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
                              'LEVEL $_level',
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
                                unawaited(_audio.pauseMusic());
                              } else {
                                setState(() => _phase = _GamePhase.running);
                                unawaited(_audio.resumeMusic());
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
                          '${(_difficulty.speedProgress * 100).round()}% SPEED',
                      color: skinColor,
                    ),
                  ),
                  Positioned(
                    top: 112,
                    right: 20,
                    child: const _StatusPill(
                      icon: Icons.north_rounded,
                      label: 'UP JUMP · DOWN SLIDE',
                      color: Color(0xFF9BA7C0),
                    ),
                  ),
                  Positioned(
                    top: 150,
                    right: 20,
                    child: _StatusPill(
                      icon: Icons.monetization_on_rounded,
                      label: 'RUN COINS +$_baseRunCoins',
                      color: TrackStyle.amber,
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
                      top: 230,
                      right: 20,
                      child: _StatusPill(
                        icon: Icons.local_fire_department_rounded,
                        label: '$_combo COMBO',
                        color: const Color(0xFFFF8A4C),
                      ),
                    ),
                  if (_mushroomTime > 0)
                    Positioned(
                      top: 280,
                      left: 0,
                      right: 0,
                      child: IgnorePointer(
                        child: Center(
                          child: MushroomPowerupBanner(
                            remainingSeconds: _mushroomTime,
                            durationSeconds: _mushroomDuration,
                          ),
                        ),
                      ),
                    ),
                  if (_perfectFeedbackTime > 0 && _mushroomTime <= 0)
                    const Positioned(
                      top: 270,
                      left: 20,
                      child: _StatusPill(
                        icon: Icons.auto_awesome_rounded,
                        label: 'PERFECT!',
                        color: Color(0xFFFFC857),
                      ),
                    ),
                  if (_slideTutorialObstacle != null &&
                      _phase == _GamePhase.running)
                    Positioned(
                      top: 220,
                      left: 0,
                      right: 0,
                      child: IgnorePointer(
                        child: Center(
                          child: _StatusPill(
                            icon: Icons.south_rounded,
                            label: 'SWIPE DOWN TO SLIDE',
                            color: TrackStyle.cyan,
                          ),
                        ),
                      ),
                    ),
                  if (_impactFeedbackTime > 0)
                    Positioned(
                      top: 370,
                      left: 16,
                      right: 16,
                      child: IgnorePointer(
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: _StatusPill(
                              icon: _impactFeedbackIcon,
                              label: _impactFeedback,
                              color: _impactFeedbackColor,
                            ),
                          ),
                        ),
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
                      key: ObjectKey(obstacle),
                      left: obstacle.x,
                      top: obstacle.boundsAt(floorY, _runElapsed).top,
                      child: Container(
                        width: obstacle.width,
                        height: obstacle.heightAt(_runElapsed),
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
                          painter: ObstacleCharacterPainter(
                            type: obstacle.type,
                            color: _obstacleStyle.color,
                            cleanEdges: _obstacleStyle.id == 'obstacle_gilded',
                            elapsed: _runElapsed + obstacle.animationPhase,
                          ),
                        ),
                      ),
                    ),
                  for (final obstacle in _obstacles)
                    if (obstacle.type == ObstacleType.overhead)
                      Positioned(
                        left: obstacle.x - 12,
                        top: floorY - obstacle.clearanceAt(_runElapsed) - 138,
                        width: obstacle.width + 24,
                        child: const IgnorePointer(child: _SlideObstacleCue()),
                      ),
                  for (final pickup in _pickups)
                    if (!pickup.collected)
                      Positioned(
                        left: pickup.x - _pickupSize(pickup.type) / 2,
                        top: pickup.y - _pickupSize(pickup.type) / 2,
                        child: Container(
                          key: ValueKey('game-pickup-${pickup.type.name}'),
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
                          child:
                              pickup.type == PickupType.mushroom
                                  ? const Text(
                                    '🍄',
                                    style: TextStyle(fontSize: 18),
                                  )
                                  : Icon(
                                    _pickupIcon(pickup.type),
                                    size: _pickupSize(pickup.type) * 0.63,
                                    color: _pickupColor(pickup.type),
                                  ),
                        ),
                      ),
                  for (final effect in _launchEffects)
                    Positioned(
                      left: effect.x,
                      top: effect.y,
                      child: CustomPaint(
                        key: ValueKey(
                          'jump-launch-${effect.trailId == 'trail_none' ? effect.effectId : effect.trailId}',
                        ),
                        size: const Size(108, 40),
                        painter: _JumpLaunchEffectPainter(
                          effectId: effect.effectId,
                          trailId: effect.trailId,
                          color: effect.color,
                          progress: effect.progress,
                        ),
                      ),
                    ),
                  if (_trail.id != 'trail_none' ||
                      _effect.id == 'effect_flower')
                    for (final particle in _trailParticles)
                      Positioned(
                        left: particle.x - particle.size * 2,
                        top: particle.y - particle.size,
                        child: _JumpTrailParticle(
                          key: ValueKey('jump-trail-${particle.styleId}'),
                          styleId: particle.styleId,
                          effectId: particle.effectId,
                          color: particle.color,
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
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          if (_shieldCharges > 0)
                            Positioned(
                              left: -17 - 8 * slideMelt,
                              top: -17 + 27 * slideMelt,
                              width: 80 + 16 * slideMelt,
                              height: 80 - 35 * slideMelt,
                              child: IgnorePointer(
                                child: CustomPaint(
                                  key: const ValueKey('player-shield-aura'),
                                  painter: ShieldAuraPainter(
                                    elapsed: _runElapsed,
                                  ),
                                ),
                              ),
                            ),
                          PlayerBall(
                            ballKey: const ValueKey('game-player'),
                            size: _playerSize,
                            characterId: widget.progress.equippedCharacterId,
                            meltProgress: slideMelt,
                            color: skinColor,
                            effectIcon: _effect.icon,
                            glowColor:
                                _mushroomTime > 0
                                    ? const Color(0xFFFFD54F).withValues(
                                      alpha:
                                          0.75 +
                                          0.2 * sin(_runElapsed * 12).abs(),
                                    )
                                    : _invulnerabilityTime > 0
                                    ? const Color(
                                      0xFF61DDF5,
                                    ).withValues(alpha: 0.7)
                                    : skinColor.withValues(alpha: 0.35),
                            glowBlurRadius: 24,
                            glowSpreadRadius: 4,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_mushroomTime > 0)
                    Positioned(
                      left: playerX - 12,
                      top: playerTop - 12,
                      child: IgnorePointer(
                        child: CustomPaint(
                          key: const ValueKey('mushroom-player-aura'),
                          size: const Size(70, 70),
                          painter: _MushroomAuraPainter(elapsed: _runElapsed),
                        ),
                      ),
                    ),
                  if (_hat.id != 'hat_none')
                    Positioned(
                      left: playerX - 2,
                      top:
                          playerTop -
                          25 +
                          (_playerSize - _slideHeight) * slideMelt,
                      child: CustomPaint(
                        key: ValueKey('player-hat-${_hat.id}'),
                        size: const Size(50, 34),
                        painter: PlayerHatPainter(
                          hatId: _hat.id,
                          color: _hat.color,
                          phase: _runElapsed,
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
                          '${widget.challenge.description}\nEndless run.',
                      accent: skinColor,
                      primaryLabel: 'START RUN',
                      onPrimary: _start,
                      footer:
                          'UP: JUMP · DOWN: SLIDE\nDOWN IN AIR: FAST-FALL OR SLAM',
                    ),
                  if (_phase == _GamePhase.paused)
                    _OverlayCard(
                      eyebrow: 'TAKE YOUR TIME',
                      title: 'PAUSED',
                      description:
                          'Your run is waiting right where you left it.',
                      accent: skinColor,
                      primaryLabel: 'RESUME RUN',
                      onPrimary: () {
                        setState(() => _phase = _GamePhase.running);
                        unawaited(_audio.resumeMusic());
                      },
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
                              : switch (_rewardedAdStatus) {
                                RewardedAdStatus.ready => 'WATCH AD · REVIVE',
                                RewardedAdStatus.loading =>
                                  'REVIVE AD LOADING…',
                                RewardedAdStatus.unavailable =>
                                  AdsService.instance.canRetryAds
                                      ? 'AD UNAVAILABLE · RETRY'
                                      : 'AD UNAVAILABLE',
                              },
                      primaryEnabled:
                          (_rewardedAdStatus == RewardedAdStatus.ready ||
                              (_rewardedAdStatus ==
                                      RewardedAdStatus.unavailable &&
                                  AdsService.instance.canRetryAds)) &&
                          !_showingRewardedAd &&
                          _reviveAvailable,
                      onPrimary:
                          _rewardedAdStatus == RewardedAdStatus.ready
                              ? _watchAdToRevive
                              : AdsService.instance.retryAds,
                      secondaryLabel: 'END RUN',
                      onSecondary: _finishRun,
                      footer: 'OPTIONAL · ONE REVIVE PER RUN',
                    ),
                  if (_phase == _GamePhase.finished)
                    _OverlayCard(
                      eyebrow:
                          isNewBest
                              ? 'PERSONAL DISTANCE RECORD'
                              : 'THAT WAS A GOOD RUN',
                      title: 'RUN OVER',
                      highlight:
                          isNewBest ? 'NEW BEST · $_distanceMeters M' : null,
                      description:
                          '$_distanceMeters m travelled · $_score obstacles · '
                          '$_perfectJumps perfect jumps · '
                          '$_powerupsCollected power-ups',
                      accent: isNewBest ? TrackStyle.amber : skinColor,
                      reward:
                          '+$_coinsEarned COINS'
                          '${_dailyChallengeComplete && _dailyChallengeBonusAvailable ? ' +${widget.challenge.reward} DAILY' : ''}',
                      primaryLabel: 'RUN IT BACK',
                      onPrimary: _restart,
                      secondaryLabel: 'COLLECT REWARDS',
                      rewardedLabel:
                          _doubleRunCoins
                              ? 'AD REWARD EARNED · RUN COINS DOUBLED'
                              : _showingRewardedAd
                              ? 'LOADING REWARD…'
                              : _rewardedAdStatus == RewardedAdStatus.ready
                              ? 'WATCH AD · DOUBLE +$_baseRunCoins RUN COINS'
                              : null,
                      rewardedComplete: _doubleRunCoins,
                      onRewarded:
                          _rewardedAdStatus == RewardedAdStatus.ready &&
                                  !_showingRewardedAd
                              ? _watchAdToDoubleCoins
                              : null,
                      onSecondary:
                          () => Navigator.of(context).pop(
                            RunResult(
                              score: _score,
                              distanceMeters: _distanceMeters,
                              jumps: _jumps,
                              pickupCoins: _pickupCoins,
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

class MushroomPowerupBanner extends StatelessWidget {
  const MushroomPowerupBanner({
    super.key,
    required this.remainingSeconds,
    required this.durationSeconds,
  });

  final double remainingSeconds;
  final double durationSeconds;

  @override
  Widget build(BuildContext context) {
    final progress =
        (remainingSeconds / durationSeconds).clamp(0.0, 1.0).toDouble();
    return Container(
      key: const ValueKey('mushroom-active-banner'),
      width: 250,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFE082), Color(0xFFFFB300)],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFF8E1), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFC857).withValues(alpha: 0.6),
            blurRadius: 22,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Row(
        children: [
          const Text('🍄', style: TextStyle(fontSize: 28)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'GOLDEN MUSHROOM',
                  style: TrackStyle.label.copyWith(
                    color: const Color(0xFF3B2600),
                    fontSize: 16,
                    letterSpacing: 0.7,
                  ),
                ),
                Text(
                  'INVINCIBLE · ${remainingSeconds.toStringAsFixed(1)}s',
                  style: TrackStyle.label.copyWith(
                    color: const Color(0xFF593A00),
                    fontSize: 11,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    backgroundColor: const Color(0x663B2600),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFF3B2600),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MushroomAuraPainter extends CustomPainter {
  const _MushroomAuraPainter({required this.elapsed});

  final double elapsed;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final rotation = elapsed * 1.7;
    final radius = 30 + 2.5 * sin(elapsed * 8);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xFFFFD54F).withValues(alpha: 0.82)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    for (var index = 0; index < 6; index++) {
      final angle = rotation + index * 2 * pi / 6;
      final point = center + Offset(cos(angle) * radius, sin(angle) * radius);
      final size = 2.4 + 0.8 * sin(elapsed * 12 + index);
      final sparkle =
          Path()
            ..moveTo(point.dx, point.dy - size * 2)
            ..lineTo(point.dx + size * 0.55, point.dy - size * 0.55)
            ..lineTo(point.dx + size * 2, point.dy)
            ..lineTo(point.dx + size * 0.55, point.dy + size * 0.55)
            ..lineTo(point.dx, point.dy + size * 2)
            ..lineTo(point.dx - size * 0.55, point.dy + size * 0.55)
            ..lineTo(point.dx - size * 2, point.dy)
            ..lineTo(point.dx - size * 0.55, point.dy - size * 0.55)
            ..close();
      canvas.drawPath(
        sparkle,
        Paint()
          ..color = (index.isEven
                  ? const Color(0xFFFFF8E1)
                  : const Color(0xFFFFB300))
              .withValues(alpha: 0.95),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MushroomAuraPainter oldDelegate) =>
      elapsed != oldDelegate.elapsed;
}

class _SlideObstacleCue extends StatelessWidget {
  const _SlideObstacleCue();

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('slide-obstacle-cue'),
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
    decoration: BoxDecoration(
      color: const Color(0xEE101B2A),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: TrackStyle.cyan, width: 1.5),
    ),
    child: const FittedBox(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.south_rounded, color: TrackStyle.cyan, size: 18),
          SizedBox(width: 3),
          Text(
            'SLIDE',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w900,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    ),
  );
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

class _JumpLaunchEffect {
  _JumpLaunchEffect({
    required this.x,
    required this.y,
    required this.effectId,
    required this.trailId,
    required this.color,
  });

  double x;
  final double y;
  final String effectId;
  final String trailId;
  final Color color;
  double age = 0;
  static const double lifetime = 0.62;

  double get progress => (age / lifetime).clamp(0.0, 1.0).toDouble();
}

class _JumpLaunchEffectPainter extends CustomPainter {
  const _JumpLaunchEffectPainter({
    required this.effectId,
    required this.trailId,
    required this.color,
    required this.progress,
  });

  final String effectId;
  final String trailId;
  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final opacity = 1 - Curves.easeOut.transform(progress);
    final center = Offset(size.width / 2, size.height - 4);
    final radius = 5 + progress * 18;
    canvas.drawOval(
      Rect.fromCenter(
        center: center,
        width: radius * 2.8,
        height: 7 + progress * 5,
      ),
      Paint()
        ..color = color.withValues(alpha: opacity * 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color.withValues(alpha: opacity * 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    if (effectId == 'effect_flower' || trailId == 'trail_bloom') {
      final bloomRadius = 4 + progress * 12;
      for (var petal = 0; petal < 6; petal++) {
        final angle = petal * pi / 3 + progress * 0.45;
        final point =
            center + Offset(cos(angle) * bloomRadius, sin(angle) * bloomRadius);
        canvas.drawCircle(
          point,
          (2.5 - progress * 0.8) * opacity,
          Paint()..color = color.withValues(alpha: opacity),
        );
      }
      canvas.drawCircle(
        center,
        2.2 * opacity,
        Paint()..color = Colors.white.withValues(alpha: opacity * 0.9),
      );
    } else {
      final sparkPaint = Paint()..color = color.withValues(alpha: opacity);
      for (var index = 0; index < 4; index++) {
        final angle = index * pi / 2 + pi / 4;
        final distance = 7 + progress * 16;
        final point =
            center + Offset(cos(angle) * distance, sin(angle) * distance);
        final spark =
            Path()
              ..moveTo(point.dx, point.dy - 3 * opacity)
              ..lineTo(point.dx + 1.2 * opacity, point.dy)
              ..lineTo(point.dx, point.dy + 3 * opacity)
              ..lineTo(point.dx - 1.2 * opacity, point.dy)
              ..close();
        canvas.drawPath(spark, sparkPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _JumpLaunchEffectPainter oldDelegate) =>
      effectId != oldDelegate.effectId ||
      trailId != oldDelegate.trailId ||
      color != oldDelegate.color ||
      progress != oldDelegate.progress;
}

class _TrailParticle {
  _TrailParticle({
    required this.x,
    required this.y,
    required this.size,
    required this.lifetime,
    required this.styleId,
    required this.effectId,
    required this.color,
  });

  double x;
  final double y;
  final double size;
  final double lifetime;
  final String styleId;
  final String effectId;
  final Color color;
  double age = 0;

  double get opacity => (1 - age / lifetime).clamp(0.0, 1.0).toDouble();
}

class _JumpTrailParticle extends StatelessWidget {
  const _JumpTrailParticle({
    super.key,
    required this.styleId,
    required this.effectId,
    required this.color,
    required this.size,
    required this.opacity,
  });

  final String styleId;
  final String effectId;
  final Color color;
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _JumpTrailPainter(
      styleId: styleId,
      effectId: effectId,
      color: color,
      opacity: opacity,
    ),
  );
}

class _JumpTrailPainter extends CustomPainter {
  const _JumpTrailPainter({
    required this.styleId,
    required this.effectId,
    required this.color,
    required this.opacity,
  });

  final String styleId;
  final String effectId;
  final Color color;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final width = size.width;
    final height = size.height;
    final centerY = height / 2;
    final alpha = opacity.clamp(0.0, 1.0).toDouble();

    if (styleId == 'trail_bloom') {
      final petalPaint =
          Paint()
            ..color = color.withValues(alpha: 0.9 * alpha)
            ..style = PaintingStyle.fill;
      final bloomCenter = Offset(width * 0.55, centerY);
      final petalRadius = min(height * 0.19, 2.4);
      final petalOffset = min(height * 0.34, 4.1);
      for (var petal = 0; petal < 5; petal++) {
        final angle = petal * 2 * pi / 5;
        canvas.drawCircle(
          bloomCenter +
              Offset(cos(angle) * petalOffset, sin(angle) * petalOffset),
          petalRadius,
          petalPaint,
        );
      }
      canvas.drawCircle(
        bloomCenter,
        min(height * 0.14, 1.8),
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
      return;
    }

    if (styleId == 'trail_pixel') {
      final paint = Paint()..color = color.withValues(alpha: 0.9 * alpha);
      canvas
        ..drawRect(Rect.fromLTWH(width * 0.12, height * 0.56, 3, 3), paint)
        ..drawRect(Rect.fromLTWH(width * 0.37, height * 0.27, 4, 4), paint)
        ..drawRect(Rect.fromLTWH(width * 0.62, height * 0.64, 3, 3), paint)
        ..drawRect(Rect.fromLTWH(width * 0.76, height * 0.37, 2, 2), paint);
      _drawEffectFlowers(canvas, size, alpha);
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
      _drawEffectFlowers(canvas, size, alpha);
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
      _drawEffectFlowers(canvas, size, alpha);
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
    _drawEffectFlowers(canvas, size, alpha);
  }

  void _drawEffectFlowers(Canvas canvas, Size size, double alpha) {
    if (effectId != 'effect_flower') return;
    final center = Offset(size.width * 0.55, size.height / 2);
    final petalPaint =
        Paint()..color = Colors.white.withValues(alpha: alpha * 0.9);
    for (var petal = 0; petal < 4; petal++) {
      final angle = petal * pi / 2;
      canvas.drawCircle(
        center + Offset(cos(angle) * 3, sin(angle) * 3),
        1.4,
        petalPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _JumpTrailPainter oldDelegate) =>
      styleId != oldDelegate.styleId ||
      effectId != oldDelegate.effectId ||
      color != oldDelegate.color ||
      opacity != oldDelegate.opacity;
}
