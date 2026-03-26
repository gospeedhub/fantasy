import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';
import 'package:fantasy_league/screens/home/home_screen.dart';
import 'package:fantasy_league/controllers/home_controller.dart';
import 'package:fantasy_league/controllers/fixtures_controller.dart';
import 'package:fantasy_league/controllers/prediction_controller.dart';
import 'package:fantasy_league/services/auth_service.dart';
import 'package:fantasy_league/services/home_service.dart';
import 'package:fantasy_league/services/activity_tracking_service.dart';
import 'package:fantasy_league/services/toast_service.dart';
import 'package:fantasy_league/services/unified_points_service.dart';
import 'package:fantasy_league/controllers/team_controller.dart';
import 'package:fantasy_league/widgets/main_app_bar.dart';
import '../../mocks.dart';

class MockBuildContext extends Mock implements BuildContext {}

void main() {
  late MockHomeController mockHome;
  late MockFixturesController mockFixtures;
  late MockPredictionController mockPrediction;
  late MockAuthService mockAuth;
  late MockHomeService mockHomeService;
  late MockActivityTrackingService mockActivity;
  late MockToastService mockToast;
  late MockUnifiedPointsService mockUnifiedPoints;
  late MockTeamController mockTeam;


  setUpAll(() async {
    // Disable Google Fonts runtime fetching for tests
    GoogleFonts.config.allowRuntimeFetching = false;
    
    registerFallbackValue(Duration.zero);
    registerFallbackValue(MockBuildContext());
    
    // Mock path provider for GetStorage
    const MethodChannel pathChannel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathChannel, (MethodCall methodCall) async {
      return '.'; 
    });

    // Mock assets for google_fonts and images
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', (ByteData? message) async {
      if (message == null) return null;
      final key = utf8.decode(message.buffer.asUint8List());
      
      if (key == 'AssetManifest.json' || key == 'FontManifest.json') {
        final manifest = {
          'google_fonts/Poppins-Regular.ttf': ['google_fonts/Poppins-Regular.ttf'],
          'google_fonts/Poppins-Bold.ttf': ['google_fonts/Poppins-Bold.ttf'],
          'google_fonts/Poppins-SemiBold.ttf': ['google_fonts/Poppins-SemiBold.ttf'],
          'google_fonts/Poppins-Medium.ttf': ['google_fonts/Poppins-Medium.ttf'],
        };
        return ByteData.view(utf8.encoder.convert(json.encode(manifest)).buffer);
      }

      if (key == 'AssetManifest.bin') {
        final manifest = {
          'google_fonts/Poppins-Regular.ttf': ['google_fonts/Poppins-Regular.ttf'],
          'google_fonts/Poppins-Bold.ttf': ['google_fonts/Poppins-Bold.ttf'],
          'google_fonts/Poppins-SemiBold.ttf': ['google_fonts/Poppins-SemiBold.ttf'],
          'google_fonts/Poppins-Medium.ttf': ['google_fonts/Poppins-Medium.ttf'],
        };
        return const StandardMessageCodec().encodeMessage(manifest);
      }
      
      if (key.contains('Poppins') || key.endsWith('.ttf') || key.endsWith('.otf')) {
        return ByteData.view(Uint8List.fromList([
          0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 // Minimal valid TTF header
        ]).buffer);
      }

      if (key.contains('.png') || key.contains('.jpg') || key.contains('.jpeg')) {
        final gifData = Uint8List.fromList([
          0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 0x01, 0x00, 0x01, 0x00, 0x80, 0x00,
          0x00, 0x00, 0x00, 0x00, 0xFF, 0xFF, 0xFF, 0x21, 0xF9, 0x04, 0x01, 0x00,
          0x00, 0x00, 0x00, 0x2C, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00,
          0x00, 0x02, 0x02, 0x44, 0x01, 0x00, 0x3B
        ]);
        return gifData.buffer.asByteData(gifData.offsetInBytes, gifData.lengthInBytes);
      }

      return null;
    });
    await GetStorage.init();
  });

  setUp(() {
    mockAuth = MockAuthService();
    mockHomeService = MockHomeService();
    mockActivity = MockActivityTrackingService();
    mockToast = MockToastService();
    mockUnifiedPoints = MockUnifiedPointsService();
    mockTeam = MockTeamController(); // Initialize mockTeam here
    mockHome = MockHomeController();
    mockFixtures = MockFixturesController();
    mockPrediction = MockPredictionController();

    mockHome.isPointsLoading.value = false;
    mockHome.isTeamLoading.value = false;
    mockHome.cachedUserPoints.value = '150';
    mockHome.cachedCurrentWeek.value = 'Week 5';
    mockHome.cachedUserRank.value = '1,234';
    mockHome.cachedUserSeasonRank.value = '5,678';
    mockHome.cachedTeamConfig.clear();

    Get.put<AuthService>(mockAuth);
    Get.put<HomeService>(mockHomeService);
    Get.put<ActivityTrackingService>(mockActivity);
    Get.put<ToastService>(mockToast);
    Get.put<UnifiedPointsService>(mockUnifiedPoints);
    Get.put<TeamController>(mockTeam);
    Get.put<HomeController>(mockHome);
    Get.put<FixturesController>(mockFixtures);
    Get.put<PredictionController>(mockPrediction);

    final mockUser = MockUser();
    when(() => mockUser.providerData).thenReturn([]);
    when(() => mockUser.displayName).thenReturn('John Doe');
    mockAuth.user.value = mockUser;
    mockAuth.isAdmin.value = false;

    when(() => mockHomeService.getWelcomeCardsData()).thenReturn([]);
    when(() => mockHomeService.getLeagueShortcutsData()).thenReturn([]);
    when(() => mockHomeService.getQuickActionsData()).thenReturn([]);

    // mockHome fields and methods are already initialized in mocks.dart

    mockTeam.isTeamDataLoading.value = false;
    when(() => mockPrediction.getUpcomingMatchesForPrediction(
          limit: any(named: 'limit'),
          forceRefresh: any(named: 'forceRefresh'),
          filterWithin24Hours: any(named: 'filterWithin24Hours'),
          silent: any(named: 'silent'),
        )).thenAnswer((_) async {});
    when(() => mockActivity.trackScreenViewWithWelcomeBack(any(), any())).thenReturn(null);
  });

  tearDown(() {
    Get.reset();
  });

  Widget createHomeScreen() {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      initialBinding: BindingsBuilder(() {
        Get.put<HomeController>(mockHome);
        Get.put<HomeService>(mockHomeService);
        Get.put<FixturesController>(mockFixtures);
        Get.put<PredictionController>(mockPrediction);
        Get.put<AuthService>(mockAuth);
        Get.put<ActivityTrackingService>(mockActivity);
        Get.put<ToastService>(mockToast);
        Get.put<UnifiedPointsService>(mockUnifiedPoints);
        Get.put<TeamController>(mockTeam);
      }),
      home: const Scaffold(
        appBar: MainAppBar(isHome: true),
        body: HomeScreen(),
      ),
    );
  }

  testWidgets('HomeScreen should render correctly with core components', (WidgetTester tester) async {
    // Set a wider viewport to avoid MainAppBar overflow at 800px (Tablet mode)
    tester.view.physicalSize = const Size(1280 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(createHomeScreen());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.textContaining('John'), findsAtLeast(1));
    // Expect 2 widgets with text '150' (one in AppBar, one in Grid)
    expect(find.text('150'), findsNWidgets(2));
  });

  testWidgets('HomeScreen should show loading state when data is being fetched', (WidgetTester tester) async {
    // Set a wider viewport
    tester.view.physicalSize = const Size(1280 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    mockHome.isPointsLoading.value = true;
    
    await tester.pumpWidget(createHomeScreen());
    await tester.pump(); 
    await tester.pump(const Duration(milliseconds: 500)); 
    
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}

class TestAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.json') {
      return ByteData.view(utf8.encode('{}').buffer);
    } else if (key == 'AssetManifest.bin') {
      final manifest = <String, List<Object?>>{
        'assets/fonts/Poppins-Regular.ttf': ['assets/fonts/Poppins-Regular.ttf'],
        'assets/fonts/Poppins-Bold.ttf': ['assets/fonts/Poppins-Bold.ttf'],
        'assets/fonts/Poppins-SemiBold.ttf': ['assets/fonts/Poppins-SemiBold.ttf'],
      };
      return const StandardMessageCodec().encodeMessage(manifest) ?? ByteData(0);
    } else if (key == 'FontManifest.json') {
      return ByteData.view(utf8.encode('[]').buffer);
    } else if (key.endsWith('.ttf')) {
      return ByteData(10);
    } else if (key.contains('logo') || key.endsWith('.png') || key.endsWith('.jpg')) {
      final gifData = Uint8List.fromList([
        0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 0x01, 0x00, 0x01, 0x00, 0x80, 0x00,
        0x00, 0x00, 0x00, 0x00, 0xFF, 0xFF, 0xFF, 0x21, 0xF9, 0x04, 0x01, 0x00,
        0x00, 0x00, 0x00, 0x2C, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00,
        0x00, 0x02, 0x02, 0x44, 0x01, 0x00, 0x3B
      ]);
      return gifData.buffer.asByteData(gifData.offsetInBytes, gifData.lengthInBytes);
    }
    return ByteData(0);
  }
}
