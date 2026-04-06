// ignore_for_file: subtype_of_sealed_class
import 'package:mocktail/mocktail.dart';
import 'package:get_storage/get_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:carousel_slider/carousel_slider.dart';
import 'package:fantasy_league/services/usage_logging_service.dart';
import 'package:fantasy_league/services/fcm_service.dart';
import 'package:fantasy_league/services/notification_service.dart';
import 'package:fantasy_league/services/activity_tracking_service.dart';
import 'package:fantasy_league/services/session_tracking_service.dart';
import 'package:fantasy_league/services/presence_service.dart';
import 'package:fantasy_league/services/state_clear_service.dart';
import 'package:fantasy_league/services/direct_firestore_service.dart';
import 'package:fantasy_league/services/api_service.dart';
import 'package:fantasy_league/controllers/team_controller.dart';
import 'package:fantasy_league/controllers/home_controller.dart';
import 'package:fantasy_league/controllers/team_management_controller.dart';
import 'package:fantasy_league/controllers/referral_controller.dart';
import 'package:fantasy_league/services/auth_service.dart';
import 'package:fantasy_league/services/home_service.dart';
import 'package:fantasy_league/services/unified_points_service.dart';
import 'package:fantasy_league/controllers/points_controller.dart';
import 'package:fantasy_league/controllers/unified_points_controller.dart';
import 'package:fantasy_league/controllers/prediction_controller.dart';
import 'package:fantasy_league/controllers/fixtures_controller.dart';
import 'package:fantasy_league/controllers/league_table_controller.dart';
import 'package:fantasy_league/controllers/weekly_performance_controller.dart';
import 'package:fantasy_league/models/prediction_model.dart';
import 'package:fantasy_league/models/unified_points_model.dart';

import 'package:get/get.dart';

import 'package:fantasy_league/services/toast_service.dart';
import 'package:fantasy_league/services/deep_link_service.dart';

// We don't need GetxMock abstract class if we use the mixin pattern

class MockFirebaseAuth extends Mock implements FirebaseAuth {}
class MockFirebaseFunctions extends Mock implements FirebaseFunctions {}
class MockGoogleSignIn extends Mock implements GoogleSignIn {}
class MockHttpsCallable extends Mock implements HttpsCallable {}
class MockUser extends Mock implements User {}

// Stable FakeUser for identity testing
class FakeUser extends Fake implements User {
  @override
  final String uid;
  @override
  final String? email;
  @override
  final String? displayName;

  FakeUser({required this.uid, this.email, this.displayName});
}

class MockUserCredential extends Mock implements UserCredential {}
class MockGoogleSignInAccount extends Mock implements GoogleSignInAccount {}
class MockGoogleSignInAuthentication extends Mock implements GoogleSignInAuthentication {}
class MockHttpClient extends Mock implements http.Client {}
class MockAuthCredential extends Fake implements AuthCredential {}
class MockUsageLoggingService extends GetxService with Mock implements UsageLoggingService {
  @override
  final onStart = InternalFinalCallback<void>();
  @override
  final onDelete = InternalFinalCallback<void>();
}
class FakeInternalFinalCallback extends InternalFinalCallback<void> {
  FakeInternalFinalCallback() : super(callback: () {});
}

class MockSessionTrackingService extends GetxService with Mock implements SessionTrackingService {
  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}
class MockStateClearService extends GetxService with Mock implements StateClearService {
  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}
class MockPresenceService extends GetxService with Mock implements PresenceService {
  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}
class MockFCMService extends GetxService with Mock implements FCMService {
  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}
class MockNotificationService extends GetxService with Mock implements NotificationService {
  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}
class MockActivityTrackingService extends GetxController with Mock implements ActivityTrackingService {
  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}
class MockToastService extends GetxService with Mock implements ToastService {
  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}
class MockDirectFirestoreService extends GetxService with Mock implements DirectFirestoreService {
  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}
class MockTeamController extends GetxController with Mock implements TeamController {
  @override
  final isTeamDataLoading = false.obs;
  @override
  final hasTeam = false.obs;
  @override
  final hasDraftTeam = false.obs;
  @override
  final isViewMode = false.obs;
  @override
  final draftTeamInfo = Rx<Map<String, dynamic>?>(null);

  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}
class MockHomeController extends GetxController with Mock implements HomeController {
  @override
  RxBool isPointsLoading = true.obs;
  @override
  RxBool isRankLoading = false.obs;
  @override
  RxBool isFixturesLoading = false.obs;
  @override
  RxBool isTeamLoading = true.obs;
  @override
  RxBool isWeekLoading = false.obs;
  @override
  RxString cachedUserPoints = '--'.obs;
  @override
  RxString cachedUserRank = '--'.obs;
  @override
  RxString cachedUserSeasonRank = '--'.obs;
  @override
  RxString cachedCurrentWeek = ''.obs;
  @override
  RxMap<String, dynamic> cachedTeamConfig = <String, dynamic>{}.obs;

  @override
  String get userDisplayName => 'John';

  @override
  Future<void> refreshAllData() async {}

  @override
  CarouselSliderController get carouselController => CarouselSliderController();

  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}
class MockTeamManagementController extends GetxController with Mock implements TeamManagementController {
  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}
class MockReferralController extends GetxController with Mock implements ReferralController {
  @override
  final isValidatingCode = false.obs;
  @override
  final codeValidationResult = Rx<Map<String, dynamic>?>(null);
  @override
  final isLoading = false.obs;

  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}
class MockAuthService extends GetxController with Mock implements AuthService {
  @override
  final user = Rx<User?>(null);
  @override
  final isAdmin = false.obs;
  @override
  final isLoading = false.obs;
  @override
  final inviteLink = ''.obs;
  @override
  final isLoggingOut = false.obs;
  @override
  final firestoreUserGate = FirestoreUserGate.loggedOut().obs;

  @override
  User? get currentUser => user.value;

  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}

class MockDeepLinkService extends GetxController with Mock implements DeepLinkService {
  @override
  final pendingInviteCode = RxnString(null);

  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}
class MockGetStorage extends Mock implements GetStorage {}
class MockApiService extends Mock implements ApiService {}
class MockHomeService extends GetxService with Mock implements HomeService {

  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}
class MockUnifiedPointsService extends GetxService with Mock implements UnifiedPointsService {
  @override
  Rx<UnifiedUserPoints?> currentUserPoints = Rx<UnifiedUserPoints?>(null);
  @override
  RxList<SeasonalRanking> seasonalRankings = <SeasonalRanking>[].obs;
  @override
  RxList<GameweekRanking> gameweekRankings = <GameweekRanking>[].obs;
  @override
  RxList<UnifiedPointsTransaction> userTransactions = <UnifiedPointsTransaction>[].obs;
  @override
  RxBool isLoading = true.obs;
  @override
  RxString errorMessage = ''.obs;
  @override
  RxInt currentGameweek = 1.obs;
  @override
  RxString currentSeason = '2025/26'.obs;
  @override
  RxBool isConnected = true.obs;
  @override
  RxString lastUpdateTime = ''.obs;
  @override
  RxInt totalUpdates = 0.obs;

  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();

  @override
  Future<void> fetchGameweekConfigDirectly();
  @override
  Future<void> refreshData();
  @override
  Future<void> forceRefreshData();
  @override
  Future<void> loadGameweekRankings(int gameweek, {String? season});
}
class MockUnifiedPointsController extends GetxController with Mock implements UnifiedPointsController {
  @override
  RxBool isInitialized = false.obs;
  @override
  RxString statusMessage = ''.obs;

  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();

  @override
  Future<void> refreshData();
}
class MockFixturesController extends GetxController with Mock implements FixturesController {
  @override
  final upcomingFixtures = <Map<String, dynamic>>[].obs;
  @override
  final isLoading = false.obs;
  @override
  final errorMessage = ''.obs;
  @override
  final currentGameweek = 1.obs;

  @override
  Future<void> loadUpcomingFixtures({int limit = 3});

  @override
  Future<void> loadAllUpcomingFixtures();

  @override
  Future<void> refreshFixtures();

  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}

class MockPointsController extends GetxController with Mock implements PointsController {
  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}

class MockPredictionController extends GetxController with Mock implements PredictionController {
  @override
  final isLoading = false.obs;
  @override
  final isCreatingPrediction = false.obs;
  @override
  final teams = <Map<String, dynamic>>[].obs;
  @override
  final fixturesWithStatus = <Map<String, dynamic>>[].obs;
  @override
  final liveMatches = <Map<String, dynamic>>[].obs;
  @override
  final isLiveMode = false.obs;
  @override
  final selectedGameweek = ''.obs;
  @override
  final currentSeasonPrediction = Rx<SeasonWinnerPrediction?>(null);
  @override
  final seasonPredictions = <SeasonWinnerPrediction>[].obs;
  @override
  final weeklyPredictions = <WeeklyMatchPrediction>[].obs;
  @override
  final upcomingMatches = <Map<String, dynamic>>[].obs;
  @override
  final countdowns = <String, Duration>{}.obs;
  @override
  final filteredMatchesForPrediction = <Map<String, dynamic>>[].obs;
  @override
  final predictionStats = Rx<PredictionStats?>(null);
  @override
  final predictionLeaderboard = <PredictionStats>[].obs;
  @override
  final errorMessage = ''.obs;

  @override
  bool isPredictionWindowOpen() => true;
  @override
  Duration getTimeUntilPredictionWindowOpens() => const Duration(hours: 1);
  @override
  String formatCountdown(Duration duration) => '1h';
  @override
  Future<void> getUpcomingMatchesForPrediction({
    int? limit,
    bool forceRefresh = false,
    bool filterWithin24Hours = false,
    bool silent = false,
  });

  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}

class MockLeagueTableController extends GetxController with Mock implements LeagueTableController {
  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}

class MockWeeklyPerformanceController extends GetxController with Mock implements WeeklyPerformanceController {
  @override
  final onStart = FakeInternalFinalCallback();
  @override
  final onDelete = FakeInternalFinalCallback();
}

class MockFirebaseFirestore extends Mock implements FirebaseFirestore {}
class MockCollectionReference extends Mock implements CollectionReference<Map<String, dynamic>> {}
class MockDocumentReference extends Mock implements DocumentReference<Map<String, dynamic>> {}
class MockDocumentSnapshot extends Mock implements DocumentSnapshot<Map<String, dynamic>> {}
class MockQuerySnapshot extends Mock implements QuerySnapshot<Map<String, dynamic>> {}
class MockQueryDocumentSnapshot extends Mock implements QueryDocumentSnapshot<Map<String, dynamic>> {}
