import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:video_player/video_player.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';
import 'dart:async';
import 'youtube_iframe_stub.dart' if (dart.library.html) 'youtube_iframe_web.dart' as iframe;
import '../../utils/responsive.dart';
import '../../theme/theme.dart';
import '../../services/video_service.dart';
import '../../models/video_model.dart';
import '../../services/toast_service.dart';

/// Ad video screen that shows before prediction submission
/// Video cannot be skipped for the first X seconds (default 10)
class AdVideoScreen extends StatefulWidget {
  const AdVideoScreen({super.key});

  @override
  State<AdVideoScreen> createState() => _AdVideoScreenState();
}

class _AdVideoScreenState extends State<AdVideoScreen> {
  VideoPlayerController? _videoController;
  YoutubePlayerController? _youtubeController;
  VideoModel? _adVideo;
  bool _isLoading = true;
  bool _videoReady = false;
  bool _canSkip = false;
  int _remainingSkipSeconds = 0;
  Timer? _skipTimer;
  final VideoService _videoService = VideoService();
  final accent = AppTheme.accentColor;
  bool _isYouTubeVideo = false;
  bool _isMuted = false;
  bool _videoIsPlaying = false; // Track if video is actually playing
  String? _youtubeVideoId; // Store YouTube video ID for web iframe
  final String _youtubeIframeViewType = 'youtube-iframe-view'; // Unique view type for iframe

  @override
  void initState() {
    super.initState();
    // Disable system UI overlays for immersive fullscreen ad experience
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _loadAdVideo();
  }

  Future<void> _loadAdVideo() async {
    try {
      final adVideo = await _videoService.getRandomAdVideo();
      
      if (adVideo == null) {
        // No ad video available, allow user to continue
        if (mounted) {
          await _restoreSystemUI();
          Get.back(result: true);
        }
        return;
      }

      if (!mounted) return;

      setState(() {
        _adVideo = adVideo;
        _remainingSkipSeconds = adVideo.skipDelaySeconds ?? 10;
      });

      _initializeVideo();
    } catch (e) {
      print('Error loading ad video: $e');
      ToastService.showError('Failed to load ad video');
      if (mounted) {
        await _restoreSystemUI();
        Get.back(result: true);
      }
    }
  }

  void _initializeVideo() {
    if (_adVideo == null) return;

    _isYouTubeVideo = _adVideo!.sourceType == VideoSourceType.youtube;

    if (_isYouTubeVideo) {
      _initializeYouTubeVideo();
    } else {
      _initializeUploadedVideo();
    }
  }

  void _attemptPlayVideo(VideoPlayerController controller) {
    print('[AdVideoScreen] Attempting to play video...');
    
    // On web, ensure volume is 0 before playing (required for autoplay)
    if (kIsWeb) {
      controller.setVolume(0.0);
      if (!_isMuted) {
        setState(() {
          _isMuted = true;
        });
      }
    }
    
    // Use a more aggressive approach for web autoplay
    if (kIsWeb) {
      // Try playing immediately
      controller.play().then((_) {
        print('[AdVideoScreen] Video play() promise resolved');
        _checkAndStartPlayback(controller);
      }).catchError((error) {
        print('[AdVideoScreen] Error playing video: $error');
        // Retry after a delay
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted && _videoController == controller && controller.value.isInitialized) {
            print('[AdVideoScreen] Retrying play() after error...');
            controller.play().then((_) {
              _checkAndStartPlayback(controller);
            });
          }
        });
      });
      
      // Also set up a periodic check to ensure playback starts
      Timer.periodic(const Duration(milliseconds: 200), (timer) {
        if (!mounted || _videoController != controller) {
          timer.cancel();
          return;
        }
        
        if (controller.value.isPlaying) {
          print('[AdVideoScreen] Video started playing (detected via periodic check)');
          timer.cancel();
          if (!_videoIsPlaying) {
            setState(() {
              _videoIsPlaying = true;
            });
            _startSkipTimer();
          }
        } else if (controller.value.isInitialized && !controller.value.isPlaying) {
          // Try to play again if initialized but not playing
          controller.play();
        }
        
        // Cancel after 3 seconds to avoid infinite checking
        if (timer.tick > 15) {
          timer.cancel();
        }
      });
    } else {
      // Mobile: simpler approach
      controller.play().then((_) {
        print('[AdVideoScreen] Video play() promise resolved');
        _checkAndStartPlayback(controller);
      }).catchError((error) {
        print('[AdVideoScreen] Error playing video: $error');
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted && _videoController == controller) {
            print('[AdVideoScreen] Retrying play()...');
            controller.play();
          }
        });
      });
    }
  }
  
  void _checkAndStartPlayback(VideoPlayerController controller) {
    // Check if video is actually playing after a short delay
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted && _videoController == controller) {
        if (controller.value.isPlaying) {
          print('[AdVideoScreen] Video is actually playing');
          if (!_videoIsPlaying) {
            setState(() {
              _videoIsPlaying = true;
            });
            _startSkipTimer();
          }
        } else {
          print('[AdVideoScreen] play() resolved but video not playing - state: ${controller.value.isInitialized}, error: ${controller.value.errorDescription}');
        }
      }
    });
  }

  void _initializeUploadedVideo() {
    if (_adVideo == null) return;

    print('[AdVideoScreen] Initializing uploaded video: ${_adVideo!.videoUrl}');
    
    // Set volume to 0 before creating controller to ensure muted autoplay on all platforms
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(_adVideo!.videoUrl),
    );

    // Set volume to 0 immediately for autoplay compliance on all platforms
    controller.setVolume(0.0);
    setState(() {
      _isMuted = true;
    });

    controller.initialize().then((_) {
      if (!mounted) {
        controller.dispose();
        return;
      }

      print('[AdVideoScreen] Video initialized successfully');
      setState(() {
        _videoController = controller;
        _videoReady = true;
        _isLoading = false;
      });

      controller.addListener(_handleVideoState);
      
      // Ensure muted on all platforms and use multiple attempts to play
      print('[AdVideoScreen] Starting muted for autoplay on all platforms');
      // Ensure volume is 0
      controller.setVolume(0.0);
      
      if (kIsWeb) {
        // Use post-frame callback to ensure UI is ready, then attempt play
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _videoController == controller && controller.value.isInitialized) {
            print('[AdVideoScreen] Web: Attempting autoplay (muted)');
            // Try immediate play
            _attemptPlayVideo(controller);
            
            // Also try after a short delay as fallback
            Future.delayed(const Duration(milliseconds: 300), () {
              if (mounted && _videoController == controller && !controller.value.isPlaying) {
                print('[AdVideoScreen] Web: Retrying autoplay after delay');
                controller.play();
              }
            });
          }
        });
      } else {
        // Auto-play video on mobile/tablet immediately (muted)
        _attemptPlayVideo(controller);
      }
    }).catchError((error) {
      print('[AdVideoScreen] Error initializing ad video: $error');
      if (mounted) {
        ToastService.showError('Failed to load video');
        _restoreSystemUI().then((_) {
          if (mounted) {
            Get.back(result: true);
          }
        });
      }
    });
  }

  void _initializeYouTubeVideo() {
    if (_adVideo == null) return;

    final videoId = _adVideo!.youtubeVideoId;
    if (videoId == null || videoId.isEmpty) {
      if (mounted) {
        ToastService.showError('Invalid YouTube video link');
        _restoreSystemUI().then((_) {
          if (mounted) {
            Get.back(result: true);
          }
        });
      }
      return;
    }

    print('[AdVideoScreen] Initializing YouTube video: $videoId');
    
    // On web, use iframe embed instead of youtube_player_flutter
    if (kIsWeb) {
      print('[AdVideoScreen] Web platform - using iframe embed for YouTube');
      
      // Register the iframe platform view FIRST, before setting state
      setState(() {
        _youtubeVideoId = videoId;
        _isMuted = true; // Start muted for autoplay compliance
      });
      
      // Register iframe after state is set but before marking as ready
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _registerYouTubeIframe();
          setState(() {
            _videoReady = true;
            _isLoading = false;
          });
          
          // Start skip timer after a short delay (iframe will autoplay)
          Future.delayed(const Duration(milliseconds: 1000), () {
            if (mounted) {
              setState(() {
                _videoIsPlaying = true;
              });
              _startSkipTimer();
              
              // Set up periodic check to prevent pause for YouTube iframe on web
              Timer.periodic(const Duration(milliseconds: 500), (timer) {
                if (!mounted || !_videoIsPlaying) {
                  timer.cancel();
                  return;
                }
                // Try to resume if paused (YouTube iframe)
                iframe.resumeYouTubePlayback(_youtubeIframeViewType);
              });
            }
          });
        }
      });
    } else {
      // Mobile/Tablet: use youtube_player_flutter, start muted
      final controller = YoutubePlayerController(
        initialVideoId: videoId,
        flags: YoutubePlayerFlags(
          autoPlay: true,
          enableCaption: false,
          controlsVisibleAtStart: false,
          hideControls: true,
          disableDragSeek: true,
          mute: true, // Start muted on mobile/tablet
          loop: false,
        ),
      )..addListener(_handleYouTubeState);

      setState(() {
        _youtubeController = controller;
        _isMuted = true; // Set muted state for mobile/tablet
        _videoReady = true;
        _isLoading = false;
      });

      // Wait for YouTube video to start playing before starting skip timer
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted && _youtubeController != null) {
          final state = _youtubeController!.value.playerState;
          if (state == PlayerState.playing || state == PlayerState.buffering) {
            setState(() {
              _videoIsPlaying = true;
            });
            _startSkipTimer();
          } else {
            // Check again after a short delay
            Timer.periodic(const Duration(milliseconds: 200), (timer) {
              if (!mounted || _youtubeController == null) {
                timer.cancel();
                return;
              }
              final state = _youtubeController!.value.playerState;
              if (state == PlayerState.playing || state == PlayerState.buffering) {
                if (mounted) {
                  setState(() {
                    _videoIsPlaying = true;
                  });
                  _startSkipTimer();
                }
                timer.cancel();
              }
            });
          }
        }
      });
    }
  }
  
  void _registerYouTubeIframe() {
    if (!kIsWeb || _youtubeVideoId == null) return;
    
    // Register platform view factory for YouTube iframe using conditional import
    // Pass callback to handle video end event
    iframe.registerYouTubeIframe(
      _youtubeIframeViewType, 
      _youtubeVideoId!, 
      _isMuted,
      onVideoEnd: _handleYouTubeIframeEnd,
    );
  }
  
  void _handleYouTubeIframeEnd() {
    print('[AdVideoScreen] YouTube iframe video ended');
    _skipTimer?.cancel();
    if (mounted) {
      _restoreSystemUI().then((_) {
        if (mounted) {
          Get.back(result: true);
        }
      });
    }
  }
  
  Widget _buildYouTubeIframeWidget() {
    if (!kIsWeb || _youtubeVideoId == null) {
      return const SizedBox.shrink();
    }
    
    return HtmlElementView(
      viewType: _youtubeIframeViewType,
    );
  }

  void _handleVideoState() {
    if (!mounted) return;
    final controller = _videoController;
    if (controller == null) return;

    // Prevent video from being paused - resume immediately if paused
    if (controller.value.isInitialized && 
        !controller.value.isPlaying && 
        _videoReady && 
        _videoIsPlaying &&
        controller.value.position < controller.value.duration) {
      print('[AdVideoScreen] Video was paused - resuming immediately');
      controller.play();
      return;
    }

    // Start skip timer when video actually starts playing
    if (controller.value.isInitialized && 
        controller.value.isPlaying && 
        !_videoIsPlaying) {
      print('[AdVideoScreen] Video started playing - starting skip timer');
      setState(() {
        _videoIsPlaying = true;
      });
      _startSkipTimer();
    }

    // Log playback state for debugging
    if (controller.value.isInitialized && !controller.value.isPlaying && _videoReady && !_videoIsPlaying) {
      print('[AdVideoScreen] Video initialized but not playing. Error: ${controller.value.errorDescription}');
    }

    // Check if video ended
    if (controller.value.isInitialized &&
        controller.value.position >= controller.value.duration &&
        controller.value.duration.inMilliseconds > 0) {
      print('[AdVideoScreen] Video ended');
      // Video ended, allow user to continue
      _skipTimer?.cancel();
      if (mounted) {
        _restoreSystemUI().then((_) {
          if (mounted) {
            Get.back(result: true);
          }
        });
      }
    }
  }

  void _handleYouTubeState() {
    if (!mounted) return;
    final controller = _youtubeController;
    if (controller == null) return;
    final value = controller.value;

    print('[AdVideoScreen] YouTube state changed: ${value.playerState}');

    // Prevent video from being paused - resume immediately if paused
    if (value.playerState == PlayerState.paused && _videoIsPlaying) {
      print('[AdVideoScreen] YouTube video was paused - resuming immediately');
      controller.play();
      return;
    }

    // Start skip timer when video actually starts playing
    if ((value.playerState == PlayerState.playing || 
         value.playerState == PlayerState.buffering) && 
        !_videoIsPlaying) {
      print('[AdVideoScreen] YouTube video started playing - starting skip timer');
      setState(() {
        _videoIsPlaying = true;
      });
      _startSkipTimer();
    }

    // Check if video ended
    if (value.playerState == PlayerState.ended) {
      print('[AdVideoScreen] YouTube video ended');
      _skipTimer?.cancel();
      if (mounted) {
        _restoreSystemUI().then((_) {
          if (mounted) {
            Get.back(result: true);
          }
        });
      }
    }
  }

  void _toggleMute() {
    final newMutedState = !_isMuted;
    
    setState(() {
      _isMuted = newMutedState;
    });
    
    if (_videoController != null) {
      _videoController!.setVolume(newMutedState ? 0.0 : 1.0);
    }
    
    if (_youtubeController != null) {
      if (newMutedState) {
        _youtubeController!.mute();
      } else {
        _youtubeController!.unMute();
      }
    }
    
    // Handle mute/unmute for YouTube iframe on web
    if (kIsWeb && _isYouTubeVideo && _youtubeVideoId != null) {
      // Send the command to mute/unmute based on the new state
      // Add a small delay to ensure iframe is ready
      Future.delayed(const Duration(milliseconds: 100), () {
        iframe.toggleYouTubeMute(_youtubeIframeViewType, newMutedState);
      });
    }
  }
  
  void _startSkipTimer() {
    // Only start timer if video is actually playing
    if (!_videoIsPlaying) {
      return;
    }

    if (_remainingSkipSeconds <= 0) {
      setState(() {
        _canSkip = true;
      });
      return;
    }

    // Cancel any existing timer
    _skipTimer?.cancel();

    _skipTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      setState(() {
        _remainingSkipSeconds--;
        if (_remainingSkipSeconds <= 0) {
          _canSkip = true;
          timer.cancel();
        }
      });
    });
  }

  void _handleSkip() {
    if (!_canSkip) return;
    
    _skipTimer?.cancel();
    _videoController?.pause();
    _youtubeController?.pause();
    
    // For YouTube iframe on web, send stop command
    if (kIsWeb && _isYouTubeVideo && _youtubeVideoId != null) {
      iframe.resumeYouTubePlayback(_youtubeIframeViewType); // This will be ignored since we're closing
    }
    
    if (mounted) {
      _restoreSystemUI().then((_) {
        if (mounted) {
          Get.back(result: true);
        }
      });
    }
  }
  
  /// Restore system UI mode to edgeToEdge before navigating back
  /// This prevents MediaQuery/viewInsets issues that cause overflow after returning
  Future<void> _restoreSystemUI() async {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    // Add a small delay to ensure the system UI mode change takes effect
    // This prevents MediaQuery/viewInsets from being cached incorrectly
    await Future.delayed(const Duration(milliseconds: 150));
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _canSkip, // Prevent back navigation until skip is allowed
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !_canSkip) {
          // Show warning when user tries to go back
          ToastService.showWarning(
            'Please wait ${_remainingSkipSeconds}s to skip this ad',
          );
        } else if (didPop) {
          // Restore system UI if user successfully navigated back
          _restoreSystemUI();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: Responsive.maxContentWidth(context),
              ),
              child: Container(
                height: MediaQuery.of(context).size.height * 0.8,
                margin: Responsive.responsivePadding(context),
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.5),
                      blurRadius: 20,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    children: [
                      // Video player - fills 80% height container
                      _isLoading
                          ? const Center(child: CircularProgressIndicator(color: Colors.white))
                          : _videoReady && _isYouTubeVideo
                              ? (kIsWeb && _youtubeVideoId != null
                                  ? Center(
                                      child: AspectRatio(
                                        aspectRatio: 16 / 9,
                                        child: _buildYouTubeIframeWidget(),
                                      ),
                                    )
                                  : _youtubeController != null
                                      ? Center(
                                          child: AspectRatio(
                                            aspectRatio: 16 / 9,
                                            child: YoutubePlayerBuilder(
                                              onExitFullScreen: () {},
                                              player: YoutubePlayer(
                                                controller: _youtubeController!,
                                                showVideoProgressIndicator: false,
                                                progressIndicatorColor: accent,
                                                progressColors: ProgressBarColors(
                                                  playedColor: accent,
                                                  bufferedColor: accent.withOpacity(0.3),
                                                  handleColor: accent,
                                                ),
                                              ),
                                              builder: (context, player) => player,
                                            ),
                                          ),
                                        )
                                      : const Center(child: CircularProgressIndicator(color: Colors.white)))
                              : _videoReady && !_isYouTubeVideo && _videoController != null
                                  ? Center(
                                      child: IgnorePointer(
                                        // Prevent tap-to-pause interactions
                                        child: AspectRatio(
                                          aspectRatio: _videoController!.value.aspectRatio,
                                          child: VideoPlayer(_videoController!),
                                        ),
                                      ),
                                    )
                                  : Center(
                                      child: Text(
                                        'Loading ad...',
                                        style: GoogleFonts.poppins(
                                          color: Colors.white,
                                          fontSize: Responsive.responsiveFontSize(context, mobile: 14, tablet: 16, desktop: 18),
                                        ),
                                      ),
                                    ),

                      // Top right controls (Mute and Skip) - positioned within video container
                      Positioned(
                        top: Responsive.isMobile(context) ? 8.0 : Responsive.isTablet(context) ? 12.0 : 16.0,
                        right: Responsive.isMobile(context) ? 8.0 : Responsive.isTablet(context) ? 12.0 : 16.0,
                        child: Material(
                          color: Colors.transparent,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                            // Mute button
                            if (_videoReady)
                              IconButton(
                                onPressed: _toggleMute,
                                icon: Icon(
                                  _isMuted ? Icons.volume_off : Icons.volume_up,
                                  color: Colors.white,
                                  size: Responsive.isMobile(context) ? 24.0 : Responsive.isTablet(context) ? 26.0 : 28.0,
                                ),
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.black.withOpacity(0.6),
                                  padding: EdgeInsets.all(Responsive.isMobile(context) ? 8.0 : Responsive.isTablet(context) ? 10.0 : 12.0),
                                ),
                              ),
                            const SizedBox(width: 8),
                            // Skip button
                            _canSkip
                                ? ElevatedButton(
                                    onPressed: _handleSkip,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.black.withOpacity(0.6),
                                      foregroundColor: Colors.white,
                                      padding: EdgeInsets.symmetric(
                                        horizontal: Responsive.isMobile(context) ? 16.0 : Responsive.isTablet(context) ? 20.0 : 24.0,
                                        vertical: Responsive.isMobile(context) ? 8.0 : Responsive.isTablet(context) ? 10.0 : 12.0,
                                      ),
                                    ),
                                    child: Text(
                                      'Skip',
                                      style: GoogleFonts.poppins(
                                        fontSize: Responsive.responsiveFontSize(context, mobile: 14, tablet: 15, desktop: 16),
                                      ),
                                    ),
                                  )
                                : Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: Responsive.isMobile(context) ? 16.0 : Responsive.isTablet(context) ? 20.0 : 24.0,
                                      vertical: Responsive.isMobile(context) ? 8.0 : Responsive.isTablet(context) ? 10.0 : 12.0,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withOpacity(0.6),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      'Skip in ${_remainingSkipSeconds}s',
                                      style: GoogleFonts.poppins(
                                        color: Colors.white,
                                        fontSize: Responsive.responsiveFontSize(context, mobile: 14, tablet: 15, desktop: 16),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      ),

                      // Video progress indicator (only for uploaded videos, shown after skip is allowed)
                      if (_videoReady && !_isYouTubeVideo && _videoController != null && _canSkip)
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          child: VideoProgressIndicator(
                            _videoController!,
                            allowScrubbing: false, // No scrubbing allowed even after skip
                            colors: VideoProgressColors(
                              playedColor: accent,
                              bufferedColor: accent.withOpacity(0.3),
                              backgroundColor: Colors.white.withOpacity(0.3),
                            ),
                          ),
                        ),

                      // Overlay to prevent interaction during non-skip period (uploaded videos)
                      if (_videoReady && !_isYouTubeVideo && _videoController != null && !_canSkip)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: Container(
                              color: Colors.transparent, // Transparent overlay to block interactions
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
      ),
    );
  }

  @override
  void dispose() {
    // Re-enable system UI overlays
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _skipTimer?.cancel();
    _videoController?.removeListener(_handleVideoState);
    _videoController?.pause();
    _videoController?.dispose();
    _youtubeController?.removeListener(_handleYouTubeState);
    _youtubeController?.pause();
    _youtubeController?.dispose();
    super.dispose();
  }
}

