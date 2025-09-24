# Fantasy League Backend

A comprehensive Node.js backend system for managing fantasy football leagues with real-time scoring, predictions, and automated gameweek processing.

## 🚀 Overview

This backend provides a robust API for fantasy football applications, featuring real-time scoring engines, prediction systems, automated gameweek management, and comprehensive data synchronization with external football APIs.

## 🏗️ Architecture

### Core Technologies
- **Node.js** with Express.js framework
- **Firebase Firestore** for real-time database
- **PostgreSQL** for structured data storage
- **API-Football** integration for live match data
- **Firebase Admin SDK** for authentication and cloud services

### Key Features
- ⚽ **Real-time Scoring Engine** - Live player performance tracking
- 🔮 **Prediction System** - User match predictions with automated scoring
- 🤖 **Automation Services** - Automated gameweek processing and reminders
- 📊 **Analytics Engine** - Comprehensive points analysis and statistics
- 🔄 **Data Synchronization** - Multi-source data integration
- 📱 **Push Notifications** - Firebase Cloud Messaging integration
- 🛡️ **Security** - JWT authentication, rate limiting, and input validation

## 📁 Project Structure

```
backend/
├── config/                 # Application configuration
│   └── app_config.js      # Centralized config management
├── database/              # Database services and schema
│   ├── DatabaseService.js # PostgreSQL connection service
│   └── schema.sql         # Database schema definitions
├── middleware/            # Express middleware
│   └── auth.js           # Authentication middleware
├── models/               # Data models and schemas
│   ├── EnhancedPlayer.js
│   ├── Formation.js
│   ├── Match.js
│   ├── PlayerMatchPoints.js
│   ├── PlayerMatchStats.js
│   ├── Prediction.js
│   ├── PremierLeagueTeam.js
│   └── ScoringRuleset.js
├── routes/               # API route definitions
│   ├── api-football.js   # External API integration
│   ├── automation.js     # Automation endpoints
│   ├── predictions.js    # Prediction management
│   ├── scoring.js        # Scoring system endpoints
│   ├── teamScores.js     # Team scoring endpoints
│   └── weekly.js         # Gameweek management
├── services/             # Business logic services
│   ├── ScoringEngineService.js    # Core scoring engine
│   ├── PredictionService.js       # Prediction processing
│   ├── GameweekService.js         # Gameweek management
│   ├── AutomationService.js       # Automation system
│   ├── RealTimeScoringService.js  # Live scoring
│   ├── PointsAnalysisService.js   # Analytics engine
│   ├── FCMService.js              # Push notifications
│   └── [20+ other services]      # Additional services
├── scripts/              # Utility and maintenance scripts
│   ├── automation/      # Automation scripts
│   ├── debugging/        # Debugging tools
│   ├── maintenance/      # System maintenance
│   ├── prediction-testing/ # Prediction testing
│   └── testing/          # General testing scripts
├── epl_mock_api/         # Mock API data and images
│   ├── data/            # JSON datasets
│   └── images/          # Team badges and player photos
├── docs/                 # Documentation
├── utils/                # Utility functions
├── index.js              # Main server entry point
└── package.json          # Dependencies and scripts
```

## 🛠️ Installation & Setup

### Prerequisites
- Node.js (v16.0.0 or higher)
- PostgreSQL database
- Firebase project with Firestore enabled
- API-Football account (optional, for live data)

### Environment Configuration

1. **Copy environment template:**
   ```bash
   cp env.example .env
   ```

2. **Configure environment variables:**
   ```env
   # Server Configuration
   PORT=5000
   NODE_ENV=development
   APP_BASE_URL=https://your-ngrok-url.ngrok.io

   # Firebase Configuration
   FIREBASE_PROJECT_ID=your-firebase-project-id
   GOOGLE_APPLICATION_CREDENTIALS=./serviceAccountKey.json

   # Database Configuration
   DB_HOST=localhost
   DB_PORT=5432
   DB_NAME=fantasy_league
   DB_USER=postgres
   DB_PASSWORD=your-postgres-password

   # API Configuration
   API_FOOTBALL_KEY=your-api-football-key
   USE_REAL_DATA=false

   # Security
   JWT_SECRET=your-jwt-secret-key
   JWT_EXPIRES_IN=7d
   ```

3. **Install dependencies:**
   ```bash
   npm install
   ```

4. **Setup database:**
   ```bash
   npm run setup-db
   ```

5. **Start the server:**
   ```bash
   # Development mode
   npm run dev

   # Production mode
   npm start
   ```

## 🔧 Core Services

### Scoring Engine Service
The heart of the fantasy league system, providing comprehensive player scoring based on match statistics and configurable rulesets.

**Key Features:**
- Position-specific scoring (GK, DEF, MID, FWD)
- Configurable scoring rulesets
- Real-time point calculation
- Historical performance tracking

### Prediction Service
Handles user match predictions with automated scoring and result processing.

**Capabilities:**
- Match outcome predictions
- Score predictions
- Automated prediction scoring
- Historical prediction analysis

### Gameweek Service
Manages gameweek lifecycle, including detection, processing, and completion.

**Features:**
- Automatic gameweek detection
- Match scheduling
- Points calculation
- Standings updates

### Automation Service
Provides intelligent automation for various league management tasks.

**Automation Types:**
- Draft reminders
- Inactivity notifications
- Prediction processing
- Data synchronization

## 📊 API Endpoints

### Core Endpoints
- `GET /api/players` - Player data and statistics
- `GET /api/teams` - Team information and standings
- `GET /api/fixtures` - Match fixtures and schedules
- `GET /api/standings` - League standings

### Scoring Endpoints
- `POST /api/scoring/calculate` - Calculate player points
- `GET /api/scoring/rulesets` - Available scoring rulesets
- `POST /api/scoring/update-ruleset` - Update scoring configuration

### Prediction Endpoints
- `POST /api/predictions/submit` - Submit match predictions
- `GET /api/predictions/user/:userId` - User prediction history
- `POST /api/predictions/process` - Process prediction results

### Team Management
- `POST /api/teams/create` - Create fantasy team
- `PUT /api/teams/:teamId` - Update team
- `GET /api/teams/:teamId/points` - Team points breakdown

## 🔄 Data Flow

### Real-time Scoring Process
1. **Data Ingestion** - External API data collection
2. **Processing** - Match statistics analysis
3. **Scoring** - Player performance calculation
4. **Storage** - Firestore and PostgreSQL updates
5. **Notification** - Real-time updates to clients

### Prediction Workflow
1. **Submission** - User prediction input
2. **Validation** - Prediction format verification
3. **Storage** - Firestore persistence
4. **Processing** - Automated result comparison
5. **Scoring** - Prediction accuracy calculation

## 🧪 Testing & Scripts

### Testing Scripts
Located in `scripts/testing/`:
- Backend functionality tests
- API endpoint validation
- Database connectivity tests
- Scoring engine verification

### Automation Scripts
Located in `scripts/automation/`:
- Prediction processing automation
- Gameweek management automation
- Data synchronization automation

### Maintenance Scripts
Located in `scripts/maintenance/`:
- Data migration tools
- System configuration scripts
- Cleanup and optimization utilities

### Running Scripts
```bash
# Run specific test
node scripts/testing/test-backend.js

# Check automation status
node scripts/automation/check-automation-status.js

# Load mock data
node scripts/maintenance/load-mock-data-to-firestore.js
```

## 🔒 Security Features

- **JWT Authentication** - Secure user authentication
- **Rate Limiting** - API request throttling
- **Input Validation** - Comprehensive data validation
- **CORS Protection** - Cross-origin request security
- **Helmet.js** - Security headers implementation
- **Environment Variables** - Sensitive data protection

## 📈 Performance Optimizations

- **Connection Pooling** - Database connection optimization
- **Caching** - Ruleset and configuration caching
- **Batch Operations** - Efficient bulk data processing
- **Lazy Loading** - On-demand data loading
- **Compression** - Response data compression

## 🚀 Deployment

### Production Checklist
- [ ] Environment variables configured
- [ ] Database schema deployed
- [ ] Firebase service account configured
- [ ] SSL certificates installed
- [ ] Monitoring and logging enabled
- [ ] Backup procedures established

### Docker Deployment
```bash
# Build image
docker build -t fantasy-league-backend .

# Run container
docker run -p 5000:5000 --env-file .env fantasy-league-backend
```

## 📚 Documentation

Additional documentation is available in the `docs/` directory:
- Automation system documentation
- Prediction testing guides
- Referral system implementation
- Gameweek detection fixes

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Submit a pull request

## 📄 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🆘 Support

For support and questions:
- Check the documentation in the `docs/` directory
- Review the testing scripts for examples
- Examine the service implementations for usage patterns

---

**Built with ❤️ for fantasy football enthusiasts**
