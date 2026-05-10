import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/video_model.dart';
import '../services/video_service.dart';
import '../models/ad_player_interface.dart';
import '../widgets/predictions/players/video_ad_player.dart';
import '../widgets/predictions/players/youtube_ad_player.dart';
import '../widgets/predictions/players/iframe_ad_player.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';

/// Controller for managing the professional advertisement experience
class AdController extends GetxController {
  final VideoModel adVideo;
  final VideoService _videoService = VideoService();
  final GetStorage _storage = GetStorage();

  // Players based on source and platform
  late final IAdPlayer player;

  // State variables
  final RxInt remainingSkipSeconds = 0.obs;
  final RxBool canSkip = false.obs;
  final RxBool isMuted = true.obs;
  final RxBool videoReady = false.obs;
  final RxBool isPlaying = false.obs;
  final RxBool isClosing = false.obs;
  final RxDouble currentProgress = 0.0.obs;

  Timer? _skipTimer;
  Timer? _enforcementTimer;
  int _retryCount = 0;
  static final int maxRetries = kIsWeb
      ? 60
      : 20; // Give mobile 10 seconds (20 * 500ms) to load
  
  bool _isSimulator = false;

  AdController({required this.adVideo});

  @override
  void onInit() {
    super.onInit();
    remainingSkipSeconds.value = adVideo.skipDelaySeconds ?? 10;
    _checkSimulatorStatus();
    _initializePlayer();
  }

  Future<void> _checkSimulatorStatus() async {
    if (kIsWeb) return;
    try {
      if (Platform.isIOS) {
        final deviceInfo = DeviceInfoPlugin();
        _isSimulator = !(await deviceInfo.iosInfo).isPhysicalDevice;
      }
    } catch (e) {
      debugPrint('[AdController] Error checking simulator status: $e');
    }
  }

  void _initializePlayer() {
    final isYouTube = adVideo.sourceType == VideoSourceType.youtube;

    if (isYouTube) {
      if (kIsWeb) {
        player = IFrameAdPlayer(
          videoId: adVideo.youtubeVideoId ?? '',
          autoMute: true,
        );
      } else {
        player = YoutubeAdPlayer(
          videoId: adVideo.youtubeVideoId ?? '',
          autoMute: true,
        );
      }
    } else {
      player = VideoAdPlayer(videoUrl: adVideo.videoUrl, autoMute: true);
    }

    // Subscribe to player events
    player.onPlaybackEnded.listen((_) {
      // Force skip button to activate since the video ended naturally
      canSkip.value = true;
      currentProgress.value = 1.0; // Instantly max out the progress bar

      // Natural end: Wait 3 seconds before navigating back for a smoother transition
      Future.delayed(const Duration(seconds: 3), () => handleSkip());
    });
    player.onStatusChanged.listen((status) => _onStatusChanged(status));

    // Initialize the player
    player.initialize().then((_) {
      videoReady.value = true;
      _startPlaybackEnforcement();
    }).catchError((error) {
      debugPrint('[AdController] Player initialization failed: $error');
      // If initialization fails completely, give them the skip button after a short delay
      // to prevent the app from being stuck
      Future.delayed(const Duration(seconds: 5), () {
        if (isClosing.value) return;
        canSkip.value = true;
      });
    });
  }

  // Flag to ensure impression is only tracked once per ad view
  bool _impressionTracked = false;

  void _onStatusChanged(AdPlayerStatus status) {
    if (isClosing.value) return;

    // Update global playing state for UI
    isPlaying.value = (status == AdPlayerStatus.playing);

    // Track impression when it first starts playing
    if (status == AdPlayerStatus.playing && !_impressionTracked) {
      _impressionTracked = true;
      _videoService.trackAdImpression(adVideo.id);
    }

    // Auto-resume skip timer if we were buffering and now playing
    if (status == AdPlayerStatus.playing && _skipTimer == null) {
      _startSkipTimer();
    }
  }

  void _startSkipTimer() {
    if (_skipTimer != null && _skipTimer!.isActive) return;

    _skipTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (isClosing.value) {
        timer.cancel();
        return;
      }

      // ONLY decrement the skip timer if the player is actively playing.
      // If it's buffering, the user shouldn't be penalized, but the countdown shouldn't move.
      if (player.status == AdPlayerStatus.playing) {
        if (remainingSkipSeconds.value > 0) {
          remainingSkipSeconds.value--;
        } else {
          canSkip.value = true;
          timer.cancel();
        }
      }
    });
  }

  /// Throttled playback enforcement: ensures ad remains playing
  void _startPlaybackEnforcement() {
    _enforcementTimer = Timer.periodic(const Duration(milliseconds: 500), (
      timer,
    ) {
      if (isClosing.value) {
        timer.cancel();
        return;
      }

      final status = player.status;

      // PATIENCE WINDOW (Smart Wiring):
      // Usually we don't enforce while buffering.
      // BUT: If we are on a simulator and stuck in buffering for more than 5 seconds,
      // we try to force play again just in case the driver is stuck.
      final isStuckBuffering = status == AdPlayerStatus.buffering && _retryCount > 10;
      final needsEnforcement =
          status == AdPlayerStatus.initial || 
          status == AdPlayerStatus.paused ||
          (_isSimulator && isStuckBuffering);

      if (videoReady.value && needsEnforcement && !canSkip.value) {
        if (_retryCount < maxRetries) {
          // Attempt to start/resume playback
          player.play();
          _retryCount++;
        } else {
          // Ultimate resilience: if force-play fails, allow skip
          debugPrint('[AdController] Playback enforcement timed out. Allowing skip.');
          canSkip.value = true;
          timer.cancel();
        }
      } else if (status == AdPlayerStatus.playing ||
          (status == AdPlayerStatus.buffering && !isStuckBuffering)) {
        _retryCount = 0; // Reset retries if video is healthy or loading normally
      }

      // Real-time progress update from player metadata
      currentProgress.value = player.progress;
    });
  }

  void toggleMute() {
    isMuted.value = !isMuted.value;
    player.setMute(isMuted.value);
  }

  Future<void> handleCTAClick() async {
    _videoService.trackAdClick(adVideo.id);

    // Use the real URL from the database, no fallbacks or guessing
    final ctaUrl = adVideo.ctaUrl;

    if (ctaUrl == null || ctaUrl.isEmpty) {
      debugPrint('[AdController] No CTA URL defined for this ad');
      return;
    }

    final uri = Uri.parse(ctaUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  void handleSkip() {
    if (isClosing.value) return;
    
    // Safety check: only allow skip if countdown finished OR video ended naturally
    final isVideoEnded = player.status == AdPlayerStatus.ended;
    if (!canSkip.value && !isVideoEnded) return;

    isClosing.value = true;
    _videoService.trackAdSkip(
      adVideo.id,
      (adVideo.skipDelaySeconds ?? 10) - remainingSkipSeconds.value,
    );

    _skipTimer?.cancel();
    _enforcementTimer?.cancel();
    player.pause();

    // Save cooldown: Don't show ads for another 5 minutes after successful view
    _storage.write('last_ad_time', DateTime.now().millisecondsSinceEpoch);

    Get.back(result: true);
  }

  /// Check if an ad should be shown (Cooldown Check)
  static bool shouldShowAd() {
    final storage = GetStorage();
    final lastAdTime = storage.read<int>('last_ad_time');
    if (lastAdTime == null) return true;

    final diff = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(lastAdTime),
    );
    return diff.inMinutes >= 5; // 5 minute cooldown
  }

  @override
  void onClose() {
    _skipTimer?.cancel();
    _enforcementTimer?.cancel();
    player.dispose();
    super.onClose();
  }
}
