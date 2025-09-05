# 🚀 ngrok Setup Guide for Fantasy League Backend

## Prerequisites
- Node.js installed
- ngrok account and authtoken
- Backend server running on port 5000

## Step 1: Install ngrok

### Windows (using winget):
```bash
winget install ngrok.ngrok
```

### Manual Installation:
1. Download from [ngrok.com](https://ngrok.com)
2. Extract to a folder in your PATH
3. Sign up for a free account
4. Get your authtoken from the dashboard

## Step 2: Configure ngrok

```bash
# Authenticate ngrok (replace YOUR_AUTHTOKEN_HERE with your actual token)
ngrok config add-authtoken YOUR_AUTHTOKEN_HERE
```

## Step 3: Start Backend Server

```bash
cd backend
npm install
npm start
```

## Step 4: Expose Backend with ngrok

In a new terminal window:
```bash
ngrok http 5000
```

You'll see output like:
```
Forwarding    https://abc123.ngrok.io -> http://localhost:5000
```

**Copy the HTTPS URL** (e.g., `https://abc123.ngrok.io`)

## Step 5: Update Configuration Files

### A. Update Flutter Environment Configuration

Create or update `.env` file in the project root:
```env
# Backend URL - Update with your ngrok URL
BACKEND_URL=https://abc123.ngrok.io

# Server preference (true = use hosted/ngrok, false = use local)
USE_HOSTED_SERVER=true

# Local development URLs (fallback)
LOCALHOST_URL=http://localhost:5000
LOCAL_IP_URL=http://192.168.1.186:5000
```

### B. Update Backend Environment

Create `backend/.env`:
```env
# Firebase Configuration
FIREBASE_PROJECT_ID=your-firebase-project-id
GOOGLE_APPLICATION_CREDENTIALS=./serviceAccountKey.json

# Server Configuration
PORT=5000
NODE_ENV=development

# App Configuration - Your ngrok URL
APP_BASE_URL=https://abc123.ngrok.io

# CORS Configuration - Allow ngrok domains
ALLOWED_ORIGINS=http://localhost:3000,http://localhost:5000,https://*.ngrok.io,https://*.ngrok-free.app

# Premier League API Configuration
PREMIER_LEAGUE_API_KEY=your-api-key-here
PREMIER_LEAGUE_API_BASE_URL=https://api.football-data.org/v4

# Security Configuration
JWT_SECRET=your-jwt-secret-key
RATE_LIMIT_WINDOW_MS=300000
RATE_LIMIT_MAX_REQUESTS=500
```

## Step 6: Test the Setup

### Test Backend Health:
```bash
curl https://abc123.ngrok.io/health
```

Expected response:
```json
{
  "status": "OK",
  "timestamp": "2024-01-01T12:00:00.000Z",
  "environment": "development",
  "firebase": "connected"
}
```

### Test API Endpoint:
```bash
curl https://abc123.ngrok.io/api/mock/teams
```

## Step 7: Update Flutter App

### A. Rebuild Flutter App:
```bash
flutter clean
flutter pub get
flutter run
```

### B. Test from Mobile Device:
1. Install the app on your mobile device
2. Ensure the app can connect to the ngrok URL
3. Test API calls (teams, players, etc.)

## Step 8: Troubleshooting

### Common Issues:

1. **CORS Errors**:
   - Ensure `ALLOWED_ORIGINS` includes your ngrok domain
   - Check that the backend is properly configured

2. **Connection Timeout**:
   - Verify ngrok is running
   - Check that the backend server is running on port 5000
   - Ensure the ngrok URL is correct in the Flutter app

3. **Firebase Issues**:
   - Verify `FIREBASE_PROJECT_ID` is correct
   - Ensure `serviceAccountKey.json` exists in the backend folder

4. **Image Loading Issues**:
   - Check that static files are being served correctly
   - Verify image URLs are using the correct ngrok domain

## Step 9: Production Considerations

### For Production Deployment:
1. Use a proper domain instead of ngrok
2. Set up SSL certificates
3. Configure proper CORS settings
4. Use environment-specific configurations
5. Set up proper logging and monitoring

## Step 10: Security Notes

### Important Security Considerations:
1. ngrok URLs are public - anyone can access your API
2. Use proper authentication and authorization
3. Implement rate limiting
4. Monitor API usage
5. Use HTTPS for all communications
6. Regularly rotate secrets and tokens

## Quick Commands Reference

```bash
# Start backend
cd backend && npm start

# Start ngrok (in new terminal)
ngrok http 5000

# Test health endpoint
curl https://your-ngrok-url.ngrok.io/health

# Test API endpoint
curl https://your-ngrok-url.ngrok.io/api/mock/teams

# Flutter commands
flutter clean
flutter pub get
flutter run
```

## Environment Variables Summary

### Backend (.env):
- `APP_BASE_URL`: Your ngrok URL
- `ALLOWED_ORIGINS`: Include ngrok domains
- `FIREBASE_PROJECT_ID`: Your Firebase project ID
- `GOOGLE_APPLICATION_CREDENTIALS`: Path to service account key

### Flutter (.env):
- `BACKEND_URL`: Your ngrok URL
- `USE_HOSTED_SERVER`: Set to `true`
- `LOCALHOST_URL`: Local development URL
- `LOCAL_IP_URL`: Local IP for mobile development
