import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:mocktail/mocktail.dart';
import 'package:fantasy_league/controllers/home_controller.dart';
import 'package:fantasy_league/services/auth_service.dart';
import 'package:fantasy_league/services/home_service.dart';
import 'package:fantasy_league/services/activity_tracking_service.dart';
import 'package:fantasy_league/services/toast_service.dart';
import 'package:fantasy_league/services/unified_points_service.dart';
import 'package:fantasy_league/controllers/unified_points_controller.dart';
import 'package:fantasy_league/controllers/fixtures_controller.dart';
import 'package:fantasy_league/models/unified_points_model.dart';
import '../../mocks.dart';

void main() {
  late HomeController controller;
  late MockAuthService mockAuth;
  late MockHomeService mockHomeService;
  late MockActivityTrackingService mockActivity;
  late MockToastService mockToast;
  late MockUnifiedPointsService mockUnifiedPoints;
  late MockUnifiedPointsController mockUnifiedPointsController;
  late MockFixturesController mockFixturesController;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const MethodChannel pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (MethodCall methodCall) async {
      return '.'; 
    });
    
    // Initialize GetStorage for testing
    await GetStorage.init();
  });

  setUp(() {
    mockAuth = MockAuthService();
    mockHomeService = MockHomeService();
    mockActivity = MockActivityTrackingService();
    mockToast = MockToastService();
    mockUnifiedPoints = MockUnifiedPointsService();
    mockUnifiedPointsController = MockUnifiedPointsController();
    mockFixturesController = MockFixturesController();

    // Create stable Rx instances to avoid workers listening to old instances
    final pointsRx = Rx<UnifiedUserPoints?>(null);
    final rankingsRx = RxList<SeasonalRanking>([]);
    final gwRankingsRx = RxList<GameweekRanking>([]);
    final transactionsRx = RxList<UnifiedPointsTransaction>([]);
    final isLoadingRx = false.obs;
    final isConnectedRx = true.obs;
    final errorMessageRx = ''.obs;
    final gwRx = 1.obs;
    final seasonRx = '2025/26'.obs;

    mockUnifiedPoints.currentUserPoints = pointsRx;
    mockUnifiedPoints.seasonalRankings = rankingsRx;
    mockUnifiedPoints.gameweekRankings = gwRankingsRx;
    mockUnifiedPoints.userTransactions = transactionsRx;
    mockUnifiedPoints.isLoading = isLoadingRx;
    mockUnifiedPoints.isConnected = isConnectedRx;
    mockUnifiedPoints.errorMessage = errorMessageRx;
    mockUnifiedPoints.currentGameweek = gwRx;
    mockUnifiedPoints.currentSeason = seasonRx;
    mockUnifiedPoints.lastUpdateTime = ''.obs;
    mockUnifiedPoints.totalUpdates = 0.obs;

    when(() => mockUnifiedPoints.rank).thenReturn(0);
    when(() => mockUnifiedPoints.getGameweekRank(any())).thenReturn(0);

    // Stub UnifiedPointsController
    when(() => mockUnifiedPointsController.hasUserPoints).thenReturn(false);
    mockUnifiedPointsController.isInitialized = true.obs;
    mockUnifiedPointsController.statusMessage = ''.obs;
    when(() => mockUnifiedPointsController.isLoading).thenReturn(false);

    // Stub Methods
    when(() => mockUnifiedPoints.forceRefreshData()).thenAnswer((_) async {});
    when(() => mockFixturesController.loadUpcomingFixtures(limit: any(named: 'limit')))
        .thenAnswer((_) async {});

    // Register all dependencies in GetX
    Get.put<AuthService>(mockAuth);
    Get.put<HomeService>(mockHomeService);
    Get.put<ActivityTrackingService>(mockActivity);
    Get.put<ToastService>(mockToast);
    Get.put<UnifiedPointsService>(mockUnifiedPoints);
    
    Get.put<UnifiedPointsController>(mockUnifiedPointsController);
    Get.put<FixturesController>(mockFixturesController);

    // Mock generic responses
    when(() => mockHomeService.getWelcomeCardsData()).thenReturn([]);
    when(() => mockHomeService.getLeagueShortcutsData()).thenReturn([]);
    when(() => mockHomeService.getQuickActionsData()).thenReturn([]);
    when(() => mockHomeService.getTeamCardConfig()).thenReturn({});
    
    controller = Get.put(HomeController());
  });

  tearDown(() async {
    // Clear storage and GetX state after each test
    await GetStorage().erase();
    Get.reset();
  });

  FakeUser _createFakeUser() {
    return FakeUser(
      uid: 'test_user_global',
      email: 'test@example.com',
      displayName: 'Test User',
    );
  }

  group('HomeController Initialization', () {
    test('test_should_start_in_loading_state_when_initialized', () {
      expect(controller.isPointsLoading.value, isTrue);
      expect(controller.cachedUserPoints.value, '--');
    });

    test('test_should_clear_data_when_clearAllCachedData_called', () {
      controller.cachedUserPoints.value = '100';
      
      controller.clearAllCachedData();

      expect(controller.cachedUserPoints.value, '0');
      expect(controller.isPointsLoading.value, isTrue);
    });
  });

  group('HomeController Authentication Resilience', () {
    test('test_should_skip_data_load_when_user_is_not_authenticated', () async {
      mockAuth.user.value = null; // Triggers clearAllCachedData internally

      await controller.refreshDataOnLogin();

      // After user logs out (or is null), clearAllCachedData sets points to '0'
      expect(controller.cachedUserPoints.value, '0');
    });

    test('test_should_set_fallbacks_when_refresh_fails', () async {
      final fakeUser = _createFakeUser();
      
      // Trigger user login and wait for re-initialization to stabilize
      mockAuth.user.value = fakeUser; 
      await Future.delayed(const Duration(milliseconds: 100));

      // Set initial wrong values to ensure fallback is actively tested
      controller.cachedUserPoints.value = '9999';
      controller.cachedUserRank.value = 'Top 1';

      // Force an error in the forceRefreshData call
      when(() => mockUnifiedPoints.forceRefreshData()).thenThrow(Exception('Sync Error'));

      await controller.refreshDataOnLogin();

      // Verify that the fallback values from catch block are set to defaults
      expect(controller.cachedUserPoints.value, '0');
      expect(controller.cachedUserRank.value, 'Pending');
    });
  });

  group('HomeController Data Logic', () {
    test('test_should_update_points_from_unified_service_on_refresh', () async {
      final fakeUser = _createFakeUser();
      mockAuth.user.value = fakeUser;
      
      // Allow re-initialization (which clears cache) to settle
      await Future.delayed(const Duration(milliseconds: 100));
      
      // Set initial "wrong" state
      controller.cachedUserPoints.value = '999';

      // Setup fresh data in mocked service
      final freshPoints = UnifiedUserPoints(
        userId: 'test_user_global',
        totalPoints: 50,
        rank: 10,
        percentile: 5.0,
        breakdown: PointsBreakdown(),
        gameweekBreakdown: {},
        lastUpdated: DateTime.now(),
        rankingUpdatedAt: DateTime.now(),
        version: 1,
      );
      
      // Verification: When forceRefreshData is called, it should update the EXISTING pointsRx
      when(() => mockUnifiedPoints.forceRefreshData()).thenAnswer((_) async {
        mockUnifiedPoints.currentUserPoints.value = freshPoints;
      });

      await controller.refreshDataOnLogin();
      
      // Verify the trigger - This is the high-rigor "Contract of Intent" check
      verify(() => mockUnifiedPoints.forceRefreshData()).called(1);
      
      // Verify that the '999' was overridden by '50'
      expect(controller.cachedUserPoints.value, '50');
    });

    test('test_should_update_team_config_from_home_service_on_refresh', () async {
      final fakeUser = _createFakeUser();
      mockAuth.user.value = fakeUser;
      
      // Set initial "wrong" state
      controller.cachedTeamConfig.value = {'id': 'wrong_id'};

      // Setup fresh data in mocked service
      final freshConfig = {'id': 'correct_id', 'name': 'My Team'};
      when(() => mockHomeService.getTeamCardConfig()).thenReturn(freshConfig);

      await controller.refreshAllData();

      // Verify that the 'wrong_id' was overridden by 'correct_id'
      expect(controller.cachedTeamConfig['id'], 'correct_id');
      verify(() => mockHomeService.getTeamCardConfig()).called(greaterThanOrEqualTo(1));
    });
  });
}
