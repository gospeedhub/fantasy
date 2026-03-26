import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fantasy_league/models/unified_points_model.dart';

void main() {
  group('PointsBreakdown', () {
    test('fromMap should parse nested pointsBreakdown', () {
      final map = {
        'pointsBreakdown': {
          'teamPerformance': 10,
          'signupBonus': 5,
          'draftBonus': 2,
          'referralPoints': 3,
          'predictionPoints': 1,
        }
      };
      
      final breakdown = PointsBreakdown.fromMap(map);
      
      expect(breakdown.teamPerformance, 10);
      expect(breakdown.signupBonus, 5);
      expect(breakdown.draftBonus, 2);
      expect(breakdown.referralPoints, 3);
      expect(breakdown.predictionPoints, 1);
      expect(breakdown.total, 21);
    });

    test('fromMap should fallback to top-level fields (legacy format)', () {
      final map = {
        'teamPerformance': 100,
        'signupBonus': 50,
        'draftBonus': 20,
        'referralPoints': 30,
        'predictionPoints': 10,
      };
      
      final breakdown = PointsBreakdown.fromMap(map);
      
      expect(breakdown.teamPerformance, 100);
      expect(breakdown.signupBonus, 50);
      expect(breakdown.draftBonus, 20);
      expect(breakdown.referralPoints, 30);
      expect(breakdown.predictionPoints, 10);
      expect(breakdown.total, 210);
    });

    test('toMap should return correct map structure', () {
      final breakdown = PointsBreakdown(
        teamPerformance: 1,
        signupBonus: 2,
        draftBonus: 3,
        referralPoints: 4,
        predictionPoints: 5,
      );
      
      final map = breakdown.toMap();
      
      expect(map['teamPerformance'], 1);
      expect(map['signupBonus'], 2);
      expect(map['draftBonus'], 3);
      expect(map['referralPoints'], 4);
      expect(map['predictionPoints'], 5);
    });
  });

  group('GameweekData', () {
    test('fromMap should parse all fields including Timestamp', () {
      final now = DateTime.now();
      final map = {
        'teamPerformance': 10,
        'points': 15,
        'rank': 500,
        'season': '2025/26',
        'updatedAt': Timestamp.fromDate(now),
      };
      
      final data = GameweekData.fromMap(map);
      
      expect(data.teamPerformance, 10);
      expect(data.points, 15);
      expect(data.rank, 500);
      expect(data.season, '2025/26');
      expect(data.updatedAt.millisecondsSinceEpoch ~/ 1000, 
             now.millisecondsSinceEpoch ~/ 1000);
    });

    test('fromMap should fallback to total field for points if points is missing', () {
      final map = {
        'total': 25,
        'updatedAt': DateTime.now(),
      };
      
      final data = GameweekData.fromMap(map);
      
      expect(data.points, 25);
    });
  });

  group('UnifiedUserPoints', () {
    test('fromMap should parse full nested structure', () {
      final now = DateTime.now();
      final map = {
        'userId': 'user123',
        'totalPoints': 1000,
        'rank': 1,
        'percentile': 99.9,
        'teamPerformance': 500, // Part of breakdown fallback
        'signupBonus': 500,
        'gameweekBreakdown': {
          '1': {
            'points': 100,
            'updatedAt': Timestamp.fromDate(now),
          }
        },
        'lastUpdated': Timestamp.fromDate(now),
        'rankingUpdatedAt': Timestamp.fromDate(now),
        '_version': 2,
      };
      
      final points = UnifiedUserPoints.fromMap(map);
      
      expect(points.userId, 'user123');
      expect(points.totalPoints, 1000);
      expect(points.rank, 1);
      expect(points.percentile, 99.9);
      expect(points.breakdown.teamPerformance, 500);
      expect(points.gameweekBreakdown.containsKey('1'), true);
      expect(points.gameweekBreakdown['1']!.points, 100);
      expect(points.version, 2);
    });

    test('toMap should serialize correctly', () {
      final now = DateTime.now();
      final points = UnifiedUserPoints(
        userId: 'u1',
        totalPoints: 10,
        rank: 5,
        percentile: 0.5,
        breakdown: PointsBreakdown(teamPerformance: 10),
        gameweekBreakdown: {
          '1': GameweekData(points: 10, updatedAt: now),
        },
        lastUpdated: now,
        rankingUpdatedAt: now,
        version: 1,
      );
      
      final map = points.toMap();
      
      expect(map['userId'], 'u1');
      expect(map['totalPoints'], 10);
      expect(map['rank'], 5);
      expect(map['percentile'], 0.5);
      expect(map['pointsBreakdown']['teamPerformance'], 10);
      expect(map['gameweekBreakdown']['1']['points'], 10);
      expect(map['_version'], 1);
    });
  });

  group('SeasonalRanking', () {
    test('fromMap handles all fields', () {
      final now = DateTime.now();
      final map = {
        'userId': 'u1',
        'displayName': 'John',
        'teamName': 'Titans',
        'totalPoints': 500,
        'rank': 10,
        'percentile': 95.0,
        'createdAt': Timestamp.fromDate(now),
      };
      
      final ranking = SeasonalRanking.fromMap(map);
      
      expect(ranking.userId, 'u1');
      expect(ranking.displayName, 'John');
      expect(ranking.teamName, 'Titans');
      expect(ranking.totalPoints, 500);
      expect(ranking.rank, 10);
      expect(ranking.percentile, 95.0);
    });
  });

  group('GameweekRanking', () {
    test('fromMap handles all fields', () {
      final map = {
        'userId': 'u1',
        'displayName': 'Player',
        'teamName': 'Squad',
        'gameweekPoints': 50,
        'gameweek': 15,
        'season': '2025/26',
        'rank': 25,
        'gameweekBreakdown': {
          'teamPerformance': 40,
          'predictionPoints': 10,
        },
      };
      
      final ranking = GameweekRanking.fromMap(map);
      
      expect(ranking.userId, 'u1');
      expect(ranking.gameweekPoints, 50);
      expect(ranking.gameweek, 15);
      expect(ranking.gameweekBreakdown.teamPerformance, 40);
    });
  });
}
