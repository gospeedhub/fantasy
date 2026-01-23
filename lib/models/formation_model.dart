class Formation {
  final String id;
  final String name;
  final Map<String, int> positions; // GK: 1, DEF: 4, MID: 4, FWD: 2
  final String description;

  const Formation({
    required this.id,
    required this.name,
    required this.positions,
    required this.description,
  });

  factory Formation.fromJson(Map<String, dynamic> json) {
    // Handle null or empty json
    if (json.isEmpty) {
      return Formation(
        id: 'default',
        name: '4-4-2',
        positions: {'GK': 1, 'DEF': 4, 'MID': 4, 'FWD': 2},
        description: 'Default formation',
      );
    }
    
    return Formation(
      id: json['id'] as String? ?? 'default',
      name: json['name'] as String? ?? '4-4-2',
      positions: Map<String, int>.from(json['positions'] as Map? ?? {'GK': 1, 'DEF': 4, 'MID': 4, 'FWD': 2}),
      description: json['description'] as String? ?? 'Default formation',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'positions': positions,
      'description': description,
    };
  }

  // Get formation string (e.g., "4-4-2")
  String get formationString {
    final def = positions['DEF'] ?? 0;
    final mid = positions['MID'] ?? 0;
    final fwd = positions['FWD'] ?? 0;
    return '$def-$mid-$fwd';
  }

  // Validate if a team matches this formation
  Map<String, dynamic> validateTeam(List<Map<String, dynamic>> players) {
    final positionCounts = <String, int>{};
    
    for (final player in players) {
      final position = player['premierLeaguePosition'] as String? ?? 'UNK';
      positionCounts[position] = (positionCounts[position] ?? 0) + 1;
    }

    // Check if all required positions are filled
    for (final entry in positions.entries) {
      final required = entry.value;
      final actual = positionCounts[entry.key] ?? 0;
      
      if (actual != required) {
        return {
          'isValid': false,
          'error': 'Need exactly $required ${entry.key}s, but have $actual',
        };
      }
    }

    // Check total players
    final totalRequired = positions.values.reduce((a, b) => a + b);
    final totalActual = players.length;
    
    if (totalActual != totalRequired) {
      return {
        'isValid': false,
        'error': 'Need exactly $totalRequired players, but have $totalActual',
      };
    }

    return {
      'isValid': true,
      'error': null,
    };
  }

  // Get available positions for this formation
  List<String> getAvailablePositions() {
    final available = <String>[];
    for (final entry in positions.entries) {
      for (int i = 0; i < entry.value; i++) {
        available.add(entry.key);
      }
    }
    return available;
  }

  // Check if a position can be added
  bool canAddPosition(String position) {
    // This would need to be implemented based on current team state
    // For now, return true if the position exists in the formation
    return positions.containsKey(position);
  }
}
