# API-Football Integration Guide

## 🎯 **Overview**

This guide explains how to integrate API-Football with your Fantasy League application using PostgreSQL for data simulation. The integration allows you to use real football data while respecting the 100 requests/day limit of the free plan.

## 🏗️ **Architecture**

```
┌─────────────────┐    ┌──────────────────┐    ┌─────────────────┐
│   Frontend      │    │   Backend API    │    │   PostgreSQL    │
│   (Flutter)     │◄──►│   (Node.js)      │◄──►│   Database      │
└─────────────────┘    └──────────────────┘    └─────────────────┘
                              │
                              ▼
                       ┌──────────────────┐
                       │   API-Football   │
                       │   (100 req/day)  │
                       └──────────────────┘
```

## 📋 **Prerequisites**

### **1. API-Football Account**
- Sign up at [API-Football](https://www.api-football.com/)
- Get your free API key (100 requests/day)
- Note: Free plan includes all endpoints but with rate limits

### **2. PostgreSQL Database**
- Install PostgreSQL 12+ on your system
- Create a database named `fantasy_league`
- Ensure PostgreSQL is running

### **3. Node.js Dependencies**
- Install required packages: `npm install`
- Set up environment variables

## 🚀 **Setup Instructions**

### **Step 1: Install PostgreSQL**

**Windows:**
```bash
# Download and install PostgreSQL from https://www.postgresql.org/download/windows/
# Or use Chocolatey:
choco install postgresql
```

**macOS:**
```bash
# Using Homebrew:
brew install postgresql
brew services start postgresql
```

**Linux (Ubuntu/Debian):**
```bash
sudo apt update
sudo apt install postgresql postgresql-contrib
sudo systemctl start postgresql
sudo systemctl enable postgresql
```

### **Step 2: Create Database**

```bash
# Connect to PostgreSQL
sudo -u postgres psql

# Create database and user
CREATE DATABASE fantasy_league;
CREATE USER fantasy_user WITH PASSWORD 'your_password';
GRANT ALL PRIVILEGES ON DATABASE fantasy_league TO fantasy_user;
\q
```

### **Step 3: Install Dependencies**

```bash
cd backend
npm install
```

### **Step 4: Environment Configuration**

Copy `env.example` to `.env` and configure:

```bash
cp env.example .env
```

Edit `.env` file:

```env
# API-Football Configuration
API_FOOTBALL_KEY=your-actual-api-key-here
USE_REAL_DATA=true

# PostgreSQL Configuration
DB_HOST=localhost
DB_PORT=5432
DB_NAME=fantasy_league
DB_USER=fantasy_user
DB_PASSWORD=your_password
```

### **Step 5: Initialize Database Schema**

```bash
# Run the schema creation
npm run setup-db
```

### **Step 6: Start the Backend**

```bash
# Development mode
npm run dev

# Production mode
npm start
```

## [REFRESHING] **Data Synchronization**

### **Automatic Sync (Recommended)**

The system automatically syncs data when:
- API requests are made and data is not in database
- Daily sync is triggered
- Manual sync is requested

### **Manual Sync**

```bash
# Sync all data
npm run sync-data

# Sync specific data types
node scripts/sync-data.js teams
node scripts/sync-data.js players
node scripts/sync-data.js standings
node scripts/sync-data.js fixtures
```

### **API Endpoints for Sync**

```bash
# Sync all data
POST /api/api-football/sync

# Sync specific data type
POST /api/api-football/sync
Content-Type: application/json
{
  "dataType": "teams"
}

# Check sync status
GET /api/api-football/sync-status

# Check API usage
GET /api/api-football/usage
```

## [STATUS] **API Usage Management**

### **Free Plan Limits**
- **100 requests per day**
- **All endpoints available**
- **Rate limiting enforced**

### **Usage Tracking**

The system tracks API usage and provides:
- Daily request count
- Remaining requests
- Usage statistics
- Automatic fallback to database

### **Optimization Strategies**

1. **Batch Data Sync**: Sync all data once per day
2. **Database Caching**: Store data locally for offline use
3. **Smart Fallback**: Use database when API limit reached
4. **Data Prioritization**: Sync most important data first

## 🔧 **Configuration Options**

### **Environment Variables**

```env
# Enable/disable real data mode
USE_REAL_DATA=true

# API-Football configuration
API_FOOTBALL_KEY=your-key

# Database configuration
DB_HOST=localhost
DB_PORT=5432
DB_NAME=fantasy_league
DB_USER=postgres
DB_PASSWORD=password
```

### **Data Source Toggle**

```bash
# Toggle between real data and mock data
POST /api/api-football/toggle-source

# Check current data source
GET /api/api-football/data-source
```

## 📈 **Data Flow**

### **1. Initial Setup**
```
API-Football → PostgreSQL → Application
```

### **2. Daily Operations**
```
Application → PostgreSQL (if data available)
Application → API-Football → PostgreSQL (if data needed)
```

### **3. Fallback Strategy**
```
API Limit Reached → Use PostgreSQL Data
API Error → Use Mock Data
```

## 🎮 **Frontend Integration**

### **Updated API Endpoints**

Your Flutter app can now use these endpoints:

```dart
// Teams with real data
GET /api/api-football/teams

// Players with real data
GET /api/api-football/players
GET /api/api-football/players?teamId=1
GET /api/api-football/players?position=GK

// Player statistics
GET /api/api-football/players/123/statistics

// League standings
GET /api/api-football/standings

// Fixtures
GET /api/api-football/fixtures
```

### **Response Format**

```json
{
  "success": true,
  "data": [...],
  "source": "API-Football + PostgreSQL",
  "count": 20
}
```

## 🔍 **Monitoring and Debugging**

### **Health Check**

```bash
GET /api/api-football/health
```

Response:
```json
{
  "status": "healthy",
  "service": "Unified Data Service",
  "dataSource": {
    "useRealData": true,
    "dataSource": "API-Football + PostgreSQL"
  },
  "apiUsage": {
    "requestsUsed": 45,
    "requestsRemaining": 55,
    "dailyLimit": 100
  }
}
```

### **Logs**

Check console logs for:
- API request tracking
- Data sync status
- Error messages
- Performance metrics

## 🚨 **Troubleshooting**

### **Common Issues**

1. **Database Connection Failed**
   ```bash
   # Check PostgreSQL is running
   sudo systemctl status postgresql
   
   # Check connection
   psql -h localhost -U fantasy_user -d fantasy_league
   ```

2. **API Key Invalid**
   ```bash
   # Verify API key in .env file
   # Test API key at https://www.api-football.com/
   ```

3. **Rate Limit Exceeded**
   ```bash
   # Check usage
   GET /api/api-football/usage
   
   # Wait for daily reset or use database data
   ```

4. **Data Sync Failed**
   ```bash
   # Check sync status
   GET /api/api-football/sync-status
   
   # Retry sync
   POST /api/api-football/sync
   ```

### **Performance Optimization**

1. **Database Indexing**: Indexes are automatically created
2. **Connection Pooling**: PostgreSQL connection pooling enabled
3. **Caching**: In-memory caching for frequently accessed data
4. **Batch Operations**: Bulk insert/update operations

## 📚 **API Documentation**

### **Available Endpoints**

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/api/api-football/teams` | GET | Get Premier League teams |
| `/api/api-football/players` | GET | Get players (with filters) |
| `/api/api-football/players/:id` | GET | Get specific player |
| `/api/api-football/players/:id/statistics` | GET | Get player statistics |
| `/api/api-football/standings` | GET | Get league standings |
| `/api/api-football/fixtures` | GET | Get fixtures |
| `/api/api-football/sync` | POST | Sync data from API |
| `/api/api-football/usage` | GET | Get API usage stats |
| `/api/api-football/sync-status` | GET | Get sync status |
| `/api/api-football/data-source` | GET | Get data source info |
| `/api/api-football/toggle-source` | POST | Toggle data source |
| `/api/api-football/health` | GET | Health check |

## 🎯 **Best Practices**

### **1. Data Management**
- Sync data daily during off-peak hours
- Monitor API usage regularly
- Keep database updated with latest data

### **2. Error Handling**
- Implement fallback mechanisms
- Log all API errors
- Provide user-friendly error messages

### **3. Performance**
- Use database queries for complex operations
- Cache frequently accessed data
- Optimize API calls

### **4. Security**
- Keep API keys secure
- Use environment variables
- Implement rate limiting

## 🚀 **Next Steps**

1. **Set up PostgreSQL database**
2. **Configure API-Football key**
3. **Run initial data sync**
4. **Update frontend to use new endpoints**
5. **Monitor API usage and optimize**

## 📞 **Support**

- **API-Football Documentation**: https://www.api-football.com/documentation
- **PostgreSQL Documentation**: https://www.postgresql.org/docs/
- **Node.js Documentation**: https://nodejs.org/docs/

---

**Document Version**: 1.0  
**Last Updated**: December 2024  
**Next Review**: March 2025
