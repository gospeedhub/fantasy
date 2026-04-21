// Web-specific implementation for YouTube iframe mirrored from main app
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;
import 'dart:convert' as convert;

// Store iframe references for mute/unmute control
final Map<String, html.IFrameElement> _iframeMap = {};
// Store callbacks for video events
final Map<String, void Function()> _onVideoEndCallbacks = {};
final Map<String, void Function(int)> _onStateChangeCallbacks = {};
final Map<String, void Function(double, double)> _onProgressCallbacks = {};

// Map numeric IDs from YouTube back to our internal viewType string
final Map<String, String> _idToViewType = {};

// Global listener flag to avoid duplicate listeners
bool _isListenerRegistered = false;

/// Ensure the global message listener for YouTube events is active
void _ensureGlobalListener() {
  if (_isListenerRegistered) return;

  html.window.onMessage.listen((html.MessageEvent event) {
    // Only process messages from YouTube
    if (event.origin != 'https://www.youtube.com') return;

    try {
      final String rawData = event.data.toString();
      // YouTube sometimes sends non-JSON messages (like strings starting with '["')
      if (!rawData.startsWith('{')) return;

      final data = convert.jsonDecode(rawData) as Map<String, dynamic>;

      // Determine which player instance this message belongs to
      // YouTube strips string IDs so we matched it with a numeric playerId
      String? viewType;
      String? idFromYouTube;

      if (data.containsKey('id')) {
        idFromYouTube = data['id'].toString();
      } else if (data.containsKey('widgetId')) {
        idFromYouTube = data['widgetId'].toString();
      }

      if (idFromYouTube != null) {
        viewType = _idToViewType[idFromYouTube];
      }

      // Final verification: Ensure we actually know about this player
      if (viewType == null || !_iframeMap.containsKey(viewType)) {
        return;
      }

      // Handle onStateChange events
      if (data['event'] == 'onStateChange') {
        final info = data['info'];
        if (info is Map) {
          // Force state update from playerState if present
          final state = info['playerState'] as int?;
          if (state != null) {
            final stateCallback = _onStateChangeCallbacks[viewType];
            if (stateCallback != null) stateCallback(state);

            // YouTube player states: 0 (ended)
            if (state == 0) {
              final callback = _onVideoEndCallbacks[viewType];
              if (callback != null) callback();
            }
          }
        } else if (info is int) {
          // Handle older API format
          final stateCallback = _onStateChangeCallbacks[viewType];
          if (stateCallback != null) stateCallback(info);

          if (info == 0) {
            final callback = _onVideoEndCallbacks[viewType];
            if (callback != null) callback();
          }
        }
      }
      
      // Handle infoDelivery events (contains currentTime and duration)
      if (data['event'] == 'infoDelivery') {
        final info = data['info'] as Map<String, dynamic>?;
        if (info != null) {
          final currentTime = info['currentTime'] as num?;
          final duration = info['duration'] as num?;

          if (currentTime != null && duration != null) {
            final progressCallback = _onProgressCallbacks[viewType];
            if (progressCallback != null) {
              progressCallback(currentTime.toDouble(), duration.toDouble());
            }
          }

          // Force state update from playerState if present
          final state = info['playerState'] as int?;
          if (state != null) {
            final stateCallback = _onStateChangeCallbacks[viewType];
            if (stateCallback != null) stateCallback(state);
          }
        }
      }
    } catch (e) {
      // Ignore parsing errors for unrelated messages
    }
  });

  _isListenerRegistered = true;
}

/// Register YouTube iframe platform view for web
void registerYouTubeIframe(
  String viewType,
  int playerId,
  String videoId,
  bool isMuted, {
  void Function()? onVideoEnd,
  void Function(int)? onStateChange,
  void Function(double, double)? onProgress,
}) {
  ui_web.platformViewRegistry.registerViewFactory(viewType, (int viewId) {
    final iframe = html.IFrameElement()
      ..id = viewType
      ..src = buildYouTubeEmbedUrl(videoId, isMuted, playerId.toString())
      ..style.border = 'none'
      ..style.width = '100%'
      ..style.height = '100%'
      ..allow = 'autoplay; encrypted-media'
      ..allowFullscreen = true;

    // Store iframe reference for mute/unmute control
    _iframeMap[viewType] = iframe;
    _idToViewType[playerId.toString()] = viewType;

    // Send the mandatory handshake to unlock YouTube's event bus
    iframe.onLoad.listen((event) {
      try {
        final handshake = {
          'event': 'listening',
          'id': playerId,
          'channel': 'widget'
        };
        iframe.contentWindow?.postMessage(
          convert.jsonEncode(handshake),
          'https://www.youtube.com',
        );
      } catch (e) {
        // Silently handle handshake errors
      }
    });

    if (onVideoEnd != null) {
      _onVideoEndCallbacks[viewType] = onVideoEnd;
    }
    if (onStateChange != null) {
      _onStateChangeCallbacks[viewType] = onStateChange;
    }
    if (onProgress != null) {
      _onProgressCallbacks[viewType] = onProgress;
    }

    _ensureGlobalListener();

    return iframe;
  });
}

/// Build YouTube embed URL with autoplay and mute parameters
String buildYouTubeEmbedUrl(String videoId, bool isMuted, String id) {
  // Trim trailing slash from origin for strict YouTube API matching
  final origin = Uri.base.origin.replaceAll(RegExp(r'/$'), '');
  
  return 'https://www.youtube.com/embed/$videoId'
      '?autoplay=1'
      '&mute=1'
      '&controls=1'
      '&modestbranding=1'
      '&rel=0'
      '&showinfo=0'
      '&loop=0'
      '&enablejsapi=1'
      '&origin=$origin'
      '&widgetid=$id'
      '&id=$id';
}

/// Toggle mute/unmute for YouTube iframe using postMessage
void toggleYouTubeMute(String viewType, bool shouldMute) {
  final iframe = _iframeMap[viewType];
  if (iframe == null || iframe.contentWindow == null) {
    return;
  }
  _sendMuteCommand(iframe, shouldMute);
}

void _sendMuteCommand(html.IFrameElement iframe, bool shouldMute) {
  try {
    final command = shouldMute ? 'mute' : 'unMute';
    final message = {'event': 'command', 'func': command};

    iframe.contentWindow!.postMessage(
      convert.jsonEncode(message),
      'https://www.youtube.com',
    );
  } catch (e) {
    // Silently handle command errors
  }
}

/// Resume YouTube iframe playback if paused
void resumeYouTubePlayback(String viewType) {
  final iframe = _iframeMap[viewType];
  if (iframe == null || iframe.contentWindow == null) {
    return;
  }

  try {
    final message = {'event': 'command', 'func': 'playVideo'};
    iframe.contentWindow!.postMessage(
      convert.jsonEncode(message),
      'https://www.youtube.com',
    );
  } catch (e) {
    // Silently handle command errors
  }
}
