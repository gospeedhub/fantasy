# Phase 6: Remaining Screens & Widgets Dark Theme Implementation Plan

## Overview
This phase completes the dark theme implementation for the remaining 15 components (10 screens + 5 widgets) that still have hardcoded colors.

## Remaining Components Analysis

### **Screens (10 total)**

#### **1. Prediction Screens (5 screens)**
- `lib/screens/predictions/predictions_screen.dart` - Main predictions screen
- `lib/screens/predictions/prediction_dashboard_screen.dart` - Prediction dashboard  
- `lib/screens/predictions/prediction_results_screen.dart` - Prediction results
- `lib/screens/predictions/weekly_match_prediction_screen.dart` - Weekly match predictions
- `lib/screens/predictions/season_winner_prediction_screen.dart` - Season winner predictions

#### **2. Leaderboard Screens (4 screens)**
- `lib/screens/leaderboards/leaderboards_screen.dart` - Main leaderboards screen
- `lib/screens/leaderboards/fantasy_league_rankings_tab.dart` - Fantasy rankings tab
- `lib/screens/leaderboards/all_weeks_rankings_screen.dart` - All weeks rankings
- `lib/screens/leaderboards/premier_league_standings_tab.dart` - Premier League standings tab

#### **3. Fantasy Team Screens (2 screens)**
- `lib/screens/fantasy_team/team_preview_screen.dart` - Team preview screen
- `lib/screens/fantasy_team/team_statistics_screen.dart` - Team statistics screen

#### **4. Other Screens (1 screen)**
- `lib/screens/premier_league/premier_league_teams_screen.dart` - Premier League teams screen

### **Widgets (5 total)**

#### **1. Custom Widgets (3 widgets)**
- `lib/widgets/custom_button.dart` - Custom button widget
- `lib/widgets/search_modal_widget.dart` - Search modal widget
- `lib/widgets/fantasy_rankings_table.dart` - Fantasy rankings table

#### **2. Home Widgets (2 widgets)**
- `lib/widgets/home/fantasy_card.dart` - Fantasy card widget
- `lib/widgets/home/welcome_carousel.dart` - Welcome carousel widget

## Implementation Strategy

### **Phase 6.1: Prediction Screens (Day 1-2)**
**Priority: High** - These are core user-facing screens

#### **6.1.1 Predictions Screen**
- **File**: `lib/screens/predictions/predictions_screen.dart`
- **Changes**:
  - Background: `Colors.grey.shade50` → `Theme.of(context).colorScheme.surface`
  - AppBar: `Colors.white` → `Theme.of(context).colorScheme.onPrimary`
  - TabBar: `Colors.white` → `Theme.of(context).colorScheme.surface`
  - Tab colors: `Colors.grey[600]` → `Theme.of(context).colorScheme.onSurfaceVariant`

#### **6.1.2 Prediction Dashboard Screen**
- **File**: `lib/screens/predictions/prediction_dashboard_screen.dart`
- **Changes**:
  - Background: `Colors.grey.shade50` → `Theme.of(context).colorScheme.surface`
  - AppBar colors: theme-aware
  - Card backgrounds: theme-aware

#### **6.1.3 Prediction Results Screen**
- **File**: `lib/screens/predictions/prediction_results_screen.dart`
- **Changes**:
  - Background: `Colors.grey.shade50` → `Theme.of(context).colorScheme.surface`
  - Tab section: `Colors.white` → `Theme.of(context).colorScheme.surface`
  - Tab colors: theme-aware

#### **6.1.4 Weekly Match Prediction Screen**
- **File**: `lib/screens/predictions/weekly_match_prediction_screen.dart`
- **Changes**:
  - Background and card colors: theme-aware
  - Text colors: theme-aware

#### **6.1.5 Season Winner Prediction Screen**
- **File**: `lib/screens/predictions/season_winner_prediction_screen.dart`
- **Changes**:
  - Background and card colors: theme-aware
  - Text colors: theme-aware

### **Phase 6.2: Leaderboard Screens (Day 2-3)**
**Priority: High** - Frequently accessed by users

#### **6.2.1 Leaderboards Screen**
- **File**: `lib/screens/leaderboards/leaderboards_screen.dart`
- **Changes**:
  - Background: `AppTheme.surfaceSoft` → `Theme.of(context).colorScheme.surface`
  - TabBar: `Colors.white` → `Theme.of(context).colorScheme.surface`
  - AppBar colors: theme-aware
  - Tab colors: `Colors.grey[600]` → `Theme.of(context).colorScheme.onSurfaceVariant`

#### **6.2.2 Fantasy League Rankings Tab**
- **File**: `lib/screens/leaderboards/fantasy_league_rankings_tab.dart`
- **Changes**:
  - Loading state colors: `Colors.grey` → `Theme.of(context).colorScheme.onSurfaceVariant`
  - Text colors: theme-aware

#### **6.2.3 All Weeks Rankings Screen**
- **File**: `lib/screens/leaderboards/all_weeks_rankings_screen.dart`
- **Changes**:
  - Background and card colors: theme-aware
  - Text colors: theme-aware

#### **6.2.4 Premier League Standings Tab**
- **File**: `lib/screens/leaderboards/premier_league_standings_tab.dart`
- **Changes**:
  - Background and card colors: theme-aware
  - Text colors: theme-aware

### **Phase 6.3: Fantasy Team Screens (Day 3)**
**Priority: Medium** - Team management screens

#### **6.3.1 Team Preview Screen**
- **File**: `lib/screens/fantasy_team/team_preview_screen.dart`
- **Changes**:
  - Background: `AppTheme.surfaceSoft` → `Theme.of(context).colorScheme.surface`
  - AppBar: `Colors.white` → `Theme.of(context).colorScheme.onPrimary`
  - Dialog colors: theme-aware

#### **6.3.2 Team Statistics Screen**
- **File**: `lib/screens/fantasy_team/team_statistics_screen.dart`
- **Changes**:
  - Background: `AppTheme.surfaceSoft` → `Theme.of(context).colorScheme.surface`
  - TabBar: `Colors.white` → `Theme.of(context).colorScheme.surface`
  - Tab colors: theme-aware

### **Phase 6.4: Other Screens (Day 3)**
**Priority: Medium**

#### **6.4.1 Premier League Teams Screen**
- **File**: `lib/screens/premier_league/premier_league_teams_screen.dart`
- **Changes**:
  - Background and card colors: theme-aware
  - Text colors: theme-aware

### **Phase 6.5: Custom Widgets (Day 4)**
**Priority: High** - Reusable across multiple screens

#### **6.5.1 Custom Button Widget**
- **File**: `lib/widgets/custom_button.dart`
- **Changes**:
  - Default colors: `Color(0xFF345DC8)` → `Theme.of(context).colorScheme.primary`
  - Text colors: theme-aware
  - Border colors: theme-aware

#### **6.5.2 Search Modal Widget**
- **File**: `lib/widgets/search_modal_widget.dart`
- **Changes**:
  - Modal background: theme-aware
  - Input field colors: theme-aware
  - Text colors: theme-aware

#### **6.5.3 Fantasy Rankings Table Widget**
- **File**: `lib/widgets/fantasy_rankings_table.dart`
- **Changes**:
  - Table background: theme-aware
  - Row colors: theme-aware
  - Text colors: theme-aware

### **Phase 6.6: Home Widgets (Day 4)**
**Priority: Medium** - Home screen components

#### **6.6.1 Fantasy Card Widget**
- **File**: `lib/widgets/home/fantasy_card.dart`
- **Changes**:
  - Card background: theme-aware
  - Shadow colors: theme-aware
  - Text colors: theme-aware

#### **6.6.2 Welcome Carousel Widget**
- **File**: `lib/widgets/home/welcome_carousel.dart`
- **Changes**:
  - Carousel background: theme-aware
  - Indicator colors: theme-aware
  - Text colors: theme-aware

## Common Color Replacements

### **Background Colors**
```dart
// BEFORE
backgroundColor: Colors.grey.shade50
backgroundColor: AppTheme.surfaceSoft
backgroundColor: Colors.white

// AFTER
backgroundColor: Theme.of(context).colorScheme.surface
```

### **AppBar Colors**
```dart
// BEFORE
backgroundColor: AppTheme.primaryColor
foregroundColor: Colors.white
color: Colors.white

// AFTER
backgroundColor: Theme.of(context).colorScheme.primary
foregroundColor: Theme.of(context).colorScheme.onPrimary
color: Theme.of(context).colorScheme.onPrimary
```

### **Text Colors**
```dart
// BEFORE
color: Colors.grey[600]
color: Colors.white
color: Colors.black87

// AFTER
color: Theme.of(context).colorScheme.onSurfaceVariant
color: Theme.of(context).colorScheme.onSurface
color: Theme.of(context).colorScheme.onSurface
```

### **Tab Colors**
```dart
// BEFORE
labelColor: AppTheme.primaryColor
unselectedLabelColor: Colors.grey[600]

// AFTER
labelColor: Theme.of(context).colorScheme.primary
unselectedLabelColor: Theme.of(context).colorScheme.onSurfaceVariant
```

## Testing Strategy

### **Per Component Testing**
1. Test in light theme - ensure no visual changes
2. Test in dark theme - verify proper dark colors
3. Test theme switching - ensure smooth transitions
4. Test all interactive elements

### **Integration Testing**
1. Navigate between screens in both themes
2. Test modal dialogs and overlays
3. Test form inputs and buttons
4. Verify consistent appearance across all screens

## Success Criteria

### **Phase 6 Complete When:**
- [ ] All 10 remaining screens support dark theme
- [ ] All 5 remaining widgets support dark theme
- [ ] Light theme appearance unchanged
- [ ] Dark theme looks consistent and professional
- [ ] Theme switching works smoothly
- [ ] No linter errors introduced
- [ ] All interactive elements work in both themes

## Estimated Timeline
- **Total Duration**: 4 days
- **Phase 6.1**: Prediction Screens (Day 1-2)
- **Phase 6.2**: Leaderboard Screens (Day 2-3)
- **Phase 6.3**: Fantasy Team Screens (Day 3)
- **Phase 6.4**: Other Screens (Day 3)
- **Phase 6.5**: Custom Widgets (Day 4)
- **Phase 6.6**: Home Widgets (Day 4)

## Risk Mitigation
- **Preserve Light Theme**: Always test light theme after changes
- **Incremental Changes**: One component at a time
- **Rollback Plan**: Git commits for each component
- **User Testing**: Test theme switching frequently

## Notes
- Keep hardcoded colors for feature-specific elements (success/error colors, etc.)
- Focus on structural colors (backgrounds, text, borders)
- Ensure accessibility in both themes
- Maintain visual hierarchy and contrast
