import 'referral_model.dart';
import 'points_transaction_model.dart';

class ReferralNetworkModel {
  final List<String> level1;
  final List<String> level2;
  final List<String> level3;
  final Map<String, String> userNames;
  final Map<String, String> invitedBy; // childUid -> directInviterUid
  final int total;
  final int level1Count;
  final int level2Count;
  final int level3Count;

  ReferralNetworkModel({
    required this.level1,
    required this.level2,
    required this.level3,
    required this.userNames,
    required this.invitedBy,
    required this.total,
    this.level1Count = 0,
    this.level2Count = 0,
    this.level3Count = 0,
  });

  factory ReferralNetworkModel.fromMap(Map<String, dynamic> map) {
    // Robustly handle either lists or numbers (legacy sync/stats API)
    final l1 = map['level1'] is List
        ? List<String>.from(map['level1'])
        : <String>[];
    final l2 = map['level2'] is List
        ? List<String>.from(map['level2'])
        : <String>[];
    final l3 = map['level3'] is List
        ? List<String>.from(map['level3'])
        : <String>[];
    final names = map['userNames'] is Map
        ? Map<String, String>.from(map['userNames'])
        : <String, String>{};
    final invitedBy = map['invitedBy'] is Map
        ? Map<String, String>.from(map['invitedBy'])
        : <String, String>{};

    return ReferralNetworkModel(
      level1: l1,
      level2: l2,
      level3: l3,
      userNames: names,
      invitedBy: invitedBy,
      total: map['total'] ?? (l1.length + l2.length + l3.length),
      level1Count: map['level1Count'] ?? l1.length,
      level2Count: map['level2Count'] ?? l2.length,
      level3Count: map['level3Count'] ?? l3.length,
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
      hasReceivedTeamDraftingPoints:
          map['hasReceivedTeamDraftingPoints'] ?? false,
      network: ReferralNetworkModel.fromMap(map['network'] ?? {}),
      recentReferrals:
          (map['recentReferrals'] as List<dynamic>?)
              ?.map((item) => ReferralModel.fromMap(item))
              .toList() ??
          [],
      recentTransactions:
          (map['recentTransactions'] as List<dynamic>?)
              ?.map((item) => PointsTransactionModel.fromMap(item))
              .toList() ??
          [],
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
