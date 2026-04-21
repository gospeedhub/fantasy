import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../utils/network_config.dart';
import 'dart:html' as html;
import '../../models/admin/admin_invite_model.dart';
import '../../services/admin/users_admin_service.dart';
import '../../services/admin/admin_invite_service.dart';
import '../../services/admin/admin_auth_service.dart';
import '../../services/admin/admin_api_service.dart';
import '../../services/admin/admin_error_handler.dart';
import '../../services/toast_service.dart';
import '../../routes/app_router.dart';

/// Controller for user management
class UsersManagementController extends GetxController {
  late final UsersAdminService _service;
  late final AdminInviteService _inviteService;

  @override
  void onInit() {
    super.onInit();
    // Safely get or register services
    if (!Get.isRegistered<UsersAdminService>()) {
      Get.put(UsersAdminService(), permanent: true);
    }
    if (!Get.isRegistered<AdminInviteService>()) {
      Get.put(AdminInviteService(), permanent: true);
    }
    _service = Get.find<UsersAdminService>();
    _inviteService = Get.find<AdminInviteService>();

    loadUserCounts();
    _listenToUsers(); // Replaces loadUsers()
    _listenToOnlineUsers();
    _listenToPendingInvites();
  }

  final RxList<Map<String, dynamic>> users = <Map<String, dynamic>>[].obs;
  final RxList<Map<String, dynamic>> onlineUsers = <Map<String, dynamic>>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool isInviting = false.obs;
  final RxBool isCreatingAdmin = false.obs;
  final RxString searchQuery = ''.obs;
  final RxString selectedFilter =
      'all'.obs; // 'all', 'admin', 'normal', 'online'

  // User counts
  final RxInt totalUsers = 0.obs;
  final RxInt adminUsers = 0.obs;
  final RxInt normalUsers = 0.obs;
  final RxInt currentPage = 0.obs;
  final int pageSize = 25;

  // Pending Admin Invites
  final RxList<AdminInvite> pendingInvites = <AdminInvite>[].obs;
  final RxBool isLoadingInvites = false.obs;

  StreamSubscription<List<Map<String, dynamic>>>? _usersSubscription;
  StreamSubscription<List<Map<String, dynamic>>>? _onlineUsersSubscription;
  StreamSubscription<List<AdminInvite>>? _pendingInvitesSubscription;

  @override
  void onClose() {
    _usersSubscription?.cancel();
    _onlineUsersSubscription?.cancel();
    _pendingInvitesSubscription?.cancel();
    super.onClose();
  }

  Future<void> loadUserCounts() async {
    try {
      final counts = await _service.getUserCounts();
      totalUsers.value = counts['total'] ?? 0;
      adminUsers.value = counts['admin'] ?? 0;
      normalUsers.value = counts['normal'] ?? 0;
    } catch (e) {
      print('Error loading user counts: $e');
    }
  }

  void _listenToUsers() {
    isLoading.value = true;
    _usersSubscription?.cancel();
    
    // Check if we are in 'online' filter mode
    if (selectedFilter.value == 'online') {
      _usersSubscription = _service.usersStream(
        searchQuery: searchQuery.value.isEmpty ? null : searchQuery.value,
        userType: null, // Get all types, filter later
      ).listen((allUsers) {
        final onlineIds = onlineUsers.map((u) => u['id'] as String).toSet();
        users.value = allUsers.where((user) {
          final userId = user['id'] as String?;
          return userId != null && onlineIds.contains(userId);
        }).toList();
        isLoading.value = false;
        currentPage.value = 0;
      }, onError: (e) {
        print('Error in users stream: $e');
        isLoading.value = false;
      });
    } else {
      _usersSubscription = _service.usersStream(
        searchQuery: searchQuery.value.isEmpty ? null : searchQuery.value,
        userType: selectedFilter.value == 'all' ? null : selectedFilter.value,
      ).listen((userList) {
        users.value = userList;
        isLoading.value = false;
        // Don't reset page if it's a real-time update, 
        // but search/filter changes usually reset.
        // We'll reset only if searching.
      }, onError: (e) {
        print('Error in users stream: $e');
        isLoading.value = false;
      });
    }
  }

  // Backwards compatibility or manual refresh
  Future<void> loadUsers() async {
    _listenToUsers();
  }

  void _listenToOnlineUsers() {
    _onlineUsersSubscription?.cancel();
    _onlineUsersSubscription = _service.onlineUsersStream().listen(
      (onlineList) {
        onlineUsers.value = onlineList;
      },
      onError: (error) {
        print('Error listening to online users: $error');
      },
    );
  }


  void _listenToPendingInvites() {
    isLoadingInvites.value = true;
    _pendingInvitesSubscription?.cancel();
    
    _pendingInvitesSubscription = _inviteService.pendingInvitesStream().listen(
      (invites) {
        pendingInvites.value = invites;
        isLoadingInvites.value = false;
      },
      onError: (error) {
        print('Error listening to pending invites: $error');
        isLoadingInvites.value = false;
      },
    );
  }

  /// Manually refresh all relevant admin data
  Future<void> refreshData() async {
    await loadUserCounts();
    _listenToUsers();
    _listenToOnlineUsers();
    _listenToPendingInvites();
  }

  Future<void> cancelAdminInvite(AdminInvite invite) async {
    try {
      await _inviteService.cancelInvite(invite.token);
      ToastService.showSuccess('Invitation to ${invite.email} cancelled.');
    } catch (e) {
      print('Error cancelling invite: $e');
      ToastService.showError('Failed to cancel invitation: $e');
    }
  }

  void search(String query) {
    searchQuery.value = query;
    currentPage.value = 0;
    _listenToUsers();
  }



  void setFilter(String filter) {
    selectedFilter.value = filter;
    currentPage.value = 0;
    _listenToUsers();
  }

  Future<void> deleteUser(Map<String, dynamic> user) async {
    final userId = user['id'] as String?;
    if (userId == null) return;
    final isAdminUser = user['isAdmin'] == true;
    try {
      await _service.deleteUser(userId: userId, isAdmin: isAdminUser);
      ToastService.showSuccess('User removed successfully');
      // No need to loadUsers() anymore as stream handles it live!
      await loadUserCounts();
    } catch (e) {
      ToastService.showError('Failed to remove user: $e');
    }
  }

  List<Map<String, dynamic>> get pagedUsers {
    final start = currentPage.value * pageSize;
    final end = min(start + pageSize, users.length);
    if (users.isEmpty) {
      return [];
    }
    return users.sublist(start, end);
  }

  bool get hasNextPage => (currentPage.value + 1) * pageSize < users.length;
  bool get hasPreviousPage => currentPage.value > 0;

  int get pageStart => users.isEmpty ? 0 : currentPage.value * pageSize + 1;

  int get pageEnd =>
      users.isEmpty ? 0 : min(users.length, (currentPage.value + 1) * pageSize);

  void goToNextPage() {
    if (hasNextPage) {
      currentPage.value++;
    }
  }

  void goToPreviousPage() {
    if (hasPreviousPage) {
      currentPage.value--;
    }
  }

  Future<bool> inviteAdmin(String email, String role) async {
    final authService = Get.find<AdminAuthService>();

    if (!authService.hasRole('super_admin')) {
      ToastService.showError('Only super admins can send admin invites.');
      return false;
    }

    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty) {
      ToastService.showError('Please enter an email.');
      return false;
    }

    try {
      isInviting.value = true;
      final baseUrl = _buildInviteBaseUrl();
      await _inviteService.createInvite(
        email: trimmedEmail,
        role: role,
        baseUrl: baseUrl,
      );
      ToastService.showSuccess('Invitation sent to $trimmedEmail');
      return true;
    } catch (e) {
      print('Error inviting admin: $e');
      AdminErrorHandler.handleError(e, context: 'send invite');
      return false;
    } finally {
      isInviting.value = false;
    }
  }

  String? _buildInviteBaseUrl() {
    if (!kIsWeb) return null;
    final uri = Uri.base;
    if (uri.scheme.isEmpty) return null;
    final host = uri.hasPort ? '${uri.host}:${uri.port}' : uri.host;
    if (host.isEmpty) return null;
    return '${uri.scheme}://$host${AppRoutes.adminRegister}';
  }

  String? _buildLoginBaseUrl() {
    if (!kIsWeb) return null;
    final uri = Uri.base;
    if (uri.scheme.isEmpty) return null;
    final host = uri.hasPort ? '${uri.host}:${uri.port}' : uri.host;
    if (host.isEmpty) return null;
    return '${uri.scheme}://$host${AppRoutes.adminLogin}';
  }

  Future<bool> suspendUser(Map<String, dynamic> user, String reason) async {
    final userId = user['id'] as String?;
    if (userId == null) return false;
    try {
      final success = await _service.suspendUser(userId, reason);
      if (success) {
        ToastService.showSuccess('User suspended successfully');
        final idx = users.indexWhere((u) => u['id'] == userId);
        if (idx != -1) {
          users[idx] = {
            ...users[idx],
            'isSuspended': true,
            'isBanned': false,
          };
        }
      } else {
        ToastService.showError('Failed to suspend user');
      }
      return success;
    } catch (e) {
      ToastService.showError('Error suspending user: $e');
      return false;
    }
  }

  Future<bool> banUser(Map<String, dynamic> user, String reason) async {
    final userId = user['id'] as String?;
    if (userId == null) return false;
    try {
      final success = await _service.banUser(userId, reason);
      if (success) {
        ToastService.showSuccess('User blocked successfully');
        final idx = users.indexWhere((u) => u['id'] == userId);
        if (idx != -1) {
          users[idx] = {
            ...users[idx],
            'isBanned': true,
            'isSuspended': false,
          };
        }
      } else {
        ToastService.showError('Failed to block user');
      }
      return success;
    } catch (e) {
      ToastService.showError('Error blocking user: $e');
      return false;
    }
  }

  Future<bool> createAdminUser({
    required String email,
    required String password,
    String? displayName,
    String role = 'admin',
  }) async {
    final authService = Get.find<AdminAuthService>();

    if (!authService.hasRole('super_admin')) {
      ToastService.showError('Only super admins can create admin users.');
      return false;
    }

    final trimmedEmail = email.trim().toLowerCase();
    if (trimmedEmail.isEmpty) {
      ToastService.showError('Please enter an email.');
      return false;
    }

    if (password.length < 6) {
      ToastService.showError('Password must be at least 6 characters long.');
      return false;
    }

    try {
      isCreatingAdmin.value = true;

      final emailExists = await _service.checkEmailExists(trimmedEmail);
      if (emailExists) {
        ToastService.showError(
          'An account with this email already exists.',
        );
        return false;
      }

      final callable = FirebaseFunctions.instance.httpsCallable(
        'createAdminUser',
      );
      final baseUrl = _buildLoginBaseUrl();

      final result = await callable.call({
        'email': trimmedEmail,
        'password': password,
        'displayName': displayName?.trim() ?? '',
        'role': role,
        if (baseUrl != null) 'baseUrl': baseUrl,
      });

      final data = result.data as Map<String, dynamic>?;
      if (data != null && data['ok'] == true) {
        ToastService.showSuccess('Admin user created successfully');
        await loadUsers();
        await loadUserCounts();
        return true;
      } else {
        ToastService.showError(
          'Failed to create admin user. Please try again.',
        );
        return false;
      }
    } catch (e) {
      print('Error creating admin user: $e');
      AdminErrorHandler.handleError(e, context: 'create admin user');
      return false;
    } finally {
      isCreatingAdmin.value = false;
    }
  }
  Future<void> exportUsers(String filter) async {
    try {
      isLoading.value = true;
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        ToastService.showError('Session expired. Please log in again.');
        return;
      }

      // 1. Pre-verification check
      // This ensures the session is valid and backend is ready without navigating away
      final timezoneOffset = DateTime.now().timeZoneOffset.inMinutes;
      final apiService = Get.find<AdminApiService>();
      final checkResult = await apiService.get('/api/admin/users/export?filter=$filter&checkOnly=true&timezoneOffset=$timezoneOffset');

      if (checkResult['success'] != true) {
        // Error is likely already handled by AdminApiService.toast, but we stop here
        return;
      }

      // 2. Trigger actual browser download
      final token = await user.getIdToken();
      final baseUrl = NetworkConfig.backendUrl;
      final exportUrl = '$baseUrl/api/admin/users/export?filter=$filter&token=$token&timezoneOffset=$timezoneOffset';

      if (kIsWeb) {
        // Direct browser streaming download
        final anchor = html.AnchorElement(href: exportUrl)
          ..setAttribute("download", "users_export_${filter}.xlsx")
          ..click();
        
        ToastService.showSuccess('Export started successfully.');
      } else {
        ToastService.showInfo('Exporting is currently optimized for Web.');
      }
    } catch (e) {
      print('Error exporting users: $e');
      // AdminApiService usually handles standard HTTP errors, but we catch others here
      if (!e.toString().contains('timed out')) {
        ToastService.showError('Failed to start export');
      }
    } finally {
      isLoading.value = false;
    }
  }
}

