import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:ui' as ui;
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../../theme/theme.dart';
import '../../utils/responsive.dart';
import '../../services/video_service.dart';
import '../../services/toast_service.dart';
import '../../controllers/ad_controller.dart';

/// Ad video screen that shows before prediction submission
/// Professionally designed cinematic ad experience with production-grade enforcement
class AdVideoScreen extends StatefulWidget {
  const AdVideoScreen({super.key});

  @override
  State<AdVideoScreen> createState() => _AdVideoScreenState();
}

class _AdVideoScreenState extends State<AdVideoScreen> with SingleTickerProviderStateMixin {
  final VideoService _videoService = VideoService();
  AdController? _controller;
  bool _isLoading = true;
  final String accent = 'amber'; // Custom ad accent

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _loadRandomAd();
  }

  Future<void> _loadRandomAd() async {
    try {
      final adVideo = await _videoService.getRandomAdVideo();
      
      if (adVideo == null) {
        await _restoreSystemUI();
        Get.back(result: true);
        return;
      }

      if (mounted) {
        setState(() {
          _controller = Get.put(AdController(adVideo: adVideo));
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading ad video: $e');
      await _restoreSystemUI();
      Get.back(result: true);
    }
  }

  Future<void> _restoreSystemUI() async {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: Colors.white70)),
      );
    }

    if (_controller == null) return const SizedBox.shrink();

    return PopScope(
      canPop: false, // Always prevent back until skipped or finished
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          ToastService.showWarning(
            'Please wait for the ad to finish to continue',
          );
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Cinematic Background Layer
            _buildCinematicBackground(),

            // 2. Video Player Layer
            Obx(() => AnimatedOpacity(
                  opacity: _controller!.videoReady.value ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 800),
                  child: _controller!.player.buildPlayer(context),
                )),

            // Interaction Shield (Prevents accidental pauses/clicks on YouTube surface)
            if (kIsWeb)
              Positioned.fill(
                child: PointerInterceptor(
                  debug: false,
                  child: GestureDetector(
                    onTap: () {
                      // Captures clicks but does nothing, preventing them from reaching the iframe
                      debugPrint('[AdVideoScreen] Shield captured interaction');
                    },
                    child: Container(color: Colors.transparent),
                  ),
                ),
              ),

            // 3. UI Content Layers
            _buildOverlayGradients(),
            
            // Top Navigation / Brand Space
            _buildTopOverlays(),

            // Interaction Layer (CTA & Brand Info)
            // _buildBottomOverlays(),
            
            // Skip Control
            _buildSkipControl(),

            // Progress Indicator (Top - Standard Ad Style)
            _buildTopProgressIndicator(),
          ],
        ),
      ),
    );
  }

  Widget _buildCinematicBackground() {
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment.center,
          radius: 1.2,
          colors: [
            Colors.grey[900]!.withOpacity(0.3),
            Colors.black,
          ],
        ),
      ),
    );
  }

  Widget _buildOverlayGradients() {
    return Positioned.fill(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.center,
            colors: [
              Colors.black.withOpacity(0.85),
              Colors.black.withOpacity(0.4),
              Colors.transparent,
            ],
            stops: const [0.0, 0.3, 0.6],
          ),
        ),
      ),
    );
  }

  Widget _buildTopOverlays() {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 16,
      left: 16,
      right: 16,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Ad Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.black45,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.white24, width: 0.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Ad',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.info_outline, color: Colors.white70, size: 14),
              ],
            ),
          ),
          
          // Mute Toggle (Premium glass style)
          PointerInterceptor(
            child: GestureDetector(
              onTap: _controller!.toggleMute,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black45,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24),
                ),
                child: Obx(() => Icon(
                      _controller!.isMuted.value ? Icons.volume_off : Icons.volume_up,
                      color: Colors.white,
                      size: 22,
                    )),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomOverlays() {
    return Positioned(
      bottom: MediaQuery.of(context).padding.bottom + 24,
      left: 24,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Ultra-minimal branding tag
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.2), // Very faint background
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Clean Logo
                SizedBox(
                  width: 28,
                  height: 28,
                  child: ClipOval(
                    child: Image.asset(
                      'lib/assets/applogo/icon.png',
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) =>
                          const Icon(Icons.stars, color: AppTheme.accentColor, size: 20),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                
                // Minimal Text
                Text(
                  '@GoSpeedhub',
                  style: GoogleFonts.poppins(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildSkipControl() {
    return Positioned(
      bottom: MediaQuery.of(context).padding.bottom + 120,
      right: 0,
      child: Obx(() {
        // Resilient visibility: Show skip control if playing OR if ready and on Web
        final isVisible = _controller!.isPlaying.value || (kIsWeb && _controller!.videoReady.value);
        
        return AnimatedOpacity(
          opacity: isVisible ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 300),
          child: PointerInterceptor(
            child: _controller!.canSkip.value
                ? _buildActiveSkipButton()
                : _buildSkipCountdown(),
          ),
        );
      }),
    );
  }

  Widget _buildActiveSkipButton() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _controller!.handleSkip,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(35),
          bottomLeft: Radius.circular(35),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.8),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(35),
              bottomLeft: Radius.circular(35),
            ),
            border: Border.all(color: Colors.white30, width: 0.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Skip Ad',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
              const SizedBox(width: 10),
              const Icon(Icons.skip_next, color: Colors.white, size: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSkipCountdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.6),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(35),
          bottomLeft: Radius.circular(35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Skip Ad in',
            style: GoogleFonts.poppins(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(width: 8),
          Text(
            '${_controller!.remainingSkipSeconds.value}',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildTopProgressIndicator() {
    return Positioned(
      top: 6,
      left: 0,
      right: 0,
      child: Obx(() {
        // High-visibility amber color (YouTube/Ad standard)
        const Color adProgressColor = Colors.amber;
        
        return Container(
          height: 3,
          width: double.infinity,
          color: Colors.white10,
          child: Align(
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: MediaQuery.of(context).size.width * _controller!.currentProgress.value.clamp(0.01, 1.0),
              height: 3,
              decoration: BoxDecoration(
                color: adProgressColor,
                boxShadow: [
                  BoxShadow(
                    color: adProgressColor.withOpacity(0.5),
                    blurRadius: 4,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  @override
  void dispose() {
    _restoreSystemUI();
    // AdController is handled by Get.put and onClose() will cleanup player
    super.dispose();
  }
}
