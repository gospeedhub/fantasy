# Complete Mock Data Update Guide

## 🎯 Overview
This guide will help you update all mock data to match real API-Football data for the Premier League 2023 season.

## 📋 Prerequisites

### 1. Get API-Football Key
1. Go to [API-Football](https://www.api-football.com/)
2. Sign up for a free account
3. Get your API key from the dashboard
4. Free plan gives you 100 requests per day

### 2. Set Up Environment
Create `backend/.env` file:
```env
API_FOOTBALL_KEY=your-actual-api-football-key-here
```

### 3. Install Dependencies
```bash
cd backend
npm install axios
```

## 🚀 Step-by-Step Instructions

### Step 1: Create Backup (Recommended)
```bash
cd backend
node scripts/backup-mock-data.js create
```
This creates a timestamped backup of all your current mock data.

### Step 2: Run the Update Script
```bash
cd backend
node scripts/update-mock-data.js
```

### Step 3: Verify the Update
Check the console output for:
```
🎉 Mock data update completed successfully!
📈 Summary:
   - Teams: 20
   - Players: 500+
   - Coaches: 20
   - Standings: 20
   - Fixtures: 380+
   - API calls used: 75/100
```

## [STATUS] What Gets Updated

### Teams (`teams.json`)
- **Before**: Mock team IDs (1, 2, 3...)
- **After**: Real API-Football IDs (42, 66, 35...)
- **Data**: Real team names, stadiums, founded years, logos

### Players (`players.json`)
- **Before**: Mock player data with wrong team associations
- **After**: Real players with correct team IDs and statistics
- **Data**: Real names, positions, ages, nationalities, ratings

### Coaches (`coaches.json`)
- **Before**: Generic coach names
- **After**: Team-specific manager information
- **Data**: Real manager names, experience, formations

### Standings (`standings.json`)
- **Before**: Mock league positions
- **After**: Real 2023 Premier League table
- **Data**: Actual points, wins, draws, losses, goals

### Fixtures (`fixtures.json`)
- **Before**: Mock match data
- **After**: Real 2023 Premier League fixtures
- **Data**: Real match dates, venues, scores, teams

## 🔧 Advanced Usage

### Custom Season
Edit `backend/scripts/update-mock-data.js`:
```javascript
this.season = 2024; // Change to desired season
```

### Skip Image Downloads
Comment out these lines to save API calls:
```javascript
// await this.downloadTeamBadges(teams);
// await this.downloadPlayerPhotos(players);
```

### Partial Updates
Update only specific data:
```javascript
const updater = new MockDataUpdater();
await updater.updateTeams(); // Only teams
await updater.updateStandings(); // Only standings
```

## 🛠️ Troubleshooting

### Common Issues

#### 1. "Daily API limit reached"
**Solution**: Wait until next day or upgrade API plan
```bash
# Check your usage
curl -H "X-RapidAPI-Key: YOUR_KEY" \
     -H "X-RapidAPI-Host: v3.football.api-sports.io" \
     "https://v3.football.api-sports.io/status"
```

#### 2. "API request failed"
**Solutions**:
- Check internet connection
- Verify API key is correct
- Check API-Football service status

#### 3. "No teams data in API response"
**Solutions**:
- Verify API key has correct permissions
- Check if API-Football is experiencing issues
- Try again later

#### 4. "Failed to download image"
**Solution**: Images are optional, script continues without them

### Debug Mode
Add debug logging to see detailed API responses:
```javascript
// In update-mock-data.js, add:
console.log('🔍 Debug: API response:', JSON.stringify(data, null, 2));
```

## 📁 File Structure After Update

```
backend/epl_mock_api/
├── data/
│   ├── teams.json          # [SUCCESS] Updated with real team IDs
│   ├── players.json        # [SUCCESS] Updated with real player data
│   ├── coaches.json        # [SUCCESS] Updated with real manager data
│   ├── standings.json      # [SUCCESS] Updated with real league table
│   ├── fixtures.json       # [SUCCESS] Updated with real match data
│   └── ...                 # Other files unchanged
├── images/
│   ├── badges/             # [SUCCESS] Team logos (if downloaded)
│   └── players/            # [SUCCESS] Player photos (if downloaded)
└── backup/
    └── 2024-01-15T10-30-00-000Z/  # [SUCCESS] Backup of original data
        ├── teams.json
        ├── players.json
        └── ...
```

## [REFRESHING] Rollback Instructions

If something goes wrong, restore from backup:

### 1. List Available Backups
```bash
node scripts/backup-mock-data.js list
```

### 2. Restore Specific Backup
```bash
node scripts/backup-mock-data.js restore 2024-01-15T10-30-00-000Z
```

## 📈 Performance Tips

### Optimize API Usage
1. **Run during off-peak hours** (API-Football has better response times)
2. **Skip image downloads** if not needed (saves ~30 API calls)
3. **Update incrementally** (teams first, then players)

### Monitor Usage
The script shows real-time usage:
```
[SUCCESS] API request successful (45/100 used today)
```

## 🎯 Expected Results

After running the script, your app should:

1. **Show real Premier League teams** with correct names and logos
2. **Display real players** with correct team associations
3. **Show real league standings** with actual 2023 positions
4. **Load real fixtures** with actual match data
5. **Use correct team IDs** for all API calls

## 🔍 Verification Steps

### 1. Check Team IDs
```bash
# Should show real API-Football team IDs
cat backend/epl_mock_api/data/teams.json | grep '"id"'
```

### 2. Check Player Associations
```bash
# Should show real team IDs (42, 66, 35, etc.)
cat backend/epl_mock_api/data/players.json | grep '"teamId"'
```

### 3. Test in App
1. Open EPL team selection screen
2. Verify teams load from API-Football
3. Select a team and verify players load correctly
4. Check that team IDs match between teams and players

## 📞 Support

If you encounter issues:

1. **Check logs**: Look for detailed error messages in console
2. **Verify API key**: Test with a simple API call
3. **Check permissions**: Ensure your API key has access to Premier League data
4. **Review documentation**: Check API-Football docs for endpoint details

## 🎉 Success Indicators

You'll know the update was successful when:

- [SUCCESS] Console shows "Mock data update completed successfully!"
- [SUCCESS] All data files have been updated
- [SUCCESS] Team IDs are real API-Football IDs (42, 66, 35, etc.)
- [SUCCESS] Players are associated with correct teams
- [SUCCESS] App loads real Premier League data
- [SUCCESS] No more "mock data" messages in the app

The script is designed to be safe, comprehensive, and easy to use. It will transform your mock data into real Premier League data that matches API-Football's structure perfectly!
