import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../models/video_model.dart';
import '../constants/firestore_collections.dart';
import 'toast_service.dart';

// Export VideoSourceType for use in other files
export '../models/video_model.dart' show VideoSourceType;

/// Service for managing tutorial and ad videos
/// Handles video uploads to Firebase Storage and CRUD operations in Firestore
class VideoService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  /// Get active tutorial video
  Future<VideoModel?> getActiveTutorialVideo() async {
    try {
      // First try with orderBy (requires index)
      try {
        final querySnapshot = await _firestore
            .collection(FirestoreCollections.tutorialVideos)
            .where('isActive', isEqualTo: true)
            .where('type', isEqualTo: VideoType.tutorial.toString().split('.').last)
            .orderBy('createdAt', descending: true)
            .limit(1)
            .get();

        if (querySnapshot.docs.isNotEmpty) {
          final doc = querySnapshot.docs.first;
          return VideoModel.fromMap(doc.data(), doc.id);
        }
      } catch (e) {
        // If index error, fall back to query without orderBy
        final errorString = e.toString().toLowerCase();
        if (errorString.contains('index')) {
          print('=== Firestore Index Required for Tutorial Videos ===');
          print('Collection: tutorialVideos');
          print('Required Index: isActive (Ascending) + type (Ascending) + createdAt (Descending)');
          print('Index Link: https://console.firebase.google.com/project/gospeed-hub/firestore/indexes?create_composite=Clhwcm9qZWN0cy9nb3NwZWVkLWh1Yi9kYXRhYmFzZXMvKGRlZmF1bHQpL2NvbGxlY3Rpb25Hcm91cHMvdHV0b3JpYWxWaWRlb3MvaW5kZXhlcy9fEAEaEgoIaXNBY3RpdmUqCAYIARABGAEaEgoEdHlwZSoIBggCEAEYARoSCgpjcmVhdGVkQXQqCAYIBBABGAE');
          print('======================================================');
        }
        
        // Fallback: Get all active tutorial videos and sort client-side
        final querySnapshot = await _firestore
            .collection(FirestoreCollections.tutorialVideos)
            .where('isActive', isEqualTo: true)
            .where('type', isEqualTo: VideoType.tutorial.toString().split('.').last)
            .get();

        if (querySnapshot.docs.isEmpty) {
          return null;
        }

        // Sort by createdAt client-side and get the most recent
        final videos = querySnapshot.docs
            .map((doc) => VideoModel.fromMap(doc.data(), doc.id))
            .toList();
        
        videos.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return videos.first;
      }

      return null;
    } catch (e) {
      print('Error fetching active tutorial video: $e');
      return null;
    }
  }

  /// Get random active ad video based on priority
  Future<VideoModel?> getRandomAdVideo() async {
    try {
      final querySnapshot = await _firestore
          .collection(FirestoreCollections.adVideos)
          .where('isActive', isEqualTo: true)
          .where('type', isEqualTo: VideoType.ad.toString().split('.').last)
          .get();

      if (querySnapshot.docs.isEmpty) {
        return null;
      }

      // Convert to models
      final videos = querySnapshot.docs
          .map((doc) => VideoModel.fromMap(doc.data(), doc.id))
          .toList();

      // Weighted random selection based on priority
      if (videos.isEmpty) return null;

      // Calculate total weight (priority + 1 to ensure all videos have at least weight 1)
      final totalWeight = videos.fold<int>(
        0,
        (sum, video) => sum + (video.priority + 1),
      );

      // Generate random number
      final random = DateTime.now().millisecondsSinceEpoch % totalWeight;
      int currentWeight = 0;

      for (final video in videos) {
        currentWeight += (video.priority + 1);
        if (random < currentWeight) {
          return video;
        }
      }

      // Fallback to first video if something goes wrong
      return videos.first;
    } catch (e) {
      print('Error fetching random ad video: $e');
      return null;
    }
  }

  /// Get all tutorial videos (for admin)
  Future<List<VideoModel>> getAllTutorialVideos() async {
    try {
      final querySnapshot = await _firestore
          .collection(FirestoreCollections.tutorialVideos)
          .orderBy('createdAt', descending: true)
          .get();

      return querySnapshot.docs
          .map((doc) => VideoModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      print('Error fetching tutorial videos: $e');
      return [];
    }
  }

  /// Get all ad videos (for admin)
  Future<List<VideoModel>> getAllAdVideos() async {
    try {
      final querySnapshot = await _firestore
          .collection(FirestoreCollections.adVideos)
          .orderBy('createdAt', descending: true)
          .get();

      return querySnapshot.docs
          .map((doc) => VideoModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      print('Error fetching ad videos: $e');
      return [];
    }
  }

  /// Upload video file to Firebase Storage
  Future<String?> uploadVideoFile(
    File videoFile,
    String fileName, {
    Function(double)? onProgress,
  }) async {
    try {
      final ref = _storage.ref().child('videos/$fileName');
      final uploadTask = ref.putFile(
        videoFile,
        SettableMetadata(
          contentType: 'video/mp4',
          cacheControl: 'public, max-age=31536000',
        ),
      );

      // Listen to upload progress
      uploadTask.snapshotEvents.listen((snapshot) {
        final progress = snapshot.bytesTransferred / snapshot.totalBytes;
        onProgress?.call(progress);
      });

      final snapshot = await uploadTask;
      final downloadUrl = await snapshot.ref.getDownloadURL();
      return downloadUrl;
    } catch (e) {
      print('Error uploading video file: $e');
      ToastService.showError('Failed to upload video. Please try again.');
      return null;
    }
  }

  /// Upload thumbnail image to Firebase Storage
  Future<String?> uploadThumbnail(File imageFile, String fileName) async {
    try {
      final ref = _storage.ref().child('video_thumbnails/$fileName');
      final uploadTask = ref.putFile(
        imageFile,
        SettableMetadata(
          contentType: 'image/jpeg',
          cacheControl: 'public, max-age=31536000',
        ),
      );

      final snapshot = await uploadTask;
      final downloadUrl = await snapshot.ref.getDownloadURL();
      return downloadUrl;
    } catch (e) {
      print('Error uploading thumbnail: $e');
      ToastService.showError('Failed to upload thumbnail. Please try again.');
      return null;
    }
  }

  /// Create tutorial video
  Future<VideoModel?> createTutorialVideo({
    required String title,
    required String description,
    required String videoUrl,
    String? thumbnailUrl,
    required String createdBy,
    VideoSourceType sourceType = VideoSourceType.uploaded,
  }) async {
    try {
      final now = DateTime.now();
      final videoData = {
        'title': title,
        'description': description,
        'videoUrl': videoUrl,
        'thumbnailUrl': thumbnailUrl,
        'type': VideoType.tutorial.toString().split('.').last,
        'sourceType': sourceType.toString().split('.').last,
        'isActive': true,
        'createdAt': Timestamp.fromDate(now),
        'updatedAt': Timestamp.fromDate(now),
        'createdBy': createdBy,
      };

      final docRef = await _firestore
          .collection(FirestoreCollections.tutorialVideos)
          .add(videoData);

      return VideoModel.fromMap(videoData, docRef.id);
    } catch (e) {
      print('Error creating tutorial video: $e');
      ToastService.showError('Failed to create tutorial video.');
      return null;
    }
  }

  /// Create ad video
  Future<VideoModel?> createAdVideo({
    required String title,
    required String description,
    required String videoUrl,
    String? thumbnailUrl,
    required String createdBy,
    int skipDelaySeconds = 10,
    int priority = 0,
    VideoSourceType sourceType = VideoSourceType.uploaded,
  }) async {
    try {
      final now = DateTime.now();
      final videoData = {
        'title': title,
        'description': description,
        'videoUrl': videoUrl,
        'thumbnailUrl': thumbnailUrl,
        'type': VideoType.ad.toString().split('.').last,
        'sourceType': sourceType.toString().split('.').last,
        'isActive': true,
        'createdAt': Timestamp.fromDate(now),
        'updatedAt': Timestamp.fromDate(now),
        'createdBy': createdBy,
        'skipDelaySeconds': skipDelaySeconds,
        'priority': priority,
      };

      final docRef = await _firestore
          .collection(FirestoreCollections.adVideos)
          .add(videoData);

      return VideoModel.fromMap(videoData, docRef.id);
    } catch (e) {
      print('Error creating ad video: $e');
      ToastService.showError('Failed to create ad video.');
      return null;
    }
  }

  /// Update video
  Future<bool> updateVideo(VideoModel video) async {
    try {
      final collection = video.type == VideoType.tutorial
          ? FirestoreCollections.tutorialVideos
          : FirestoreCollections.adVideos;

      await _firestore
          .collection(collection)
          .doc(video.id)
          .update(video.toMap());

      return true;
    } catch (e) {
      print('Error updating video: $e');
      ToastService.showError('Failed to update video.');
      return false;
    }
  }

  /// Delete video
  Future<bool> deleteVideo(VideoModel video) async {
    try {
      final collection = video.type == VideoType.tutorial
          ? FirestoreCollections.tutorialVideos
          : FirestoreCollections.adVideos;

      // Delete from Firestore
      await _firestore.collection(collection).doc(video.id).delete();

      // Optionally delete from Storage (you may want to keep videos for backup)
      // Uncomment if you want to delete video files from storage as well
      // try {
      //   final videoRef = _storage.refFromURL(video.videoUrl);
      //   await videoRef.delete();
      //   if (video.thumbnailUrl != null) {
      //     final thumbRef = _storage.refFromURL(video.thumbnailUrl!);
      //     await thumbRef.delete();
      //   }
      // } catch (e) {
      //   print('Error deleting video files from storage: $e');
      // }

      return true;
    } catch (e) {
      print('Error deleting video: $e');
      ToastService.showError('Failed to delete video.');
      return false;
    }
  }

  /// Toggle video active status
  Future<bool> toggleVideoActiveStatus(VideoModel video) async {
    try {
      final collection = video.type == VideoType.tutorial
          ? FirestoreCollections.tutorialVideos
          : FirestoreCollections.adVideos;

      await _firestore
          .collection(collection)
          .doc(video.id)
          .update({
        'isActive': !video.isActive,
        'updatedAt': Timestamp.fromDate(DateTime.now()),
      });

      return true;
    } catch (e) {
      print('Error toggling video active status: $e');
      ToastService.showError('Failed to update video status.');
      return false;
    }
  }

  // --- AD TRACKING & ANALYTICS ---

  /// Track when an ad impression starts
  Future<void> trackAdImpression(String videoId) async {
    print('[AdTracking] Impression recorded for: $videoId');
    // Implement Firestore increment or external analytics call here
  }

  /// Track when a user clicks/taps an ad (Visit Site/CTA)
  Future<void> trackAdClick(String videoId) async {
    print('[AdTracking] Click recorded for: $videoId');
    // Implement Firestore increment or external analytics call here
  }

  /// Track when a user skips an ad
  Future<void> trackAdSkip(String videoId, int secondsWatched) async {
    print('[AdTracking] Skip recorded for: $videoId after ${secondsWatched}s');
    // Implement Firestore increment or external analytics call here
  }
}

