import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/award_model.dart';

/// Model for a finalized winner record (weekly, season, or prediction)
class WinnerRecord {
  final String userId;
  final String displayName;
  final String teamName;
  final int? points; // weekly / season fantasy points
  final int? rank;
  final String? season;
  final int? gameweek;
  final String? winnerType; // 'weekly' | 'season' | 'prediction'
  // prediction-specific
  final String? predictedTeam;
  final String? actualChampion;

  const WinnerRecord({
    required this.userId,
    required this.displayName,
    required this.teamName,
    this.points,
    this.rank,
    this.season,
    this.gameweek,
    this.winnerType,
    this.predictedTeam,
    this.actualChampion,
  });

  factory WinnerRecord.fromMap(
    Map<String, dynamic> d,
    String type, {
    int? index,
  }) {
    int? parsePoints(dynamic v) {
      if (v == null) return null;
      return (v as num).toInt();
    }

    // Handle new 'winners' array if present and index is provided
    if (d.containsKey('winners') && index != null) {
      final List<dynamic> winners = d['winners'] as List<dynamic>;
      if (index < winners.length) {
        final w = winners[index] as Map<String, dynamic>;
        return WinnerRecord(
          userId: w['userId'] as String? ?? '',
          displayName: w['displayName'] as String? ?? 'Unknown User',
          teamName: w['teamName'] as String? ?? 'Unknown Team',
          points: parsePoints(w['totalPoints'] ?? w['points']),
          rank: (w['rank'] as num?)?.toInt() ?? (index + 1),
          season: d['originalSeason'] as String? ?? d['season'] as String?,
          gameweek: (d['gameweek'] as num?)?.toInt(),
          winnerType: type,
          predictedTeam: d['actualWinnerTeamName'] as String?,
          actualChampion: d['actualWinnerTeamName'] as String?,
        );
      }
    }

    // Fallback for old format or direct mapping
    return WinnerRecord(
      userId: d['winnerUserId'] as String? ?? '',
      displayName: d['winnerDisplayName'] as String? ?? 'Unknown User',
      teamName: d['winnerTeamName'] as String? ?? 'Unknown Team',
      points: parsePoints(d['trueTotalPoints'] ?? d['totalPoints']),
      rank: (d['rank'] as num?)?.toInt() ?? 1,
      season: d['originalSeason'] as String? ?? d['season'] as String?,
      gameweek: (d['gameweek'] as num?)?.toInt(),
      winnerType: type,
      predictedTeam: d['winnerPredictedTeam'] as String?,
      actualChampion: d['actualWinnerTeamName'] as String?,
    );
  }
}

/// Service for fetching awards and winner records for user-facing screens
class AwardsService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ── Awards (prize definitions) ──────────────────────────────────────────

  Future<List<AwardModel>> getAwards({String? category}) async {
    try {
      Query query = _db.collection('awards').where('isActive', isEqualTo: true);

      if (category != null) {
        query = query.where('category', isEqualTo: category);
      }

      query = query.orderBy('displayOrder');

      final snapshot = await query.get();
      return snapshot.docs.map((doc) {
        final data = Map<String, dynamic>.from(
          doc.data() as Map<String, dynamic>,
        );
        data.remove('id');
        return AwardModel.fromJson({'id': doc.id, ...data});
      }).toList();
    } catch (e) {
      print('[ERROR] AwardsService.getAwards: $e');
      rethrow;
    }
  }

  Future<List<AwardModel>> getWeeklyAwards() => getAwards(category: 'weekly');
  Future<List<AwardModel>> getSeasonAwards() => getAwards(category: 'season');
  Future<List<AwardModel>> getPredictionAwards() =>
      getAwards(category: 'prediction');
  Future<List<AwardModel>> getTournamentAwards() =>
      getAwards(category: 'tournament');

  // ── Winners (finalized records) ─────────────────────────────────────────

  /// Helper to parse multiple winners from a doc
  List<WinnerRecord> _parseWinners(Map<String, dynamic> data, String type) {
    if (data.containsKey('winners')) {
      final List<dynamic> winners = data['winners'] as List<dynamic>;
      return List.generate(
        winners.length,
        (i) => WinnerRecord.fromMap(data, type, index: i),
      );
    }
    return [WinnerRecord.fromMap(data, type)];
  }

  /// Fetch all finalized weekly winners (ordered by gameweek DESC)
  Future<List<WinnerRecord>> getAllWeeklyWinners() async {
    try {
      final snap = await _db
          .collection('weekly_winners')
          .orderBy('gameweek', descending: true)
          .limit(100)
          .get();

      final List<WinnerRecord> allWinners = [];
      for (var doc in snap.docs) {
        allWinners.addAll(_parseWinners(doc.data(), 'weekly'));
      }
      return allWinners;
    } catch (e) {
      print('[ERROR] AwardsService.getAllWeeklyWinners: $e');
      return [];
    }
  }

  /// Fetch winner(s) for a specific gameweek
  Future<List<WinnerRecord>> getWeeklyWinners(
    int gameweek, {
    String? season,
  }) async {
    try {
      final safeSeason = (season ?? '2025/26').replaceAll('/', '-');
      final docId = 'gw_${gameweek}_$safeSeason';
      final doc = await _db.collection('weekly_winners').doc(docId).get();

      if (!doc.exists) return [];
      return _parseWinners(doc.data()!, 'weekly');
    } catch (e) {
      print('[ERROR] AwardsService.getWeeklyWinners: $e');
      return [];
    }
  }

  /// Fetch the finalized season winners
  Future<List<WinnerRecord>> getSeasonWinners({
    String season = '2025/26',
  }) async {
    try {
      final safeSeason = season.replaceAll('/', '-');
      final doc = await _db
          .collection('season_winners')
          .doc('season_$safeSeason')
          .get();

      if (!doc.exists) return [];
      return _parseWinners(doc.data()!, 'season');
    } catch (e) {
      print('[ERROR] AwardsService.getSeasonWinners: $e');
      return [];
    }
  }

  /// Fetch the prediction winners
  Future<List<WinnerRecord>> getPredictionWinners({
    String season = '2025/26',
  }) async {
    try {
      final safeSeason = season.replaceAll('/', '-');
      final doc = await _db
          .collection('season_prediction_winners')
          .doc('pred_$safeSeason')
          .get();

      if (!doc.exists) return [];
      return _parseWinners(doc.data()!, 'prediction');
    } catch (e) {
      print('[ERROR] AwardsService.getPredictionWinners: $e');
      return [];
    }
  }

  /// Fetch the bracket/tournament winners
  Future<List<WinnerRecord>> getTournamentWinners({
    String season = '2026',
  }) async {
    try {
      // Bracket winners are stored in bracket_winners collection
      final doc = await _db
          .collection('bracket_winners')
          .doc('bracket_$season')
          .get();

      if (!doc.exists) return [];
      return _parseWinners(doc.data()!, 'tournament');
    } catch (e) {
      print('[ERROR] AwardsService.getTournamentWinners: $e');
      return [];
    }
  }
}
