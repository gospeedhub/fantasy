import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../../models/ad_player_interface.dart';

/// Implementation of IAdPlayer using VideoPlayerController (Native Video)
class VideoAdPlayer implements IAdPlayer {
  final String videoUrl;
  final bool autoMute;

  VideoPlayerController? _controller;
  final StreamController<void> _startedController =
      StreamController<void>.broadcast();
  final StreamController<void> _endedController =
      StreamController<void>.broadcast();

  bool _isDisposed = false;

  AdPlayerStatus _status = AdPlayerStatus.initial;
  final StreamController<AdPlayerStatus> _statusController =
      StreamController<AdPlayerStatus>.broadcast();
  bool _playbackStartedFlag = false;

  VideoAdPlayer({required this.videoUrl, this.autoMute = true});

  @override
  Stream<void> get onPlaybackStarted => _startedController.stream;

  @override
  Stream<void> get onPlaybackEnded => _endedController.stream;

  @override
  Stream<AdPlayerStatus> get onStatusChanged => _statusController.stream;

  @override
  AdPlayerStatus get status => _status;

  @override
  bool get isPlaying => _controller?.value.isPlaying ?? false;

  @override
  double get progress {
    if (_controller == null || !_controller!.value.isInitialized) return 0.0;
    final duration = _controller!.value.duration.inMilliseconds;
    if (duration == 0) return 0.0;
    return _controller!.value.position.inMilliseconds / duration;
  }

  @override
  Future<void> initialize() async {
    _controller = VideoPlayerController.networkUrl(Uri.parse(videoUrl));

    if (autoMute || kIsWeb) {
      await _controller!.setVolume(0.0);
    }

    await _controller!.initialize();
    _controller!.addListener(_onStateChanged);
  }

  void _onStateChanged() {
    if (_isDisposed || _controller == null) return;

    final value = _controller!.value;
    final oldStatus = _status;

    // Map Native Video states to AdPlayerStatus
    if (value.isBuffering) {
      _status = AdPlayerStatus.buffering;
    } else if (value.isPlaying) {
      _status = AdPlayerStatus.playing;
    } else if (value.isInitialized && value.position >= value.duration) {
      _status = AdPlayerStatus.ended;
    } else if (value.isInitialized) {
      _status = AdPlayerStatus.paused;
    } else {
      _status = AdPlayerStatus.initial;
    }

    if (oldStatus != _status) {
      _statusController.add(_status);
    }

    // Detect playback start accurately (position must move)
    if (!_playbackStartedFlag &&
        value.isPlaying &&
        value.position > Duration.zero) {
      _playbackStartedFlag = true;
      _startedController.add(null);
    }

    // Detect completion
    if (value.isInitialized &&
        value.position >= value.duration &&
        value.duration > Duration.zero) {
      _endedController.add(null);
    }
  }

  @override
  Future<void> play() async {
    if (_controller == null || _isDisposed) return;

    // Throttled playback enforcement: only call play if not already playing
    if (!_controller!.value.isPlaying) {
      try {
        await _controller!.play();
      } catch (e) {
        debugPrint('[VideoAdPlayer] Play error: $e');
      }
    }
  }

  @override
  Future<void> pause() async {
    await _controller?.pause();
  }

  @override
  Future<void> setMute(bool mute) async {
    await _controller?.setVolume(mute ? 0.0 : 1.0);
  }

  @override
  Widget buildPlayer(BuildContext context) {
    if (_controller == null || !_controller!.value.isInitialized) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white70),
      );
    }

    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: _controller!.value.size.width,
          height: _controller!.value.size.height,
          child: VideoPlayer(_controller!),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    _controller?.removeListener(_onStateChanged);
    _controller?.dispose();
    _startedController.close();
    _endedController.close();
    _statusController.close();
  }
}
