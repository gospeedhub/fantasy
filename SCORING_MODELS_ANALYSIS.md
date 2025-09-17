# Scoring Models Analysis: Purpose & Usage

## [STATUS] **Overview**

The Fantasy League application has **two distinct scoring models** that serve different purposes:

1. **`scoring_model.dart`** - **Match Performance Scoring System**
2. **`scoring_system_model.dart`** - **Team Building Budget System**

## 🏆 **1. scoring_model.dart - Match Performance Scoring System**

### **Purpose:**
This model handles **real-time match performance scoring** for individual players based on their actual match statistics (goals, assists, clean sheets, etc.).

### **Core Components:**

#### **PlayerMatchStats Class**
```dart
class PlayerMatchStats {
  final int minutes;
  final int goals;
  final int assists;
  final int shotsOnTarget;
  final int keyPasses;
  final bool cleanSheet;
  final int tackles;
  final int blocks;
  final int interceptions;
  final int clearances;
  final int saves;
  final int penaltySaves;
  final int goalsAgainst;
  final int yellowCards;
  final int redCards;
}
```

#### **ScoringResult Class**
```dart
class ScoringResult {
  final int pointsTotal;
  final Map<String, int> breakdown;
}
```

#### **ScoringSystem Class**
- **Default scoring configuration** with position-based points
- **Real-time scoring algorithm** for match performance
- **Position-based scoring rules** (GK, DEF, MID, FWD)
- **Helper methods** for UI display and formatting

### **Scoring Rules (v1.0):**
- **Goals**: FWD:4, MID:5, DEF/GK:6 points
- **Assists**: 3 points
- **Clean Sheets**: DEF/GK:4, MID:1 points
- **Cards**: Yellow:-1, Red:-3 points
- **Optional**: SOT, KP, minutes, defensive actions

### **Services & Screens That Use This Model:**

#### **Services:**
1. **`ScoringService`** (`lib/services/scoring_service.dart`)
   - **Purpose**: API communication with backend scoring system
   - **Backend Calls**:
     - `GET /api/scoring/config` - Get scoring configuration
     - `GET /api/scoring/players/:id/statistics` - Get player statistics
     - `GET /api/scoring/points` - Get current points
     - `GET /api/scoring/leaderboard` - Get leaderboard
     - `POST /api/scoring/ingest/events` - Ingest match events
     - `POST /api/scoring/recompute` - Recompute points
     - `POST /api/scoring/test` - Test scoring function

2. **`ScoringController`** (`lib/controllers/scoring_controller.dart`)
   - **Purpose**: State management for scoring system
   - **Uses**: `ScoringService` for backend communication
   - **Features**: Loading states, error handling, local calculations

#### **Screens:**
1. **`PlayersListScreen`** (`lib/screens/scoring/players_list_screen.dart`)
   - **Purpose**: Display players with real-time scoring
   - **Features**: Position filtering, team filtering, scoring breakdown
   - **Backend Data**: Player statistics, scoring rules, leaderboard

2. **`PlayerCard`** (`lib/widgets/player_card.dart`)
   - **Purpose**: Individual player card with scoring display
   - **Features**: Points display, breakdown, position colors

### **Backend Integration:**
- **Backend Routes**: `backend/routes/scoring.js`
- **Backend Service**: `ScoringEngineService.js`
- **Database Models**: `ScoringRuleset.js`, `PlayerMatchStats.js`, `PlayerMatchPoints.js`

---

## 🎮 **2. scoring_system_model.dart - Team Building Budget System**

### **Purpose:**
This model handles **team building budget management** using a unified points system instead of dollar-based budgets.

### **Core Components:**

#### **ScoringSystem Class**
```dart
class ScoringSystem {
  // Budget allocation
  static const int leagueBudget = 50; // Budget for team drafting
  static const int maxTeamSize = 11; // Maximum players in starting lineup
  static const int maxSubstitutes = 6; // Maximum substitute players
  
  // Position-based point costs for league system
  static const Map<String, int> positionCosts = {
    'GK': 1,    // Goalkeepers: 1 point
    'DEF': 2,   // Defenders: 2 points
    'MID': 3,   // Midfielders: 3 points
    'FWD': 5,   // Forwards: 5 points
  };
}
```

#### **UserBudget Class**
```dart
class UserBudget {
  final int totalBudget;
  final int usedBudget;
  final int remainingBudget;
  final int maxTeamSize;
  final List<String> selectedPlayers;
}
```

### **Budget System:**
- **Total Budget**: 50 points for team building
- **Position Costs**: GK:1, DEF:2, MID:3, FWD:5 points
- **Team Size**: 11 starting + 6 substitutes = 17 total
- **Formation Validation**: Ensures valid team composition

### **Services & Screens That Use This Model:**

#### **Services:**
1. **`TeamController`** (`lib/controllers/team_controller.dart`)
   - **Purpose**: Team building and budget management
   - **Features**:
     - Player selection/deselection
     - Budget tracking
     - Formation validation
     - Team storage
   - **Backend Calls**: None (local storage only)
   - **Uses**: `ScoringSystem` for budget calculations

2. **`PointsController`** (`lib/controllers/points_controller.dart`)
   - **Purpose**: User points and budget management
   - **Features**:
     - Total points tracking
     - Budget management
     - Transaction history
     - Points earning/spending
   - **Backend Calls**: None (local storage only)
   - **Uses**: `ScoringSystem` for budget rules

#### **Screens:**
1. **`TeamBuilderScreen`** (`lib/screens/fantasy/team_builder_screen.dart`)
   - **Purpose**: Build fantasy teams with budget constraints
   - **Features**: Player selection, budget tracking, formation validation
   - **Backend Data**: Players, formations, coaches (via `PremierLeagueService`)

2. **`TeamPreviewScreen`** (`lib/screens/fantasy/team_preview_screen.dart`)
   - **Purpose**: Preview team composition and budget usage
   - **Features**: Team overview, budget breakdown, formation display

### **Backend Integration:**
- **No direct backend calls** - uses local storage
- **Data Source**: Player data from `PremierLeagueService`
- **Storage**: Local storage via `GetStorage`

---

## [REFRESHING] **3. Key Differences & Integration**

### **scoring_model.dart (Match Performance)**
- **Purpose**: Real-time match scoring
- **Data Source**: Backend API calls
- **Scope**: Individual player performance
- **Updates**: Real-time during matches
- **Backend Integration**: Full API integration

### **scoring_system_model.dart (Team Building)**
- **Purpose**: Team building budget
- **Data Source**: Local storage
- **Scope**: Team composition and budget
- **Updates**: User actions (add/remove players)
- **Backend Integration**: None (local only)

### **Integration Points:**
1. **Team Builder** uses both models:
   - `scoring_system_model.dart` for budget management
   - `scoring_model.dart` for player performance display

2. **Player Selection** considers both:
   - Budget constraints from `scoring_system_model.dart`
   - Performance data from `scoring_model.dart`

---

## [STATUS] **4. Backend Data Flow Summary**

### **scoring_model.dart Backend Calls:**
```
Frontend → ScoringService → Backend API
├── GET /api/scoring/config
├── GET /api/scoring/players/:id/statistics
├── GET /api/scoring/points
├── GET /api/scoring/leaderboard
├── POST /api/scoring/ingest/events
├── POST /api/scoring/recompute
└── POST /api/scoring/test
```

### **scoring_system_model.dart Backend Calls:**
```
Frontend → Local Storage (No Backend Calls)
├── Player data from PremierLeagueService
├── Local budget management
└── Local team storage
```

---

## 🎯 **5. Usage Recommendations**

### **When to Use scoring_model.dart:**
- [SUCCESS] Displaying player performance scores
- [SUCCESS] Real-time match scoring
- [SUCCESS] Player statistics and breakdowns
- [SUCCESS] Leaderboards and rankings
- [SUCCESS] Match analysis

### **When to Use scoring_system_model.dart:**
- [SUCCESS] Team building and player selection
- [SUCCESS] Budget management and constraints
- [SUCCESS] Formation validation
- [SUCCESS] Team composition rules
- [SUCCESS] Local team storage

### **Integration Best Practices:**
1. **Team Builder**: Use both models together
2. **Player Display**: Show both budget cost and performance score
3. **Validation**: Use budget system for team constraints
4. **Performance**: Use match scoring for player evaluation

This dual-model approach provides a comprehensive scoring system that handles both real-time performance tracking and team building constraints.
