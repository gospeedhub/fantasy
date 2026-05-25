import 'dart:io' show Platform;
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Manages native application icon notification badges for iOS
class BadgeService extends GetxService {
  static const _channel = MethodChannel('com.ifemwireless.gospeedhub/badge');

  /// Clear application notification badge count
  Future<void> clearBadge() async {
    if (!Platform.isIOS) return;

    try {
      await _channel.invokeMethod('clearBadge');
      print('[SUCCESS] [BadgeService] Notification badge cleared');

      // Reset dynamic unread count in Firestore
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({'unreadNotificationCount': 0})
            .then((_) => print('[SUCCESS] [BadgeService] Reset Firestore unread count'))
            .catchError((e) => print('[ERROR] [BadgeService] Reset Firestore failed: $e'));
      }
    } catch (e) {
      print('[ERROR] [BadgeService] Failed to clear badge: $e');
    }
  }

  /// Set application notification badge count to specific value
  Future<void> setBadge(int count) async {
    if (!Platform.isIOS) return;

    try {
      await _channel.invokeMethod('setBadge', {'count': count});
      print('[SUCCESS] [BadgeService] Notification badge set to $count');
    } catch (e) {
      print('[ERROR] [BadgeService] Failed to set badge to $count: $e');
    }
  }
}
