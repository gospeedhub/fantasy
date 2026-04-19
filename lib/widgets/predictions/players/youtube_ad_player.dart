import 'dart:async';
import 'package:flutter/material.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import '../../../models/ad_player_interface.dart';

/// Implementation of IAdPlayer using YoutubePlayerController (Native Mobile)
class YoutubeAdPlayer implements IAdPlayer {
  final String videoId;
  final bool autoMute;

  YoutubePlayerController? _controller;
  final StreamController<void> _startedController =
      StreamController<void>.broadcast();
  final StreamController<void> _endedController =
      StreamController<void>.broadcast();

  AdPlayerStatus _status = AdPlayerStatus.initial;
  final StreamController<AdPlayerStatus> _statusController =
      StreamController<AdPlayerStatus>.broadcast();

  bool _isDisposed = false;
  bool _playbackStartedFlag = false;

  YoutubeAdPlayer({required this.videoId, this.autoMute = true});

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
    if (_controller == null) return 0.0;
    final total = _controller!.metadata.duration.inMilliseconds;
    if (total == 0) return 0.0;
    return _controller!.value.position.inMilliseconds / total;
  }

  @override
  Future<void> initialize() async {
    _controller = YoutubePlayerController(
      initialVideoId: videoId,
      flags: YoutubePlayerFlags(
        autoPlay: true,
        mute: autoMute,
        hideControls: true,
        disableDragSeek: true,
        enableCaption: false,
        controlsVisibleAtStart: false,
      ),
    )..addListener(_onStateChanged);
  }

  void _onStateChanged() {
    if (_isDisposed || _controller == null) return;

    final value = _controller!.value;
    final oldStatus = _status;

    // Map Youtube Player states to AdPlayerStatus
    if (value.playerState == PlayerState.buffering) {
      _status = AdPlayerStatus.buffering;
    } else if (value.playerState == PlayerState.playing) {
      _status = AdPlayerStatus.playing;
    } else if (value.playerState == PlayerState.ended) {
      _status = AdPlayerStatus.ended;
    } else if (value.playerState == PlayerState.paused) {
      _status = AdPlayerStatus.paused;
    } else {
      _status = AdPlayerStatus.initial;
    }

    if (oldStatus != _status) {
      _statusController.add(_status);
    }

    // Detect playback start accurately
    if (!_playbackStartedFlag && value.playerState == PlayerState.playing) {
      _playbackStartedFlag = true;
      _startedController.add(null);
    }

    // Detect completion
    if (value.playerState == PlayerState.ended) {
      _endedController.add(null);
    }
  }

  @override
  Future<void> play() async {
    if (_controller == null || _isDisposed) return;

    // Throttled playback enforcement
    if (!_controller!.value.isPlaying &&
        _controller!.value.playerState != PlayerState.buffering) {
      _controller!.play();
    }
  }

  @override
  Future<void> pause() async {
    _controller?.pause();
  }

  @override
  Future<void> setMute(bool mute) async {
    if (mute) {
      _controller?.mute();
    } else {
      _controller?.unMute();
    }
  }

  @override
  Widget buildPlayer(BuildContext context) {
    if (_controller == null) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white70),
      );
    }

    return SizedBox.expand(
      child: YoutubePlayer(
        controller: _controller!,
        showVideoProgressIndicator: false,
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
