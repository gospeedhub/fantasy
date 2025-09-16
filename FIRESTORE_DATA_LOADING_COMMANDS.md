# Firestore Data Loading Commands Guide

## Overview
This guide provides the exact commands to load specific mock data to Firestore, including teams, players, player_match_stats, and image handling.

---

## Available Scripts

### 1. **Selective Data Loading Script** (`load-specific-collections.js`)
This script allows you to load specific collections to Firestore.

### 2. **Complete Data Loading Script** (`load-mock-data-to-firestore.js`)
This script loads all mock data to Firestore.

---

## Commands for Specific Data Loading

### **Load Teams Only**
```bash
cd backend
node load-specific-collections.js teams
```

### **Load Players Only**
```bash
cd backend
node load-specific-collections.js players
```

### **Load Player Match Stats Only**
```bash
cd backend
node load-specific-collections.js player_match_stats
```

### **Load Multiple Collections (Teams + Players + Stats)**
```bash
cd backend
node load-specific-collections.js teams players player_match_stats
```

### **Load All Available Collections**
```bash
cd backend
node load-specific-collections.js --all
```

---

## Available Collections

Based on the EPL mock data structure, these collections are available:

| Collection | Data File | Description |
|------------|-----------|-------------|
| `teams` | `teams.json` | Premier League teams (20 teams) |
| `players` | `players.json` | All players (360+ players) |
| `player_match_stats` | `player_match_stats.json` | Individual match statistics |
| `player_stats` | `player_stats.json` | Aggregated player statistics |
| `coaches` | `coaches.json` | Team coaches |
| `formations` | `formations.json` | Available formations |
| `fixtures` | `fixtures.json` | Match fixtures |
| `matches` | `matches_completed.json` | Completed matches |
| `points` | `points.json` | Points data |
| `standings` | `standings.json` | League standings |
| `leaderboard` | `leaderboard.json` | Fantasy league leaderboard |
| `users` | `users.json` | Mock users |
| `userTeams` | `user_teams.json` | User fantasy teams |
| `transfers` | `transfers.json` | Transfer data |
| `trades` | `trades.json` | Trade data |
| `notifications` | `notifications.json` | Notifications |
| `how_to_play` | `how_to_play.json` | How to play content |
| `historical_stats` | `historical_stats.json` | Historical statistics |

---

## Image Handling

### **Current Image Setup**
The images are currently served as static files through the backend server, not stored in Firebase Storage. The image paths are:

- **Team Badges**: `backend/epl_mock_api/images/badges/`
- **Player Photos**: `backend/epl_mock_api/images/players/`
- **EPL Logos**: `backend/epl_mock_api/images/badges/epl_logos/`

### **Image URLs in Data**
The mock data includes image URLs that point to the backend server:
- Team badges: `/api/mock/static/badges/{team_id}_{short_name}.png`
- Player photos: `/api/mock/static/players/{player_id}.png`

### **To Upload Images to Firebase Storage** (Optional)
If you want to upload images to Firebase Storage instead of serving them statically, you'll need to:

1. **Install Firebase Storage dependency**:
```bash
cd backend
npm install @google-cloud/storage
```

2. **Create an image upload script**:
```javascript
// upload-images-to-storage.js
const admin = require('firebase-admin');
const path = require('path');
const fs = require('fs');

// Initialize Firebase Admin
if (!admin.apps.length) {
  admin.initializeApp();
}

const bucket = admin.storage().bucket();

async function uploadImages() {
  const imagesPath = path.join(__dirname, 'epl_mock_api', 'images');
  
  // Upload team badges
  const badgesPath = path.join(imagesPath, 'badges');
  const badgeFiles = fs.readdirSync(badgesPath).filter(f => f.endsWith('.png'));
  
  for (const file of badgeFiles) {
    const filePath = path.join(badgesPath, file);
    const fileName = `badges/${file}`;
    await bucket.upload(filePath, { destination: fileName });
    console.log(`Uploaded: ${fileName}`);
  }
  
  // Upload player photos
  const playersPath = path.join(imagesPath, 'players');
  const playerFiles = fs.readdirSync(playersPath).filter(f => f.endsWith('.png'));
  
  for (const file of playerFiles) {
    const filePath = path.join(playersPath, file);
    const fileName = `players/${file}`;
    await bucket.upload(filePath, { destination: fileName });
    console.log(`Uploaded: ${fileName}`);
  }
}

uploadImages().catch(console.error);
```

3. **Run the image upload script**:
```bash
cd backend
node upload-images-to-storage.js
```

---

## Prerequisites

### **1. Firebase Setup**
Ensure you have:
- `serviceAccountKey.json` in the backend directory
- Firebase project configured
- Firestore enabled

### **2. Environment Setup**
```bash
cd backend
npm install
```

### **3. Verify Data Files**
Ensure the data files exist in:
- `backend/epl_mock_api/data/`
- `backend/epl_mock_api/images/`

---

## Recommended Loading Sequence

For optimal performance and data consistency, load in this order:

### **1. Core Data (Essential)**
```bash
cd backend
node load-specific-collections.js teams players
```

### **2. Statistics Data**
```bash
cd backend
node load-specific-collections.js player_match_stats player_stats
```

### **3. Additional Data (Optional)**
```bash
cd backend
node load-specific-collections.js fixtures matches standings
```

### **4. User Data (If needed)**
```bash
cd backend
node load-specific-collections.js users userTeams
```

---

## Verification Commands

### **Check Loaded Data**
```bash
cd backend
node check-firestore-data.js
```

### **Clear Collections (if needed)**
```bash
cd backend
node load-specific-collections.js --clear teams players player_match_stats
```

---

## Example: Load Complete Fantasy League Data

```bash
# Navigate to backend directory
cd backend

# Load core team and player data
node load-specific-collections.js teams players

# Load player statistics and match data
node load-specific-collections.js player_match_stats player_stats

# Load fixtures and standings
node load-specific-collections.js fixtures standings

# Verify the data was loaded
node check-firestore-data.js
```

---

## Troubleshooting

### **Common Issues:**

1. **"serviceAccountKey.json not found"**
   - Ensure the Firebase service account key is in the backend directory

2. **"No data found in file"**
   - Check that the JSON files exist in `backend/epl_mock_api/data/`

3. **"Permission denied"**
   - Verify Firebase project permissions and service account setup

4. **"Collection already exists"**
   - Use `--clear` flag to clear existing data before loading new data

### **Data Verification:**
After loading, check Firestore console to verify:
- Documents were created in the correct collections
- Data structure matches expected format
- Image URLs are accessible

---

## Performance Notes

- **Batch Operations**: The scripts use Firestore batch writes for efficiency
- **Error Handling**: Individual document failures won't stop the entire process
- **Memory Usage**: Large datasets are processed in batches to avoid memory issues
- **Timestamps**: All documents get `createdAt` and `updatedAt` timestamps

---

## Next Steps After Loading

1. **Verify Data**: Check Firestore console for loaded data
2. **Test API Endpoints**: Ensure backend APIs return the loaded data
3. **Update Image URLs**: If using Firebase Storage, update image URLs in the data
4. **Test Frontend**: Verify the frontend can access and display the data

This setup provides a complete fantasy league database with teams, players, statistics, and images ready for your application.
