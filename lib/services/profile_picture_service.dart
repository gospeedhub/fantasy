import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'toast_service.dart';

class ProfilePictureService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final ImagePicker _picker = ImagePicker();

  /// Pick an image from gallery
  Future<XFile?> pickImageFromGallery() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      return image;
    } catch (e) {
      print('Error picking image from gallery: $e');
      ToastService.showError(
        'Failed to pick image from gallery. Please try again.',
      );
      return null;
    }
  }

  /// Take a photo with camera
  Future<XFile?> takePhotoWithCamera() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      return image;
    } catch (e) {
      print('Error taking photo with camera: $e');
      ToastService.showError(
        'Failed to take photo with camera. Please try again.',
      );
      return null;
    }
  }

  /// Upload profile picture to Firebase Storage (web-safe: bytes + putData).
  Future<String?> uploadProfilePicture(XFile imageFile) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        ToastService.showError('You are not signed in.');
        return null;
      }

      final bytes = await imageFile.readAsBytes();
      if (bytes.isEmpty) {
        ToastService.showError('Could not read the selected image.');
        return null;
      }

      final fileName =
          'profile_pictures/${user.uid}/${DateTime.now().millisecondsSinceEpoch}.jpg';

      final storageRef = _storage.ref().child(fileName);

      final uploadTask = storageRef.putData(
        Uint8List.fromList(bytes),
        SettableMetadata(
          contentType: imageFile.mimeType ?? 'image/jpeg',
        ),
      );

      final snapshot = await uploadTask;
      
      // Get download URL
      final downloadUrl = await snapshot.ref.getDownloadURL();
      
      ToastService.showSuccess('Profile picture uploaded successfully!');
      return downloadUrl;
    } catch (e) {
      print('Error uploading profile picture: $e');
      ToastService.showError('Failed to upload profile picture. Please try again.');
      return null;
    }
  }

  /// Update user's profile picture URL in Firebase Auth
  Future<bool> updateProfilePictureUrl(String photoURL) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        ToastService.showError('You are not signed in.');
        return false;
      }

      await user.updatePhotoURL(photoURL);
      return true;
    } catch (e) {
      print('Error updating profile picture URL: $e');
      ToastService.showError('Failed to update profile picture. Please try again.');
      return false;
    }
  }

  /// Delete profile picture from Firebase Storage
  Future<bool> deleteProfilePicture(String photoURL) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        ToastService.showError('You are not signed in.');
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
        ToastService.showError('Invalid profile picture path format.');
        return false;
      }

      // Extract userId and fileName from the path
      final pathParts = storagePath.split('/');
      if (pathParts.length < 3) {
        print('Invalid path structure: $storagePath');
        ToastService.showError('Invalid profile picture path structure.');
        return false;
      }

      final userId = pathParts[1];
      final fileName = pathParts[2];
      
      print('Path parts - userId: $userId, fileName: $fileName');
      print('Current user UID: ${user.uid}');

      // Verify the user owns this file
      if (userId != user.uid) {
        print('User ${user.uid} cannot delete file owned by $userId');
        ToastService.showError('You can only delete your own profile picture.');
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

      ToastService.showSuccess('Profile picture removed successfully!');
      return true;
    } catch (e) {
      print('Error deleting profile picture: $e');
      
      // Provide more specific error messages
      if (e.toString().contains('storage/unauthorized')) {
        ToastService.showError('You are not authorized to delete this file.');
      } else if (e.toString().contains('storage/not-found')) {
        ToastService.showError('Profile picture not found in storage.');
      } else if (e.toString().contains('storage/network-error')) {
        ToastService.showError('Network error while deleting profile picture. Please try again.');
      } else {
        ToastService.showError('Failed to remove profile picture. Please try again.');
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
