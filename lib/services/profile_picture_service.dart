import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';

class ProfilePictureService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final ImagePicker _picker = ImagePicker();

  /// Pick an image from gallery
  Future<File?> pickImageFromGallery() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      
      if (image != null) {
        return File(image.path);
      }
      return null;
    } catch (e) {
      print('Error picking image from gallery: $e');
      Get.snackbar('Error', 'Failed to pick image from gallery');
      return null;
    }
  }

  /// Take a photo with camera
  Future<File?> takePhotoWithCamera() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      
      if (image != null) {
        return File(image.path);
      }
      return null;
    } catch (e) {
      print('Error taking photo with camera: $e');
      Get.snackbar('Error', 'Failed to take photo with camera');
      return null;
    }
  }

  /// Upload profile picture to Firebase Storage
  Future<String?> uploadProfilePicture(File imageFile) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        Get.snackbar('Error', 'User not authenticated');
        return null;
      }

      // Create a unique filename
      final fileName = 'profile_pictures/${user.uid}/${DateTime.now().millisecondsSinceEpoch}.jpg';
      
      // Create storage reference
      final storageRef = _storage.ref().child(fileName);
      
      // Upload the file
      final uploadTask = storageRef.putFile(imageFile);
      
      // Show progress
      Get.snackbar('Uploading', 'Please wait while we upload your profile picture...');
      
      // Wait for upload to complete
      final snapshot = await uploadTask;
      
      // Get download URL
      final downloadUrl = await snapshot.ref.getDownloadURL();
      
      Get.snackbar('Success', 'Profile picture uploaded successfully!');
      return downloadUrl;
    } catch (e) {
      print('Error uploading profile picture: $e');
      Get.snackbar('Error', 'Failed to upload profile picture');
      return null;
    }
  }

  /// Update user's profile picture URL in Firebase Auth
  Future<bool> updateProfilePictureUrl(String photoURL) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        Get.snackbar('Error', 'User not authenticated');
        return false;
      }

      await user.updatePhotoURL(photoURL);
      return true;
    } catch (e) {
      print('Error updating profile picture URL: $e');
      Get.snackbar('Error', 'Failed to update profile picture');
      return false;
    }
  }

  /// Delete profile picture from Firebase Storage
  Future<bool> deleteProfilePicture(String photoURL) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        Get.snackbar('Error', 'User not authenticated');
        return false;
      }

      print('Attempting to delete profile picture with URL: $photoURL');

      // Firebase Storage URLs have this format:
      // https://firebasestorage.googleapis.com/v0/b/bucket-name/o/path%2Fto%2Ffile?alt=media&token=...
      
      // Extract the path from the URL
      String storagePath;
      
      if (photoURL.contains('firebasestorage.googleapis.com')) {
        // This is a Firebase Storage URL
        final uri = Uri.parse(photoURL);
        
        // The path is in the 'o' query parameter
        if (uri.queryParameters.containsKey('o')) {
          final encodedPath = uri.queryParameters['o']!;
          storagePath = Uri.decodeComponent(encodedPath);
          print('Extracted storage path from Firebase URL: $storagePath');
        } else {
          // Try to extract from path segments
          final pathSegments = uri.pathSegments;
          if (pathSegments.isNotEmpty) {
            storagePath = pathSegments.last;
            print('Extracted storage path from path segments: $storagePath');
          } else {
            throw Exception('Could not extract storage path from Firebase URL');
          }
        }
      } else {
        // This might be a direct path or different URL format
        storagePath = photoURL;
        print('Using URL as direct storage path: $storagePath');
      }

      // Verify the path structure
      if (!storagePath.startsWith('profile_pictures/')) {
        print('Invalid storage path format: $storagePath');
        Get.snackbar('Error', 'Invalid profile picture path format');
        return false;
      }

      // Extract userId and fileName from the path
      final pathParts = storagePath.split('/');
      if (pathParts.length < 3) {
        print('Invalid path structure: $storagePath');
        Get.snackbar('Error', 'Invalid profile picture path structure');
        return false;
      }

      final userId = pathParts[1];
      final fileName = pathParts[2];
      
      print('Path parts - userId: $userId, fileName: $fileName');
      print('Current user UID: ${user.uid}');

      // Verify the user owns this file
      if (userId != user.uid) {
        print('User ${user.uid} cannot delete file owned by $userId');
        Get.snackbar('Error', 'You can only delete your own profile picture');
        return false;
      }

      // Delete from storage
      final storageRef = _storage.ref().child(storagePath);
      print('Attempting to delete from storage path: $storagePath');
      
      await storageRef.delete();
      print('Profile picture deleted from storage successfully');

      // Update user profile to remove photo URL
      await user.updatePhotoURL(null);
      print('User profile photoURL updated to null');

      Get.snackbar('Success', 'Profile picture removed successfully!');
      return true;
    } catch (e) {
      print('Error deleting profile picture: $e');
      
      // Provide more specific error messages
      if (e.toString().contains('storage/unauthorized')) {
        Get.snackbar('Error', 'You are not authorized to delete this file');
      } else if (e.toString().contains('storage/not-found')) {
        Get.snackbar('Error', 'Profile picture not found in storage');
      } else if (e.toString().contains('storage/network-error')) {
        Get.snackbar('Error', 'Network error while deleting profile picture');
      } else {
        Get.snackbar('Error', 'Failed to remove profile picture: ${e.toString()}');
      }
      
      return false;
    }
  }

  /// Clear all profile picture service data (used when user logs out or deletes account)
  void clearAllData() {
    try {
      print('[INFO] ProfilePictureService: Clearing all profile picture service data...');
      // ProfilePictureService doesn't store local state, so just log
      print('[SUCCESS] ProfilePictureService: All profile picture service data cleared');
    } catch (e) {
      print('[ERROR] ProfilePictureService: Error clearing data: $e');
    }
  }
}
