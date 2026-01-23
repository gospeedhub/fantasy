class ReferralModel {
  final String id;
  final String referrerId;
  final String referredUserId;
  final String inviteCode;
  final int pointsAwarded;
  final int level;
  final String status;
  final DateTime createdAt;
  final DateTime? completedAt;

  ReferralModel({
    required this.id,
    required this.referrerId,
    required this.referredUserId,
    required this.inviteCode,
    required this.pointsAwarded,
    required this.level,
    required this.status,
    required this.createdAt,
    this.completedAt,
  });

  factory ReferralModel.fromMap(Map<String, dynamic> map) {
    return ReferralModel(
      id: map['id'] ?? '',
      referrerId: map['referrerId'] ?? '',
      referredUserId: map['referredUserId'] ?? '',
      inviteCode: map['inviteCode'] ?? '',
      pointsAwarded: map['pointsAwarded'] ?? 0,
      level: map['level'] ?? 1,
      status: map['status'] ?? 'pending',
      createdAt: _parseDateTime(map['createdAt']),
      completedAt: map['completedAt'] != null 
          ? _parseDateTime(map['completedAt'])
          : null,
    );
  }

  // Helper method to parse dates from either ISO strings or Firestore timestamps
  static DateTime _parseDateTime(dynamic dateValue) {
    if (dateValue == null) return DateTime.now();
    
    if (dateValue is String) {
      // Handle ISO string dates from backend
      try {
        return DateTime.parse(dateValue);
      } catch (e) {
        print('Error parsing ISO date string: $dateValue');
        return DateTime.now();
      }
    } else if (dateValue is Map<String, dynamic>) {
      // Handle Firestore timestamp objects (fallback for direct Firestore queries)
      if (dateValue['_seconds'] != null && dateValue['_nanoseconds'] != null) {
        return DateTime.fromMillisecondsSinceEpoch(
          (dateValue['_seconds'] as int) * 1000 + 
          (dateValue['_nanoseconds'] as int) ~/ 1000000
        );
      } else if (dateValue['toDate'] != null) {
        // Handle Firestore Timestamp objects with toDate method
        return (dateValue as dynamic).toDate();
      }
    }
    
    return DateTime.now();
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'referrerId': referrerId,
      'referredUserId': referredUserId,
      'inviteCode': inviteCode,
      'pointsAwarded': pointsAwarded,
      'level': level,
      'status': status,
      'createdAt': createdAt.toIso8601String(),
      'completedAt': completedAt?.toIso8601String(),
    };
  }
}
