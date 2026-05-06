class UserBracketPrediction {
  final String userId;
  final Map<String, String> predictions; // matchId -> teamId
  final DateTime lastUpdated;
  final bool isFinalized;

  const UserBracketPrediction({
    required this.userId,
    required this.predictions,
    required this.lastUpdated,
    this.isFinalized = false,
  });

  factory UserBracketPrediction.fromJson(Map<String, dynamic> json) {
    return UserBracketPrediction(
      userId: json['userId'] as String? ?? '',
      predictions: Map<String, String>.from(json['predictions'] ?? {}),
      lastUpdated: json['lastUpdated'] != null
          ? DateTime.parse(json['lastUpdated'])
          : DateTime.now(),
      isFinalized: json['isFinalized'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'predictions': predictions,
      'lastUpdated': lastUpdated.toIso8601String(),
      'isFinalized': isFinalized,
    };
  }

  UserBracketPrediction copyWith({
    String? userId,
    Map<String, String>? predictions,
    DateTime? lastUpdated,
    bool? isFinalized,
  }) {
    return UserBracketPrediction(
      userId: userId ?? this.userId,
      predictions: predictions ?? this.predictions,
      lastUpdated: lastUpdated ?? this.lastUpdated,
      isFinalized: isFinalized ?? this.isFinalized,
    );
  }
}
