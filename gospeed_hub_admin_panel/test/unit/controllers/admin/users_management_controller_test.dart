import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:gospeed_hub_admin_panel/models/admin/admin_invite_model.dart';
import 'package:gospeed_hub_admin_panel/controllers/admin/users_management_controller.dart';
import 'package:gospeed_hub_admin_panel/services/admin/admin_invite_service.dart';
import 'package:gospeed_hub_admin_panel/services/admin/users_admin_service.dart';

class TestAdminInviteService extends GetxService implements AdminInviteService {
  List<AdminInvite> streamData = [];
  bool cancelCalled = false;
  String? cancelTokenStr;

  @override
  Stream<List<AdminInvite>> pendingInvitesStream({bool useOrderBy = true}) => Stream.value(streamData);

  @override
  Future<void> cancelInvite(String token) async {
    cancelCalled = true;
    cancelTokenStr = token;
  }
  
  // Unused by this test but required by interface
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class TestUsersAdminService extends GetxService implements UsersAdminService {
  @override
  Future<Map<String, int>> getUserCounts() async => {'total': 0, 'admin': 0, 'normal': 0};

  @override
  Future<List<Map<String, dynamic>>> getUsers({
    String? searchQuery, 
    String? userType,
    int limit = 50,
    DocumentSnapshot? startAfter,
  }) async => [];

  @override
  Stream<List<Map<String, dynamic>>> onlineUsersStream() => const Stream.empty();

  @override
  Stream<List<Map<String, dynamic>>> usersStream({String? searchQuery, String? userType}) => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late UsersManagementController controller;
  late TestAdminInviteService testInviteService;
  late TestUsersAdminService testUsersAdminService;

  setUp(() {
    Get.reset();
    
    testInviteService = TestAdminInviteService();
    testUsersAdminService = TestUsersAdminService();
    
    Get.put<UsersAdminService>(testUsersAdminService);
    Get.put<AdminInviteService>(testInviteService);
    
    controller = UsersManagementController();
    Get.put(controller);
  });

  group('UsersManagementController - Pending Invites', () {
    test('Initializes with empty pending invites', () {
      expect(controller.pendingInvites.isEmpty, true);
    });

    test('Loads pending invites from stream', () async {
      final invite1 = AdminInvite(
        token: 'token1', email: 'test1@test.com', role: 'admin', 
        used: false, createdAt: DateTime.now()
      );
      
      // Update stream data
      testInviteService.streamData = [invite1];
          
      // Re-init controller
      Get.delete<UsersManagementController>();
      final newController = UsersManagementController();
      Get.put(newController);
      
      await Future.delayed(const Duration(milliseconds: 100));
      
      expect(newController.pendingInvites.length, 1);
      expect(newController.pendingInvites.first.token, 'token1');
    });

    test('cancelAdminInvite calls service cancel method', () async {
      final invite = AdminInvite(
        token: 'my_cancel_token', email: 'cancel@test.com', role: 'admin', 
        used: false, createdAt: DateTime.now()
      );

      await controller.cancelAdminInvite(invite);

      expect(testInviteService.cancelCalled, true);
      expect(testInviteService.cancelTokenStr, 'my_cancel_token');
    });
  });
}
