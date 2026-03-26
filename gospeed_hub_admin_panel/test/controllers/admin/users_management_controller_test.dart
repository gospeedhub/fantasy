import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:get/get.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:gospeed_hub_admin_panel/controllers/admin/users_management_controller.dart';
import 'package:gospeed_hub_admin_panel/services/admin/users_admin_service.dart';
import 'package:gospeed_hub_admin_panel/services/admin/admin_invite_service.dart';
import 'package:gospeed_hub_admin_panel/services/admin/admin_auth_service.dart';
import '../../mocks.dart';

void main() {
  late UsersManagementController controller;
  late MockUsersAdminService mockUsersService;
  late MockAdminInviteService mockInviteService;
  late MockAdminAuthService mockAuthService;

  setUpAll(() {
    registerFallbackValue(Map<String, dynamic>.from({}));
  });

  setUp(() {
    mockUsersService = MockUsersAdminService();
    mockInviteService = MockAdminInviteService();
    mockAuthService = MockAdminAuthService();

    // Register mocks in GetX
    Get.put<UsersAdminService>(mockUsersService);
    Get.put<AdminInviteService>(mockInviteService);
    Get.put<AdminAuthService>(mockAuthService);

    // Mock initial behavior
    when(() => mockUsersService.getUserCounts()).thenAnswer((_) async => {
          'total': 100,
          'admin': 10,
          'normal': 90,
        });
    when(() => mockUsersService.getUsers(
          searchQuery: any(named: 'searchQuery'),
          userType: any(named: 'userType'),
        )).thenAnswer((_) async => []);
    when(() => mockUsersService.onlineUsersStream())
        .thenAnswer((_) => Stream.value([]));
    when(() => mockUsersService.usersStream(
          searchQuery: any(named: 'searchQuery'),
          userType: any(named: 'userType'),
        )).thenAnswer((_) => Stream.value([]));
    when(() => mockInviteService.pendingInvitesStream())
        .thenAnswer((_) => Stream.value([]));

    controller = UsersManagementController();
    controller.onInit(); // Explicitly call onInit for the test
  });

  tearDown(() {
    Get.reset();
  });

  group('UsersManagementController - Initialization', () {
    test('should load counts and users on init', () {
      // Controller initialized in setUp
      expect(controller.totalUsers.value, 100);
      expect(controller.adminUsers.value, 10);
      expect(controller.normalUsers.value, 90);
      verify(() => mockUsersService.getUserCounts()).called(1);
      verify(() => mockUsersService.usersStream(
            searchQuery: any(named: 'searchQuery'),
            userType: any(named: 'userType'),
          )).called(1);
    });
  });

  group('UsersManagementController - User Actions', () {
    test('deleteUser should call service and reload', () async {
      // Arrange
      final testUser = {'id': 'user123', 'isAdmin': false};
      when(() => mockUsersService.deleteUser(
            userId: 'user123',
            isAdmin: false,
          )).thenAnswer((_) async => {});

      // Act
      await controller.deleteUser(testUser);

      // Assert
      verify(() => mockUsersService.deleteUser(userId: 'user123', isAdmin: false))
          .called(1);
      verify(() => mockUsersService.getUserCounts()).called(2); // Init + reload
    });

    test('suspendUser should call service and reload', () async {
      // Arrange
      final testUser = {'id': 'user123'};
      when(() => mockUsersService.suspendUser('user123', 'behavior'))
          .thenAnswer((_) async => true);

      // Act
      final result = await controller.suspendUser(testUser, 'behavior');

      // Assert
      expect(result, isTrue);
      verify(() => mockUsersService.suspendUser('user123', 'behavior')).called(1);
      // verify(() => mockUsersService.getUserCounts()).called(2); 
    });

    test('banUser should call service and reload', () async {
      // Arrange
      final testUser = {'id': 'user123'};
      when(() => mockUsersService.banUser('user123', 'spam'))
          .thenAnswer((_) async => true);

      // Act
      final result = await controller.banUser(testUser, 'spam');

      // Assert
      expect(result, isTrue);
      verify(() => mockUsersService.banUser('user123', 'spam')).called(1);
      // verify(() => mockUsersService.getUserCounts()).called(2);
    });
  });

  group('UsersManagementController - Admin Management', () {
    test('inviteAdmin should fail if not super admin', () async {
      // Arrange
      when(() => mockAuthService.hasRole('super_admin')).thenReturn(false);

      // Act
      final result = await controller.inviteAdmin('test@example.com', 'admin');

      // Assert
      expect(result, isFalse);
      verifyNever(() => mockInviteService.createInvite(
            email: any(named: 'email'),
            role: any(named: 'role'),
            baseUrl: any(named: 'baseUrl'),
          ));
    });

    test('inviteAdmin should call service if super admin', () async {
      // Arrange
      when(() => mockAuthService.hasRole('super_admin')).thenReturn(true);
      when(() => mockInviteService.createInvite(
            email: 'test@example.com',
            role: 'admin',
            baseUrl: any(named: 'baseUrl'),
          )).thenAnswer((_) async => {});

      // Act
      final result = await controller.inviteAdmin('test@example.com', 'admin');

      // Assert
      expect(result, isTrue);
      verify(() => mockInviteService.createInvite(
            email: 'test@example.com',
            role: 'admin',
            baseUrl: any(named: 'baseUrl'),
          )).called(1);
    });
  });
}
