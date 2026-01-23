class Coach {
  final String id;
  final String name;
  final String teamId;
  final String teamName;
  final String teamShortName;
  final String nationality;
  final int age;
  final String photoUrl;
  final int experienceYears;
  final double rating; // 1.0 to 5.0
  final String formation;
  final String style; // e.g., "Attacking", "Defensive", "Balanced"
  final int points; // Cost in points system

  const Coach({
    required this.id,
    required this.name,
    required this.teamId,
    required this.teamName,
    required this.teamShortName,
    required this.nationality,
    required this.age,
    required this.photoUrl,
    required this.experienceYears,
    required this.rating,
    required this.formation,
    required this.style,
    required this.points,
  });

  factory Coach.fromJson(Map<String, dynamic> json) {
    return Coach(
      id: json['id'] as String,
      name: json['name'] as String,
      teamId: json['teamId'] as String,
      teamName: json['teamName'] as String,
      teamShortName: json['teamShortName'] as String,
      nationality: json['nationality'] as String,
      age: json['age'] as int,
      photoUrl: json['photoUrl'] as String,
      experienceYears: json['experienceYears'] as int,
      rating: (json['rating'] as num).toDouble(),
      formation: json['formation'] as String,
      style: json['style'] as String,
      points: json['points'] as int,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'teamId': teamId,
      'teamName': teamName,
      'teamShortName': teamShortName,
      'nationality': nationality,
      'age': age,
      'photoUrl': photoUrl,
      'experienceYears': experienceYears,
      'rating': rating,
      'formation': formation,
      'style': style,
      'points': points,
    };
  }

  // Get rating display
  String get ratingDisplay => rating.toStringAsFixed(1);
  
  // Get rating color
  String get ratingColor {
    if (rating >= 4.5) return 'Legendary';
    if (rating >= 4.0) return 'Elite';
    if (rating >= 3.5) return 'Premium';
    if (rating >= 3.0) return 'Standard';
    if (rating >= 2.5) return 'Budget';
    return 'Basic';
  }

  // Get points display
  String get pointsDisplay => '$points pts';
}
