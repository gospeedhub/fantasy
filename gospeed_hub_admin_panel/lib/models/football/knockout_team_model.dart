class KnockoutTeam {
  final String id;
  final String name;
  final String code; // e.g., 'USA', 'MEX'
  final String flagUrl;
  final String? primaryColor;

  const KnockoutTeam({
    required this.id,
    required this.name,
    required this.code,
    required this.flagUrl,
    this.primaryColor,
  });

  factory KnockoutTeam.fromJson(Map<String, dynamic> json) {
    return KnockoutTeam(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      code: json['code'] as String? ?? '',
      flagUrl: json['flagUrl'] as String? ?? '',
      primaryColor: json['primaryColor'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'code': code,
      'flagUrl': flagUrl,
      'primaryColor': primaryColor,
    };
  }

  KnockoutTeam copyWith({
    String? id,
    String? name,
    String? code,
    String? flagUrl,
    String? primaryColor,
  }) {
    return KnockoutTeam(
      id: id ?? this.id,
      name: name ?? this.name,
      code: code ?? this.code,
      flagUrl: flagUrl ?? this.flagUrl,
      primaryColor: primaryColor ?? this.primaryColor,
    );
  }
}
