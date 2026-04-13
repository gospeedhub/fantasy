class PredictionResult {
  final String id;
  final String type; // 'season' or 'weekly'
  final String title;
  final String subtitle;
  final String prediction;
  final String? actualResult; // New field for actual results
  final int? predictedHomeScore; // Predicted home team score
  final int? predictedAwayScore; // Predicted away team score
  final int? actualHomeScore; // Actual home team score
  final int? actualAwayScore; // Actual away team score
  final bool isCorrect;
  final int pointsAwarded;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final String status; // 'correct', 'incorrect', 'pending'
  final String iconName;
  final String colorName;
  final Map<String, dynamic>?
  moreOptions; // New field for additional prediction options
  final Map<String, dynamic>?
  actualMoreOptions; // New field for actual additional results
  /// Firestore `predictedTeamId` (season winner).
  final String? predictedTeamId;
  /// Firestore `homeTeamId` / `awayTeamId` (weekly match).
  final String? homeTeamId;
  final String? awayTeamId;

  const PredictionResult({
    required this.id,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.prediction,
    this.actualResult,
    this.predictedHomeScore,
    this.predictedAwayScore,
    this.actualHomeScore,
    this.actualAwayScore,
    required this.isCorrect,
    required this.pointsAwarded,
    required this.createdAt,
    this.updatedAt,
    required this.status,
    required this.iconName,
    required this.colorName,
    this.moreOptions,
    this.actualMoreOptions,
    this.predictedTeamId,
    this.homeTeamId,
    this.awayTeamId,
  });

  factory PredictionResult.fromFirestore(
    Map<String, dynamic> data,
    String docId,
  ) {
    return PredictionResult(
      id: docId,
      type: data['type'] ?? '',
      title: data['title'] ?? '',
      subtitle: data['subtitle'] ?? '',
      prediction: data['prediction'] ?? '',
      actualResult: data['actualResult'],
      predictedHomeScore: data['predictedHomeScore'],
      predictedAwayScore: data['predictedAwayScore'],
      actualHomeScore: data['actualHomeScore'],
      actualAwayScore: data['actualAwayScore'],
      isCorrect: data['isCorrect'] ?? false,
      pointsAwarded: data['pointsAwarded'] ?? 0,
      createdAt: _parseDateTime(data['createdAt']),
      updatedAt: data['updatedAt'] != null
          ? _parseDateTime(data['updatedAt'])
          : null,
      status: data['status'] ?? 'pending',
      iconName: data['iconName'] ?? '',
      colorName: data['colorName'] ?? '',
      moreOptions: data['moreOptions'],
      actualMoreOptions: data['actualMoreOptions'],
      predictedTeamId: _optionalId(data['predictedTeamId']),
      homeTeamId: _optionalId(data['homeTeamId']),
      awayTeamId: _optionalId(data['awayTeamId']),
    );
  }

  static String? _optionalId(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isEmpty ? null : s;
  }

  static DateTime _parseDateTime(dynamic timestamp) {
    if (timestamp == null) return DateTime.now();
    if (timestamp is Map<String, dynamic>) {
      return DateTime.fromMillisecondsSinceEpoch(
        (timestamp['_seconds'] as int) * 1000 +
            ((timestamp['_nanoseconds'] as int) / 1000000).round(),
      );
    }
    return DateTime.now();
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type,
      'title': title,
      'subtitle': subtitle,
      'prediction': prediction,
      'actualResult': actualResult,
      'predictedHomeScore': predictedHomeScore,
      'predictedAwayScore': predictedAwayScore,
      'actualHomeScore': actualHomeScore,
      'actualAwayScore': actualAwayScore,
      'isCorrect': isCorrect,
      'pointsAwarded': pointsAwarded,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
      'status': status,
      'iconName': iconName,
      'colorName': colorName,
      'moreOptions': moreOptions,
      'actualMoreOptions': actualMoreOptions,
      'predictedTeamId': predictedTeamId,
      'homeTeamId': homeTeamId,
      'awayTeamId': awayTeamId,
    };
  }

  PredictionResult copyWith({
    String? id,
    String? type,
    String? title,
    String? subtitle,
    String? prediction,
    String? actualResult,
    int? predictedHomeScore,
    int? predictedAwayScore,
    int? actualHomeScore,
    int? actualAwayScore,
    bool? isCorrect,
    int? pointsAwarded,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? status,
    String? iconName,
    String? colorName,
    Map<String, dynamic>? moreOptions,
    Map<String, dynamic>? actualMoreOptions,
    String? predictedTeamId,
    String? homeTeamId,
    String? awayTeamId,
  }) {
    return PredictionResult(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      prediction: prediction ?? this.prediction,
      actualResult: actualResult ?? this.actualResult,
      predictedHomeScore: predictedHomeScore ?? this.predictedHomeScore,
      predictedAwayScore: predictedAwayScore ?? this.predictedAwayScore,
      actualHomeScore: actualHomeScore ?? this.actualHomeScore,
      actualAwayScore: actualAwayScore ?? this.actualAwayScore,
      isCorrect: isCorrect ?? this.isCorrect,
      pointsAwarded: pointsAwarded ?? this.pointsAwarded,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      status: status ?? this.status,
      iconName: iconName ?? this.iconName,
      colorName: colorName ?? this.colorName,
      moreOptions: moreOptions ?? this.moreOptions,
      actualMoreOptions: actualMoreOptions ?? this.actualMoreOptions,
      predictedTeamId: predictedTeamId ?? this.predictedTeamId,
      homeTeamId: homeTeamId ?? this.homeTeamId,
      awayTeamId: awayTeamId ?? this.awayTeamId,
    );
  }
}

class PredictionResultFilter {
  final String searchQuery;
  final String statusFilter;
  final String typeFilter;

  const PredictionResultFilter({
    this.searchQuery = '',
    this.statusFilter = 'all',
    this.typeFilter = 'all',
  });

  PredictionResultFilter copyWith({
    String? searchQuery,
    String? statusFilter,
    String? typeFilter,
  }) {
    return PredictionResultFilter(
      searchQuery: searchQuery ?? this.searchQuery,
      statusFilter: statusFilter ?? this.statusFilter,
      typeFilter: typeFilter ?? this.typeFilter,
    );
  }
}

class PredictionResultState {
  final List<PredictionResult> allPredictions;
  final List<PredictionResult> seasonPredictions;
  final List<PredictionResult> weeklyPredictions;
  final bool isLoading;
  final String errorMessage;
  final PredictionResultFilter filter;

  const PredictionResultState({
    this.allPredictions = const [],
    this.seasonPredictions = const [],
    this.weeklyPredictions = const [],
    this.isLoading = false,
    this.errorMessage = '',
    this.filter = const PredictionResultFilter(),
  });

  PredictionResultState copyWith({
    List<PredictionResult>? allPredictions,
    List<PredictionResult>? seasonPredictions,
    List<PredictionResult>? weeklyPredictions,
    bool? isLoading,
    String? errorMessage,
    PredictionResultFilter? filter,
  }) {
    return PredictionResultState(
      allPredictions: allPredictions ?? this.allPredictions,
      seasonPredictions: seasonPredictions ?? this.seasonPredictions,
      weeklyPredictions: weeklyPredictions ?? this.weeklyPredictions,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage ?? this.errorMessage,
      filter: filter ?? this.filter,
    );
  }

  List<PredictionResult> getFilteredPredictions(int tabIndex) {
    List<PredictionResult> predictions = [];

    switch (tabIndex) {
      case 0:
        predictions = allPredictions;
        break;
      case 1:
        predictions = weeklyPredictions;
        break;
      case 2:
        predictions = seasonPredictions;
        break;
    }

    // Apply search filter
    if (filter.searchQuery.isNotEmpty) {
      predictions = predictions.where((prediction) {
        return prediction.subtitle.toLowerCase().contains(
              filter.searchQuery.toLowerCase(),
            ) ||
            prediction.prediction.toLowerCase().contains(
              filter.searchQuery.toLowerCase(),
            );
      }).toList();
    }

    // Apply status filter
    if (filter.statusFilter != 'all') {
      predictions = predictions.where((prediction) {
        return prediction.status == filter.statusFilter;
      }).toList();
    }

    return predictions;
  }
}
