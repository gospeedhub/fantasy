# Mock Data Updater Configuration

## Overview
This script updates all mock data files to match real API-Football data for the 2023 Premier League season.

## Prerequisites

### 1. API-Football Key
You need a valid API-Football key from [API-Football](https://www.api-football.com/).

### 2. Environment Setup
Create a `.env` file in the backend directory:
```env
API_FOOTBALL_KEY=your-actual-api-football-key-here
```

### 3. Dependencies
Make sure you have the required npm packages:
```bash
cd backend
npm install axios
```

## Usage

### Basic Usage
```bash
cd backend
node scripts/update-mock-data.js
```

### With Environment Variables
```bash
cd backend
API_FOOTBALL_KEY=your-key-here node scripts/update-mock-data.js
```

### Programmatic Usage
```javascript
const MockDataUpdater = require('./scripts/update-mock-data');

const updater = new MockDataUpdater();
await updater.updateAllData();
```

## What Gets Updated

### 1. Teams (`teams.json`)
- [SUCCESS] Real API-Football team IDs
- [SUCCESS] Correct team names and codes
- [SUCCESS] Stadium information
- [SUCCESS] Founded years
- [SUCCESS] Team logos/badges

### 2. Players (`players.json`)
- [SUCCESS] Real player IDs (generated sequentially)
- [SUCCESS] Correct team associations
- [SUCCESS] Player positions mapped from API-Football
- [SUCCESS] Player statistics and ratings
- [SUCCESS] Market value estimates
- [SUCCESS] Player photos (optional)

### 3. Coaches (`coaches.json`)
- [SUCCESS] Manager information for each team
- [SUCCESS] Correct team associations
- [SUCCESS] Manager ratings and experience
- [SUCCESS] Formation preferences

### 4. Standings (`standings.json`)
- [SUCCESS] Real league positions
- [SUCCESS] Correct team IDs
- [SUCCESS] Points, wins, draws, losses
- [SUCCESS] Goals for/against

### 5. Fixtures (`fixtures.json`)
- [SUCCESS] Real match data
- [SUCCESS] Correct team IDs
- [SUCCESS] Match dates and venues
- [SUCCESS] Scores and status

### 6. Images (Optional)
- [SUCCESS] Team badges/logos
- [SUCCESS] Player photos
- [SUCCESS] Organized in proper directories

## Rate Limiting

The script respects API-Football's rate limits:
- **Free Plan**: 100 requests per day
- **Automatic tracking**: Shows usage (X/100 used today)
- **Smart batching**: Groups requests efficiently

## Error Handling

- [SUCCESS] **API failures**: Falls back gracefully
- [SUCCESS] **Missing data**: Uses sensible defaults
- [SUCCESS] **Rate limits**: Stops before exceeding limits
- [SUCCESS] **Network issues**: Retries with timeouts

## Output Structure

```
backend/epl_mock_api/
├── data/
│   ├── teams.json          # Updated with real team IDs
│   ├── players.json        # Updated with real player data
│   ├── coaches.json        # Updated with real manager data
│   ├── standings.json      # Updated with real league table
│   └── fixtures.json       # Updated with real match data
└── images/
    ├── badges/             # Team logos (if downloaded)
    └── players/            # Player photos (if downloaded)
```

## Troubleshooting

### Common Issues

1. **"Daily API limit reached"**
   - Wait until next day or upgrade to premium plan
   - Check your API key usage at API-Football dashboard

2. **"API request failed"**
   - Check your internet connection
   - Verify API key is correct
   - Check API-Football service status

3. **"Failed to download image"**
   - Images are optional, script continues without them
   - Check disk space and permissions

4. **"No teams data in API response"**
   - API-Football might be down
   - Check your API key permissions

### Debug Mode

Add debug logging:
```javascript
// In the script, uncomment these lines:
console.log('🔍 Debug: API response:', JSON.stringify(data, null, 2));
```

## Customization

### Modify Team IDs
Edit the `apiFootballTeamIds` object in the script:
```javascript
this.apiFootballTeamIds = {
  "Arsenal": 42,
  "Chelsea": 49,
  // ... add your custom mappings
};
```

### Change Season
Modify the season in the constructor:
```javascript
this.season = 2024; // Change to desired season
```

### Skip Image Downloads
Comment out these lines in `updateAllData()`:
```javascript
// await this.downloadTeamBadges(teams);
// await this.downloadPlayerPhotos(players);
```

## Safety Features

- [SUCCESS] **Backup**: Original files are preserved
- [SUCCESS] **Validation**: Checks data integrity
- [SUCCESS] **Rollback**: Can restore from backup if needed
- [SUCCESS] **Logging**: Detailed progress and error logs

## Performance

- **Typical runtime**: 2-5 minutes
- **API calls used**: ~50-80 (depending on teams/players)
- **Data size**: ~2-5MB total
- **Memory usage**: ~100MB peak

## Support

For issues or questions:
1. Check the console logs for detailed error messages
2. Verify your API-Football key and permissions
3. Check the API-Football documentation
4. Review the script's error handling sections
