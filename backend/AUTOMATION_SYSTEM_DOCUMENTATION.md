# Fantasy League Automation System Documentation

## Overview

The Fantasy League Automation System provides real-time, event-driven automation for team stats and score storage. The system automatically detects data changes, calculates player points, updates team scores, and maintains standings without requiring manual intervention.

## Architecture

### Core Components

1. **DataChangeListenerService** - Monitors Firebase collections for real-time changes
2. **RealTimeScoringService** - Processes player statistics and calculates points in real-time
3. **EnhancedTeamScoreService** - Calculates and updates team scores automatically
4. **AutomationService** - Orchestrates all automation services and provides management APIs
5. **ErrorHandlingService** - Provides retry mechanisms, circuit breakers, and error recovery
6. **MonitoringService** - Monitors system health, collects metrics, and triggers alerts

### Data Flow

```
Player Stats Change → DataChangeListenerService → RealTimeScoringService → 
EnhancedTeamScoreService → Firebase Storage → MonitoringService
```

## Features

### Real-Time Data Processing
- **Automatic Detection**: Monitors `player_match_stats`, `matches`, `userTeams`, and `scoring_rulesets` collections
- **Immediate Processing**: Processes changes as they occur, not on a schedule
- **Duplicate Prevention**: Prevents duplicate processing using processing queues
- **Batch Processing**: Processes multiple items efficiently to avoid overwhelming the system

### Scoring Engine Integration
- **Existing Integration**: Uses your existing `ScoringEngineService` for point calculations
- **Ruleset Support**: Automatically applies active scoring rulesets
- **Position-Aware**: Calculates points based on player positions (FWD, MID, DEF, GK)
- **Captain Bonuses**: Automatically applies captain and vice-captain bonuses

### Team Score Management
- **Automatic Updates**: Updates team scores when player points change
- **Season Totals**: Maintains cumulative season statistics
- **Standings**: Updates gameweek standings when games complete
- **User Teams**: Tracks all users who have specific players

### Error Handling & Recovery
- **Retry Mechanism**: Automatically retries failed operations with exponential backoff
- **Circuit Breaker**: Prevents cascading failures by temporarily disabling failing operations
- **Timeout Protection**: Prevents operations from hanging indefinitely
- **Firebase Error Handling**: Specifically handles Firebase-specific errors

### Monitoring & Alerting
- **Health Checks**: Monitors system health every 30 seconds
- **Metrics Collection**: Collects performance metrics every 60 seconds
- **Alert System**: Triggers alerts for high error rates, processing delays, queue overloads
- **Logging**: Comprehensive logging of all automation events

## API Endpoints

### Automation Management

#### Start Automation Services
```http
POST /api/automation/start
Authorization: Bearer <admin_token>
```

#### Stop Automation Services
```http
POST /api/automation/stop
Authorization: Bearer <admin_token>
```

#### Get Automation Status
```http
GET /api/automation/status
Authorization: Bearer <admin_token>
```

### Real-Time Processing

#### Enable Real-Time Processing
```http
POST /api/automation/real-time/enable
Authorization: Bearer <admin_token>
```

#### Disable Real-Time Processing
```http
POST /api/automation/real-time/disable
Authorization: Bearer <admin_token>
```

### Manual Triggers

#### Trigger Player Processing
```http
POST /api/automation/trigger/player
Authorization: Bearer <admin_token>
Content-Type: application/json

{
  "playerId": "player_123",
  "matchId": "match_456",
  "gameweek": 1
}
```

#### Trigger Match Processing
```http
POST /api/automation/trigger/match
Authorization: Bearer <admin_token>
Content-Type: application/json

{
  "matchId": "match_456",
  "gameweek": 1
}
```

### Monitoring

#### Get System Health
```http
GET /api/automation/health
Authorization: Bearer <admin_token>
```

#### Get System Metrics
```http
GET /api/automation/metrics
Authorization: Bearer <admin_token>
```

#### Get Recent Alerts
```http
GET /api/automation/alerts?limit=50&severity=critical
Authorization: Bearer <admin_token>
```

#### Get Automation Logs
```http
GET /api/automation/logs?limit=100&eventType=player_stats_change&status=completed
Authorization: Bearer <admin_token>
```

### Configuration

#### Update Performance Thresholds
```http
POST /api/automation/config/performance-thresholds
Authorization: Bearer <admin_token>
Content-Type: application/json

{
  "thresholds": {
    "maxProcessingTime": 30000,
    "maxQueueSize": 100,
    "maxErrorRate": 0.1,
    "maxMemoryUsage": 0.8
  }
}
```

#### Update Error Handling Configuration
```http
POST /api/automation/config/error-handling
Authorization: Bearer <admin_token>
Content-Type: application/json

{
  "config": {
    "maxRetries": 3,
    "retryDelay": 1000,
    "maxRetryDelay": 30000,
    "errorThreshold": 10
  }
}
```

## Firebase Collections

### New Collections Created

#### automationLogs
Stores all automation events and processing logs.
```javascript
{
  eventType: "player_stats_change",
  data: { playerId: "123", matchId: "456", gameweek: 1 },
  timestamp: "2025-01-27T10:30:00Z",
  status: "completed",
  source: "DataChangeListenerService"
}
```

#### health_status
Stores system health check results.
```javascript
{
  timestamp: "2025-01-27T10:30:00Z",
  overall: "healthy",
  services: {
    firebase: { status: "healthy", responseTime: 150 },
    automation: { status: "healthy", message: "Running normally" },
    listeners: { status: "healthy", message: "4 listeners active" },
    queues: { status: "healthy", message: "Processing queues normal: 5 items" },
    memory: { status: "healthy", message: "Memory usage normal: 45.2%" }
  }
}
```

#### system_metrics
Stores system performance metrics.
```javascript
{
  timestamp: "2025-01-27T10:30:00Z",
  system: {
    memory: { heapUsed: 50000000, heapTotal: 100000000 },
    cpu: { user: 1000000, system: 500000 },
    uptime: 3600
  },
  automation: {
    totalEvents: 150,
    errorEvents: 5,
    successEvents: 145,
    errorRate: 0.033
  },
  performance: {
    avgProcessingTime: 2500,
    maxProcessingTime: 8000,
    sampleSize: 100
  }
}
```

#### alerts
Stores system alerts and notifications.
```javascript
{
  type: "error_rate_high",
  severity: "warning",
  message: "Error rate is 15.0%, exceeding threshold of 10%",
  value: 0.15,
  threshold: 0.1,
  timestamp: "2025-01-27T10:30:00Z"
}
```

#### player_season_totals
Stores cumulative player statistics.
```javascript
{
  playerId: "player_123",
  season: "2025-26",
  totalPoints: 150,
  totalGameweeks: 10,
  averagePoints: 15.0,
  lastUpdated: "2025-01-27T10:30:00Z"
}
```

#### user_season_totals
Stores cumulative user team statistics.
```javascript
{
  userId: "user_123",
  season: "2025-26",
  totalPoints: 1200,
  totalGameweeks: 10,
  averagePoints: 120.0,
  bestGameweek: 150,
  worstGameweek: 80,
  gameweekScores: { 1: 120, 2: 135, 3: 110 },
  lastUpdated: "2025-01-27T10:30:00Z"
}
```

#### gameweek_standings
Stores gameweek-specific standings.
```javascript
{
  gameweek: 1,
  season: "2025-26",
  standings: [
    { userId: "user_123", teamName: "Team A", totalPoints: 150, rank: 1 },
    { userId: "user_456", teamName: "Team B", totalPoints: 140, rank: 2 }
  ],
  updatedAt: "2025-01-27T10:30:00Z",
  source: "realtime_automation"
}
```

## Configuration

### Environment Variables

```bash
# Enable automation services
ENABLE_AUTOMATION=true

# Firebase configuration
FIREBASE_PROJECT_ID=your-project-id

# Performance thresholds
MAX_PROCESSING_TIME=30000
MAX_QUEUE_SIZE=100
MAX_ERROR_RATE=0.1
MAX_MEMORY_USAGE=0.8

# Error handling
MAX_RETRIES=3
RETRY_DELAY=1000
MAX_RETRY_DELAY=30000
ERROR_THRESHOLD=10
```

### Service Configuration

#### DataChangeListenerService
- **Batch Size**: 50 items per batch
- **Processing Delay**: 100ms between batches
- **Queue Management**: Prevents duplicate processing

#### RealTimeScoringService
- **Batch Size**: 50 items per batch
- **Processing Delay**: 100ms between batches
- **Queue Management**: Prevents duplicate processing

#### ErrorHandlingService
- **Max Retries**: 3 attempts
- **Retry Delay**: 1 second base delay
- **Max Retry Delay**: 30 seconds
- **Error Threshold**: 10 errors before circuit breaker

#### MonitoringService
- **Health Check Interval**: 30 seconds
- **Metrics Collection Interval**: 60 seconds
- **Alert Check Interval**: 2 minutes

## Usage Examples

### Starting the Automation System

```javascript
const AutomationService = require('./services/AutomationService');
const automationService = new AutomationService();

// Start all automation services
automationService.start();

// Enable real-time processing
automationService.enableRealTimeProcessing();

// Check status
const status = automationService.getAutomationStatus();
console.log('Automation running:', status.isRunning);
console.log('Real-time enabled:', status.realTimeEnabled);
```

### Manual Processing

```javascript
// Process a specific player
const result = await automationService.triggerPlayerProcessing(
  'player_123',
  'match_456',
  1
);

// Process a specific match
const result = await automationService.triggerMatchProcessing(
  'match_456',
  1
);
```

### Monitoring

```javascript
const MonitoringService = require('./services/MonitoringService');
const monitoringService = new MonitoringService();

// Initialize monitoring
monitoringService.initialize();

// Get health status
const health = await monitoringService.performHealthCheck();
console.log('System health:', health.overall);

// Get metrics
const metrics = await monitoringService.collectMetrics();
console.log('System metrics:', metrics);
```

### Error Handling

```javascript
const ErrorHandlingService = require('./services/ErrorHandlingService');
const errorHandlingService = new ErrorHandlingService();

// Execute with retry
const result = await errorHandlingService.executeWithRetry(
  async () => {
    // Your operation here
    return await someOperation();
  },
  'operation_id'
);

// Execute with timeout
const result = await errorHandlingService.executeWithTimeout(
  async () => {
    // Your operation here
    return await someOperation();
  },
  30000, // 30 second timeout
  'operation_id'
);
```

## Testing

### Running Tests

```bash
# Run the comprehensive test suite
node test-automation.js

# Test specific components
node -e "
const AutomationTester = require('./test-automation');
const tester = new AutomationTester();
tester.testServiceInitialization();
"
```

### Test Coverage

The test suite covers:
- Service initialization
- Data change listeners
- Real-time scoring
- Error handling mechanisms
- Monitoring system
- Automation service
- End-to-end workflow

## Troubleshooting

### Common Issues

#### Automation Not Starting
- Check `ENABLE_AUTOMATION` environment variable
- Verify Firebase service account key exists
- Check Firebase project ID configuration

#### Real-Time Processing Not Working
- Ensure automation service is started
- Check if real-time processing is enabled
- Verify data change listeners are active

#### High Error Rates
- Check Firebase quotas and limits
- Verify network connectivity
- Review error logs for specific issues

#### Performance Issues
- Monitor processing queue sizes
- Check system memory usage
- Review processing time metrics

### Debugging

#### Enable Debug Logging
```javascript
// Set debug level
process.env.DEBUG = 'automation:*';

// Or specific services
process.env.DEBUG = 'automation:listeners,automation:scoring';
```

#### Check Processing Queues
```javascript
const status = automationService.getProcessingQueueStatus();
console.log('Queue status:', status);
```

#### View Recent Logs
```javascript
// Get recent automation logs
const logs = await db
  .collection('automationLogs')
  .where('timestamp', '>=', new Date(Date.now() - 3600000))
  .orderBy('timestamp', 'desc')
  .limit(100)
  .get();
```

## Performance Considerations

### Optimization Tips

1. **Batch Processing**: The system processes items in batches to avoid overwhelming Firebase
2. **Queue Management**: Prevents duplicate processing using processing queues
3. **Lazy Loading**: Services are loaded only when needed to reduce memory usage
4. **Connection Pooling**: Firebase connections are reused efficiently
5. **Error Recovery**: Automatic retry mechanisms prevent data loss

### Scaling

- **Horizontal Scaling**: Multiple instances can run simultaneously
- **Load Balancing**: Firebase handles load balancing automatically
- **Queue Management**: Processing queues prevent overload
- **Circuit Breakers**: Prevent cascading failures

## Security

### Authentication
- All API endpoints require admin authentication
- Firebase security rules protect data access
- Service account keys are securely managed

### Data Protection
- All data changes are logged for audit trails
- Error handling prevents data corruption
- Processing queues prevent duplicate operations

## Maintenance

### Regular Tasks

1. **Monitor Health**: Check system health regularly
2. **Review Logs**: Monitor automation logs for issues
3. **Update Thresholds**: Adjust performance thresholds as needed
4. **Clean Up**: Remove old logs and metrics periodically

### Backup Strategy

- **Firebase Backup**: Use Firebase backup services
- **Log Retention**: Keep automation logs for audit purposes
- **Metrics Storage**: Store metrics for performance analysis

## Future Enhancements

### Planned Features

1. **Webhook Support**: Send notifications to external systems
2. **Advanced Analytics**: More detailed performance metrics
3. **Custom Alerts**: User-defined alert conditions
4. **API Rate Limiting**: Protect against abuse
5. **Multi-Season Support**: Handle multiple seasons simultaneously

### Integration Opportunities

1. **Slack/Discord**: Send alerts to team channels
2. **Email Notifications**: Send critical alerts via email
3. **External APIs**: Integrate with external data sources
4. **Dashboard**: Web-based monitoring dashboard
5. **Mobile App**: Mobile notifications for critical events

## Support

### Getting Help

1. **Check Logs**: Review automation logs for error details
2. **Monitor Health**: Use health check endpoints
3. **Review Metrics**: Analyze performance metrics
4. **Test Components**: Use the test suite to verify functionality

### Reporting Issues

When reporting issues, include:
- System health status
- Recent error logs
- Performance metrics
- Steps to reproduce
- Expected vs actual behavior

---

This automation system provides a robust, scalable solution for real-time fantasy league management. It automatically handles data changes, calculates scores, and maintains standings without manual intervention, while providing comprehensive monitoring and error handling capabilities.
