/// Centralized Firestore collection names for better maintainability
/// This ensures consistency across the entire application and makes it easy to update collection names
class FirestoreCollections {
  // User-related collections
  static const String users = 'users';
  static const String userTeams = 'userTeams';
  static const String teamManagementStats = 'teamManagementStats';
  static const String draftTeams = 'draft_teams';

  // Points and transactions
  static const String pointsTransactions = 'pointsTransactions';
  static const String teamScores = 'teamScores';

  // NEW: Unified points system collections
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
  static const String appUsageLogs =
      'appUsageLogs'; // Legacy - not used, see usageLogs below
  static const String usageLogs =
      'usageLogs'; // Application usage logs collection
  static const String adminInvites = 'adminInvites';

  // Video collections
  static const String tutorialVideos = 'tutorialVideos';
  static const String adVideos = 'adVideos';

  // Private constructor to prevent instantiation
  FirestoreCollections._();
}
