import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../../services/admin/users_admin_service.dart';
import '../../services/admin/admin_invite_service.dart';
import '../../services/admin/admin_services_init.dart';
import '../../services/admin/admin_error_handler.dart';
import '../../services/toast_service.dart';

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
    loadUsers();
    _listenToOnlineUsers();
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

  StreamSubscription<List<Map<String, dynamic>>>? _onlineUsersSubscription;

  @override
  void onClose() {
    _onlineUsersSubscription?.cancel();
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

  Future<void> loadUsers() async {
    try {
      isLoading.value = true;
      List<Map<String, dynamic>> usersList;

      if (selectedFilter.value == 'online') {
        // Filter to show only online users
        final allUsers = await _service.getUsers(
          searchQuery: searchQuery.value.isEmpty ? null : searchQuery.value,
          userType: null, // Get all users first
        );
        final onlineIds = onlineUsers.map((u) => u['id'] as String).toSet();
        usersList = allUsers.where((user) {
          final userId = user['id'] as String?;
          return userId != null && onlineIds.contains(userId);
        }).toList();
      } else {
        usersList = await _service.getUsers(
          searchQuery: searchQuery.value.isEmpty ? null : searchQuery.value,
          userType: selectedFilter.value == 'all' ? null : selectedFilter.value,
        );
      }

      users.value = usersList;
      currentPage.value = 0;
    } catch (e) {
      print('Error loading users: $e');
      ToastService.showError('Failed to load users');
    } finally {
      isLoading.value = false;
    }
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

  void search(String query) {
    searchQuery.value = query;
    // Load in background without showing loading indicator
    _loadUsersInBackground();
  }

  /// Load users in background without showing loading indicator
  Future<void> _loadUsersInBackground() async {
    try {
      // Don't set isLoading - load silently in background
      List<Map<String, dynamic>> usersList;

      if (selectedFilter.value == 'online') {
        // Filter to show only online users
        final allUsers = await _service.getUsers(
          searchQuery: searchQuery.value.isEmpty ? null : searchQuery.value,
          userType: null, // Get all users first
        );
        final onlineIds = onlineUsers.map((u) => u['id'] as String).toSet();
        usersList = allUsers.where((user) {
          final userId = user['id'] as String?;
          return userId != null && onlineIds.contains(userId);
        }).toList();
      } else {
        usersList = await _service.getUsers(
          searchQuery: searchQuery.value.isEmpty ? null : searchQuery.value,
          userType: selectedFilter.value == 'all' ? null : selectedFilter.value,
        );
      }

      users.value = usersList;
      currentPage.value = 0;
    } catch (e) {
      print('Error loading users in background: $e');
      // Don't show error toast for background loading to avoid interrupting user
    }
  }

  void setFilter(String filter) {
    selectedFilter.value = filter;
    loadUsers();
  }

  Future<void> deleteUser(Map<String, dynamic> user) async {
    final userId = user['id'] as String?;
    if (userId == null) return;
    final isAdminUser = user['isAdmin'] == true;
    try {
      await _service.deleteUser(userId: userId, isAdmin: isAdminUser);
      ToastService.showSuccess('User removed successfully');
      await loadUsers();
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
    final authService = getAdminAuthService();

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
    return '${uri.scheme}://$host/#/admin/register';
  }

  String? _buildLoginBaseUrl() {
    if (!kIsWeb) return null;
    final uri = Uri.base;
    if (uri.scheme.isEmpty) return null;
    final host = uri.hasPort ? '${uri.host}:${uri.port}' : uri.host;
    if (host.isEmpty) return null;
    return '${uri.scheme}://$host/#/admin/login';
  }

  Future<bool> createAdminUser({
    required String email,
    required String password,
    String? displayName,
    String role = 'admin',
  }) async {
    final authService = getAdminAuthService();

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
}
