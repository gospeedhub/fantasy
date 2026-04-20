class PremierLeaguePlayer {
  final String id;
  final String name;
  final String position; // GK, DEF, MID, FWD
  final String teamId;
  final String teamName;
  final String teamShortName;
  final String nationality;
  final int age;
  final double price; 
  final int points; 
  final String? imageUrl;
  final String? photoUrl; 
  final Map<String, dynamic> stats; 
  final bool isInjured;
  final String? injuryStatus;
  final int form; 
  final int totalPoints; 

  const PremierLeaguePlayer({
    required this.id,
    required this.name,
    required this.position,
    required this.teamId,
    required this.teamName,
    required this.teamShortName,
    required this.nationality,
    required this.age,
    required this.price,
    required this.points,
    this.imageUrl,
    this.photoUrl,
    required this.stats,
    this.isInjured = false,
    this.injuryStatus,
    this.form = 5,
    this.totalPoints = 0,
  });

  factory PremierLeaguePlayer.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final name = json['name'] as String? ?? '';
    final position = json['position'] as String? ?? 'MID';

    return PremierLeaguePlayer(
      id: id,
      name: name,
      position: position,
      teamId: json['teamId']?.toString() ?? '',
      teamName: json['teamName'] as String? ?? '',
      teamShortName: json['teamShortName'] as String? ?? '',
      nationality: json['nationality'] as String? ?? '',
      age: (json['age'] as num?)?.toInt() ?? 0,
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      points: (json['points'] as num?)?.toInt() ?? 50,
      photoUrl: json['photoUrl'] as String? ?? '',
      imageUrl: json['imageUrl'] as String? ?? json['photoUrl'] as String? ?? '',
      stats: json['stats'] != null ? Map<String, dynamic>.from(json['stats']) : {},
      isInjured: json['isInjured'] as bool? ?? false,
      injuryStatus: json['injuryStatus'] as String? ?? '',
      form: (json['form'] as num?)?.toInt() ?? 5,
      totalPoints: (json['totalPoints'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'position': position,
      'teamId': teamId,
      'teamName': teamName,
      'teamShortName': teamShortName,
      'nationality': nationality,
      'age': age,
      'price': price,
      'points': points,
      'imageUrl': imageUrl,
      'photoUrl': photoUrl,
      'stats': stats,
      'isInjured': isInjured,
      'injuryStatus': injuryStatus,
      'form': form,
      'totalPoints': totalPoints,
    };
  }
}
