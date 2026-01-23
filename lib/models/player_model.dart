class PlayerModel {
  final String id;
  final String name;
  final String position; // e.g., Guard, Forward, Midfielder, etc.
  final double priceMillions;
  final String teamCode; // e.g., PHI
  final String countryCode; // e.g., US
  final String? imageUrl;

  const PlayerModel({
    required this.id,
    required this.name,
    required this.position,
    required this.priceMillions,
    required this.teamCode,
    required this.countryCode,
    this.imageUrl,
  });

  factory PlayerModel.fromJson(Map<String, dynamic> json) {
    return PlayerModel(
      id: json['id'] as String,
      name: json['name'] as String,
      position: json['position'] as String,
      priceMillions: (json['priceMillions'] as num).toDouble(),
      teamCode: json['teamCode'] as String,
      countryCode: json['countryCode'] as String,
      imageUrl: json['imageUrl'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'position': position,
      'priceMillions': priceMillions,
      'teamCode': teamCode,
      'countryCode': countryCode,
      'imageUrl': imageUrl,
    };
  }
}


