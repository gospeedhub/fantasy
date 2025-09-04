class UserModel {
  final String uid;
  final String email;
  final String? displayName;
  final String? photoURL;
  final DateTime createdAt;
  final String? inviteCode;
  final String? inviteLink;
  final int totalPoints;
  final int totalReferrals;
  final String? referredBy;
  final int referralLevel;
  final bool hasReceivedTeamDraftingPoints;
  final DateTime? updatedAt;

  UserModel({
    required this.uid,
    required this.email,
    this.displayName,
    this.photoURL,
    required this.createdAt,
    this.inviteCode,
    this.inviteLink,
    this.totalPoints = 0,
    this.totalReferrals = 0,
    this.referredBy,
    this.referralLevel = 0,
    this.hasReceivedTeamDraftingPoints = false,
    this.updatedAt,
  });

  factory UserModel.fromFirebaseUser(dynamic user) {
    return UserModel(
      uid: user.uid,
      email: user.email ?? '',
      displayName: user.displayName,
      photoURL: user.photoURL,
      createdAt: DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'displayName': displayName,
      'photoURL': photoURL,
      'createdAt': createdAt.toIso8601String(),
      'inviteCode': inviteCode,
      'inviteLink': inviteLink,
      'totalPoints': totalPoints,
      'totalReferrals': totalReferrals,
      'referredBy': referredBy,
      'referralLevel': referralLevel,
      'hasReceivedTeamDraftingPoints': hasReceivedTeamDraftingPoints,
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map['uid'] ?? '',
      email: map['email'] ?? '',
      displayName: map['displayName'],
      photoURL: map['photoURL'],
      createdAt: DateTime.parse(map['createdAt']),
      inviteCode: map['inviteCode'],
      inviteLink: map['inviteLink'],
      totalPoints: map['totalPoints'] ?? 0,
      totalReferrals: map['totalReferrals'] ?? 0,
      referredBy: map['referredBy'],
      referralLevel: map['referralLevel'] ?? 0,
      hasReceivedTeamDraftingPoints: map['hasReceivedTeamDraftingPoints'] ?? false,
      updatedAt: map['updatedAt'] != null ? DateTime.parse(map['updatedAt']) : null,
    );
  }

  UserModel copyWith({
    String? uid,
    String? email,
    String? displayName,
    String? photoURL,
    DateTime? createdAt,
    String? inviteCode,
    String? inviteLink,
    int? totalPoints,
    int? totalReferrals,
    String? referredBy,
    int? referralLevel,
    bool? hasReceivedTeamDraftingPoints,
    DateTime? updatedAt,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      photoURL: photoURL ?? this.photoURL,
      createdAt: createdAt ?? this.createdAt,
      inviteCode: inviteCode ?? this.inviteCode,
      inviteLink: inviteLink ?? this.inviteLink,
      totalPoints: totalPoints ?? this.totalPoints,
      totalReferrals: totalReferrals ?? this.totalReferrals,
      referredBy: referredBy ?? this.referredBy,
      referralLevel: referralLevel ?? this.referralLevel,
      hasReceivedTeamDraftingPoints: hasReceivedTeamDraftingPoints ?? this.hasReceivedTeamDraftingPoints,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
