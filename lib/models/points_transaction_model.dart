class PointsTransactionModel {
  final String id;
  final String userId;
  final String type;
  final int points;
  final String? referralId;
  final String description;
  final DateTime createdAt;

  PointsTransactionModel({
    required this.id,
    required this.userId,
    required this.type,
    required this.points,
    this.referralId,
    required this.description,
    required this.createdAt,
  });

  factory PointsTransactionModel.fromMap(Map<String, dynamic> map) {
    // Handle both old 'type' and new unified 'source' fields
    final type = map['type'] ?? map['source'] ?? '';
    
    // Handle both top-level description and metadata-nested description
    String description = map['description'] ?? '';
    if (description.isEmpty && map['metadata'] != null) {
      final metadata = map['metadata'] as Map<String, dynamic>;
      description = metadata['description'] ?? '';
    }
    
    // Fallback description based on type if still empty
    if (description.isEmpty) {
      if (type == 'referral_signup') description = 'Bonus for joining via referral code';
      if (type == 'signup_bonus') description = 'Welcome to GoSpeed Hub bonus';
    }

    return PointsTransactionModel(
      id: map['id'] ?? '',
      userId: map['userId'] ?? '',
      type: type,
      points: map['points'] ?? 0,
      referralId: map['referralId'],
      description: description,
      createdAt: _parseDateTime(map['createdAt']),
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
      'userId': userId,
      'type': type,
      'points': points,
      'referralId': referralId,
      'description': description,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  String get typeDisplayName {
    switch (type) {
      case 'level1_bonus':
        return 'Direct Referral';
      case 'level2_bonus':
        return 'Level 2 Referral';
      case 'level3_bonus':
        return 'Level 3 Referral';
      case 'referral_signup':
        return 'Referral Signup Bonus';
      case 'signup_bonus':
        return 'Welcome Signup Bonus';
      default:
        return type.replaceAll('_', ' ').split(' ').map((word) => 
          word.isNotEmpty ? '${word[0].toUpperCase()}${word.substring(1)}' : ''
        ).join(' ');
    }
  }
}
