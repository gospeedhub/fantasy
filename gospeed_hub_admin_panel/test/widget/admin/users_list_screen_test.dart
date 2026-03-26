import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:rxdart/rxdart.dart';
import 'package:gospeed_hub_admin_panel/models/admin/admin_invite_model.dart';
import 'package:gospeed_hub_admin_panel/controllers/admin/users_management_controller.dart';
import 'package:gospeed_hub_admin_panel/services/admin/admin_invite_service.dart';
import 'package:gospeed_hub_admin_panel/services/admin/users_admin_service.dart';
import 'package:gospeed_hub_admin_panel/services/admin/admin_auth_service.dart';
import 'package:gospeed_hub_admin_panel/screens/admin/users/users_list_screen.dart';

// Test Doubles
class FakeAdminAuthService extends GetxService implements AdminAuthService {
  final RxString adminDocumentId = 'admin1'.obs;
  @override
  bool hasRole(String role) => true; // Super admin
  @override
  bool hasPermission(String permission) => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeUsersAdminService extends GetxService implements UsersAdminService {
  @override
  Future<Map<String, int>> getUserCounts() async => {'total': 0, 'admin': 0, 'normal': 0};
  @override
  Future<List<Map<String, dynamic>>> getUsers({String? searchQuery, String? userType, int limit = 50, dynamic startAfter}) async => [];
  @override
  Stream<List<Map<String, dynamic>>> onlineUsersStream() => Stream.value([]);
  @override
  Stream<List<Map<String, dynamic>>> usersStream({String? searchQuery, String? userType}) => Stream.value([]);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeAdminInviteService extends GetxService implements AdminInviteService {
  final _subject = BehaviorSubject<List<AdminInvite>>.seeded([]);
  
  void emit(List<AdminInvite> invites) {
    _subject.add(invites);
  }

  @override
  Stream<List<AdminInvite>> pendingInvitesStream() => _subject.stream;
  @override
  Future<void> cancelInvite(String token) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

extension StartWithExtension<T> on Stream<T> {
  Stream<T> startWith(T value) async* {
    yield value;
    yield* this;
  }
}

void main() {
  setUp(() {
    Get.reset();
    Get.put<AdminAuthService>(FakeAdminAuthService(), permanent: true);
    Get.put<UsersAdminService>(FakeUsersAdminService(), permanent: true);
    Get.put<AdminInviteService>(FakeAdminInviteService(), permanent: true);
  });

  Widget createWidgetUnderTest() {
    return const GetMaterialApp(
      home: Scaffold(
        body: UsersListScreen(),
      ),
    );
  }

  testWidgets('Renders UsersListScreen with pending invites', (WidgetTester tester) async {
    // Set a larger screen size to avoid overflows
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    // Inject custom pending invites
    final inviteService = Get.find<AdminInviteService>() as FakeAdminInviteService;
    
    // We must pre-initialize the controller so it accepts our mock stream
    Get.put(UsersManagementController());

    inviteService.emit([
      AdminInvite(
        token: 'token123',
        email: 'pending_admin@example.com',
        role: 'admin',
        used: false,
        createdAt: DateTime.now(),
      )
    ]);

    await tester.pumpWidget(createWidgetUnderTest());
    await tester.pumpAndSettle();

    // Open the pending invites dialog
    await tester.tap(find.text('Pending Invites'));
    await tester.pump(); // Start opening
    await tester.pump(const Duration(milliseconds: 500)); // Wait for animation
    await tester.pumpAndSettle();

    // Verify the widget correctly displays the pending invite in the dialog
    expect(find.text('Pending Admin Invitations'), findsOneWidget);
    expect(find.text('pending_admin@example.com'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
  });
}
