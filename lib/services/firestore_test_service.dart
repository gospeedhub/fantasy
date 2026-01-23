import 'package:get/get.dart';
import 'direct_firestore_service.dart';

/// Test service to verify Firestore connection and data availability
class FirestoreTestService extends GetxService {
  late final DirectFirestoreService _firestoreService;

  @override
  void onInit() {
    super.onInit();
    _firestoreService = Get.find<DirectFirestoreService>();
  }

  /// Test Firestore connection and data availability
  Future<Map<String, dynamic>> runConnectionTest() async {
    final results = <String, dynamic>{};
    
    print('[INFO] Starting Firestore connection test...');
    
    try {
      // Test 1: Check if we can connect to Firestore
      results['connection'] = await _testConnection();
      
      // Test 2: Check data availability
      results['dataAvailability'] = await _testDataAvailability();
      
      // Test 3: Check performance
      results['performance'] = await _testPerformance();
      
      // Test 4: Check real-time capabilities
      results['realtime'] = await _testRealTimeCapabilities();
      
      results['overall'] = _calculateOverallScore(results);
      
      print('[SUCCESS] Firestore test completed');
      return results;
      
    } catch (e) {
      print('[ERROR] Firestore test failed: $e');
      results['error'] = e.toString();
      results['overall'] = 'Failed';
      return results;
    }
  }

  /// Test basic Firestore connection
  Future<Map<String, dynamic>> _testConnection() async {
    try {
      final startTime = DateTime.now();
      
      // Try to read from a collection
      await _firestoreService.firestore.collection('teams').limit(1).get();
      
      final endTime = DateTime.now();
      final duration = endTime.difference(startTime).inMilliseconds;
      
      return {
        'status': 'Success',
        'latency': '${duration}ms',
        'message': 'Connected to Firestore successfully',
      };
    } catch (e) {
      return {
        'status': 'Failed',
        'error': e.toString(),
        'message': 'Failed to connect to Firestore',
      };
    }
  }

  /// Test data availability in collections
  Future<Map<String, dynamic>> _testDataAvailability() async {
    final collections = ['teams', 'players', 'player_match_stats', 'userTeams', 'users'];
    final results = <String, int>{};
    
    try {
      for (final collection in collections) {
        final snapshot = await _firestoreService.firestore
            .collection(collection)
            .limit(1)
            .get();
        
        if (snapshot.docs.isNotEmpty) {
          // Get total count (approximate)
          final countSnapshot = await _firestoreService.firestore
              .collection(collection)
              .get();
          results[collection] = countSnapshot.docs.length;
        } else {
          results[collection] = 0;
        }
      }
      
      final totalDocuments = results.values.fold(0, (sum, count) => sum + count);
      
      return {
        'status': 'Success',
        'collections': results,
        'totalDocuments': totalDocuments,
        'message': 'Data available in ${results.length} collections',
      };
    } catch (e) {
      return {
        'status': 'Failed',
        'error': e.toString(),
        'message': 'Failed to check data availability',
      };
    }
  }

  /// Test performance with sample operations
  Future<Map<String, dynamic>> _testPerformance() async {
    try {
      final results = <String, int>{};
      
      // Test 1: Single document read
      final start1 = DateTime.now();
      await _firestoreService.getTeam('1');
      final end1 = DateTime.now();
      results['singleRead'] = end1.difference(start1).inMilliseconds;
      
      // Test 2: Batch read (if teams exist)
      final start2 = DateTime.now();
      await _firestoreService.getAllTeams();
      final end2 = DateTime.now();
      results['batchRead'] = end2.difference(start2).inMilliseconds;
      
      // Test 3: Player with stats (if players exist)
      final start3 = DateTime.now();
      await _firestoreService.getPlayerStatistics('1000');
      final end3 = DateTime.now();
      results['statsRead'] = end3.difference(start3).inMilliseconds;
      
      return {
        'status': 'Success',
        'latencies': results,
        'averageLatency': results.values.fold(0, (sum, latency) => sum + latency) / results.length,
        'message': 'Performance test completed',
      };
    } catch (e) {
      return {
        'status': 'Failed',
        'error': e.toString(),
        'message': 'Performance test failed',
      };
    }
  }

  /// Test real-time capabilities
  Future<Map<String, dynamic>> _testRealTimeCapabilities() async {
    try {
      // Test if we can create a stream
      final stream = _firestoreService.firestore
          .collection('teams')
          .limit(1)
          .snapshots();
      
      // Listen for a short time
      final subscription = stream.listen(
        (snapshot) {
          // Stream is working
        },
        onError: (error) {
          throw error;
        },
      );
      
      // Wait a bit then cancel
      await Future.delayed(const Duration(milliseconds: 500));
      subscription.cancel();
      
      return {
        'status': 'Success',
        'message': 'Real-time streams are working',
      };
    } catch (e) {
      return {
        'status': 'Failed',
        'error': e.toString(),
        'message': 'Real-time streams failed',
      };
    }
  }

  /// Calculate overall test score
  String _calculateOverallScore(Map<String, dynamic> results) {
    int score = 0;
    int totalTests = 4;
    
    if (results['connection']?['status'] == 'Success') score++;
    if (results['dataAvailability']?['status'] == 'Success') score++;
    if (results['performance']?['status'] == 'Success') score++;
    if (results['realtime']?['status'] == 'Success') score++;
    
    final percentage = (score / totalTests * 100).round();
    
    if (percentage >= 90) return 'Excellent';
    if (percentage >= 70) return 'Good';
    if (percentage >= 50) return 'Fair';
    return 'Poor';
  }

  /// Get test summary for UI display
  Map<String, dynamic> getTestSummary(Map<String, dynamic> results) {
    return {
      'overallScore': results['overall'],
      'connectionStatus': results['connection']?['status'] ?? 'Unknown',
      'dataAvailable': results['dataAvailability']?['totalDocuments'] ?? 0,
      'averageLatency': results['performance']?['averageLatency'] ?? 0,
      'realtimeSupported': results['realtime']?['status'] == 'Success',
      'recommendation': _getRecommendation(results),
    };
  }

  /// Get recommendation based on test results
  String _getRecommendation(Map<String, dynamic> results) {
    final overall = results['overall'] as String;
    final dataAvailable = results['dataAvailability']?['totalDocuments'] ?? 0;
    
    if (overall == 'Excellent' && dataAvailable > 1000) {
      return 'Direct Firestore access is highly recommended for optimal performance';
    } else if (overall == 'Good' && dataAvailable > 100) {
      return 'Direct Firestore access is recommended for better performance';
    } else if (overall == 'Fair') {
      return 'Direct Firestore access is available but API might be more reliable';
    } else {
      return 'Stick with API service for now, Firestore needs setup';
    }
  }

  /// Quick test for specific collection
  Future<bool> testCollection(String collectionName) async {
    try {
      final snapshot = await _firestoreService.firestore
          .collection(collectionName)
          .limit(1)
          .get();
      
      return snapshot.docs.isNotEmpty;
    } catch (e) {
      print('[ERROR] Collection $collectionName test failed: $e');
      return false;
    }
  }

  /// Get collection statistics
  Future<Map<String, int>> getCollectionStats() async {
    final collections = ['teams', 'players', 'player_match_stats', 'userTeams', 'users'];
    final stats = <String, int>{};
    
    for (final collection in collections) {
      try {
        final snapshot = await _firestoreService.firestore
            .collection(collection)
            .get();
        stats[collection] = snapshot.docs.length;
      } catch (e) {
        stats[collection] = -1; // Error indicator
      }
    }
    
    return stats;
  }
}
