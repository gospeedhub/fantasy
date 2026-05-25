import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../widgets/main_app_bar.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../services/connectivity_service.dart';
import '../../services/video_service.dart';
import '../predictions/youtube_iframe_stub.dart'
    if (dart.library.html) '../predictions/youtube_iframe_web.dart'
    as iframe;
import 'package:pointer_interceptor/pointer_interceptor.dart';
import '../../models/video_model.dart';
import '../../services/toast_service.dart';
import '../../routes/app_router.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'dart:io';

class TutorialGateScreen extends StatefulWidget {
  final Future<void> Function()? onVideoCompleted;
  final bool preventBackNavigation;
  final String title;
  final String description;
  final bool showSkipAction;
  final String pendingStatusText;
  final String completedStatusText;
  final String primaryButtonText;
  final String primaryButtonTextWatched;

  const TutorialGateScreen({
    super.key,
    this.onVideoCompleted,
    this.preventBackNavigation = false,
    this.title = 'Tutorial Video',
    this.description =
        'This video shows how to use GoSpeed Hub. We require it so every manager starts on the same page.',
    this.showSkipAction = true,
    this.pendingStatusText = 'You can skip this tutorial at any time.',
    this.completedStatusText = 'Tutorial complete! You can now continue.',
    this.primaryButtonText = 'Skip & Continue',
    this.primaryButtonTextWatched = 'Continue',
  });

  @override
  State<TutorialGateScreen> createState() => _TutorialGateScreenState();
}

class _TutorialGateScreenState extends State<TutorialGateScreen>
    with WidgetsBindingObserver {
  VideoPlayerController? _videoController;
  YoutubePlayerController? _youtubeController;
  final ScrollController _scrollController = ScrollController();
  bool _videoWatched = false;
  bool _videoSetupFailed = false;
  bool _videoPlayerReady = false;
  bool _showPoorNetworkMessage = false;
  bool _isLoading = false;
  bool _isUsingUploadedVideo = false;
  VideoModel? _uploadedVideo;
  Timer? _loadingTimer;
  Timer? _autoRetryTimer;
  bool _isSimulator = false;
  final accent = AppTheme.accentColor;
  late ConnectivityService _connectivityService;
  final VideoService _videoService = VideoService();
  bool _isMuted = true;
  Widget? _activeYoutubePlayer;

  @override
  void initState() {
    super.initState();
    // Get or create connectivity service
    if (Get.isRegistered<ConnectivityService>()) {
      _connectivityService = Get.find<ConnectivityService>();
    } else {
      _connectivityService = Get.put(ConnectivityService());
    }
    _checkConnectivityAndInitialize();

    // Add lifecycle observer for mobile backgrounding
    WidgetsBinding.instance.addObserver(this);
    _checkSimulatorStatus();
  }

  Future<void> _checkSimulatorStatus() async {
    if (kIsWeb) return;
    try {
      if (Platform.isIOS) {
        final deviceInfo = DeviceInfoPlugin();
        _isSimulator = !(await deviceInfo.iosInfo).isPhysicalDevice;
      }
    } catch (e) {
      debugPrint('[TutorialGateScreen] Error checking simulator status: $e');
    }
  }

  Future<void> _checkConnectivityAndInitialize() async {
    final hasInternet = await _connectivityService.checkConnectivity();

    if (hasInternet) {
      await _loadTutorialVideo();
      // Start monitoring connectivity
      _startConnectivityMonitoring();
    } else {
      // Show no internet message immediately
      if (mounted) {
        setState(() {
          _showPoorNetworkMessage = true;
        });
      }
      // Start connectivity monitoring to detect when internet comes back
      _startConnectivityMonitoring();
    }
  }

  Future<void> _loadTutorialVideo() async {
    try {
      final tutorialVideo = await _videoService.getActiveTutorialVideo();

      if (tutorialVideo == null) {
        // No video configured - check if it's a query error or truly no video
        print(
          'No active tutorial video found. Check if video exists and is marked as active in admin panel.',
        );
        if (mounted) {
          setState(() {
            _videoSetupFailed = true;
          });
        }
        return;
      }

      // Validate video URL
      if (tutorialVideo.videoUrl.isEmpty) {
        print('Tutorial video has empty URL');
        if (mounted) {
          setState(() {
            _videoSetupFailed = true;
          });
        }
        return;
      }

      if (mounted) {
        setState(() {
          _uploadedVideo = tutorialVideo;
          _isUsingUploadedVideo =
              tutorialVideo.sourceType == VideoSourceType.uploaded;
          _videoSetupFailed =
              false; // Reset failed state when loading new video
        });

        // Initialize based on video source type
        if (tutorialVideo.sourceType == VideoSourceType.youtube) {
          _initializeYouTubeVideo(tutorialVideo);
        } else {
          _initializeUploadedVideo();
        }
      }
    } catch (e) {
      print('Error loading tutorial video: $e');
      if (mounted) {
        // Check if it's a Firestore permission/index error
        final errorString = e.toString().toLowerCase();
        if (errorString.contains('permission') ||
            errorString.contains('index')) {
          // This might be a Firestore rules/index issue
          print(
            'Possible Firestore permission or index issue. Check Firestore rules and indexes.',
          );
        }
        setState(() {
          _videoSetupFailed = true;
        });
      }
    }
  }

  void _initializeUploadedVideo() {
    if (_uploadedVideo == null) return;

    final controller = VideoPlayerController.networkUrl(
      Uri.parse(_uploadedVideo!.videoUrl),
    );

    // Set timeout for video initialization (30 seconds)
    final timeoutTimer = Timer(const Duration(seconds: 30), () {
      if (mounted && !_videoPlayerReady) {
        print('Video initialization timeout');
        controller.dispose();
        setState(() {
          _showPoorNetworkMessage = true;
        });
        _startAutoRetry();
      }
    });

    controller
        .initialize()
        .then((_) {
          timeoutTimer.cancel();
          if (mounted) {
            setState(() {
              _videoController = controller;
              _videoPlayerReady = true;
              _showPoorNetworkMessage = false;
            });
            controller.addListener(_handleVideoPlayerState);
            controller.play();
          }
        })
        .catchError((error) {
          timeoutTimer.cancel();
          print('Error initializing video: $error');
          if (mounted) {
            // Check if it's a network error or invalid URL
            final errorString = error.toString().toLowerCase();
            if (errorString.contains('network') ||
                errorString.contains('connection') ||
                errorString.contains('timeout')) {
              setState(() {
                _showPoorNetworkMessage = true;
              });

              // On Simulator, if we hit a network error, allow skip
              if (_isSimulator) {
                Future.delayed(const Duration(seconds: 2), () {
                  if (mounted && !_videoWatched) {
                    setState(() => _videoWatched = true);
                  }
                });
              }
              _startAutoRetry();
            } else {
              // Invalid URL or other error
              setState(() {
                _videoSetupFailed = true;
              });
            }
          }
        });
  }

  void _initializeYouTubeVideo(VideoModel video) {
    final videoId = video.youtubeVideoId;
    if (videoId == null || videoId.isEmpty) {
      if (mounted) {
        setState(() {
          _videoSetupFailed = true;
        });
      }
      return;
    }

    // Reset states
    _loadingTimer?.cancel();
    if (mounted) {
      setState(() {
        _videoPlayerReady = false;
        _showPoorNetworkMessage = false;
      });
    }

    // On Web, use the iframe utility to avoid inappwebview crashes
    if (kIsWeb) {
      if (mounted) {
        // Register iframe BEFORE setting _videoPlayerReady = true
        // and before the next build() to avoid "unregistered_view_type"
        final uniqueViewType = 'tutorial-$videoId';
        // Use a high numeric ID to avoid conflicts with ad players
        final playerId = 1000 + DateTime.now().millisecondsSinceEpoch % 10000;
        iframe.registerYouTubeIframe(
          uniqueViewType,
          playerId,
          videoId,
          true, // Start muted
          onVideoEnd: () {
            if (mounted) {
              setState(() {
                _videoWatched = true;
              });
            }
          },
        );

        setState(() {
          _isMuted = true;
          _videoPlayerReady = true;
          _videoSetupFailed = false;
        });
      }
      return;
    }

    final controller = YoutubePlayerController(
      initialVideoId: videoId,
      flags: const YoutubePlayerFlags(
        autoPlay: false,
        enableCaption: true,
        controlsVisibleAtStart: true,
        disableDragSeek: false,
      ),
    )..addListener(_handleYouTubeState);

    if (mounted) {
      setState(() {
        _youtubeController = controller;
      });
    } else {
      _youtubeController = controller;
    }

    // Start timer to detect poor network after 20 seconds (increased for YouTube)
    _loadingTimer = Timer(const Duration(seconds: 20), () {
      if (mounted && !_videoPlayerReady) {
        // Video is still loading after timeout, show poor network message
        try {
          _youtubeController?.pause();
        } catch (e) {
          print('Error pausing video: $e');
        }
        setState(() {
          _showPoorNetworkMessage = true;
        });

        // On Simulator, if video hangs, allow skip
        if (_isSimulator) {
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted && !_videoWatched) {
              setState(() => _videoWatched = true);
            }
          });
        }
        _startAutoRetry();
      }
    });
  }

  void _handleVideoPlayerState() {
    if (!mounted) return;
    final controller = _videoController;
    if (controller == null) return;

    if (controller.value.isInitialized) {
      if (!_videoPlayerReady) {
        setState(() {
          _videoPlayerReady = true;
          _showPoorNetworkMessage = false;
        });
      }

      // Check if video ended
      if (controller.value.position >= controller.value.duration &&
          controller.value.duration.inMilliseconds > 0) {
        if (!_videoWatched) {
          setState(() {
            _videoWatched = true;
          });
        }
      }
    }
  }

  void _startConnectivityMonitoring() {
    _connectivityService.startMonitoring(
      interval: const Duration(seconds: 5),
      onConnectivityChanged: (isConnected) {
        if (!mounted) return;

        if (isConnected) {
          if (!_videoPlayerReady &&
              !_videoSetupFailed &&
              _uploadedVideo != null) {
            // Re-initialize video if connection restored
            if (_uploadedVideo!.sourceType == VideoSourceType.youtube) {
              _initializeYouTubeVideo(_uploadedVideo!);
            } else {
              _initializeUploadedVideo();
            }
          } else if (_showPoorNetworkMessage && !_videoPlayerReady) {
            _refreshVideo();
          }
        } else {
          if (mounted) {
            setState(() {
              _showPoorNetworkMessage = true;
            });
          }
        }
      },
    );
  }

  void _handleYouTubeState() {
    if (!mounted) return;
    final controller = _youtubeController;
    if (controller == null) return;
    final value = controller.value;

    // Check for errors - YouTube player errors are typically in playerState
    if (value.playerState == PlayerState.unknown ||
        (value.playerState == PlayerState.unStarted &&
            value.position.inSeconds > 0)) {
      // Video might have an issue, but don't fail immediately
      // Let the timeout handle it
    }

    if (!_videoPlayerReady && value.isReady) {
      _loadingTimer?.cancel();
      _autoRetryTimer?.cancel();
      setState(() {
        _videoPlayerReady = true;
        _showPoorNetworkMessage = false;
      });
    }

    if (!_videoWatched && value.playerState == PlayerState.ended) {
      setState(() {
        _videoWatched = true;
      });
      controller.removeListener(_handleYouTubeState);
    }
  }

  Future<void> _refreshVideo() async {
    final hasInternet = await _connectivityService.checkConnectivity();
    if (!hasInternet) {
      ToastService.showError(
        'Please check your internet connection and try again.',
      );
      return;
    }

    _autoRetryTimer?.cancel();
    _videoController?.removeListener(_handleVideoPlayerState);
    _videoController?.dispose();
    _youtubeController?.removeListener(_handleYouTubeState);
    _youtubeController?.dispose();

    await _loadTutorialVideo();
  }

  void _startAutoRetry() {
    _autoRetryTimer?.cancel();
    _autoRetryTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (_uploadedVideo?.sourceType == VideoSourceType.youtube) {
        final controller = _youtubeController;
        if (controller != null) {
          final value = controller.value;
          if (value.isReady) {
            timer.cancel();
            _loadingTimer?.cancel();
            setState(() {
              _videoPlayerReady = true;
              _showPoorNetworkMessage = false;
            });
          }
        }
      } else {
        final controller = _videoController;
        if (controller != null && controller.value.isInitialized) {
          timer.cancel();
          _loadingTimer?.cancel();
          setState(() {
            _videoPlayerReady = true;
            _showPoorNetworkMessage = false;
          });
        }
      }
    });
  }

  void _handleSkip() {
    setState(() {
      _videoWatched = true;
    });
  }

  void _closeWithFallback({Object? result}) {
    if (!mounted) return;
    if (Navigator.of(context).canPop()) {
      Get.back(result: result);
      return;
    }
    Get.offAllNamed(AppRoutes.home);
  }

  Widget _buildVideoPlayer() {
    if (_isUsingUploadedVideo && _videoController != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: _videoController!.value.aspectRatio,
              child: VideoPlayer(_videoController!),
            ),
          ),
          // Video controls overlay
          Positioned.fill(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  if (_videoController!.value.isPlaying) {
                    _videoController!.pause();
                  } else {
                    _videoController!.play();
                  }
                });
              },
              child: Container(
                color: Colors.transparent,
                child: Center(
                  child: Icon(
                    _videoController!.value.isPlaying
                        ? Icons.pause_circle_outline
                        : Icons.play_circle_outline,
                    color: Colors.white.withOpacity(0.8),
                    size: 64,
                  ),
                ),
              ),
            ),
          ),
          // Full screen toggle
          Positioned(
            top: 8,
            right: 8,
            child: IconButton(
              icon: const Icon(Icons.fullscreen, color: Colors.white, size: 30),
              onPressed: () {
                _toggleFullScreen();
              },
            ),
          ),
          // Progress indicator
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: VideoProgressIndicator(
              _videoController!,
              allowScrubbing: true,
              colors: VideoProgressColors(
                playedColor: accent,
                bufferedColor: accent.withOpacity(0.3),
                backgroundColor: Colors.white.withOpacity(0.3),
              ),
            ),
          ),
        ],
      );
    } else if (!_isUsingUploadedVideo &&
        _youtubeController != null &&
        !kIsWeb) {
      return _activeYoutubePlayer ?? _buildVideoPlaceholder();
    } else if (!_isUsingUploadedVideo && kIsWeb && _uploadedVideo != null) {
      // YouTube iframe for Web
      final videoId = _uploadedVideo!.youtubeVideoId ?? '';
      final viewType = 'tutorial-$videoId';

      return Stack(
        fit: StackFit.expand,
        children: [
          HtmlElementView(viewType: viewType),
          // Mute/Unmute toggle for Web (Autoplay requires muted start)
          Positioned(
            bottom: 12,
            right: 12,
            child: PointerInterceptor(
              child: Material(
                color: Colors.black.withOpacity(0.6),
                borderRadius: BorderRadius.circular(30),
                child: IconButton(
                  icon: Icon(
                    _isMuted ? Icons.volume_off : Icons.volume_up,
                    color: Colors.white,
                  ),
                  onPressed: () {
                    setState(() {
                      _isMuted = !_isMuted;
                    });
                    iframe.toggleYouTubeMute(viewType, _isMuted);
                  },
                ),
              ),
            ),
          ),
          // Info overlay about needing to unmute
          if (_isMuted)
            Positioned(
              top: 12,
              left: 12,
              child: PointerInterceptor(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'Video is muted',
                    style: TextStyle(color: Colors.white, fontSize: 10),
                  ),
                ),
              ),
            ),
        ],
      );
    }
    return _buildVideoPlaceholder();
  }

  Widget _buildVideoPlaceholder() {
    final text = _videoSetupFailed
        ? 'Tutorial video is not available at the moment.\nYou can skip and continue.'
        : 'Loading tutorial video...';
    return Container(
      color: Colors.grey[200],
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey[700]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = _videoWatched ? Colors.green : accent;
    final statusText = _videoWatched
        ? widget.completedStatusText
        : widget.pendingStatusText;

    final scaffold = PopScope(
      canPop: !widget.preventBackNavigation,
      child: Scaffold(
        appBar: MainAppBar(
          title: widget.title,
          showSearch: false,
          showStats: false,
          showProfile: false,
          showLeading: !widget.preventBackNavigation,
          showBackWhenNoStack: !widget.preventBackNavigation,
          fallbackBackRoute: AppRoutes.home,
          actions: [
            // Skip button - always visible
            if (widget.showSkipAction && !_videoWatched)
              TextButton(
                onPressed: _handleSkip,
                child: Text(
                  'Skip',
                  style: TextStyle(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white
                        : Colors.black87,
                  ),
                ),
              ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: Responsive.responsivePadding(context),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: Responsive.isMobile(context)
                      ? double.infinity
                      : Responsive.isTablet(context)
                      ? 800
                      : 700,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: AspectRatio(
                        aspectRatio: Responsive.isMobile(context)
                            ? 1.5
                            : 16 / 9,
                        child: Obx(() {
                          final isConnected =
                              _connectivityService.isConnected.value;
                          final shouldShowOverlay =
                              (_showPoorNetworkMessage || !isConnected) &&
                              !_videoPlayerReady;

                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              if (!shouldShowOverlay) _buildVideoPlayer(),
                              if (shouldShowOverlay)
                                Container(
                                  color: Colors.black.withOpacity(0.7),
                                  child: Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.signal_wifi_off,
                                          color: Colors.white70,
                                          size: 48,
                                        ),
                                        const SizedBox(height: 16),
                                        Text(
                                          'Poor network connection',
                                          style: GoogleFonts.poppins(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        ElevatedButton(
                                          onPressed: _refreshVideo,
                                          child: const Text('Retry'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          );
                        }),
                      ),
                    ),
                    const SizedBox(height: 12),
                    AnimatedOpacity(
                      opacity: _videoPlayerReady ? 1 : 0.7,
                      duration: const Duration(milliseconds: 300),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            _videoWatched
                                ? Icons.check_circle
                                : Icons.info_outline,
                            color: statusColor,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              statusText,
                              style: GoogleFonts.poppins(
                                fontSize: Responsive.responsiveFontSize(
                                  context,
                                  mobile: 14,
                                  tablet: 15,
                                  desktop: 16,
                                ),
                                fontWeight: FontWeight.w500,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.description,
                      style: GoogleFonts.poppins(
                        fontSize: Responsive.responsiveFontSize(
                          context,
                          mobile: 13,
                          tablet: 14,
                          desktop: 15,
                        ),
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isLoading
                            ? null
                            : () async {
                                if (widget.onVideoCompleted != null) {
                                  if (mounted) {
                                    setState(() {
                                      _isLoading = true;
                                    });
                                  }

                                  await widget.onVideoCompleted!();

                                  // If still mounted, it means navigation didn't happen (failure)
                                  // So we go back to register screen
                                  if (mounted) {
                                    setState(() {
                                      _isLoading = false;
                                    });
                                    _closeWithFallback();
                                  }
                                } else {
                                  _closeWithFallback(result: true);
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                height: 24,
                                width: 24,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                _videoWatched
                                    ? widget.primaryButtonTextWatched
                                    : widget.primaryButtonText,
                                style: GoogleFonts.poppins(
                                  fontSize: Responsive.responsiveFontSize(
                                    context,
                                    mobile: 16,
                                    tablet: 17,
                                    desktop: 18,
                                  ),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (!_isUsingUploadedVideo && _youtubeController != null && !kIsWeb) {
      return YoutubePlayerBuilder(
        onExitFullScreen: () {
          SystemChrome.setPreferredOrientations([
            DeviceOrientation.portraitUp,
          ]);
        },
        player: YoutubePlayer(
          controller: _youtubeController!,
          showVideoProgressIndicator: true,
          progressIndicatorColor: accent,
          progressColors: ProgressBarColors(
            playedColor: accent,
            handleColor: accent,
            bufferedColor: accent.withOpacity(0.3),
          ),
        ),
        builder: (context, player) {
          _activeYoutubePlayer = player;
          return scaffold;
        },
      );
    }

    return scaffold;
  }

  void _toggleFullScreen() {
    if (_videoController == null) return;

    Get.to(
      () => FullScreenVideoPlayer(
        controller: _videoController!,
        accentColor: accent,
      ),
      fullscreenDialog: true,
      transition: Transition.fadeIn,
      duration: const Duration(milliseconds: 300),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Pause video when app goes to background/inactive
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _videoController?.pause();
      _youtubeController?.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    _loadingTimer?.cancel();
    _autoRetryTimer?.cancel();
    // Do not stop monitoring globally as it may be used by other screens
    // ConnectivityService is a singleton GetxController
    _videoController?.removeListener(_handleVideoPlayerState);
    _videoController?.dispose();
    _youtubeController?.removeListener(_handleYouTubeState);
    _youtubeController?.dispose();
    super.dispose();
  }
}

class FullScreenVideoPlayer extends StatefulWidget {
  final VideoPlayerController controller;
  final Color accentColor;

  const FullScreenVideoPlayer({
    super.key,
    required this.controller,
    required this.accentColor,
  });

  @override
  State<FullScreenVideoPlayer> createState() => _FullScreenVideoPlayerState();
}

class _FullScreenVideoPlayerState extends State<FullScreenVideoPlayer> {
  bool _showControls = true;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    // Hide status bar and bottom navigation
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    // Force landscape orientation
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _startHideTimer();
  }

  @override
  void dispose() {
    // Restore system UI when leaving full screen
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    // Force portraitUp orientation
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
    _hideTimer?.cancel();
    super.dispose();
  }

  void _startHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _showControls = false;
        });
      }
    });
  }

  void _toggleControls() {
    setState(() {
      _showControls = !_showControls;
    });
    if (_showControls) {
      _startHideTimer();
    } else {
      _hideTimer?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque, // Ensures taps are caught everywhere
        onTap: _toggleControls,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // 1. The Video - Using FittedBox to ensure it covers correctly
            SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: widget.controller.value.size.width,
                  height: widget.controller.value.size.height,
                  child: VideoPlayer(widget.controller),
                ),
              ),
            ),

            // 2. Custom Controls Overlay
            AnimatedOpacity(
              opacity: _showControls ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 300),
              child: _showControls
                  ? _buildOverlayControls()
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverlayControls() {
    return Container(
      color: Colors.black45, // Slight dimming
      child: Stack(
        children: [
          // Shrink (Exit Fullscreen) Button - Top Right
          Positioned(
            top: 20,
            right: 20,
            child: IconButton(
              icon: const Icon(
                Icons.fullscreen_exit,
                color: Colors.white,
                size: 32,
              ),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),

          // Play/Pause Center
          Center(
            child: IconButton(
              icon: Icon(
                widget.controller.value.isPlaying
                    ? Icons.pause
                    : Icons.play_arrow,
                color: Colors.white,
                size: 60,
              ),
              onPressed: () {
                setState(() {
                  if (widget.controller.value.isPlaying) {
                    widget.controller.pause();
                  } else {
                    widget.controller.play();
                  }
                });
                _startHideTimer();
              },
            ),
          ),

          // Progress Bar at the very bottom
          Positioned(
            bottom: 10,
            left: 10,
            right: 10,
            child: VideoProgressIndicator(
              widget.controller,
              allowScrubbing: true,
              colors: VideoProgressColors(
                playedColor: widget.accentColor,
                bufferedColor: widget.accentColor.withOpacity(0.3),
                backgroundColor: Colors.white.withOpacity(0.3),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
