/// Firestore collection names used by the user-facing Flutter app.
///
/// Keep collection names here before using them in services or controllers.
/// Collections with computed rankings, points, awards, or automation state are
/// usually written by the Functions backend even when the Flutter app reads
/// them directly.
class FirestoreCollections {
  // User-related collections
  static const String users = 'users';
  static const String userTeams = 'userTeams';
  static const String teamManagementStats = 'teamManagementStats';
  static const String draftTeams = 'draft_teams';

  // Points and transactions
  static const String pointsTransactions = 'pointsTransactions';
  static const String teamScores = 'teamScores';

  // Unified points system collections
  static const String userPoints = 'userPoints';
  static const String userPointsTransactions = 'userPointsTransactions';
  static const String gameweekRankings = 'gameweekRankings';

  // Player-related collections
  static const String players = 'players';
  static const String cachedPlayers = 'cachedPlayers';
  static const String playerStatistics = 'playerStatistics';
  static const String playerSeasonTotals = 'player_season_totals';
  static const String playerMatchStats = 'player_match_stats';
  static const String playerMatchPoints = 'player_match_points';

  // League and standings
  static const String standings = 'standings';

  /// @deprecated Use [gameweekRankings] instead. Kept for backward compatibility only.
  static const String gameweekStandings = 'gameweekRankings';
  static const String seasonalRankings = 'seasonalRankings';

  // Referral system
  static const String referrals = 'referrals';
  static const String inviteCodes = 'inviteCodes';
  static const String referralHierarchy = 'referralHierarchy';

  // System collections
  static const String apiUsage = 'apiUsage';

  // Prediction collections
  static const String seasonWinnerPredictions = 'seasonWinnerPredictions';
  static const String weeklyMatchPredictions = 'weeklyMatchPredictions';
  static const String predictionStats = 'predictionStats';

  // Admin collections
  static const String adminUsers = 'adminUsers';
  static const String adminActivityLogs = 'adminActivityLogs';
  static const String awards = 'awards';
  static const String userAwards = 'userAwards';
  static const String systemConfig = 'systemConfig';
  static const String cronJobLogs = 'cronJobLogs';
  static const String serverMetrics = 'serverMetrics';
  // Kept for older records; new app usage records use [usageLogs].
  static const String appUsageLogs = 'appUsageLogs';
  static const String usageLogs = 'usageLogs';
  static const String adminInvites = 'adminInvites';

  // Video collections
  static const String tutorialVideos = 'tutorialVideos';
  static const String adVideos = 'adVideos';

  // This class is a namespace for constants.
  FirestoreCollections._();
}
