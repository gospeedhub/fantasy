import 'dart:async';
import 'package:flutter/material.dart';

/// States of an ad player to distinguish between active playback and loading
enum AdPlayerStatus {
  initial,
  playing,
  buffering,
  paused,
  ended,
}

/// Base interface for all advertisement players (Native, YouTube, Web IFrame)
abstract class IAdPlayer {
  /// Current granular status of the player
  AdPlayerStatus get status;

  /// Stream of status changes
  Stream<AdPlayerStatus> get onStatusChanged;

  /// Stream that emits when playback has actually started
  Stream<void> get onPlaybackStarted;

  /// Stream that emits when the video has reached the end
  Stream<void> get onPlaybackEnded;

  /// Whether the player is currently playing
  bool get isPlaying;

  /// Current playback progress (0.0 to 1.0)
  double get progress;

  /// Initialize the player
  Future<void> initialize();

  /// Start playback
  Future<void> play();

  /// Pause playback
  Future<void> pause();

  /// Set mute status
  Future<void> setMute(bool mute);

  /// Cleanup resources
  void dispose();

  /// Build the video player widget
  Widget buildPlayer(BuildContext context);
}
