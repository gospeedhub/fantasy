import 'referral_model.dart';
import 'points_transaction_model.dart';

class ReferralNetworkModel {
  final int level1;
  final int level2;
  final int level3;
  final int total;

  ReferralNetworkModel({
    required this.level1,
    required this.level2,
    required this.level3,
    required this.total,
  });

  factory ReferralNetworkModel.fromMap(Map<String, dynamic> map) {
    return ReferralNetworkModel(
      level1: map['level1'] ?? 0,
      level2: map['level2'] ?? 0,
      level3: map['level3'] ?? 0,
      total: map['total'] ?? 0,
    );
  }
}

class ReferralStatsModel {
  final int totalPoints;
  final int totalReferrals;
  final String? inviteCode;
  final String? inviteLink;
  final int referralLevel;
  final bool hasReceivedTeamDraftingPoints;
  final ReferralNetworkModel network;
  final List<ReferralModel> recentReferrals;
  final List<PointsTransactionModel> recentTransactions;

  ReferralStatsModel({
    required this.totalPoints,
    required this.totalReferrals,
    this.inviteCode,
    this.inviteLink,
    required this.referralLevel,
    this.hasReceivedTeamDraftingPoints = false,
    required this.network,
    required this.recentReferrals,
    required this.recentTransactions,
  });

  factory ReferralStatsModel.fromMap(Map<String, dynamic> map) {
    return ReferralStatsModel(
      totalPoints: map['totalPoints'] ?? 0,
      totalReferrals: map['totalReferrals'] ?? 0,
      inviteCode: map['inviteCode'],
      inviteLink: map['inviteLink'],
      referralLevel: map['referralLevel'] ?? 0,
      hasReceivedTeamDraftingPoints: map['hasReceivedTeamDraftingPoints'] ?? false,
      network: ReferralNetworkModel.fromMap(map['network'] ?? {}),
      recentReferrals: (map['recentReferrals'] as List<dynamic>?)
          ?.map((item) => ReferralModel.fromMap(item))
          .toList() ?? [],
      recentTransactions: (map['recentTransactions'] as List<dynamic>?)
          ?.map((item) => PointsTransactionModel.fromMap(item))
          .toList() ?? [],
    );
  }

  String get levelDisplayName {
    switch (referralLevel) {
      case 0:
        return 'Founder';
      case 1:
        return 'Level 1';
      case 2:
        return 'Level 2';
      case 3:
        return 'Level 3';
      default:
        return 'Level $referralLevel';
    }
  }
}
