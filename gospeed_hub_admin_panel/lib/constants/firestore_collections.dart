/// Firestore collection names for Admin Panel
/// Includes collections used by admin functionality
class FirestoreCollections {
  // Admin collections
  static const String adminUsers = 'adminUsers';
  static const String adminActivityLogs = 'adminActivityLogs';
  static const String adminInvites = 'adminInvites';

  // User-related (for user management)
  static const String users = 'users';
  static const String userTeams = 'userTeams';
  static const String userPoints = 'userPoints';
  static const String userPointsTransactions = 'userPointsTransactions';

  // Rankings and standings (for leaderboards and analytics)
  static const String gameweekRankings = 'gameweekRankings';
  static const String seasonalRankings = 'seasonalRankings';

  // Finalized winners (written by WinnerSelectionService)
  static const String weeklyWinners = 'weekly_winners';
  static const String seasonWinners = 'season_winners';
  static const String seasonPredictionWinners = 'season_prediction_winners';

  // Referral system (for user management)
  static const String referrals = 'referrals';
  static const String referralHierarchy = 'referralHierarchy';

  // Predictions (for analytics)
  static const String weeklyMatchPredictions = 'weeklyMatchPredictions';

  // System collections
  static const String awards = 'awards';
  static const String userAwards = 'userAwards';
  static const String systemConfig = 'systemConfig';
  static const String cronJobLogs = 'cronJobLogs';
  static const String serverMetrics = 'serverMetrics';
  static const String usageLogs =
      'usageLogs'; // Application usage logs collection
  static const String appUsageLogs =
      'appUsageLogs'; // Legacy - for backward compatibility
  static const String apiUsage = 'apiUsage';

  // Video collections
  static const String tutorialVideos = 'tutorialVideos';
  static const String adVideos = 'adVideos';

  // Private constructor to prevent instantiation
  FirestoreCollections._();
}
