import 'package:mocktail/mocktail.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:get/get.dart';
import 'package:gospeed_hub_admin_panel/services/usage_logging_service.dart';
import 'package:gospeed_hub_admin_panel/services/admin/admin_presence_service.dart';
import 'package:gospeed_hub_admin_panel/services/admin/users_admin_service.dart';
import 'package:gospeed_hub_admin_panel/services/admin/admin_invite_service.dart';
import 'package:gospeed_hub_admin_panel/services/admin/admin_auth_service.dart';
import 'package:gospeed_hub_admin_panel/models/admin/admin_user_model.dart';

class MockFirebaseAuth extends Mock implements FirebaseAuth {}
class MockFirebaseFirestore extends Mock implements FirebaseFirestore {}
class MockFirebaseFunctions extends Mock implements FirebaseFunctions {}
class MockGoogleSignIn extends Mock implements GoogleSignIn {}
class MockHttpsCallable extends Mock implements HttpsCallable {}
class MockUser extends Mock implements User {}
class MockUserCredential extends Mock implements UserCredential {}
class MockGoogleSignInAccount extends Mock implements GoogleSignInAccount {}
class MockGoogleSignInAuthentication extends Mock implements GoogleSignInAuthentication {}
class MockAuthCredential extends Fake implements AuthCredential {}

class MockCollectionReference extends Mock implements CollectionReference<Map<String, dynamic>> {}
class MockDocumentReference extends Mock implements DocumentReference<Map<String, dynamic>> {}
class MockDocumentSnapshot extends Mock implements DocumentSnapshot<Map<String, dynamic>> {}
class MockQuerySnapshot extends Mock implements QuerySnapshot<Map<String, dynamic>> {}
class MockQueryDocumentSnapshot extends Mock implements QueryDocumentSnapshot<Map<String, dynamic>> {}
class MockQuery extends Mock implements Query<Map<String, dynamic>> {}
class MockAggregateQuery extends Mock implements AggregateQuery {}
class MockAggregateQuerySnapshot extends Mock implements AggregateQuerySnapshot {}

class MockUsageLoggingService extends GetxService with Mock implements UsageLoggingService {
  @override
  final onStart = InternalFinalCallback<void>();
  @override
  final onDelete = InternalFinalCallback<void>();
}

class MockAdminPresenceService extends GetxService with Mock implements AdminPresenceService {
  @override
  final onStart = InternalFinalCallback<void>();
  @override
  final onDelete = InternalFinalCallback<void>();
}

class MockUsersAdminService extends GetxService with Mock implements UsersAdminService {
  @override
  final onStart = InternalFinalCallback<void>();
  @override
  final onDelete = InternalFinalCallback<void>();
}

class MockAdminInviteService extends GetxService with Mock implements AdminInviteService {
  @override
  final onStart = InternalFinalCallback<void>();
  @override
  final onDelete = InternalFinalCallback<void>();
}

class MockAdminAuthService extends GetxService with Mock implements AdminAuthService {
  @override
  final currentAdmin = Rx<AdminUser?>(null);
  @override
  final isAdmin = false.obs;
  @override
  final isLoading = true.obs;
  @override
  final adminDocumentId = ''.obs;
  @override
  final isLoggingOut = false.obs;
  @override
  final isInitialized = false.obs;

  @override
  final onStart = InternalFinalCallback<void>();
  @override
  final onDelete = InternalFinalCallback<void>();
}

class FakeUser extends Fake implements User {
  @override
  final String uid;
  @override
  final String? email;
  @override
  final String? displayName;
  @override
  final String? photoURL;

  FakeUser({required this.uid, this.email, this.displayName, this.photoURL});
}
