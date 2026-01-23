import '../models/player_model.dart';

class PlayerRepository {
  const PlayerRepository();

  List<PlayerModel> getAllPlayers() {
    // Expanded demo dataset; replace with backend/API later
    return const [
      PlayerModel(id: '1', name: 'Tyrese Maxey', position: 'Guard', priceMillions: 17.8, teamCode: 'PHI', countryCode: 'US'),
      PlayerModel(id: '2', name: 'Dyson Daniels', position: 'Guard', priceMillions: 16.5, teamCode: 'ATL', countryCode: 'AU'),
      PlayerModel(id: '3', name: 'Stephen Curry', position: 'Guard', priceMillions: 51.9, teamCode: 'GSW', countryCode: 'US'),
      PlayerModel(id: '4', name: 'Luka Dončić', position: 'Guard', priceMillions: 49.0, teamCode: 'DAL', countryCode: 'SI'),
      PlayerModel(id: '5', name: 'LeBron James', position: 'Forward', priceMillions: 47.6, teamCode: 'LAL', countryCode: 'US'),
      PlayerModel(id: '6', name: 'Giannis Antetokounmpo', position: 'Forward', priceMillions: 45.6, teamCode: 'MIL', countryCode: 'GR'),
      PlayerModel(id: '7', name: 'Nikola Jokic', position: 'Center', priceMillions: 48.9, teamCode: 'DEN', countryCode: 'RS'),
      PlayerModel(id: '8', name: 'Joel Embiid', position: 'Center', priceMillions: 47.6, teamCode: 'PHI', countryCode: 'CM'),
      PlayerModel(id: '9', name: 'Kevin Durant', position: 'Forward', priceMillions: 47.6, teamCode: 'PHX', countryCode: 'US'),
      PlayerModel(id: '10', name: 'Jayson Tatum', position: 'Forward', priceMillions: 32.6, teamCode: 'BOS', countryCode: 'US'),
      PlayerModel(id: '11', name: 'Kyrie Irving', position: 'Guard', priceMillions: 37.0, teamCode: 'DAL', countryCode: 'AU'),
      PlayerModel(id: '12', name: 'Jamal Murray', position: 'Guard', priceMillions: 33.0, teamCode: 'DEN', countryCode: 'CA'),
      PlayerModel(id: '13', name: 'Anthony Davis', position: 'Center', priceMillions: 40.6, teamCode: 'LAL', countryCode: 'US'),
      PlayerModel(id: '14', name: 'Bam Adebayo', position: 'Center', priceMillions: 32.6, teamCode: 'MIA', countryCode: 'US'),
      PlayerModel(id: '15', name: 'Jimmy Butler', position: 'Forward', priceMillions: 45.2, teamCode: 'MIA', countryCode: 'US'),
      PlayerModel(id: '16', name: 'Shai Gilgeous-Alexander', position: 'Guard', priceMillions: 33.3, teamCode: 'OKC', countryCode: 'CA'),
      PlayerModel(id: '17', name: 'Kawhi Leonard', position: 'Forward', priceMillions: 45.6, teamCode: 'LAC', countryCode: 'US'),
      PlayerModel(id: '18', name: 'Damian Lillard', position: 'Guard', priceMillions: 45.6, teamCode: 'MIL', countryCode: 'US'),
      PlayerModel(id: '19', name: 'Donovan Mitchell', position: 'Guard', priceMillions: 33.1, teamCode: 'CLE', countryCode: 'US'),
      PlayerModel(id: '20', name: 'Devin Booker', position: 'Guard', priceMillions: 36.0, teamCode: 'PHX', countryCode: 'US'),
    ];
  }
}


