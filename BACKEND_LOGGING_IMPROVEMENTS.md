# Backend Logging Improvements - API Call Tracking

## 🚀 **Overview**

Added comprehensive logging to the Fantasy League backend to track all API calls from the frontend. Previously, the backend was silent when mock data APIs were called, making it difficult to debug and monitor frontend-backend communication.

## [STATUS] **Logging Features Added**

### **1. Global API Request Logging Middleware**

**Location**: `backend/index.js` (lines 50-100)

**Features**:
- **Request Logging**: Logs all incoming API requests with timestamps
- **Response Logging**: Logs all API responses with status codes and duration
- **Query Parameters**: Logs query parameters for GET requests
- **Request Body**: Logs request body for POST/PUT requests (sanitized)
- **Response Data**: Logs response data (truncated for large responses)
- **Performance Metrics**: Tracks request duration

**Sample Output**:
```
🚀 [2024-01-15T10:30:45.123Z] API Request:
   Method: GET
   URL: /api/premier-league/teams
   IP: ::1
   Origin: http://localhost:3000
   User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36

📤 [2024-01-15T10:30:45.456Z] API Response:
   Status: 200
   URL: /api/premier-league/teams
   Response: 20 items returned
   Duration: 333ms
   ==================================================
```

### **2. Premier League API Specific Logging**

**Enhanced Endpoints**:
- `GET /api/premier-league/teams`
- `GET /api/premier-league/teams/:teamId`
- `GET /api/premier-league/teams/:teamId/players`
- `GET /api/premier-league/teams/:teamId/stats`

**Sample Output**:
```
🏆 [PREMIER LEAGUE] Fetching all teams...
🏆 [PREMIER LEAGUE] Successfully fetched 20 teams
```

### **3. Mock Data API Specific Logging**

**Enhanced Endpoints**:
- `GET /api/mock/players`
- `GET /api/mock/teams`
- `GET /api/mock/teams/:id`

**Sample Output**:
```
🎮 [MOCK DATA] Fetching players with filters: { teamId: '1', position: 'Forward' }
🎮 [MOCK DATA] Successfully fetched 15 players
```

### **4. Health Check Logging**

**Enhanced Endpoint**:
- `GET /health`

**Sample Output**:
```
💚 [HEALTH] Health check requested
```

### **5. Server Startup Logging**

**Enhanced**: Server startup messages with clear status indicators

**Sample Output**:
```
============================================================
🚀 Fantasy League Backend Server Started Successfully!
============================================================
📡 Port: 5000
🌍 Environment: development
🔥 Firebase: [SUCCESS] Connected
🎮 Mock Data Service: [SUCCESS] Available
🏆 Premier League Service: [SUCCESS] Available
🔗 Health Check: http://localhost:5000/health
📱 API Base URL: http://localhost:5000/api
[STATUS] API Logging: [SUCCESS] Enabled (all requests will be logged)
============================================================
```

## 🔧 **Technical Implementation**

### **Middleware Structure**

```javascript
// API Request Logging Middleware
app.use((req, res, next) => {
  const timestamp = new Date().toISOString();
  const method = req.method;
  const url = req.url;
  const userAgent = req.get('User-Agent') || 'Unknown';
  const ip = req.ip || req.connection.remoteAddress || 'Unknown';
  const origin = req.get('Origin') || 'Unknown';
  
  // Log API request
  console.log(`\n🚀 [${timestamp}] API Request:`);
  console.log(`   Method: ${method}`);
  console.log(`   URL: ${url}`);
  console.log(`   IP: ${ip}`);
  console.log(`   Origin: ${origin}`);
  console.log(`   User-Agent: ${userAgent}`);
  
  // Log query parameters if present
  if (Object.keys(req.query).length > 0) {
    console.log(`   Query Params: ${JSON.stringify(req.query)}`);
  }
  
  // Log request body for POST/PUT requests (excluding sensitive data)
  if ((method === 'POST' || method === 'PUT') && req.body) {
    const sanitizedBody = { ...req.body };
    // Remove sensitive fields from logging
    delete sanitizedBody.password;
    delete sanitizedBody.token;
    delete sanitizedBody.secret;
    console.log(`   Request Body: ${JSON.stringify(sanitizedBody)}`);
  }
  
  // Log response
  const originalSend = res.send;
  res.send = function(data) {
    const responseTime = new Date().toISOString();
    const statusCode = res.statusCode;
    
    console.log(`📤 [${responseTime}] API Response:`);
    console.log(`   Status: ${statusCode}`);
    console.log(`   URL: ${url}`);
    
    // Log response data for debugging (truncated for large responses)
    if (data && typeof data === 'string') {
      try {
        const parsedData = JSON.parse(data);
        if (parsedData.data && Array.isArray(parsedData.data)) {
          console.log(`   Response: ${parsedData.data.length} items returned`);
        } else {
          console.log(`   Response: ${JSON.stringify(parsedData).substring(0, 200)}${JSON.stringify(parsedData).length > 200 ? '...' : ''}`);
        }
      } catch (e) {
        console.log(`   Response: ${data.substring(0, 200)}${data.length > 200 ? '...' : ''}`);
      }
    }
    
    console.log(`   Duration: ${Date.now() - new Date(timestamp).getTime()}ms`);
    console.log(`   ${'='.repeat(50)}\n`);
    
    originalSend.call(this, data);
  };
  
  next();
});
```

### **Endpoint-Specific Logging**

```javascript
// Example: Premier League Teams endpoint
app.get('/api/premier-league/teams', async (req, res) => {
  try {
    console.log('🏆 [PREMIER LEAGUE] Fetching all teams...');
    const teams = await premierLeagueService.getAllTeams();
    console.log(`🏆 [PREMIER LEAGUE] Successfully fetched ${teams.length} teams`);
    res.json({ success: true, data: teams });
  } catch (error) {
    console.error('[ERROR] [PREMIER LEAGUE] Error fetching teams:', error);
    res.status(500).json({ error: 'Failed to fetch teams' });
  }
});
```

## 📈 **Benefits**

### **1. Debugging & Troubleshooting**
- **Request Tracking**: See exactly what the frontend is calling
- **Error Identification**: Quickly identify which endpoints are failing
- **Performance Monitoring**: Track response times for optimization
- **Data Validation**: Verify request/response data structure

### **2. Development Workflow**
- **Real-time Monitoring**: See API calls as they happen
- **Frontend-Backend Sync**: Ensure frontend is calling correct endpoints
- **Mock Data Verification**: Confirm mock data is being served correctly
- **API Testing**: Validate API behavior during development

### **3. Production Monitoring**
- **Traffic Analysis**: Monitor API usage patterns
- **Error Tracking**: Identify and fix production issues
- **Performance Metrics**: Track API performance over time
- **Security Monitoring**: Monitor for suspicious requests

## 🎯 **Usage Examples**

### **Frontend API Call Monitoring**

When the frontend makes API calls, you'll now see detailed logs:

```
🚀 [2024-01-15T10:30:45.123Z] API Request:
   Method: GET
   URL: /api/premier-league/teams
   IP: ::1
   Origin: http://localhost:3000
   User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36

🏆 [PREMIER LEAGUE] Fetching all teams...
🏆 [PREMIER LEAGUE] Successfully fetched 20 teams

📤 [2024-01-15T10:30:45.456Z] API Response:
   Status: 200
   URL: /api/premier-league/teams
   Response: 20 items returned
   Duration: 333ms
   ==================================================
```

### **Mock Data API Monitoring**

```
🚀 [2024-01-15T10:31:00.123Z] API Request:
   Method: GET
   URL: /api/mock/players
   Query Params: {"teamId":"1","position":"Forward"}

🎮 [MOCK DATA] Fetching players with filters: { teamId: '1', position: 'Forward' }
🎮 [MOCK DATA] Successfully fetched 15 players

📤 [2024-01-15T10:31:00.456Z] API Response:
   Status: 200
   URL: /api/mock/players
   Response: 15 items returned
   Duration: 333ms
   ==================================================
```

## 🚀 **Testing the Logging**

### **1. Start the Backend Server**
```bash
cd backend
npm start
```

### **2. Make API Calls from Frontend**
- Navigate to Premier League Teams screen
- Navigate to Team Builder screen
- Check the backend console for detailed logs

### **3. Expected Log Output**
You should now see detailed logs for every API call, including:
- Request details (method, URL, parameters)
- Service-specific logs (Premier League, Mock Data)
- Response details (status, data summary, duration)

## 🔍 **Troubleshooting**

### **If Logging Doesn't Appear**
1. **Check Server Status**: Ensure backend is running on port 5000
2. **Check Frontend Configuration**: Verify frontend is calling correct backend URL
3. **Check Network**: Ensure frontend can reach backend server
4. **Check Console**: Look for any error messages in backend console

### **If Logs Are Too Verbose**
- The logging can be temporarily disabled by commenting out the middleware
- Response data is truncated to prevent console overflow
- Sensitive data (passwords, tokens) is automatically filtered

## 📝 **Future Enhancements**

### **Potential Improvements**
1. **Log File Output**: Save logs to files for production
2. **Log Levels**: Add different log levels (DEBUG, INFO, ERROR)
3. **Metrics Collection**: Track API usage statistics
4. **Alert System**: Notify on API errors or performance issues
5. **Dashboard**: Create a web dashboard for API monitoring

The logging system is now fully implemented and will provide comprehensive visibility into all frontend-backend API communication.
