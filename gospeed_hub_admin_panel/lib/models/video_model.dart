import 'package:cloud_firestore/cloud_firestore.dart';

/// Model for tutorial and ad videos stored in Firestore
class VideoModel {
  final String id;
  final String title;
  final String description;
  final String videoUrl; // Firebase Storage URL or YouTube URL/link
  final String? thumbnailUrl;
  final VideoType type;
  final VideoSourceType sourceType; // 'uploaded' or 'youtube'
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? createdBy; // Admin user ID
  final int? skipDelaySeconds; // For ad videos: number of seconds before skip is allowed (null = not skippable)
  final int priority; // For ad videos: priority for random selection (higher = more likely)
  final double? startTime; // Start offset in seconds
  final double? endTime; // End offset in seconds

  VideoModel({
    required this.id,
    required this.title,
    required this.description,
    required this.videoUrl,
    this.thumbnailUrl,
    required this.type,
    required this.sourceType,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    this.createdBy,
    this.skipDelaySeconds,
    this.priority = 0,
    this.startTime,
    this.endTime,
  });

  /// Check if video URL is a YouTube link
  bool get isYouTubeVideo {
    return videoUrl.contains('youtube.com') || 
           videoUrl.contains('youtu.be') ||
           sourceType == VideoSourceType.youtube;
  }

  /// Extract YouTube video ID from URL
  String? get youtubeVideoId {
    if (!isYouTubeVideo) return null;
    
    // Handle the same YouTube URL formats accepted by the admin panel.
    final regExp = RegExp(
      r'^(?:https?:\/\/)?(?:www\.|m\.|gaming\.)?(?:youtube(?:-nocookie)?\.com\/(?:.*[?&]v=|(?:v|e(?:mbed)?|shorts|live)\/)|youtu\.be\/)([a-zA-Z0-9_-]{11})',
      caseSensitive: false,
    );
    return regExp.firstMatch(videoUrl.trim())?.group(1);
  }

  /// Get the computed thumbnail URL
  String? get computedThumbnailUrl {
    if (thumbnailUrl != null && thumbnailUrl!.isNotEmpty) {
      return thumbnailUrl;
    }
    
    final id = youtubeVideoId;
    if (id != null) {
      return 'https://img.youtube.com/vi/$id/maxresdefault.jpg';
    }
    
    return null;
  }

  factory VideoModel.fromMap(Map<String, dynamic> map, String id) {
    // Detect source type from videoUrl if not explicitly set
    final videoUrl = map['videoUrl'] ?? '';
    VideoSourceType sourceType;
    
    if (map['sourceType'] != null) {
      sourceType = VideoSourceType.values.firstWhere(
        (e) => e.toString().split('.').last == map['sourceType'],
        orElse: () => _detectSourceType(videoUrl),
      );
    } else {
      sourceType = _detectSourceType(videoUrl);
    }

    return VideoModel(
      id: id,
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      videoUrl: videoUrl,
      thumbnailUrl: map['thumbnailUrl'],
      type: VideoType.values.firstWhere(
        (e) => e.toString().split('.').last == map['type'],
        orElse: () => VideoType.tutorial,
      ),
      sourceType: sourceType,
      isActive: map['isActive'] ?? true,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdBy: map['createdBy'],
      skipDelaySeconds: map['skipDelaySeconds'],
      priority: map['priority'] ?? 0,
      startTime: (map['startTime'] as num?)?.toDouble(),
      endTime: (map['endTime'] as num?)?.toDouble(),
    );
  }

  static VideoSourceType _detectSourceType(String videoUrl) {
    if (videoUrl.contains('youtube.com') || videoUrl.contains('youtu.be')) {
      return VideoSourceType.youtube;
    }
    return VideoSourceType.uploaded;
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'description': description,
      'videoUrl': videoUrl,
      'thumbnailUrl': thumbnailUrl,
      'type': type.toString().split('.').last,
      'sourceType': sourceType.toString().split('.').last,
      'isActive': isActive,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'createdBy': createdBy,
      'skipDelaySeconds': skipDelaySeconds,
      'priority': priority,
      'startTime': startTime,
      'endTime': endTime,
    };
  }

  VideoModel copyWith({
    String? id,
    String? title,
    String? description,
    String? videoUrl,
    String? thumbnailUrl,
    VideoType? type,
    VideoSourceType? sourceType,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    int? skipDelaySeconds,
    int? priority,
  }) {
    return VideoModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      videoUrl: videoUrl ?? this.videoUrl,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      type: type ?? this.type,
      sourceType: sourceType ?? this.sourceType,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      skipDelaySeconds: skipDelaySeconds ?? this.skipDelaySeconds,
      priority: priority ?? this.priority,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
    );
  }
}

enum VideoType {
  tutorial,
  ad,
}

enum VideoSourceType {
  uploaded, // Video file uploaded to Firebase Storage
  youtube,  // YouTube video link
}
