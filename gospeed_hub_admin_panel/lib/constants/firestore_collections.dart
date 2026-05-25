/// Firestore collection names used by the admin panel.
///
/// Admin screens read several backend-owned collections directly for speed and
/// real-time updates. Permission-sensitive writes should still go through the
/// Functions backend unless a service explicitly documents why a direct
/// Firestore write is acceptable.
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
  static const String usageLogs = 'usageLogs';

  // Kept for older records; new app usage records use [usageLogs].
  static const String appUsageLogs = 'appUsageLogs';
  static const String apiUsage = 'apiUsage';

  // Video collections
  static const String tutorialVideos = 'tutorialVideos';
  static const String adVideos = 'adVideos';

  // This class is a namespace for constants.
  FirestoreCollections._();
}
