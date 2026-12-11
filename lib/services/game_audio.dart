import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class GameAudio {
  GameAudio() {
    _coinPool = _createPool('audio/coin.wav', minPlayers: 2);
    _jumpPool = _createPool('audio/jump.wav');
    _landPool = _createPool('audio/land.wav');
    _slamPool = _createPool('audio/slam.wav');
    _musicReady = _prepareMusic();
  }

  final AudioPlayer _music = AudioPlayer();
  late final Future<AudioPool?> _coinPool;
  late final Future<AudioPool?> _jumpPool;
  late final Future<AudioPool?> _landPool;
  late final Future<AudioPool?> _slamPool;
  late final Future<void> _musicReady;
  bool _musicStarted = false;
  bool _musicPaused = false;

  Future<void> preload() async {
    await Future.wait([
      _coinPool,
      _jumpPool,
      _landPool,
      _slamPool,
      _musicReady,
    ]);
  }

  Future<void> startMusic() async {
    if (_musicStarted) {
      await resumeMusic();
      return;
    }
    try {
      await _musicReady;
      await _music.resume();
      _musicStarted = true;
      _musicPaused = false;
    } on Exception catch (error, stackTrace) {
      _reportAudioError('starting background music', error, stackTrace);
    }
  }

  Future<void> _prepareMusic() async {
    try {
      await _music.setReleaseMode(ReleaseMode.loop);
      await _music.setVolume(0.22);
      await _music.setSource(AssetSource('audio/tron_loop.wav'));
    } on Exception catch (error, stackTrace) {
      _reportAudioError('preloading background music', error, stackTrace);
    }
  }

  Future<void> pauseMusic() async {
    if (!_musicStarted || _musicPaused) return;
    try {
      await _music.pause();
      _musicPaused = true;
    } on Exception catch (error, stackTrace) {
      _reportAudioError('pausing background music', error, stackTrace);
    }
  }

  Future<void> resumeMusic() async {
    if (!_musicStarted || !_musicPaused) return;
    try {
      await _music.resume();
      _musicPaused = false;
    } on Exception catch (error, stackTrace) {
      _reportAudioError('resuming background music', error, stackTrace);
    }
  }

  Future<void> playCoin() => _play(_coinPool, 'audio/coin.wav');

  Future<void> playJump() => _play(_jumpPool, 'audio/jump.wav');

  Future<void> playLand() => _play(_landPool, 'audio/land.wav');

  Future<void> playSlam() => _play(_slamPool, 'audio/slam.wav');

  Future<AudioPool?> _createPool(String asset, {int minPlayers = 1}) async {
    try {
      return await AudioPool.create(
        source: AssetSource(asset),
        minPlayers: minPlayers,
        maxPlayers: 4,
        audioContext:
            !kIsWeb && defaultTargetPlatform == TargetPlatform.android
                ? AudioContext(
                  android: const AudioContextAndroid(
                    audioFocus: AndroidAudioFocus.none,
                  ),
                )
                : null,
      );
    } on Exception catch (error, stackTrace) {
      _reportAudioError('preloading $asset', error, stackTrace);
      return null;
    }
  }

  Future<void> _play(Future<AudioPool?> poolFuture, String asset) async {
    final pool = await poolFuture;
    if (pool == null) return;
    try {
      await pool.start();
    } on Exception catch (error, stackTrace) {
      _reportAudioError('playing $asset', error, stackTrace);
    }
  }

  Future<void> dispose() async {
    try {
      await Future.wait([
        _disposeMusic(),
        _disposePool(_coinPool),
        _disposePool(_jumpPool),
        _disposePool(_landPool),
        _disposePool(_slamPool),
      ]);
    } on Exception catch (error, stackTrace) {
      _reportAudioError('disposing audio players', error, stackTrace);
    }
  }

  Future<void> _disposePool(Future<AudioPool?> poolFuture) async {
    final pool = await poolFuture;
    await pool?.dispose();
  }

  Future<void> _disposeMusic() async {
    await _musicReady;
    await _music.dispose();
  }

  void _reportAudioError(
    String action,
    Exception error,
    StackTrace stackTrace,
  ) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'game audio',
        context: ErrorDescription('while $action'),
      ),
    );
  }
}
