# Quick Start: EPL Mock API

## 🚀 Get Started in 3 Steps

### Step 1: Start the Mock API Server

**Windows:**
```bash
cd backend
start-mock-api.bat
```

**Linux/Mac:**
```bash
cd backend
chmod +x start-mock-api.sh
./start-mock-api.sh
```

**Manual:**
```bash
cd backend
npm install
node mock-api-server.js
```

### Step 2: Test the Server

```bash
cd backend
node test-mock-api.js
```

**Expected Output:**
```
🧪 Testing EPL Mock API Server...

1. Testing health endpoint...
[SUCCESS] Health check passed: { status: 'healthy', service: 'EPL Mock API Server', port: 8000 }

2. Testing players endpoint...
[SUCCESS] Players loaded: 4682 players

3. Testing players with filters...
[SUCCESS] Arsenal players: 234 players
[SUCCESS] Goalkeepers: 156 players

🎉 All endpoints are working correctly!
```

### Step 3: Configure Flutter App

Create or update your `.env` file:
```env
API_MODE=mock
MOCK_API_URL=http://localhost:8000
```

## [STATUS] Available Data

- **4,682 Players** with detailed stats
- **20 Premier League Teams** with complete profiles
- **Realistic Fixtures & Matches**
- **League Standings & Points**
- **User Data & Transactions**
- **Team Badges & Player Photos**

## 🔗 Quick Test Commands

```bash
# Health check
curl http://localhost:8000/health

# Get all players
curl http://localhost:8000/players | jq '. | length'

# Get Arsenal players
curl "http://localhost:8000/players?teamId=1" | jq '. | length'

# Get all teams
curl http://localhost:8000/teams | jq '. | length'

# Get fixtures
curl http://localhost:8000/fixtures | jq '. | length'
```

## 🎯 Next Steps

1. **Start the server** (see Step 1)
2. **Run the test** (see Step 2)
3. **Configure Flutter** (see Step 3)
4. **Use in your app** with `MockApiService`
5. **Switch between mock/real** using `API_MODE` in `.env`

## 🆘 Troubleshooting

**Server won't start?**
- Check if Node.js is installed: `node --version`
- Check if port 8000 is free: `lsof -i :8000`

**Can't connect from Flutter?**
- Verify server is running: `curl http://localhost:8000/health`
- Check `.env` configuration
- Ensure `API_MODE=mock` is set

**Data not loading?**
- Run the test script: `node test-mock-api.js`
- Check data files exist: `ls epl_mock_api/data/`

## 📚 Full Documentation

See `MOCK_API_INTEGRATION_PLAN.md` for complete details.
