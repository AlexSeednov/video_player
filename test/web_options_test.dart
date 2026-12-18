@TestOn('browser')
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';
import 'package:video_player_web/streaming_options.dart';

/// Public controller options must reach creation before any HLS loading,
/// and live changes must not recreate the platform player.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Platform platform;
  late VideoPlayerPlatform previous;
  late VideoPlayerController controller;
  const initial = VideoPlayerWebStreamingOptions(
    maxForwardBufferDuration: Duration(seconds: 120),
    backBufferDuration: Duration(seconds: 30),
  );

  setUp(() {
    previous = VideoPlayerPlatform.instance;
    platform = _Platform();
    VideoPlayerPlatform.instance = platform;
    controller = VideoPlayerController.networkUrl(
      Uri.parse('https://example.invalid/master.m3u8'),
      videoPlayerOptions: VideoPlayerOptions(webOptions: initial),
    );
  });
  tearDown(() async {
    await controller.dispose();
    // No player subscribes when creation fails. A single-subscription
    // controller waits for its first listener before completing close().
    if (platform.failCreation) unawaited(platform.events.stream.drain<void>());
    await platform.events.close();
    VideoPlayerPlatform.instance = previous;
  });

  test(
    'options arrive at creation; live updates retain the same player',
    () async {
      await controller.initialize();
      expect(platform.creationOptions, same(initial));
      const updated = VideoPlayerWebStreamingOptions(
        maxForwardBufferDuration: Duration(seconds: 60),
        backBufferDuration: Duration(seconds: 15),
      );
      await controller.setWebOptions(updated);
      expect(platform.updatedOptions, same(updated));
      expect(platform.creationCount, 1);
    },
  );

  test(
    'failed platform creation releases the controller without an ID',
    () async {
      platform.failCreation = true;
      await expectLater(controller.initialize(), throwsStateError);
      await controller.dispose().timeout(const Duration(seconds: 2));
      expect(platform.disposedIds, isEmpty);
    },
  );

  test('a pre-initialization change is included in creation', () async {
    const updated = VideoPlayerWebStreamingOptions(
      maxForwardBufferDuration: Duration(seconds: 45),
    );
    await controller.setWebOptions(updated);
    await controller.initialize();
    expect(platform.creationOptions, same(updated));
    expect(platform.creationCount, 1);
  });
}

///
class _Platform extends VideoPlayerPlatform {
  final events = StreamController<VideoEvent>();
  VideoPlayerWebOptions? creationOptions;
  VideoPlayerWebOptions? updatedOptions;
  int creationCount = 0;

  ///
  bool failCreation = false;

  ///
  final disposedIds = <int>[];

  @override
  Future<void> init() async {}

  @override
  Future<int> createWithOptions(VideoCreationOptions options) async {
    creationCount++;
    if (failCreation) throw StateError('creation rejected');
    creationOptions = (options as VideoPlayerWebCreationOptions).webOptions;
    events.add(
      VideoEvent(
        eventType: VideoEventType.initialized,
        duration: const Duration(minutes: 10),
      ),
    );
    return 1;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => events.stream;

  @override
  Future<void> setWebOptions(
    int playerId,
    VideoPlayerWebOptions options,
  ) async {
    updatedOptions = options;
  }

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}

  @override
  Future<void> pause(int playerId) async {}

  @override
  Future<void> dispose(int playerId) async {
    disposedIds.add(playerId);
  }
}
