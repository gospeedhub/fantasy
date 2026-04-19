import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import '../../../models/ad_player_interface.dart';
import '../../../screens/predictions/youtube_iframe_stub.dart'
    if (dart.library.html) '../../../screens/predictions/youtube_iframe_web.dart'
    as iframe;

/// Implementation of IAdPlayer using HTML IFrame (Web YouTube)
class IFrameAdPlayer implements IAdPlayer {
  static int _globalPlayerId = 1;

  final String videoId;
  final bool autoMute;
  final int playerId;
  final String viewType;

  final StreamController<void> _startedController =
      StreamController<void>.broadcast();
  final StreamController<void> _endedController =
      StreamController<void>.broadcast();

  AdPlayerStatus _status = AdPlayerStatus.initial;
  final StreamController<AdPlayerStatus> _statusController =
      StreamController<AdPlayerStatus>.broadcast();

  // Real data tracked from iframe events
  double _currentTime = 0.0;
  double _duration = 1.0; // Avoid division by zero

  // Smooth extrapolation between YouTube's sparse precision ticks
  final Stopwatch _extrapolationTimer = Stopwatch();

  bool _playbackStartedFlag = false;
  bool _isDisposed = false;

  IFrameAdPlayer({required this.videoId, this.autoMute = true})
      : playerId = _globalPlayerId,
        viewType = 'youtube-ad-iframe-$_globalPlayerId' {
    _globalPlayerId++;
  }

  @override
  Stream<void> get onPlaybackStarted => _startedController.stream;

  @override
  Stream<void> get onPlaybackEnded => _endedController.stream;

  @override
  Stream<AdPlayerStatus> get onStatusChanged => _statusController.stream;

  @override
  AdPlayerStatus get status => _status;

  @override
  bool get isPlaying =>
      _status == AdPlayerStatus.playing || _status == AdPlayerStatus.buffering;

  @override
  double get progress {
    if (_status == AdPlayerStatus.initial) return 0.0;
    if (_status == AdPlayerStatus.ended) return 1.0;
    if (_duration <= 0) return 0.0;
    
    // Extrapolate smoothly between YouTube's infrequent infoDelivery ticks
    double extrapolatedTime = _currentTime;
    if (_status == AdPlayerStatus.playing) {
      extrapolatedTime += _extrapolationTimer.elapsedMilliseconds / 1000.0;
    }
    
    return (extrapolatedTime / _duration).clamp(0.0, 1.0);
  }

  @override
  Future<void> initialize() async {
    if (!kIsWeb) return;

    iframe.registerYouTubeIframe(
      viewType,
      playerId,
      videoId,
      autoMute,
      onVideoEnd: () {
        if (!_isDisposed) {
          _status = AdPlayerStatus.ended;
          _statusController.add(_status);
          _endedController.add(null);
        }
      },
      onProgress: (currentTime, duration) {
        if (_isDisposed) return;
        _currentTime = currentTime;
        _duration = duration;
        
        // We received fresh sync data from the iframe, reset out extrapolation timer
        _extrapolationTimer.reset();
        if (_status == AdPlayerStatus.playing) {
          _extrapolationTimer.start();
        }
      },
      onStateChange: (state) {
        if (_isDisposed) return;

        final oldStatus = _status;

        // YouTube player states: 1 (playing), 2 (paused), 0 (ended), 3 (buffering), -1 (unstarted)
        if (state == 1) {
          _status = AdPlayerStatus.playing;
          _extrapolationTimer.start();
        } else if (state == 3) {
          _status = AdPlayerStatus.buffering;
          _extrapolationTimer.stop();
        } else if (state == 2) {
          _status = AdPlayerStatus.paused;
          _extrapolationTimer.stop();
        } else if (state == 0) {
          _status = AdPlayerStatus.ended;
          _extrapolationTimer.stop();
          _endedController.add(null);
        } else {
          _status = AdPlayerStatus.initial;
        }

        if (oldStatus != _status) {
          _statusController.add(_status);
        }

        // Trigger 'started' signal accurately
        if (!_playbackStartedFlag && (state == 1 || state == 3)) {
          _playbackStartedFlag = true;
          _startedController.add(null);
        }
      },
    );
  }

  @override
  Future<void> play() async {
    if (kIsWeb) {
      iframe.resumeYouTubePlayback(viewType);
    }
  }

  @override
  Future<void> pause() async {
    // Ads typically don't allow pause, but interface requires it
    // No direct pause command in our iframe helper yet,
    // but we could add it if needed. For ads, we usually skip it.
  }

  @override
  Future<void> setMute(bool mute) async {
    if (kIsWeb) {
      iframe.toggleYouTubeMute(viewType, mute);
    }
  }

  @override
  Widget buildPlayer(BuildContext context) {
    if (!kIsWeb) return const SizedBox.shrink();

    // Use expanded view to let YouTube's native player handle aspect ratio (pillarbox/letterbox)
    // without stretching or forcing a specific dimension.
    return SizedBox.expand(child: HtmlElementView(viewType: viewType));
  }

  @override
  void dispose() {
    _isDisposed = true;
    _startedController.close();
    _endedController.close();
    _statusController.close();
  }
}
