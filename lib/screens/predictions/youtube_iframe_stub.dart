// Stub file for non-web platforms
// This file is used when dart.library.html is not available

/// Stub function for registering YouTube iframe (non-web platforms)
void registerYouTubeIframe(String viewType, String videoId, bool isMuted, {void Function()? onVideoEnd}) {
  // No-op on non-web platforms
}

/// Stub function for building YouTube iframe URL
String buildYouTubeEmbedUrl(String videoId, bool isMuted) {
  return '';
}

/// Stub function for toggling YouTube mute (non-web platforms)
void toggleYouTubeMute(String viewType, bool shouldMute) {
  // No-op on non-web platforms
}

/// Stub function for resuming YouTube playback (non-web platforms)
void resumeYouTubePlayback(String viewType) {
  // No-op on non-web platforms
}

