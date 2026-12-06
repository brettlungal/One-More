import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../services/ads_service.dart';
import '../home/progress_store.dart';
import 'models/obstacle.dart';
import 'models/pickup.dart';
import 'widgets/world_backdrop.dart';

enum _GamePhase { ready, running, paused, crashed, finished }

class RunResult {
  const RunResult({
    required this.score,
    required this.jumps,
    required this.perfectJumps,
    required this.powerupsCollected,
    required this.pickupCoins,
    required this.contract,
    required this.doubleRunCoins,
  });

  final int score;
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
  final Random _random = Random();

  Duration _lastElapsed = Duration.zero;
  _GamePhase _phase = _GamePhase.ready;
  double _spawnAccumulator = 0;
  double _screenWidth = 0;
  double _screenHeight = 0;
  double _swipeDistance = 0;
  double _playerLift = 0;
  double _playerVelocity = 0;
  double _pendingJumpVelocity = 0;
  double _jumpAnticipation = 0;
  double _landingSquashTime = 0;
  double _perfectFeedbackTime = 0;
  double _invulnerabilityTime = 0;
  double _runElapsed = 0;
  int _score = 0;
  int _jumps = 0;
  int _perfectJumps = 0;
  int _combo = 0;
  int _powerupsCollected = 0;
  int _pickupCoins = 0;
  int _shieldCharges = 0;
  int _spawnCount = 0;
  bool _rewardedAdReady = false;
  bool _showingRewardedAd = false;
  bool _doubleRunCoins = false;
  bool _reviveAvailable = true;

  static const double _playerSize = 46;
  static const double _gravity = 1620;
  static const double _minimumSwipeDistance = 24;
  static const double _maximumSwipeDistance = 140;
  static const double _minimumJumpVelocity = 520;
  static const double _maximumJumpVelocity = 780;
  static const double _jumpAnticipationDuration = 0.075;
  static const double _landingSquashDuration = 0.18;

  int get _baseRunCoins => 5 + _score ~/ 3 + _pickupCoins;
  int get _coinsEarned => _baseRunCoins * (_doubleRunCoins ? 2 : 1);
  int get _level => 1 + _score ~/ 10;
  int get _secondsRemaining => max(0, 60 - _runElapsed.ceil());
  bool get _sprintFinished =>
      widget.mode == RunMode.sprint && _runElapsed >= 60;
  double get _worldScrollSpeed => 255.0 + (_level - 1) * 24;
  int get _challengeProgress =>
      widget.challenge.progressFor(score: _score, jumps: _jumps);
  bool get _dailyChallengeComplete =>
      widget.challenge.isComplete(score: _score, jumps: _jumps);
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
      _perfectFeedbackTime = max(0, _perfectFeedbackTime - dt);
      _invulnerabilityTime = max(0, _invulnerabilityTime - dt);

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
          _playerVelocity = 0;
          if (wasAirborne) {
            _landingSquashTime = _landingSquashDuration;
            HapticFeedback.selectionClick();
          }
        }
      }
      _landingSquashTime = max(0, _landingSquashTime - dt);

      final speed = 255.0 + (_level - 1) * 24;
      final spawnInterval = max(0.62, 1.35 - (_level - 1) * 0.07);
      _spawnAccumulator += dt;
      while (_spawnAccumulator >= spawnInterval) {
        _spawnAccumulator -= spawnInterval;
        _spawnObstacle();
      }

      for (final obstacle in _obstacles) {
        obstacle.x -= speed * dt;
      }
      for (final pickup in _pickups) {
        pickup.x -= speed * dt;
      }

      final playerTop = floorY - _playerSize - _playerLift;
      final playerBottom = playerTop + _playerSize;
      for (final obstacle in _obstacles) {
        final overlapsHorizontally =
            obstacle.x < playerX + _playerSize &&
            obstacle.x + obstacle.width > playerX;
        final obstacleTop = floorY - obstacle.height;
        final overlapsVertically =
            playerBottom > obstacleTop && playerTop < floorY;
        if (overlapsHorizontally && overlapsVertically) {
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
          final size = pickup.type == PickupType.shield ? 30.0 : 20.0;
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
              _pickupCoins += 5;
              HapticFeedback.selectionClick();
            } else {
              _powerupsCollected++;
              _shieldCharges = 1;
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
    final height = 42 + _random.nextDouble() * 18;
    final x = _screenWidth + 24;
    final width = 26 + _random.nextDouble() * 10;
    _obstacles.add(Obstacle(x: x, y: 0, height: height, width: width));
    _spawnCount++;

    final floorY = _screenHeight - 102;
    if (_spawnCount % 5 == 0) {
      _pickups.add(
        Pickup(x: x + width / 2, y: floorY - 103, type: PickupType.shield),
      );
    } else if (_spawnCount % 3 == 0) {
      _pickups.add(
        Pickup(x: x + width / 2, y: floorY - 103, type: PickupType.coin),
      );
    }

    if (_score >= 5 && _random.nextDouble() < 0.24) {
      final secondHeight = max(
        38.0,
        height + (_random.nextDouble() - 0.5) * 18,
      );
      _obstacles.add(
        Obstacle(
          x: x + width + 60 + _random.nextDouble() * 18,
          y: 0,
          height: secondHeight,
          width: 26 + _random.nextDouble() * 10,
        ),
      );
    }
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
    if (swipeDistance < _minimumSwipeDistance) return;
    _jump(swipeDistance);
  }

  void _jump(double swipeDistance) {
    if (_phase == _GamePhase.ready) _start();
    if (_phase != _GamePhase.running ||
        _playerLift > 0 ||
        _jumpAnticipation > 0) {
      return;
    }
    final jumpStrength = ((swipeDistance - _minimumSwipeDistance) /
            (_maximumSwipeDistance - _minimumSwipeDistance))
        .clamp(0.0, 1.0);
    _pendingJumpVelocity =
        _minimumJumpVelocity +
        (_maximumJumpVelocity - _minimumJumpVelocity) * jumpStrength;
    final speed = 255.0 + (_level - 1) * 24;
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

  void _restart() {
    setState(() {
      _obstacles.clear();
      _pickups.clear();
      _spawnAccumulator = 0;
      _playerLift = 0;
      _playerVelocity = 0;
      _pendingJumpVelocity = 0;
      _swipeDistance = 0;
      _jumpAnticipation = 0;
      _landingSquashTime = 0;
      _perfectFeedbackTime = 0;
      _invulnerabilityTime = 0;
      _runElapsed = 0;
      _score = 0;
      _jumps = 0;
      _perfectJumps = 0;
      _combo = 0;
      _powerupsCollected = 0;
      _pickupCoins = 0;
      _shieldCharges = 0;
      _spawnCount = 0;
      _doubleRunCoins = false;
      _reviveAvailable = true;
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
    return Scaffold(
      backgroundColor: const Color(0xFF0A0F1D),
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
                              style: const TextStyle(
                                color: Color(0xFF9BA7C0),
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$_score',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.w900,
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
                      label: '${10 - _score % 10} TO LEVEL UP',
                      color: skinColor,
                    ),
                  ),
                  Positioned(
                    top: 112,
                    right: 20,
                    child: const _StatusPill(
                      icon: Icons.north_rounded,
                      label: 'SWIPE UP TO JUMP',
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
                  if (_shieldCharges > 0)
                    const Positioned(
                      top: 190,
                      left: 20,
                      child: _StatusPill(
                        icon: Icons.shield_rounded,
                        label: 'SHIELD READY',
                        color: Color(0xFF61DDF5),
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
                      top: 232,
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
                          color: _obstacleStyle.color,
                          borderRadius: BorderRadius.circular(
                            _obstacleStyle.id == 'obstacle_gilded' ? 3 : 9,
                          ),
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
                      ),
                    ),
                  for (final pickup in _pickups)
                    if (!pickup.collected)
                      Positioned(
                        left:
                            pickup.x -
                            (pickup.type == PickupType.shield ? 15 : 10),
                        top:
                            pickup.y -
                            (pickup.type == PickupType.shield ? 15 : 10),
                        child: Container(
                          width: pickup.type == PickupType.shield ? 30 : 20,
                          height: pickup.type == PickupType.shield ? 30 : 20,
                          decoration: BoxDecoration(
                            color:
                                pickup.type == PickupType.shield
                                    ? const Color(
                                      0xFF61DDF5,
                                    ).withValues(alpha: 0.18)
                                    : const Color(
                                      0xFFFFC857,
                                    ).withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color:
                                  pickup.type == PickupType.shield
                                      ? const Color(0xFF61DDF5)
                                      : const Color(0xFFFFC857),
                              width: 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    pickup.type == PickupType.shield
                                        ? const Color(
                                          0xFF61DDF5,
                                        ).withValues(alpha: 0.45)
                                        : const Color(
                                          0xFFFFC857,
                                        ).withValues(alpha: 0.45),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                          child: Icon(
                            pickup.type == PickupType.shield
                                ? Icons.shield_rounded
                                : Icons.monetization_on_rounded,
                            size: pickup.type == PickupType.shield ? 19 : 14,
                            color:
                                pickup.type == PickupType.shield
                                    ? const Color(0xFF61DDF5)
                                    : const Color(0xFFFFC857),
                          ),
                        ),
                      ),
                  if (_trail.id != 'trail_none')
                    for (var index = 0; index < 3; index++)
                      Positioned(
                        left: playerX - (index + 1) * 13,
                        top: playerTop + 8 + index * 6,
                        child: Container(
                          width: 10 - index * 2,
                          height: 10 - index * 2,
                          decoration: BoxDecoration(
                            color: _trail.color.withValues(
                              alpha: 0.72 - index * 0.18,
                            ),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: _trail.color.withValues(alpha: 0.35),
                                blurRadius: 8,
                              ),
                            ],
                          ),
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
                              : 'DAILY $_challengeProgress/${widget.challenge.target}',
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
                      footer: 'SWIPE UP · LONGER SWIPES JUMP HIGHER',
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
                          _sprintFinished
                              ? 'TIME ATTACK COMPLETE'
                              : 'THAT WAS A GOOD RUN',
                      title: _sprintFinished ? 'TIME UP' : 'RUN OVER',
                      description:
                          '$_score score · $_perfectJumps perfect jumps · '
                          '$_powerupsCollected power-ups',
                      accent: skinColor,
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
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFF192238),
      borderRadius: BorderRadius.circular(30),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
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
              child: Container(
                padding: const EdgeInsets.fromLTRB(26, 30, 26, 24),
                decoration: BoxDecoration(
                  color: const Color(0xFF151D30),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: const Color(0xFF29344C)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      eyebrow,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: accent,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      description,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFFADB7CA),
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
                          foregroundColor: const Color(0xFF111421),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        child: Text(
                          primaryLabel,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1,
                          ),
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
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF68E0B2),
                            side: const BorderSide(color: Color(0xFF3B806D)),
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
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(
                      footer,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF77839B),
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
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
