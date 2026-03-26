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
  
  // NEW: Drafting points fields
  final int draftingPoints;
  final int usedDraftingPoints;
  
  // NEW: Signup and draft bonus tracking
  final int signupBonus; // 30 points awarded on first signup
  final int draftBonus; // 20 points awarded when user drafts and saves team
  final bool hasReceivedSignupBonus;
  final bool hasReceivedDraftBonus;
  
  // NEW: Team performance points tracking
  final int teamPoints; // Points earned from team performance
  final int seasonTeamPoints; // Total team points for the season
  final DateTime? lastTeamPointsUpdate; // Last time team points were updated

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
    this.draftingPoints = 0,
    this.usedDraftingPoints = 0,
    this.signupBonus = 0,
    this.draftBonus = 0,
    this.hasReceivedSignupBonus = false,
    this.hasReceivedDraftBonus = false,
    this.teamPoints = 0,
    this.seasonTeamPoints = 0,
    this.lastTeamPointsUpdate,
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
      'draftingPoints': draftingPoints,
      'usedDraftingPoints': usedDraftingPoints,
      'signupBonus': signupBonus,
      'draftBonus': draftBonus,
      'hasReceivedSignupBonus': hasReceivedSignupBonus,
      'hasReceivedDraftBonus': hasReceivedDraftBonus,
      'teamPoints': teamPoints,
      'seasonTeamPoints': seasonTeamPoints,
      'lastTeamPointsUpdate': lastTeamPointsUpdate?.toIso8601String(),
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map['uid'] ?? '',
      email: map['email'] ?? '',
      displayName: map['displayName'],
      photoURL: map['photoURL'],
      createdAt: _parseDateTime(map['createdAt']) ?? DateTime.now(),
      inviteCode: map['inviteCode'],
      inviteLink: map['inviteLink'],
      totalPoints: map['totalPoints'] ?? 0,
      totalReferrals: map['totalReferrals'] ?? 0,
      referredBy: map['referredBy'],
      referralLevel: map['referralLevel'] ?? 0,
      hasReceivedTeamDraftingPoints: map['hasReceivedTeamDraftingPoints'] ?? false,
      updatedAt: _parseDateTime(map['updatedAt']),
      draftingPoints: map['draftingPoints'] ?? 0,
      usedDraftingPoints: map['usedDraftingPoints'] ?? 0,
      signupBonus: map['signupBonus'] ?? 0,
      draftBonus: map['draftBonus'] ?? 0,
      hasReceivedSignupBonus: map['hasReceivedSignupBonus'] ?? false,
      hasReceivedDraftBonus: map['hasReceivedDraftBonus'] ?? false,
      teamPoints: map['teamPoints'] ?? 0,
      seasonTeamPoints: map['seasonTeamPoints'] ?? 0,
      lastTeamPointsUpdate: _parseDateTime(map['lastTeamPointsUpdate']),
    );
  }

  factory UserModel.fromFirestore(dynamic doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return UserModel.fromMap({
      ...data,
      'uid': doc.id,
    });
  }

  /// Helper method to parse DateTime from various formats
  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    
    if (value is DateTime) {
      return value;
    }
    
    if (value is String) {
      try {
        return DateTime.parse(value);
      } catch (e) {
        return null;
      }
    }
    
    // Handle Firestore Timestamp
    if (value.runtimeType.toString().contains('Timestamp')) {
      try {
        return value.toDate();
      } catch (e) {
        return null;
      }
    }
    
    return null;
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
    int? draftingPoints,
    int? usedDraftingPoints,
    int? signupBonus,
    int? draftBonus,
    bool? hasReceivedSignupBonus,
    bool? hasReceivedDraftBonus,
    int? teamPoints,
    int? seasonTeamPoints,
    DateTime? lastTeamPointsUpdate,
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
      draftingPoints: draftingPoints ?? this.draftingPoints,
      usedDraftingPoints: usedDraftingPoints ?? this.usedDraftingPoints,
      signupBonus: signupBonus ?? this.signupBonus,
      draftBonus: draftBonus ?? this.draftBonus,
      hasReceivedSignupBonus: hasReceivedSignupBonus ?? this.hasReceivedSignupBonus,
      hasReceivedDraftBonus: hasReceivedDraftBonus ?? this.hasReceivedDraftBonus,
      teamPoints: teamPoints ?? this.teamPoints,
      seasonTeamPoints: seasonTeamPoints ?? this.seasonTeamPoints,
      lastTeamPointsUpdate: lastTeamPointsUpdate ?? this.lastTeamPointsUpdate,
    );
  }

  // Computed properties for drafting points
  int get availableDraftingPoints => draftingPoints - usedDraftingPoints;
  double get draftingPointsUsagePercentage => draftingPoints > 0 ? usedDraftingPoints / draftingPoints : 0.0;
  bool get hasDraftingPoints => availableDraftingPoints > 0;
  
  // Computed properties for team points
  bool get hasTeamPoints => teamPoints > 0;
  bool get hasSeasonTeamPoints => seasonTeamPoints > 0;
  double get teamPointsContribution => totalPoints > 0 ? teamPoints / totalPoints : 0.0;
}
