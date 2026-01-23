// Web-specific implementation for YouTube iframe
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import 'dart:convert' as convert;

// Store iframe references for mute/unmute control
final Map<String, html.IFrameElement> _iframeMap = {};
// Store callbacks for video end events
final Map<String, void Function()> _onVideoEndCallbacks = {};

/// Register YouTube iframe platform view for web
void registerYouTubeIframe(String viewType, String videoId, bool isMuted, {void Function()? onVideoEnd}) {
  ui_web.platformViewRegistry.registerViewFactory(
    viewType,
    (int viewId) {
      final iframe = html.IFrameElement()
        ..src = buildYouTubeEmbedUrl(videoId, isMuted)
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..allow = 'autoplay; encrypted-media'
        ..allowFullscreen = true;
      
      // Store iframe reference for mute/unmute control
      _iframeMap[viewType] = iframe;
      
      // Store callback for video end
      if (onVideoEnd != null) {
        _onVideoEndCallbacks[viewType] = onVideoEnd;
      }
      
      // Listen for postMessage events from YouTube iframe
      html.window.onMessage.listen((html.MessageEvent event) {
        // Only process messages from YouTube
        if (event.origin != 'https://www.youtube.com') {
          return;
        }
        
        try {
          final data = convert.jsonDecode(event.data.toString()) as Map<String, dynamic>;
          
          // Check if this is a state change event
          if (data['event'] == 'onStateChange') {
            final state = data['info'] as int?;
            // YouTube player states: -1 (unstarted), 0 (ended), 1 (playing), 2 (paused), 3 (buffering), 5 (cued)
            if (state == 0) {
              // Video ended
              print('[YouTubeIframe] Video ended detected via postMessage');
              final callback = _onVideoEndCallbacks[viewType];
              if (callback != null) {
                callback();
              }
            }
          }
        } catch (e) {
          // Ignore parsing errors for non-JSON messages
        }
      });
      
      return iframe;
    },
  );
}

/// Build YouTube embed URL with autoplay and mute parameters
/// Initially muted for autoplay compliance, but can be toggled
String buildYouTubeEmbedUrl(String videoId, bool isMuted) {
  // Always start muted for autoplay compliance, user can unmute via button
  return 'https://www.youtube.com/embed/$videoId?autoplay=1&mute=1&controls=0&modestbranding=1&rel=0&showinfo=0&loop=0&enablejsapi=1&origin=${Uri.base.origin}';
}

/// Toggle mute/unmute for YouTube iframe using postMessage
void toggleYouTubeMute(String viewType, bool shouldMute) {
  final iframe = _iframeMap[viewType];
  if (iframe == null || iframe.contentWindow == null) {
    print('[YouTubeIframe] Iframe not found for viewType: $viewType');
    // Retry after a short delay in case iframe isn't ready yet
    Future.delayed(const Duration(milliseconds: 200), () {
      final retryIframe = _iframeMap[viewType];
      if (retryIframe != null && retryIframe.contentWindow != null) {
        _sendMuteCommand(retryIframe, shouldMute);
      }
    });
    return;
  }
  
  _sendMuteCommand(iframe, shouldMute);
}

void _sendMuteCommand(html.IFrameElement iframe, bool shouldMute) {
  try {
    // Use YouTube IFrame API postMessage to control mute/unmute
    final command = shouldMute ? 'mute' : 'unMute';
    final message = {
      'event': 'command',
      'func': command,
    };
    
    // Send postMessage to YouTube iframe - must use correct origin
    iframe.contentWindow!.postMessage(
      convert.jsonEncode(message),
      'https://www.youtube.com',
    );
    
    print('[YouTubeIframe] Sent $command command to iframe');
  } catch (e) {
    print('[YouTubeIframe] Error toggling mute: $e');
  }
}

/// Resume YouTube iframe playback if paused
void resumeYouTubePlayback(String viewType) {
  final iframe = _iframeMap[viewType];
  if (iframe == null || iframe.contentWindow == null) {
    return;
  }
  
  try {
    final message = {
      'event': 'command',
      'func': 'playVideo',
    };
    
    // Send postMessage to YouTube iframe - must use correct origin
    iframe.contentWindow!.postMessage(
      convert.jsonEncode(message),
      'https://www.youtube.com',
    );
    
    print('[YouTubeIframe] Sent playVideo command to iframe');
  } catch (e) {
    print('[YouTubeIframe] Error resuming playback: $e');
  }
}

