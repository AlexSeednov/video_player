import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';
import 'package:video_player_android/video_player_android.dart';
import 'package:video_player_avfoundation/video_player_avfoundation.dart';

void main() {
  final uri = Uri.parse('https://example.invalid/stream');
  final license = Uri.parse('https://example.invalid/license');
  const start = Duration(milliseconds: 37125);

  test('Preparation goal is optional and separate from normal buffering', () {
    const initial = Duration(milliseconds: 6125);
    final source = VideoSource(uri: uri, initialBuffer: initial);
    final android =
        source.platformSource(AndroidVideoPlayer()) as AndroidVideoSource;
    final apple =
        source.platformSource(AVFoundationVideoPlayer())
            as AVFoundationVideoSource;
    expect(android.initialBufferMs, 6125);
    expect(apple.initialBufferSeconds, 6.125);
    expect(apple.forwardBufferSeconds, 600);
    expect(source.webOptions(null).initialBufferDuration, initial);
    expect(
      source.webOptions(null).maxForwardBufferDuration,
      const Duration(minutes: 10),
    );
    expect(VideoSource(uri: uri).initialBuffer, isNull);
    for (final invalid in [Duration.zero, const Duration(minutes: 11)]) {
      expect(
        () => VideoSource(uri: uri, initialBuffer: invalid),
        throwsArgumentError,
      );
    }
  });

  test(
    'Android starts at the saved offset without sending internal headers',
    () {
      final source = VideoSource(
        uri: uri,
        initialPosition: start,
        drm: VideoDrm(license: license),
      );
      final native =
          source.platformSource(AndroidVideoPlayer()) as AndroidVideoSource;
      expect(native.httpHeaders, isEmpty);
      expect(native.startPositionMs, start.inMilliseconds);
      expect(native.licenseUri, license.toString());
      expect(source.webOptions(null).startPosition, start);
    },
  );

  test('FairPlay and offline identity are isolated from network headers', () {
    final certificate = Uri.parse('https://example.invalid/certificate');
    final source = VideoSource(
      uri: uri,
      drm: VideoDrm(license: license, certificate: certificate),
    );
    final backend = AVFoundationVideoPlayer();
    final native = source.platformSource(backend) as AVFoundationVideoSource;
    expect(native.httpHeaders, isEmpty);
    expect(native.certificateUri, certificate.toString());
    expect(native.forwardBufferSeconds, 600);
    expect(
      () => source.platformSource(AndroidVideoPlayer()),
      throwsUnsupportedError,
    );
    final offline =
        VideoSource(uri: uri, offlineId: 'item').platformSource(backend)
            as AVFoundationVideoSource;
    expect(offline.offlineId, 'item');
    expect(offline.licenseUri, isNull);
    expect(
      () => VideoSource(uri: uri, offlineId: 'item', drm: source.drm),
      throwsArgumentError,
    );
  });
}
