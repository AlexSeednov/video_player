import 'package:video_player_android/video_player_android.dart';
import 'package:video_player_avfoundation/video_player_avfoundation.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';
import 'package:video_player_web/streaming_options.dart';

/// License endpoints for a protected network stream.
final class VideoDrm {
  ///
  const VideoDrm({
    required this.license,
    this.certificate,
    this.jsonFairPlay = false,
  });

  ///
  final Uri license;

  /// A certificate selects FairPlay. Without it the stream uses Widevine.
  final Uri? certificate;

  /// Use an SPC/CKC JSON envelope for FairPlay on web.
  final bool jsonFairPlay;

  ///
  WebDrmSource get web => WebDrmSource(
    license: license,
    certificate: certificate,
    jsonFairPlay: jsonFairPlay,
  );
}

/// One source contract for first open, replacement and signed URL refresh.
final class VideoSource {
  ///
  VideoSource({
    required this.uri,
    this.drm,
    this.offlineId,
    this.initialPosition = Duration.zero,
    this.forwardBuffer = const Duration(minutes: 10),
    this.backBuffer,
    this.initialBuffer,
    this.mimeType,
  }) {
    if (offlineId != null && (offlineId!.isEmpty || drm != null) ||
        initialPosition.isNegative ||
        forwardBuffer <= Duration.zero ||
        (initialBuffer != null &&
            (initialBuffer!.inMilliseconds <= 0 ||
                initialBuffer! > forwardBuffer)) ||
        backBuffer?.isNegative == true) {
      throw ArgumentError('Invalid playback source');
    }
  }

  ///
  final Uri uri;

  ///
  final VideoDrm? drm;

  /// Identifier passed only to a registered local package provider.
  final String? offlineId;

  ///
  final Duration initialPosition;

  ///
  final Duration forwardBuffer;

  ///
  final Duration? backBuffer;

  /// Optional target while preparing a paused source, lifted on first play.
  final Duration? initialBuffer;

  ///
  final String? mimeType;

  ///
  bool get protected => drm != null || offlineId != null;

  ///
  VideoFormat? get format => !protected
      ? null
      : drm?.certificate != null
      ? VideoFormat.hls
      : VideoFormat.dash;

  ///
  DataSourceType get type =>
      uri.scheme == 'file' ? DataSourceType.file : DataSourceType.network;

  ///
  VideoPlayerWebStreamingOptions webOptions(int? previous) =>
      VideoPlayerWebStreamingOptions(
        maxForwardBufferDuration: forwardBuffer,
        initialBufferDuration: initialBuffer,
        backBufferDuration: backBuffer,
        previousPlayerId: previous,
        drm: drm?.web,
        startPosition: drm == null ? null : initialPosition,
        mimeType: drm == null
            ? mimeType
            : drm?.certificate == null
            ? 'application/dash+xml'
            : 'application/x-mpegurl',
      );

  ///
  DataSource platformSource(VideoPlayerPlatform platform) {
    final url = uri.toString();
    if (platform is AndroidVideoPlayer) {
      if (drm?.certificate != null) throw UnsupportedError('Expected Widevine');
      return AndroidVideoSource(
        sourceType: type,
        uri: url,
        formatHint: format,
        startPositionMs: initialPosition.inMilliseconds,
        initialBufferMs: initialBuffer?.inMilliseconds,
        licenseUri: drm?.license.toString(),
        offlineId: offlineId,
      );
    }
    if (platform is AVFoundationVideoPlayer) {
      if (drm != null && drm?.certificate == null)
        throw UnsupportedError('Expected FairPlay');
      return AVFoundationVideoSource(
        sourceType: type,
        uri: url,
        licenseUri: drm?.license.toString(),
        certificateUri: drm?.certificate?.toString(),
        offlineId: offlineId,
        forwardBufferSeconds: forwardBuffer.inMilliseconds / 1000,
        initialBufferSeconds: initialBuffer == null
            ? null
            : initialBuffer!.inMilliseconds / 1000,
      );
    }
    if (offlineId != null)
      throw UnsupportedError('Offline playback unavailable');
    return DataSource(sourceType: type, uri: url, formatHint: format);
  }
}
