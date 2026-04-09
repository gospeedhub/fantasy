import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart'
    show FirebaseDatabase, DatabaseEvent;
import 'package:get/get.dart';
import '../../constants/firestore_collections.dart';
import '../../models/admin/usage_log_model.dart';
import 'admin_api_service.dart';
import 'admin_auth_service.dart';

/// Service for user management operations
/// Handles fetching users, online status, and activity tracking
class UsersAdminService extends GetxController {
  final FirebaseFirestore _firestore;
  final FirebaseDatabase _database;
  final AdminApiService _apiService;

  UsersAdminService({
    FirebaseFirestore? firestore,
    FirebaseDatabase? database,
    AdminApiService? apiService,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _database = database ?? FirebaseDatabase.instance,
        _apiService = apiService ?? AdminApiService();

  AdminAuthService get _authService => Get.find<AdminAuthService>();

  void _checkNotSelf(String userId) {
    if (_authService.adminDocumentId.value == userId) {
      throw Exception('Admin cannot perform this action on themselves');
    }
  }

  /// Get all users (both regular and admin) with pagination
  Future<List<Map<String, dynamic>>> getUsers({
    int limit = 50,
    DocumentSnapshot? startAfter,
    String? searchQuery,
    String? userType, // 'all', 'admin', 'normal'
  }) async {
    try {
      final Map<String, Map<String, dynamic>> distinctUsers = {};

      // If searching, fetch more users to allow client-side filtering
      // Firestore range queries only work for prefix matching, so we fetch all and filter client-side
      final fetchLimit = (searchQuery != null && searchQuery.isNotEmpty)
          ? 500
          : limit;

      // 1. Fetch regular users from 'users' collection
      if (userType == null || userType == 'all' || userType == 'normal') {
        Query usersQuery = _firestore.collection('users');

        // Don't use Firestore where clauses for search - fetch more and filter client-side
        usersQuery = usersQuery.limit(fetchLimit);

        if (startAfter != null && searchQuery == null) {
          // Only use pagination if not searching
          usersQuery = usersQuery.startAfterDocument(startAfter);
        }

        final usersSnapshot = await usersQuery.get();
        for (var doc in usersSnapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;
          distinctUsers[doc.id] = {
            'id': doc.id,
            'userType': 'normal', // Default, might be upgraded to admin below
            'isAdmin': false,
            ...data,
          };
        }
      }

      // 2. Fetch admin users from 'adminUsers' collection and MERGE
      if (userType == null || userType == 'all' || userType == 'admin') {
        Query adminQuery = _firestore.collection('adminUsers');
        adminQuery = adminQuery.limit(fetchLimit);

        final adminSnapshot = await adminQuery.get();
        for (var doc in adminSnapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;

          final rawDisplayName = (data['displayName'] as String?)?.trim();
          final rawEmail = (data['email'] as String?)?.trim();
          final resolvedDisplayName =
              (rawDisplayName != null && rawDisplayName.isNotEmpty)
              ? rawDisplayName
              : (rawEmail != null && rawEmail.isNotEmpty)
              ? rawEmail
              : 'Admin User';

          final adminEntry = {
            'id': doc.id,
            'userType': 'admin',
            'isAdmin': true,
            ...data,
            'role': data['role'] ?? 'admin',
            'permissions': data['permissions'] ?? [],
            'displayName': resolvedDisplayName,
            'email': rawEmail ?? '',
            'photoURL': data['photoURL'],
            'isActive': data['isActive'] ?? true,
          };

          if (distinctUsers.containsKey(doc.id)) {
            // MERGE: User exists as normal user. Upgrade them.
            // We keep the 'normal' user data but override admin-specific fields
            final existingIndex = distinctUsers[doc.id]!;
            distinctUsers[doc.id] = {
              ...existingIndex,
              ...adminEntry, // Admin data takes precedence
              'userType': 'admin', // Upgrade type
              'isAdmin': true,
            };
          } else {
            // New admin-only user
            distinctUsers[doc.id] = adminEntry;
          }
        }
      }

      final allUsers = distinctUsers.values.toList();

      // Apply client-side filtering if search query is provided
      if (searchQuery != null && searchQuery.isNotEmpty) {
        final lowerQuery = searchQuery.toLowerCase().trim();
        final filteredUsers = allUsers.where((user) {
          final displayName = (user['displayName'] ?? '')
              .toString()
              .toLowerCase();
          final email = (user['email'] ?? '').toString().toLowerCase();
          return displayName.contains(lowerQuery) || email.contains(lowerQuery);
        }).toList();

        // Sort matches - if searching "john", "john" comes before "johnny"
        filteredUsers.sort((a, b) {
          final nameA = (a['displayName'] ?? '').toString().toLowerCase();
          final nameB = (b['displayName'] ?? '').toString().toLowerCase();
          final startsA = nameA.startsWith(lowerQuery) ? 0 : 1;
          final startsB = nameB.startsWith(lowerQuery) ? 0 : 1;
          return startsA.compareTo(startsB);
        });

        final result = filteredUsers.take(limit).toList();
        print(
          '[UsersAdminService] getUsers: returning ${result.length} users (filtered by "$searchQuery")',
        );
        return result;
      }

      final result = allUsers.take(limit).toList();
      return result;
    } catch (e) {
      print('Error fetching users: $e');
      rethrow;
    }
  }

  /// Real-time stream of all users (regular + admin)
  Stream<List<Map<String, dynamic>>> usersStream({
    String? searchQuery,
    String? userType,
  }) {
    final controller = StreamController<List<Map<String, dynamic>>>();
    List<Map<String, dynamic>> regularUsers = [];
    List<Map<String, dynamic>> adminUsers = [];
    bool regularReady = false;
    bool adminReady = false;

    void emitMerged() {
      // Only emit if both are ready at least once
      if (!regularReady || !adminReady) return;

      final Map<String, Map<String, dynamic>> distinctUsers = {};

      if (userType == null || userType == 'all' || userType == 'normal') {
        for (var user in regularUsers) {
          distinctUsers[user['id']] = {
            ...user,
            'userType': 'normal',
            'isAdmin': false,
          };
        }
      }

      if (userType == null || userType == 'all' || userType == 'admin') {
        for (var admin in adminUsers) {
          final id = admin['id'];
          final adminEntry = {
            ...admin,
            'userType': 'admin',
            'isAdmin': true,
          };

          if (distinctUsers.containsKey(id)) {
            distinctUsers[id] = {
              ...distinctUsers[id]!,
              ...adminEntry,
            };
          } else {
            distinctUsers[id] = adminEntry;
          }
        }
      }

      var allUsers = distinctUsers.values.toList();

      // Apply search filter if present
      if (searchQuery != null && searchQuery.isNotEmpty) {
        final lowerQuery = searchQuery.toLowerCase().trim();
        allUsers = allUsers.where((user) {
          final displayName = (user['displayName'] ?? '').toString().toLowerCase();
          final email = (user['email'] ?? '').toString().toLowerCase();
          return displayName.contains(lowerQuery) || email.contains(lowerQuery);
        }).toList();
      }

      controller.add(allUsers);
    }

    StreamSubscription? regSub;
    StreamSubscription? admSub;

    // Listen to regular users
    if (userType == null || userType == 'all' || userType == 'normal') {
      regSub = _firestore.collection('users').snapshots().listen((snapshot) {
        regularUsers = snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
        regularReady = true;
        emitMerged();
      });
    } else {
      regularReady = true;
    }

    // Listen to admin users
    if (userType == null || userType == 'all' || userType == 'admin') {
      admSub = _firestore.collection('adminUsers').snapshots().listen((snapshot) {
        adminUsers = snapshot.docs.map((doc) => {'id': doc.id, ...doc.data()}).toList();
        adminReady = true;
        emitMerged();
      });
    } else {
      adminReady = true;
    }

    controller.onCancel = () {
      regSub?.cancel();
      admSub?.cancel();
    };

    return controller.stream;
  }


  /// Get total count of all users (regular + admin)
  Future<Map<String, int>> getUserCounts() async {
    try {
      // Get all admin IDs to check for overlap
      final adminSnap = await _firestore.collection('adminUsers').get();
      final adminIds = adminSnap.docs.map((doc) => doc.id).toSet();
      final adminCount = adminIds.length;

      // Get count of regular users
      final regularUsersQuery = await _firestore
          .collection('users')
          .count()
          .get();
      final usersCount = regularUsersQuery.count ?? 0;

      // To find the true total, we need to know how many admins are NOT in the 'users' collection
      // Since we already have all admin IDs, we could theoretically check each one, 
      // but if the number of admins is small, we can just fetch the 'users' IDs for those admins.
      
      int adminsNotInUsersCount = 0;
      if (adminIds.isNotEmpty) {
        // Partition admin IDs into chunks of 10 for 'whereIn' queries
        final idList = adminIds.toList();
        for (var i = 0; i < idList.length; i += 10) {
            final chunk = idList.sublist(i, i + 10 > idList.length ? idList.length : i + 10);
            final overlapSnap = await _firestore
                .collection('users')
                .where(FieldPath.documentId, whereIn: chunk)
                .get();
            adminsNotInUsersCount += (chunk.length - overlapSnap.docs.length);
        }
      }

      final totalUniqueUsers = usersCount + adminsNotInUsersCount;
      final normalCount = totalUniqueUsers - adminCount;

      final counts = {
        'total': totalUniqueUsers,
        'admin': adminCount,
        'normal': normalCount,
      };
      
      return counts;
    } catch (e) {
      return {'total': 0, 'admin': 0, 'normal': 0};
    }
  }

  /// Check if an email address is already registered in users or adminUsers
  Future<bool> checkEmailExists(String email) async {
    final normalised = email.trim().toLowerCase();
    try {
      final results = await Future.wait([
        _firestore
            .collection('users')
            .where('email', isEqualTo: normalised)
            .limit(1)
            .get(),
        _firestore
            .collection('adminUsers')
            .where('email', isEqualTo: normalised)
            .limit(1)
            .get(),
      ]);
      return results.any((snapshot) => snapshot.docs.isNotEmpty);
    } catch (e) {
      print('Error checking email existence: $e');
      return false;
    }
  }

  /// Real-time stream of online users (isOnline == true)
  /// Includes both regular users and admin users
  /// Uses server-side filtering to reduce Firestore reads
  Stream<List<Map<String, dynamic>>> onlineUsersStream() {
    final controller = StreamController<List<Map<String, dynamic>>>();
    List<Map<String, dynamic>> regularUsers = [];
    List<Map<String, dynamic>> adminUsers = [];
    Map<String, dynamic> presenceByUid = {};
    bool regularReady = false;
    bool adminReady = false;
    bool presenceReady = false;
    bool hasEmittedInitial = false;

    void emitIfReady() {
      // Emit immediately on first ready state, then on subsequent updates
      if (!hasEmittedInitial && (regularReady || adminReady || presenceReady)) {
        // First emission - emit even if only one collection is ready
        hasEmittedInitial = true;
      }

      // Emit updates after initial load
      if (hasEmittedInitial) {
        // Dedup logic: Merge regular and admin users
        final Map<String, Map<String, dynamic>> distinctOnline = {};

        // Add regular users first
        for (var user in regularUsers) {
          distinctOnline[user['id']] = user;
        }

        // Merge admin users (override/update if exists)
        for (var admin in adminUsers) {
          final id = admin['id'];
          if (distinctOnline.containsKey(id)) {
            distinctOnline[id] = {
              ...distinctOnline[id]!,
              ...admin,
              'isAdmin': true, // Ensure admin status is set
              'userType': 'admin', // Upgrade type
            };
          } else {
            distinctOnline[id] = admin;
          }
        }

        final allOnlineUsers = distinctOnline.values.toList();
        final filteredOnlineUsers = allOnlineUsers.where((user) {
          final uid = user['id']?.toString();
          if (uid == null || uid.isEmpty) return false;

          final presence = presenceByUid[uid] as Map<String, dynamic>?;
          if (presence != null) {
            return _isPresenceOnline(presence);
          }

          // Fallback for users not yet migrated to RTDB presence.
          final firestoreIsOnline = user['isOnline'] == true;
          if (!firestoreIsOnline) return false;
          final lastSeen = _parseTimestamp(user['lastSeen']);
          if (lastSeen == null) return firestoreIsOnline;
          return DateTime.now().difference(lastSeen).inSeconds <= 90;
        }).toList();

        // Sort by lastSeen descending
        filteredOnlineUsers.sort((a, b) {
          final aSeen =
              _parseTimestamp(a['lastSeen']) ??
              _parseTimestamp(a['lastLoginAt']);
          final bSeen =
              _parseTimestamp(b['lastSeen']) ??
              _parseTimestamp(b['lastLoginAt']);
          if (aSeen == null && bSeen == null) return 0;
          if (aSeen == null) return 1;
          if (bSeen == null) return -1;
          return bSeen.compareTo(aSeen);
        });

        controller.add(filteredOnlineUsers);
      }
    }

    // Listen to regular users - use SERVER-SIDE filtering to reduce reads
    StreamSubscription<QuerySnapshot>? regularSubscription;

    try {
      regularSubscription = _firestore
          .collection(FirestoreCollections.users)
          .where('isOnline', isEqualTo: true) // Server-side filter
          .snapshots()
          .listen(
            (snapshot) {
              regularUsers = snapshot.docs.map((doc) {
                final data = doc.data();
                return {'id': doc.id, 'isAdmin': false, ...data};
              }).toList();

              regularReady = true;
              print(
                '[UsersAdminService] onlineUsersStream: regular users snapshot received (${regularUsers.length})',
              );
              emitIfReady();
            },
            onError: (error) {
              _checkAndPrintIndexError(
                error,
              ); // Explicitly check for index errors
              print('Error listening to regular users: $error');
              regularReady = true;
              regularUsers = [];
              emitIfReady();
            },
          );
    } catch (e) {
      print('Error setting up regular users stream: $e');
      regularReady = true;
      regularUsers = [];
      emitIfReady();
    }

    StreamSubscription<QuerySnapshot>? adminSubscription;
    StreamSubscription<DatabaseEvent>? presenceSubscription;

    try {
      adminSubscription = _firestore
          .collection(FirestoreCollections.adminUsers)
          .where('isOnline', isEqualTo: true) // Server-side filter
          .snapshots()
          .listen(
            (snapshot) {
              adminUsers = snapshot.docs.map((doc) {
                final data = doc.data();
                final rawDisplayName = (data['displayName'] as String?)?.trim();
                final rawEmail = (data['email'] as String?)?.trim();
                final resolvedDisplayName =
                    (rawDisplayName != null && rawDisplayName.isNotEmpty)
                    ? rawDisplayName
                    : (rawEmail != null && rawEmail.isNotEmpty)
                    ? rawEmail
                    : 'Admin';
                return {
                  'id': doc.id,
                  'isAdmin': true,
                  'role': data['role'] ?? 'admin',
                  'displayName': resolvedDisplayName,
                  'email': rawEmail ?? '',
                  ...data,
                };
              }).toList();

              adminReady = true;
              print(
                '[UsersAdminService] onlineUsersStream: admin users snapshot received (${adminUsers.length})',
              );
              emitIfReady();
            },
            onError: (error) {
              _checkAndPrintIndexError(
                error,
              ); // Explicitly check for index errors
              print('Error listening to admin users: $error');
              adminReady = true;
              adminUsers = [];
              emitIfReady();
            },
          );
    } catch (e) {
      print('Error setting up admin users stream: $e');
      adminReady = true;
      adminUsers = [];
      emitIfReady();
    }

    try {
      presenceSubscription = _database.ref('presence').onValue.listen(
        (event) {
          final value = event.snapshot.value;
          if (value is Map) {
            presenceByUid = Map<String, dynamic>.from(value);
          } else {
            presenceByUid = {};
          }
          presenceReady = true;
          emitIfReady();
        },
        onError: (error) {
          print('Error listening to RTDB presence: $error');
          presenceReady = true;
          presenceByUid = {};
          emitIfReady();
        },
      );
    } catch (e) {
      print('Error setting up RTDB presence stream: $e');
      presenceReady = true;
      presenceByUid = {};
      emitIfReady();
    }

    controller.onCancel = () {
      regularSubscription?.cancel();
      adminSubscription?.cancel();
      presenceSubscription?.cancel();
    };

    return controller.stream;
  }

  Stream<bool> userOnlineStatusStream(
    String userId, {
    bool fallbackFirestore = true,
  }) {
    final rtdbRef = _database.ref('presence/$userId');
    return rtdbRef.onValue.asyncMap((event) async {
      final value = event.snapshot.value;
      if (value is Map) {
        final presence = Map<String, dynamic>.from(value);
        return _isPresenceOnline(presence);
      }

      if (!fallbackFirestore) return false;
      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (userDoc.exists) {
        final data = userDoc.data() ?? {};
        final isOnline = data['isOnline'] == true;
        final lastSeen = _parseTimestamp(data['lastSeen']);
        if (!isOnline) return false;
        return lastSeen == null
            ? true
            : DateTime.now().difference(lastSeen).inSeconds <= 90;
      }

      final adminDoc = await _firestore
          .collection('adminUsers')
          .doc(userId)
          .get();
      if (!adminDoc.exists) return false;
      final data = adminDoc.data() ?? {};
      final isOnline = data['isOnline'] == true;
      final lastSeen = _parseTimestamp(data['lastSeen']);
      if (!isOnline) return false;
      return lastSeen == null
          ? true
          : DateTime.now().difference(lastSeen).inSeconds <= 90;
    });
  }

  DateTime? _parseTimestamp(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (_) {}
    }
    return null;
  }

  bool _isPresenceOnline(Map<String, dynamic> presence) {
    final isOnline = presence['isOnline'] == true;
    if (!isOnline) return false;
    final lastSeenRaw = presence['lastSeen'];
    if (lastSeenRaw is int) {
      final lastSeen = DateTime.fromMillisecondsSinceEpoch(lastSeenRaw);
      return DateTime.now().difference(lastSeen).inSeconds <= 90;
    }
    return true;
  }

  Future<void> deleteUser({
    required String userId,
    bool isAdmin = false,
  }) async {
    try {
      _checkNotSelf(userId);
      print('[UsersAdminService] deleteUser: starting deletion for $userId');

      // Call the backend API for comprehensive deletion
      // This handles Firebase Auth, Firestore, and Storage
      final response = await _apiService.delete('/api/admin/users/$userId');

      if (response['success'] == true) {
        print(
          '[UsersAdminService] deleteUser: successfully deleted user $userId via backend',
        );
      } else {
        throw Exception(response['error'] ?? 'Failed to delete user');
      }
    } catch (e) {
      print('[UsersAdminService] Error deleting user: $e');
      rethrow;
    }
  }

  /// Get total teams count
  Future<int> getTeamsCount() async {
    try {
      final teamsSnapshot = await _firestore
          .collection('userTeams')
          .count()
          .get();
      final count = teamsSnapshot.count ?? 0;
      print('[UsersAdminService] getTeamsCount: $count');
      return count;
    } catch (e) {
      print('Error fetching teams count: $e');
      return 0;
    }
  }

  /// Get user activity
  Future<UserActivity> getUserActivity(String userId) async {
    try {
      final response = await _apiService.get(
        '/api/admin/users/$userId/activity',
      );
      if (response['success'] == true) {
        final activity = UserActivity.fromJson(response['data']);
        print(
          '[UsersAdminService] getUserActivity: fetched activity for $userId',
        );
        return activity;
      }
      throw Exception(response['error'] ?? 'Failed to fetch user activity');
    } catch (e) {
      print('Error fetching user activity: $e');
      rethrow;
    }
  }

  /// Get user activity timeline from API
  Future<List<AppUsageLog>> getUserActivityTimelineFromApi(
    String userId, {
    int limit = 100,
  }) async {
    try {
      final response = await _apiService.get(
        '/api/admin/users/$userId/activity/timeline?limit=$limit',
      );
      if (response['success'] == true) {
        final List<dynamic> logs = response['data'] ?? [];
        final result = logs.map((log) => AppUsageLog.fromJson(log)).toList();
        print(
          '[UsersAdminService] getUserActivityTimelineFromApi: fetched ${result.length} logs for $userId',
        );
        return result;
      }
      throw Exception(response['error'] ?? 'Failed to fetch activity timeline');
    } catch (e) {
      print('Error fetching activity timeline: $e');
      rethrow;
    }
  }

  /// Suspend a user account
  Future<bool> suspendUser(String userId, String reason, {Duration? duration}) async {
    try {
      _checkNotSelf(userId);
      
      final now = DateTime.now();
      final suspendedUntil = duration != null ? now.add(duration) : null;

      final updateData = {
        'isSuspended': true,
        'isBanned': false,
        'suspensionReason': reason,
        'suspendedAt': FieldValue.serverTimestamp(),
        'suspendedUntil': suspendedUntil != null ? Timestamp.fromDate(suspendedUntil) : null,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      final futures = <Future>[
        _firestore
            .collection('users')
            .doc(userId)
            .set(updateData, SetOptions(merge: true)),
      ];

      // Also update adminUsers if the user is an admin
      final adminDoc = await _firestore
          .collection('adminUsers')
          .doc(userId)
          .get();
      if (adminDoc.exists) {
        futures.add(
          _firestore
              .collection('adminUsers')
              .doc(userId)
              .set({
                'isActive': false, 
                'isSuspended': true,
                'isBanned': false,
                'updatedAt': FieldValue.serverTimestamp()
              }, SetOptions(merge: true)),
        );
      }

      await Future.wait(futures);
      return true;
    } catch (e) {
      print('Error suspending user: $e');
      return false;
    }
  }

  /// Unsuspend a user account
  Future<bool> unsuspendUser(String userId) async {
    try {
      final updateData = {
        'isSuspended': false,
        'suspensionReason': null,
        'suspendedAt': null,
        'suspendedUntil': null,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      final futures = <Future>[
        _firestore
            .collection('users')
            .doc(userId)
            .set(updateData, SetOptions(merge: true)),
      ];

      // Also update adminUsers if the user is an admin
      final adminDoc = await _firestore
          .collection('adminUsers')
          .doc(userId)
          .get();
      if (adminDoc.exists) {
        futures.add(
          _firestore
              .collection('adminUsers')
              .doc(userId)
              .set({
                'isActive': true, 
                'isSuspended': false,
                'updatedAt': FieldValue.serverTimestamp()
              }, SetOptions(merge: true)),
        );
      }

      await Future.wait(futures);
      return true;
    } catch (e) {
      print('Error unsuspending user: $e');
      return false;
    }
  }

  /// Ban a user account
  Future<bool> banUser(String userId, String reason) async {
    try {
      _checkNotSelf(userId);

      final updateData = {
        'isBanned': true,
        'isSuspended': false,
        'suspendedUntil': null,
        'suspensionReason': null,
        'banReason': reason,
        'bannedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      final futures = <Future>[
        _firestore
            .collection('users')
            .doc(userId)
            .set(updateData, SetOptions(merge: true)),
      ];

      // Also update adminUsers if the user is an admin
      final adminDoc = await _firestore
          .collection('adminUsers')
          .doc(userId)
          .get();
      if (adminDoc.exists) {
        futures.add(
          _firestore
              .collection('adminUsers')
              .doc(userId)
              .set({
                'isActive': false, 
                'isBanned': true,
                'isSuspended': false,
                'updatedAt': FieldValue.serverTimestamp()
              }, SetOptions(merge: true)),
        );
      }

      await Future.wait(futures);
      return true;
    } catch (e) {
      print('Error banning user: $e');
      return false;
    }
  }

  /// Unban a user account
  Future<bool> unbanUser(String userId) async {
    try {
      final updateData = {
        'isBanned': false,
        'banReason': null,
        'bannedAt': null,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      final futures = <Future>[
        _firestore
            .collection('users')
            .doc(userId)
            .set(updateData, SetOptions(merge: true)),
      ];

      // Also update adminUsers if the user is an admin
      final adminDoc = await _firestore
          .collection('adminUsers')
          .doc(userId)
          .get();
      if (adminDoc.exists) {
        futures.add(
          _firestore
              .collection('adminUsers')
              .doc(userId)
              .set({
                'isActive': true, 
                'isBanned': false,
                'updatedAt': FieldValue.serverTimestamp()
              }, SetOptions(merge: true)),
        );
      }

      await Future.wait(futures);
      return true;
    } catch (e) {
      print('Error unbanning user: $e');
      return false;
    }
  }

  /// Adjust user points
  Future<bool> adjustUserPoints(
    String userId,
    int points,
    String reason,
  ) async {
    try {
      final response = await _apiService.post(
        '/api/admin/users/$userId/points/adjust',
        {'points': points, 'reason': reason},
      );
      return response['success'] == true;
    } catch (e) {
      print('Error adjusting user points: $e');
      return false;
    }
  }

  /// Get comprehensive user details
  /// Fetches user data from either users or adminUsers collection
  Future<Map<String, dynamic>> getUserDetails(
    String userId, {
    bool isAdmin = false,
  }) async {
    try {
      final collection = isAdmin
          ? FirestoreCollections.adminUsers
          : FirestoreCollections.users;

      final doc = await _firestore.collection(collection).doc(userId).get();

      if (!doc.exists) {
        throw Exception('User not found');
      }

      final data = doc.data() as Map<String, dynamic>;
      final rawDisplayName = (data['displayName'] as String?)?.trim();
      final rawEmail = (data['email'] as String?)?.trim();

      final resolvedDisplayName =
          (rawDisplayName != null && rawDisplayName.isNotEmpty)
          ? rawDisplayName
          : (rawEmail != null && rawEmail.isNotEmpty)
          ? rawEmail
          : (isAdmin ? 'Admin User' : 'Unnamed User');

      return {
        'id': doc.id,
        'isAdmin': isAdmin,
        'userType': isAdmin ? 'admin' : 'normal',
        'displayName': resolvedDisplayName,
        'email': rawEmail ?? '',
        'photoURL': data['photoURL'],
        'createdAt': data['createdAt'],
        'lastLoginAt': data['lastLoginAt'],
        'lastSeen': data['lastSeen'],
        'isOnline': data['isOnline'] ?? false,
        'isActive': data['isActive'] ?? true,
        'role': isAdmin ? (data['role'] ?? 'admin') : null,
        'permissions': isAdmin ? (data['permissions'] ?? []) : null,
        ...data,
      };
    } catch (e) {
      print('Error fetching user details: $e');
      rethrow;
    }
  }

  /// Get user points summary from userPoints collection
  Future<Map<String, dynamic>?> getUserPointsSummary(String userId) async {
    try {
      final doc = await _firestore
          .collection(FirestoreCollections.userPoints)
          .doc(userId)
          .get();

      if (!doc.exists) {
        print(
          '[UsersAdminService] getUserPointsSummary: no points summary for $userId',
        );
        return null;
      }

      final data = doc.data() as Map<String, dynamic>;
      final result = {
        'totalPoints': data['totalPoints'] ?? 0,
        'rank': data['rank'] ?? 0,
        'percentile': data['percentile'] ?? 0.0,
        'pointsBreakdown': data['pointsBreakdown'] ?? {},
        'gameweekBreakdown': data['gameweekBreakdown'] ?? {},
        'lastUpdated': data['lastUpdated'],
        'season': data['season'] ?? '2025/26',
      };
      print(
        '[UsersAdminService] getUserPointsSummary: fetched summary for $userId: ${result['totalPoints']} points',
      );
      return result;
    } catch (e) {
      print('Error fetching user points summary: $e');
      return null;
    }
  }

  /// Get user teams from userTeams collection
  Future<List<Map<String, dynamic>>> getUserTeams(String userId) async {
    try {
      final snapshot = await _firestore
          .collection(FirestoreCollections.userTeams)
          .where('userId', isEqualTo: userId)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {'id': doc.id, ...data};
      }).toList();
      // Note: callers expect list result; log size in callers if needed
    } catch (e) {
      print('Error fetching user teams: $e');
      return [];
    }
  }

  /// Get user referral information
  Future<Map<String, dynamic>?> getUserReferralInfo(String userId) async {
    try {
      // Get referral hierarchy (contains total network)
      final hierarchyDoc = await _firestore
          .collection(FirestoreCollections.referralHierarchy)
          .doc(userId)
          .get();

      // Get referrals made by this user
      final referralsSnapshot = await _firestore
          .collection(FirestoreCollections.referrals)
          .where('referrerId', isEqualTo: userId)
          .get();

      // Get user document for invite code
      final userDoc = await _firestore
          .collection(FirestoreCollections.users)
          .doc(userId)
          .get();

      final userData = userDoc.data();

      Map<String, dynamic>? hierarchyData;
      if (hierarchyDoc.exists) {
        hierarchyData = hierarchyDoc.data();
      }

      return {
        'totalReferrals': referralsSnapshot.docs.length,
        'totalNetwork':
            hierarchyData?['totalNetwork'] ??
            0, // Total network size (all levels)
        'inviteCode': userData?['inviteCode'],
        'inviteLink': userData?['inviteLink'],
        'referralLevel': hierarchyData?['referralLevel'] ?? 0,
        'referredBy': hierarchyData?['referredBy'],
        'referrals': referralsSnapshot.docs.map((doc) {
          final data = doc.data();
          return {'id': doc.id, ...data};
        }).toList(),
      };
    } catch (e) {
      print('Error fetching user referral info: $e');
      return null;
    }
  }

  /// Get user points transactions
  Future<List<Map<String, dynamic>>> getUserPointsTransactions(
    String userId, {
    int limit = 20,
  }) async {
    try {
      final snapshot = await _firestore
          .collection(FirestoreCollections.userPointsTransactions)
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {'id': doc.id, ...data};
      }).toList();
    } catch (e) {
      _checkAndPrintIndexError(e);
      print('Error fetching user points transactions: $e');
      return [];
    }
  }

  /// Get user activity timeline from appUsageLogs (Firestore)
  /// Fetches ALL activity types: screen views, actions, sessions, etc.
  /// Also includes server-side activities if they're logged with userId
  Future<List<Map<String, dynamic>>> getUserActivityTimelineFromFirestore(
    String userId, {
    int limit = 50,
  }) async {
    try {
      // Fetch all activity logs for this user (all activity types)
      // Try with orderBy first, fallback without if index is missing
      List<Map<String, dynamic>> activities = [];
      try {
        final snapshot = await _firestore
            .collection(FirestoreCollections.appUsageLogs)
            .where('userId', isEqualTo: userId)
            .orderBy('timestamp', descending: true)
            .limit(limit)
            .get();

        activities = snapshot.docs.map((doc) {
          final data = doc.data();
          return {'id': doc.id, ...data};
        }).toList();
      } catch (e) {
        // If the ordered query fails (likely due to missing index), print the link!
        print(
          '[Firestore] ⚠️ Primary Activity Log query failed. Checking for index...',
        );
        _checkAndPrintIndexError(e);

        // Fallback to fetching without orderBy and sorting client-side
        final snapshot = await _firestore
            .collection(FirestoreCollections.appUsageLogs)
            .where('userId', isEqualTo: userId)
            .limit(limit * 2) // Get more to account for potential missing data
            .get();

        activities = snapshot.docs.map((doc) {
          final data = doc.data();
          return {'id': doc.id, ...data};
        }).toList();

        // Sort manually by timestamp (most recent first)
        activities.sort((a, b) {
          final aTime = _parseTimestamp(a['timestamp']);
          final bTime = _parseTimestamp(b['timestamp']);
          if (aTime == null && bTime == null) return 0;
          if (aTime == null) return 1;
          if (bTime == null) return -1;
          return bTime.compareTo(aTime);
        });

        // Limit after sorting
        activities = activities.take(limit).toList();
      }

      // Also check for server-side activities that might be logged differently
      // Some server activities might be in adminActivityLogs with userId reference
      try {
        final adminLogsSnapshot = await _firestore
            .collection(FirestoreCollections.adminActivityLogs)
            .where('userId', isEqualTo: userId)
            .orderBy('timestamp', descending: true)
            .limit(limit ~/ 2)
            .get();

        for (var doc in adminLogsSnapshot.docs) {
          final data = doc.data();
          activities.add({
            'id': doc.id,
            'activityType': 'server_action',
            'action': data['action'] ?? 'Server action',
            'description':
                data['description'] ?? data['action'] ?? 'Automated action',
            'timestamp': data['timestamp'] ?? data['createdAt'],
            'userId': userId,
            'source': 'server',
          });
        }
      } catch (e) {
        // Admin activity logs might not exist or have different structure
      }

      // Sort all activities by timestamp (most recent first)
      activities.sort((a, b) {
        final aTime = _parseTimestamp(a['timestamp']);
        final bTime = _parseTimestamp(b['timestamp']);
        if (aTime == null && bTime == null) return 0;
        if (aTime == null) return 1;
        if (bTime == null) return -1;
        return bTime.compareTo(aTime);
      });

      return activities.take(limit).toList();
    } catch (e) {
      print('Error fetching user activity timeline: $e');
      return [];
    }
  }

  /// Get user sessions for analytics
  /// Fetches directly from userSessions collection (same as analytics screen)
  Future<List<Map<String, dynamic>>> getUserSessions(String userId) async {
    try {
      // Fetch sessions directly from userSessions collection (same source as analytics screen)
      final snapshot = await _firestore
          .collection('userSessions')
          .where('userId', isEqualTo: userId)
          .orderBy('startedAt', descending: true)
          .limit(100)
          .get();

      return snapshot.docs.map((doc) {
        final data = doc.data();
        final startedAt = _parseTimestamp(data['startedAt']);
        final endedAt = _parseTimestamp(data['endedAt']);
        final lastActivityAt = _parseTimestamp(data['lastActivityAt']);

        // Calculate duration: use endedAt if available, otherwise use lastActivityAt or current time
        int durationSeconds = data['durationSeconds'] as int? ?? 0;
        if (durationSeconds == 0 && startedAt != null) {
          final endTime = endedAt ?? lastActivityAt ?? DateTime.now();
          durationSeconds = endTime.difference(startedAt).inSeconds;
          if (durationSeconds < 0) durationSeconds = 0;
        }

        return {
          'sessionId': doc.id,
          'startedAt': startedAt,
          'endedAt': endedAt,
          'lastActivityAt': lastActivityAt,
          'durationSeconds': durationSeconds,
          'totalActions': data['totalActions'] as int? ?? 0,
          'isActive': data['isActive'] as bool? ?? false,
          'loginMethod': data['loginMethod'] as String? ?? 'unknown',
          'platform': data['platform'] as String? ?? 'unknown',
          'appVersion': data['appVersion'] as String? ?? 'unknown',
        };
      }).toList();
    } catch (e) {
      print('Error fetching user sessions: $e');
      _checkAndPrintIndexError(e);
      // Fallback: try to get sessions without orderBy if index is missing
      try {
        final snapshot = await _firestore
            .collection('userSessions')
            .where('userId', isEqualTo: userId)
            .limit(100)
            .get();

        final sessions = snapshot.docs.map((doc) {
          final data = doc.data();
          final startedAt = _parseTimestamp(data['startedAt']);
          final endedAt = _parseTimestamp(data['endedAt']);
          final lastActivityAt = _parseTimestamp(data['lastActivityAt']);

          int durationSeconds = data['durationSeconds'] as int? ?? 0;
          if (durationSeconds == 0 && startedAt != null) {
            final endTime = endedAt ?? lastActivityAt ?? DateTime.now();
            durationSeconds = endTime.difference(startedAt).inSeconds;
            if (durationSeconds < 0) durationSeconds = 0;
          }

          return {
            'sessionId': doc.id,
            'startedAt': startedAt,
            'endedAt': endedAt,
            'lastActivityAt': lastActivityAt,
            'durationSeconds': durationSeconds,
            'totalActions': data['totalActions'] as int? ?? 0,
            'isActive': data['isActive'] as bool? ?? false,
            'loginMethod': data['loginMethod'] as String? ?? 'unknown',
            'platform': data['platform'] as String? ?? 'unknown',
            'appVersion': data['appVersion'] as String? ?? 'unknown',
          };
        }).toList();

        // Sort by startedAt descending manually
        sessions.sort((a, b) {
          final aTime = a['startedAt'] as DateTime?;
          final bTime = b['startedAt'] as DateTime?;
          if (aTime == null && bTime == null) return 0;
          if (aTime == null) return 1;
          if (bTime == null) return -1;
          return bTime.compareTo(aTime);
        });

        return sessions;
      } catch (fallbackError) {
        print('Error in fallback session fetch: $fallbackError');
        return [];
      }
    }
  }

  /// Get system config (for current gameweek, etc.)
  Future<Map<String, dynamic>?> getSystemConfig() async {
    try {
      final doc = await _firestore
          .collection(FirestoreCollections.systemConfig)
          .doc('config')
          .get();

      if (!doc.exists) {
        return null;
      }

      return doc.data();
    } catch (e) {
      print('Error fetching system config: $e');
      return null;
    }
  }

  /// Helper to check if an error is due to a missing index and print it clearly
  void _checkAndPrintIndexError(dynamic error) {
    final errorString = error.toString();
    if (errorString.contains('requires an index') ||
        errorString.contains('FAILED_PRECONDITION')) {
      print(
        '\n\n=============================================================',
      );
      print('🚫 FIRESTORE MISSING INDEX DETECTED');
      print('=============================================================');
      print('The following query failed because it requires an index.');
      print(
        'Please copy and paste the link below into your browser to create it:',
      );
      print('');

      // Extract link if possible, or just print the whole message
      // Firestore usually puts the link at the end of the message
      print(errorString);

      print('');
      print(
        '=============================================================\n\n',
      );
    }
  }
}
