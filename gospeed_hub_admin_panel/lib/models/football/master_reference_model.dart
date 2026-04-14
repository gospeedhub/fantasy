class MasterTeam {
  final int id;
  final String name;
  final String? code;
  final String country;
  final int? founded;
  final String logo;
  final String? venueName;
  final String? venueCity;
  final int? venueCapacity;
  final List<int> sourceLeagues;

  MasterTeam({
    required this.id,
    required this.name,
    this.code,
    required this.country,
    this.founded,
    required this.logo,
    this.venueName,
    this.venueCity,
    this.venueCapacity,
    this.sourceLeagues = const [],
  });

  factory MasterTeam.fromJson(Map<String, dynamic> json) {
    return MasterTeam(
      id: json['id'] as int,
      name: json['name'] as String,
      code: json['code'] as String?,
      country: json['country'] as String,
      founded: json['founded'] as int?,
      logo: json['logo'] as String,
      venueName: json['venueName'] as String?,
      venueCity: json['venueCity'] as String?,
      venueCapacity: json['venueCapacity'] as int?,
      sourceLeagues: List<int>.from(json['sourceLeagues'] ?? []),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'code': code,
      'country': country,
      'founded': founded,
      'logo': logo,
      'venueName': venueName,
      'venueCity': venueCity,
      'venueCapacity': venueCapacity,
      'sourceLeagues': sourceLeagues,
    };
  }
}

class MasterPlayer {
  final int id;
  final String name;
  final String? firstname;
  final String? lastname;
  final int? age;
  final String? nationality;
  final String photo;

  MasterPlayer({
    required this.id,
    required this.name,
    this.firstname,
    this.lastname,
    this.age,
    this.nationality,
    required this.photo,
  });

  factory MasterPlayer.fromJson(Map<String, dynamic> json) {
    return MasterPlayer(
      id: json['id'] as int,
      name: json['name'] as String,
      firstname: json['firstname'] as String?,
      lastname: json['lastname'] as String?,
      age: json['age'] as int?,
      nationality: json['nationality'] as String?,
      photo: json['photo'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'firstname': firstname,
      'lastname': lastname,
      'age': age,
      'nationality': nationality,
      'photo': photo,
    };
  }
}
