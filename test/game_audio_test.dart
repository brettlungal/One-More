import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:one_more/services/game_audio.dart';

class _TestAudioCache extends AudioCache {
  @override
  Future<String> loadPath(String fileName) async => fileName;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sound effects do not take focus from the looping music', () async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel = MethodChannel('xyz.luan/audioplayers');
    const globalChannel = MethodChannel('xyz.luan/audioplayers.global');
    const globalEvents = MethodChannel('xyz.luan/audioplayers.global/events');
    final originalCache = AudioCache.instance;
    final originalPlatform = debugDefaultTargetPlatformOverride;
    final eventChannels = <MethodChannel>[];
    final sources = <String, String>{};
    final focus = <String, int>{};
    var contextCalls = 0;
    String? playingMusic;

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AudioCache.instance = _TestAudioCache();
    messenger.setMockMethodCallHandler(globalChannel, (_) async => null);
    messenger.setMockMethodCallHandler(globalEvents, (_) async => null);
    messenger.setMockMethodCallHandler(channel, (call) async {
      final args = call.arguments as Map<dynamic, dynamic>;
      final id = args['playerId'] as String;
      switch (call.method) {
        case 'create':
          final events = MethodChannel('xyz.luan/audioplayers/events/$id');
          eventChannels.add(events);
          messenger.setMockMethodCallHandler(events, (_) async => null);
        case 'setAudioContext':
          contextCalls++;
          if (defaultTargetPlatform == TargetPlatform.android) {
            focus[id] = args['audioFocus'] as int;
          }
        case 'setSourceUrl':
          sources[id] = args['url'] as String;
          final data = const StandardMethodCodec().encodeSuccessEnvelope({
            'event': 'audio.onPrepared',
            'value': true,
          });
          await messenger.handlePlatformMessage(
            'xyz.luan/audioplayers/events/$id',
            data,
            (_) {},
          );
        case 'resume':
          if (focus[id] != 0) playingMusic = null;
          if (sources[id] == 'audio/tron_loop.wav') playingMusic = id;
        case 'pause':
          if (playingMusic == id) playingMusic = null;
      }
      return null;
    });
    addTearDown(() {
      AudioCache.instance = originalCache;
      debugDefaultTargetPlatformOverride = originalPlatform;
      messenger.setMockMethodCallHandler(channel, null);
      messenger.setMockMethodCallHandler(globalChannel, null);
      messenger.setMockMethodCallHandler(globalEvents, null);
      for (final events in eventChannels) {
        messenger.setMockMethodCallHandler(events, null);
      }
    });

    final audio = GameAudio();
    await audio.preload();
    await audio.startMusic();
    expect(playingMusic, isNotNull);

    await audio.playJump();
    await audio.playLand();
    await audio.playSlam();
    await Future.wait([audio.playCoin(), audio.playCoin(), audio.playCoin()]);
    expect(playingMusic, isNotNull);
    final effectPlayers =
        sources.keys
            .where((id) => sources[id] != 'audio/tron_loop.wav')
            .toList();
    expect(effectPlayers, hasLength(6));
    expect(effectPlayers.map((id) => focus[id]), everyElement(0));

    await audio.pauseMusic();
    expect(playingMusic, isNull);
    await audio.resumeMusic();
    expect(playingMusic, isNotNull);
    await audio.dispose();

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    contextCalls = 0;
    final iosAudio = GameAudio();
    await iosAudio.preload();
    expect(contextCalls, 0);
    await iosAudio.dispose();
  });
}
