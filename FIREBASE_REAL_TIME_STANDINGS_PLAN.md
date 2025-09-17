# Firebase Real-Time Standings Implementation Plan

## Current Backend Ranking Logic Analysis

### Current Ranking Algorithm (from backend/index.js lines 1570-1588):
```javascript
const sortedStandings = standings.sort((a, b) => {
  // Primary sort: Points (descending)
  if (b.points !== a.points) {
    return b.points - a.points;
  }
  
  // Secondary sort: Goal difference (descending)
  if (b.gd !== a.gd) {
    return b.gd - a.gd;
  }
  
  // Tertiary sort: Goals for (descending)
  if (b.gf !== a.gf) {
    return b.gf - a.gf;
  }
  
  // Final sort: Team ID (ascending) for consistency
  return a.teamId - b.teamId;
});
```

### Ranking Criteria (in order of priority):
1. **Points** (descending) - Most important
2. **Goal Difference** (descending) - Tiebreaker 1
3. **Goals For** (descending) - Tiebreaker 2
4. **Team ID** (ascending) - Final tiebreaker for consistency

## Implementation Plan

### Phase 1: Firebase Data Structure Setup

#### 1.1 Create Standings Collection Structure
```javascript
// Firebase Collection: standings
// Document ID: teamId (1, 2, 3, ..., 20)
{
  teamId: 1,
  teamName: "Arsenal",
  teamShortName: "ARS",
  teamLogoUrl: "/api/mock/images/badges/1_ARS.png",
  
  // Statistics
  played: 4,
  won: 3,
  drawn: 0,
  lost: 1,
  goalsFor: 14,
  goalsAgainst: 5,
  goalDifference: 9,
  points: 9,
  
  // Ranking
  position: 2, // Calculated based on ranking algorithm
  previousPosition: 1, // For position change detection
  
  // Form (last 5 matches)
  form: "WWLW",
  
  // Metadata
  lastUpdated: Timestamp,
  season: "2025/26",
  gameweek: 4,
  
  // Change tracking
  positionChanged: true,
  pointsChanged: true,
  goalsChanged: true
}
```

#### 1.2 Create Standings Update Service
```javascript
// backend/services/FirebaseStandingsService.js
class FirebaseStandingsService {
  constructor() {
    this.db = admin.firestore();
    this.mockDataService = new MockDataService();
  }

  // Initialize standings in Firebase from mock data
  async initializeStandings() {
    try {
      const [standings, teams] = await Promise.all([
        this.mockDataService.getStandings(),
        this.mockDataService.getTeams()
      ]);

      const teamMap = new Map();
      teams.forEach(team => {
        teamMap.set(team.id, team);
      });

      // Sort standings using the same algorithm
      const sortedStandings = this.sortStandings(standings);
      
      // Save to Firebase with positions
      const batch = this.db.batch();
      
      sortedStandings.forEach((standing, index) => {
        const team = teamMap.get(standing.teamId);
        const position = index + 1;
        
        const docRef = this.db.collection('standings').doc(standing.teamId.toString());
        batch.set(docRef, {
          teamId: standing.teamId,
          teamName: team?.name || 'Unknown Team',
          teamShortName: team?.shortName || 'UNK',
          teamLogoUrl: this.buildTeamLogoUrl(team),
          
          // Statistics
          played: standing.played,
          won: standing.won,
          drawn: standing.drawn,
          lost: standing.lost,
          goalsFor: standing.gf,
          goalsAgainst: standing.ga,
          goalDifference: standing.gd,
          points: standing.points,
          
          // Ranking
          position: position,
          previousPosition: position,
          
          // Form
          form: this.generateFormString(standing),
          
          // Metadata
          lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          season: '2025/26',
          gameweek: 4,
          
          // Change tracking
          positionChanged: false,
          pointsChanged: false,
          goalsChanged: false
        });
      });

      await batch.commit();
      console.log('[SUCCESS] Standings initialized in Firebase');
    } catch (error) {
      console.error('[ERROR] Failed to initialize standings:', error);
      throw error;
    }
  }

  // Sort standings using the same algorithm as backend
  sortStandings(standings) {
    return standings.sort((a, b) => {
      // Primary sort: Points (descending)
      if (b.points !== a.points) {
        return b.points - a.points;
      }
      
      // Secondary sort: Goal difference (descending)
      if (b.gd !== a.gd) {
        return b.gd - a.gd;
      }
      
      // Tertiary sort: Goals for (descending)
      if (b.gf !== a.gf) {
        return b.gf - a.gf;
      }
      
      // Final sort: Team ID (ascending) for consistency
      return a.teamId - b.teamId;
    });
  }

  // Update standings with new data
  async updateStandings(updates) {
    try {
      // Get current standings
      const standingsSnapshot = await this.db.collection('standings').get();
      const currentStandings = [];
      
      standingsSnapshot.forEach(doc => {
        currentStandings.push({ id: doc.id, ...doc.data() });
      });

      // Apply updates
      const updatedStandings = this.applyUpdates(currentStandings, updates);
      
      // Re-sort and recalculate positions
      const sortedStandings = this.sortStandings(updatedStandings);
      
      // Update Firebase with new positions and change flags
      const batch = this.db.batch();
      
      sortedStandings.forEach((standing, index) => {
        const newPosition = index + 1;
        const previousPosition = standing.position;
        const positionChanged = newPosition !== previousPosition;
        
        const docRef = this.db.collection('standings').doc(standing.teamId.toString());
        batch.update(docRef, {
          ...standing,
          position: newPosition,
          previousPosition: previousPosition,
          positionChanged: positionChanged,
          lastUpdated: admin.firestore.FieldValue.serverTimestamp()
        });
      });

      await batch.commit();
      console.log('[SUCCESS] Standings updated in Firebase');
    } catch (error) {
      console.error('[ERROR] Failed to update standings:', error);
      throw error;
    }
  }
}
```

### Phase 2: Backend API Enhancement

#### 2.1 Add Firebase Standings Endpoints
```javascript
// backend/index.js

// Initialize standings in Firebase
app.post('/api/standings/initialize', async (req, res) => {
  try {
    const standingsService = new FirebaseStandingsService();
    await standingsService.initializeStandings();
    
    res.json({
      success: true,
      message: 'Standings initialized in Firebase'
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      error: 'Failed to initialize standings'
    });
  }
});

// Update standings (for testing/simulation)
app.post('/api/standings/update', async (req, res) => {
  try {
    const { updates } = req.body;
    const standingsService = new FirebaseStandingsService();
    await standingsService.updateStandings(updates);
    
    res.json({
      success: true,
      message: 'Standings updated successfully'
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      error: 'Failed to update standings'
    });
  }
});

// Get standings from Firebase (for comparison)
app.get('/api/standings/firebase', async (req, res) => {
  try {
    const standingsSnapshot = await db.collection('standings').get();
    const standings = [];
    
    standingsSnapshot.forEach(doc => {
      standings.push(doc.data());
    });
    
    res.json({
      success: true,
      data: standings
    });
  } catch (error) {
    res.status(500).json({
      success: false,
      error: 'Failed to fetch standings from Firebase'
    });
  }
});
```

### Phase 3: Frontend Real-Time Controller

#### 3.1 Create Firebase Standings Controller
```dart
// lib/controllers/firebase_standings_controller.dart
class FirebaseStandingsController extends GetxController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  // Individual team observables
  final RxMap<int, LeagueTableEntry> _teamEntries = <int, LeagueTableEntry>{}.obs;
  final RxString lastUpdated = ''.obs;
  final RxBool isConnected = false.obs;
  final RxList<PositionChange> positionChanges = <PositionChange>[].obs;
  
  StreamSubscription<QuerySnapshot>? _standingsListener;
  
  @override
  void onInit() {
    super.onInit();
    _setupRealTimeListener();
  }
  
  @override
  void onClose() {
    _standingsListener?.cancel();
    super.onClose();
  }
  
  // Setup real-time Firebase listener
  void _setupRealTimeListener() {
    _standingsListener = _firestore
        .collection('standings')
        .orderBy('position')
        .snapshots()
        .listen(_handleStandingsUpdate, onError: _handleError);
  }
  
  // Handle real-time updates
  void _handleStandingsUpdate(QuerySnapshot snapshot) {
    isConnected.value = true;
    
    for (final docChange in snapshot.docChanges) {
      final data = docChange.doc.data() as Map<String, dynamic>;
      final teamId = data['teamId'] as int;
      
      switch (docChange.type) {
        case DocumentChangeType.added:
        case DocumentChangeType.modified:
          _updateTeamEntry(teamId, data);
          break;
        case DocumentChangeType.removed:
          _teamEntries.remove(teamId);
          break;
      }
    }
    
    lastUpdated.value = DateTime.now().toIso8601String();
  }
  
  // Update individual team entry
  void _updateTeamEntry(int teamId, Map<String, dynamic> data) {
    final existingEntry = _teamEntries[teamId];
    final newEntry = LeagueTableEntry.fromMap(data);
    
    // Check for position changes
    if (existingEntry != null && existingEntry.position != newEntry.position) {
      _trackPositionChange(existingEntry, newEntry);
    }
    
    _teamEntries[teamId] = newEntry;
  }
  
  // Track position changes for animations
  void _trackPositionChange(LeagueTableEntry oldEntry, LeagueTableEntry newEntry) {
    final change = PositionChange(
      teamId: newEntry.teamId,
      teamName: newEntry.teamName,
      oldPosition: oldEntry.position,
      newPosition: newEntry.position,
      changeType: newEntry.position < oldEntry.position 
          ? PositionChangeType.up 
          : PositionChangeType.down,
      timestamp: DateTime.now(),
    );
    
    positionChanges.insert(0, change);
    
    // Keep only last 10 changes
    if (positionChanges.length > 10) {
      positionChanges.removeLast();
    }
  }
  
  // Get sorted entries (reactive)
  List<LeagueTableEntry> get sortedEntries {
    return _teamEntries.values.toList()
      ..sort((a, b) => a.position.compareTo(b.position));
  }
  
  // Get team by ID
  LeagueTableEntry? getTeamById(int teamId) {
    return _teamEntries[teamId];
  }
  
  // Get teams that changed position
  List<LeagueTableEntry> get teamsWithPositionChanges {
    return _teamEntries.values.where((entry) => entry.positionChanged).toList();
  }
}
```

#### 3.2 Create Position Change Model
```dart
// lib/models/position_change_model.dart
class PositionChange {
  final int teamId;
  final String teamName;
  final int oldPosition;
  final int newPosition;
  final PositionChangeType changeType;
  final DateTime timestamp;
  
  PositionChange({
    required this.teamId,
    required this.teamName,
    required this.oldPosition,
    required this.newPosition,
    required this.changeType,
    required this.timestamp,
  });
  
  int get positionDifference => (newPosition - oldPosition).abs();
}

enum PositionChangeType {
  up,    // Moved up in table
  down,  // Moved down in table
}
```

### Phase 4: Optimized UI Implementation

#### 4.1 Selective UI Updates with Animations
```dart
// lib/screens/leaderboards/premier_league_standings_tab.dart
class _PremierLeagueStandingsTabState extends State<PremierLeagueStandingsTab> {
  late FirebaseStandingsController _controller;
  
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Header with connection status
        _buildHeaderWithStatus(),
        
        // Position changes indicator
        Obx(() => _buildPositionChangesIndicator()),
        
        // Table with selective updates
        Expanded(
          child: Obx(() {
            final entries = _controller.sortedEntries;
            return _buildOptimizedTable(entries);
          }),
        ),
        
        // Last updated indicator
        Obx(() => _buildLastUpdated(_controller.lastUpdated.value)),
      ],
    );
  }
  
  Widget _buildPositionChangesIndicator() {
    if (_controller.positionChanges.isEmpty) return const SizedBox.shrink();
    
    return Container(
      margin: const EdgeInsets.all(8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: _controller.positionChanges.take(5).map((change) {
            return _buildPositionChangeChip(change);
          }).toList(),
        ),
      ),
    );
  }
  
  Widget _buildPositionChangeChip(PositionChange change) {
    final color = change.changeType == PositionChangeType.up 
        ? Colors.green 
        : Colors.red;
    
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            change.changeType == PositionChangeType.up 
                ? Icons.arrow_upward 
                : Icons.arrow_downward,
            color: color,
            size: 16,
          ),
          const SizedBox(width: 4),
          Text(
            '${change.teamName} ${change.oldPosition}→${change.newPosition}',
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildOptimizedTable(List<LeagueTableEntry> entries) {
    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        return Obx(() => _buildAnimatedTableRow(entry, index));
      },
    );
  }
  
  Widget _buildAnimatedTableRow(LeagueTableEntry entry, int index) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeInOut,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: Container(
          key: ValueKey('${entry.teamId}_${entry.position}_${entry.points}'),
          child: _buildRowContent(entry, index),
        ),
      ),
    );
  }
}
```

### Phase 5: Testing & Simulation

#### 5.1 Create Standings Update Simulator
```javascript
// backend/services/StandingsSimulator.js
class StandingsSimulator {
  constructor() {
    this.standingsService = new FirebaseStandingsService();
  }
  
  // Simulate realistic standings changes
  async simulateStandingsChanges() {
    const changes = this.generateRealisticChanges();
    await this.standingsService.updateStandings(changes);
  }
  
  // Generate realistic changes
  generateRealisticChanges() {
    const changes = [];
    
    // Simulate 1-3 teams having changes per update
    const numChanges = Math.floor(Math.random() * 3) + 1;
    const teamsToChange = this.getRandomTeams(numChanges);
    
    teamsToChange.forEach(teamId => {
      changes.push({
        teamId: teamId,
        type: this.getRandomChangeType(),
        value: this.getRandomChangeValue()
      });
    });
    
    return changes;
  }
  
  // Start simulation
  startSimulation() {
    setInterval(async () => {
      await this.simulateStandingsChanges();
    }, 60000); // Simulate changes every minute
  }
}
```

## Benefits of This Implementation

### 1. **Real-time Updates**
- ✅ Changes appear instantly via Firebase streams
- ✅ No more 30-second polling delays
- ✅ Live-sports-like experience

### 2. **Accurate Ranking**
- ✅ Uses same algorithm as backend
- ✅ Proper tie-breaking (points → goal difference → goals for → team ID)
- ✅ Position changes tracked and animated

### 3. **Selective Updates**
- ✅ Only changed rows update
- ✅ Position change animations
- ✅ No full table rebuilds

### 4. **Performance**
- ✅ Reduced server load
- ✅ Efficient Firebase queries
- ✅ Optimized UI updates

## Implementation Timeline

### Week 1: Backend Setup
- [ ] Create `FirebaseStandingsService`
- [ ] Initialize standings in Firebase
- [ ] Add update endpoints
- [ ] Test ranking algorithm

### Week 2: Frontend Controller
- [ ] Create `FirebaseStandingsController`
- [ ] Implement Firebase listeners
- [ ] Add position change tracking
- [ ] Test real-time updates

### Week 3: UI Implementation
- [ ] Implement selective UI updates
- [ ] Add position change animations
- [ ] Add connection status indicators
- [ ] Performance optimization

### Week 4: Testing & Polish
- [ ] Create standings simulator
- [ ] End-to-end testing
- [ ] Error handling
- [ ] Documentation

This implementation provides a robust, real-time standings system that accurately reflects position changes and provides a smooth user experience!
