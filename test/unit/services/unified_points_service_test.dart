import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:fantasy_league/services/unified_points_service.dart';
import 'package:fantasy_league/models/unified_points_model.dart';
import '../../mocks.dart';

void main() {
  late UnifiedPointsService service;
  late MockFirebaseFirestore mockFirestore;
  late MockFirebaseAuth mockAuth;
  late MockUser mockUser;
  late MockCollectionReference mockSystemConfigColl;
  late MockDocumentReference mockGameweekDoc;

  setUpAll(() {
    registerFallbackValue(MockDocumentSnapshot());
  });

  setUp(() {
    mockFirestore = MockFirebaseFirestore();
    mockAuth = MockFirebaseAuth();
    mockUser = MockUser();
    mockSystemConfigColl = MockCollectionReference();
    mockGameweekDoc = MockDocumentReference();

    when(() => mockAuth.currentUser).thenReturn(mockUser);
    when(() => mockUser.uid).thenReturn('u1');
    when(() => mockAuth.authStateChanges()).thenAnswer((_) => Stream.value(mockUser));

    when(() => mockFirestore.collection('systemConfig')).thenReturn(mockSystemConfigColl);
    when(() => mockSystemConfigColl.doc('gameweekConfig')).thenReturn(mockGameweekDoc);
    when(() => mockGameweekDoc.snapshots()).thenAnswer((_) => Stream.empty());
    
    // Default collection mocks to avoid background errors during onInit
    final mockRankingsColl = MockCollectionReference();
    when(() => mockFirestore.collection('gameweekRankings')).thenReturn(mockRankingsColl);
    when(() => mockRankingsColl.doc(any())).thenReturn(mockGameweekDoc);

    final defaultSnapshot = MockDocumentSnapshot();
    when(() => defaultSnapshot.exists).thenReturn(false);
    when(() => mockGameweekDoc.get()).thenAnswer((_) async => defaultSnapshot);

    service = UnifiedPointsService(auth: mockAuth, firestore: mockFirestore);
  });

  tearDown(() {
    Get.reset();
  });

  group('UnifiedPointsService - Initialization', () {
    test('should fetch initial gameweek config successfully', () async {
      final mockSnapshot = MockDocumentSnapshot();
      when(() => mockSnapshot.exists).thenReturn(true);
      when(() => mockSnapshot.data()).thenReturn({
        'currentGameweek': 5,
        'season': '2025/26',
      });

      when(() => mockGameweekDoc.get()).thenAnswer((_) async => mockSnapshot);
      
      await service.fetchGameweekConfigDirectly();
      
      expect(service.currentGameweek.value, 5);
      expect(service.currentSeason.value, '2025/26');
    });

    test('should handle missing gameweek config gracefully', () async {
      final mockSnapshot = MockDocumentSnapshot();
      when(() => mockSnapshot.exists).thenReturn(false);

      when(() => mockGameweekDoc.get()).thenAnswer((_) async => mockSnapshot);
      
      await service.fetchGameweekConfigDirectly();
      
      // Should keep default values
      expect(service.currentGameweek.value, 1);
    });
  });

  group('UnifiedPointsService - Rankings', () {
    test('loadGameweekRankings should update gameweekRankings list', () async {
      final mockRankingsColl = MockCollectionReference();
      final mockDoc = MockDocumentReference();
      final mockSnapshot = MockDocumentSnapshot();
      
      when(() => mockFirestore.collection('gameweekRankings')).thenReturn(mockRankingsColl);
      when(() => mockRankingsColl.doc('5_2025-26')).thenReturn(mockDoc);
      when(() => mockDoc.get()).thenAnswer((_) async => mockSnapshot);
      
      when(() => mockSnapshot.exists).thenReturn(true);
      when(() => mockSnapshot.data()).thenReturn(<String, dynamic>{
        'rankings': [
          <String, dynamic>{
            'userId': 'u1',
            'displayName': 'Player 1',
            'teamName': 'Team A',
            'gameweekPoints': 50,
            'gameweek': 5,
            'season': '2025/26',
            'rank': 1,
            'gameweekBreakdown': <String, dynamic>{},
          }
        ]
      });

      await service.loadGameweekRankings(5);
      
      expect(service.gameweekRankings, isNotEmpty);
      expect(service.gameweekRankings.first.userId, 'u1');
      expect(service.gameweekRankings.first.gameweekPoints, 50);
    });
  });

  group('UnifiedPointsService - Refresh', () {
    test('forceRefreshData should trigger direct fetches', () async {
      final mockSnapshot = MockDocumentSnapshot();
      when(() => mockSnapshot.exists).thenReturn(true);
      when(() => mockSnapshot.data()).thenReturn({'currentGameweek': 1});
      when(() => mockGameweekDoc.get()).thenAnswer((_) async => mockSnapshot);
      
      final mockUserPointsColl = MockCollectionReference();
      final mockUserDoc = MockDocumentReference();
      final mockUserSnapshot = MockDocumentSnapshot();
      when(() => mockFirestore.collection('userPoints')).thenReturn(mockUserPointsColl);
      when(() => mockUserPointsColl.doc(any())).thenReturn(mockUserDoc);
      when(() => mockUserSnapshot.exists).thenReturn(true);
      when(() => mockUserSnapshot.data()).thenReturn(<String, dynamic>{
        'userId': 'u1',
        'totalPoints': 100,
        'rank': 1,
        'percentile': 10.0,
      });
      when(() => mockUserDoc.get()).thenAnswer((_) async => mockUserSnapshot);

      await service.forceRefreshData();
      
      verify(() => mockGameweekDoc.get()).called(greaterThanOrEqualTo(1));
      verify(() => mockUserDoc.get()).called(greaterThanOrEqualTo(1));
      expect(service.currentUserPoints.value?.totalPoints, 100);
    });
  });

  group('UnifiedPointsService - High Rigor & Resilience', () {
    test('Anti-Lying: should override initial wrong points with fresh data', () async {
      // Set initial "wrong" state
      service.currentUserPoints.value = UnifiedUserPoints(
        userId: 'u1',
        totalPoints: 999,
        rank: 999,
        percentile: 99.9,
        breakdown: PointsBreakdown(),
        gameweekBreakdown: {},
        lastUpdated: DateTime.now(),
        rankingUpdatedAt: DateTime.now(),
        version: 1,
      );

      final mockUserPointsColl = MockCollectionReference();
      final mockUserDoc = MockDocumentReference();
      final mockUserSnapshot = MockDocumentSnapshot();
      when(() => mockFirestore.collection('userPoints')).thenReturn(mockUserPointsColl);
      when(() => mockUserPointsColl.doc(any())).thenReturn(mockUserDoc);
      when(() => mockUserSnapshot.exists).thenReturn(true);
      when(() => mockUserSnapshot.data()).thenReturn(<String, dynamic>{
        'userId': 'u1',
        'totalPoints': 50,
        'rank': 10,
        'percentile': 5.0,
      });
      when(() => mockUserDoc.get()).thenAnswer((_) async => mockUserSnapshot);

      await service.forceRefreshData();

      // Verify override
      expect(service.currentUserPoints.value?.totalPoints, 50);
      expect(service.currentUserPoints.value?.rank, 10);
    });

    test('Resilience: should handle Firestore fetch errors gracefully', () async {
      when(() => mockGameweekDoc.get()).thenThrow(Exception('Firestore error'));
      
      // Should not crash
      await service.fetchGameweekConfigDirectly();
      
      // Values should remain at defaults or previous values
      expect(service.currentGameweek.value, 1);
    });

    test('Auth Integration: should clear data on logout', () async {
      // 1. Setup initial data
      service.currentUserPoints.value = UnifiedUserPoints(
        userId: 'u1',
        totalPoints: 100,
        rank: 1,
        percentile: 10.0,
        breakdown: PointsBreakdown(),
        gameweekBreakdown: {},
        lastUpdated: DateTime.now(),
        rankingUpdatedAt: DateTime.now(),
        version: 1,
      );
      service.seasonalRankings.add(SeasonalRanking(
        userId: 'u1',
        displayName: 'Test User',
        teamName: 'Test Team',
        totalPoints: 100,
        rank: 1,
        percentile: 10.0,
        createdAt: DateTime.now(),
      ));
      
      // 2. Simulate logout
      final authController = StreamController<User?>();
      when(() => mockAuth.authStateChanges()).thenAnswer((_) => authController.stream);
      
      // Re-init listener for the test (or re-init service)
      service.onInit(); 
      
      authController.add(null);
      await Future.delayed(Duration.zero);

      // 3. Verify data cleared
      expect(service.currentUserPoints.value, isNull);
      expect(service.seasonalRankings, isEmpty);
      
      await authController.close();
    });

    test('Contract: should handle malformed points data', () async {
      final mockUserPointsColl = MockCollectionReference();
      final mockUserDoc = MockDocumentReference();
      final mockUserSnapshot = MockDocumentSnapshot();
      when(() => mockFirestore.collection('userPoints')).thenReturn(mockUserPointsColl);
      when(() => mockUserPointsColl.doc(any())).thenReturn(mockUserDoc);
      when(() => mockUserSnapshot.exists).thenReturn(true);
      
      // Malformed data (missing required fields or wrong types)
      when(() => mockUserSnapshot.data()).thenReturn(<String, dynamic>{
        'totalPoints': 'corrupted_string', // Should be int
      });
      when(() => mockUserDoc.get()).thenAnswer((_) async => mockUserSnapshot);

      await service.forceRefreshData();

      // Should not crash, and uses default 0 for malformed numeric fields
      expect(service.currentUserPoints.value, isNotNull);
      expect(service.currentUserPoints.value?.totalPoints, 0);
    });
  });
}
