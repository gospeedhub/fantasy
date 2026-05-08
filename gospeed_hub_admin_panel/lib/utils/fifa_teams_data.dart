class FifaTeamData {
  final String name;
  final String code;
  final String flagCode;

  const FifaTeamData({
    required this.name,
    required this.code,
    required this.flagCode,
  });

  String get flagUrl =>
      'https://flagcdn.com/w160/${flagCode.toLowerCase()}.png';

  static const List<FifaTeamData> allTeams = [
    // HOSTS
    FifaTeamData(name: 'Canada', code: 'CAN', flagCode: 'CA'),
    FifaTeamData(name: 'Mexico', code: 'MEX', flagCode: 'MX'),
    FifaTeamData(name: 'United States', code: 'USA', flagCode: 'US'),

    // AFC
    FifaTeamData(name: 'Australia', code: 'AUS', flagCode: 'AU'),
    FifaTeamData(name: 'Iraq', code: 'IRQ', flagCode: 'IQ'),
    FifaTeamData(name: 'Iran', code: 'IRN', flagCode: 'IR'),
    FifaTeamData(name: 'Japan', code: 'JPN', flagCode: 'JP'),
    FifaTeamData(name: 'Jordan', code: 'JOR', flagCode: 'JO'),
    FifaTeamData(name: 'Korea Republic', code: 'KOR', flagCode: 'KR'),
    FifaTeamData(name: 'Qatar', code: 'QAT', flagCode: 'QA'),
    FifaTeamData(name: 'Saudi Arabia', code: 'KSA', flagCode: 'SA'),
    FifaTeamData(name: 'Uzbekistan', code: 'UZB', flagCode: 'UZ'),

    // CAF
    FifaTeamData(name: 'Algeria', code: 'ALG', flagCode: 'DZ'),
    FifaTeamData(name: 'Cape Verde', code: 'CPV', flagCode: 'CV'),
    FifaTeamData(name: 'Congo DR', code: 'COD', flagCode: 'CD'),
    FifaTeamData(name: 'Côte d\'Ivoire', code: 'CIV', flagCode: 'CI'),
    FifaTeamData(name: 'Egypt', code: 'EGY', flagCode: 'EG'),
    FifaTeamData(name: 'Ghana', code: 'GHA', flagCode: 'GH'),
    FifaTeamData(name: 'Morocco', code: 'MAR', flagCode: 'MA'),
    FifaTeamData(name: 'Senegal', code: 'SEN', flagCode: 'SN'),
    FifaTeamData(name: 'South Africa', code: 'RSA', flagCode: 'ZA'),
    FifaTeamData(name: 'Tunisia', code: 'TUN', flagCode: 'TN'),

    // CONCACAF
    FifaTeamData(name: 'Curaçao', code: 'CUW', flagCode: 'CW'),
    FifaTeamData(name: 'Haiti', code: 'HAI', flagCode: 'HT'),
    FifaTeamData(name: 'Panama', code: 'PAN', flagCode: 'PA'),

    // CONMEBOL
    FifaTeamData(name: 'Argentina', code: 'ARG', flagCode: 'AR'),
    FifaTeamData(name: 'Brazil', code: 'BRA', flagCode: 'BR'),
    FifaTeamData(name: 'Colombia', code: 'COL', flagCode: 'CO'),
    FifaTeamData(name: 'Ecuador', code: 'ECU', flagCode: 'EC'),
    FifaTeamData(name: 'Paraguay', code: 'PAR', flagCode: 'PY'),
    FifaTeamData(name: 'Uruguay', code: 'URU', flagCode: 'UY'),

    // OFC
    FifaTeamData(name: 'New Zealand', code: 'NZL', flagCode: 'NZ'),

    // UEFA
    FifaTeamData(name: 'Austria', code: 'AUT', flagCode: 'AT'),
    FifaTeamData(name: 'Belgium', code: 'BEL', flagCode: 'BE'),
    FifaTeamData(
      name: 'Bosnia and Herzegovina',
      code: 'BIH',
      flagCode: 'BA',
    ),
    FifaTeamData(name: 'Croatia', code: 'CRO', flagCode: 'HR'),
    FifaTeamData(name: 'Czechia', code: 'CZE', flagCode: 'CZ'),
    FifaTeamData(name: 'England', code: 'ENG', flagCode: 'GB'),
    FifaTeamData(name: 'France', code: 'FRA', flagCode: 'FR'),
    FifaTeamData(name: 'Germany', code: 'GER', flagCode: 'DE'),
    FifaTeamData(name: 'Netherlands', code: 'NED', flagCode: 'NL'),
    FifaTeamData(name: 'Norway', code: 'NOR', flagCode: 'NO'),
    FifaTeamData(name: 'Portugal', code: 'POR', flagCode: 'PT'),
    FifaTeamData(name: 'Scotland', code: 'SCO', flagCode: 'GB'),
    FifaTeamData(name: 'Spain', code: 'ESP', flagCode: 'ES'),
    FifaTeamData(name: 'Sweden', code: 'SWE', flagCode: 'SE'),
    FifaTeamData(name: 'Switzerland', code: 'SUI', flagCode: 'CH'),
    FifaTeamData(name: 'Türkiye', code: 'TUR', flagCode: 'TR'),
  ];
}