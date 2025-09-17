# 🚀 Backend Setup Guide

## Prerequisites
- Node.js (v16 or higher)
- npm or yarn
- Firebase project with service account key

## Step 1: Environment Setup

### Create `.env` file in `backend/` directory:
```bash
# Firebase Configuration
FIREBASE_PROJECT_ID=your-actual-firebase-project-id
GOOGLE_APPLICATION_CREDENTIALS=./serviceAccountKey.json

# Server Configuration
PORT=5000
NODE_ENV=development

# App Configuration
APP_BASE_URL=http://localhost:5000

# CORS Configuration
ALLOWED_ORIGINS=*

# Optional: Rate limiting and security
JWT_SECRET=your-jwt-secret-key-here
RATE_LIMIT_WINDOW_MS=900000
RATE_LIMIT_MAX_REQUESTS=100
```

### Update Firebase Project ID:
Replace `your-actual-firebase-project-id` with your real Firebase project ID.

## Step 2: Install Dependencies

```bash
cd backend
npm install
```

## Step 3: Start Backend Server

### Development Mode (with auto-restart):
```bash
npm run dev
```

### Production Mode:
```bash
npm start
```

## Step 4: Verify Backend is Running

### Check Health Endpoint:
```bash
curl http://localhost:5000/health
```

Expected Response:
```json
{
  "status": "OK",
  "timestamp": "2024-01-01T12:00:00.000Z",
  "environment": "development",
  "firebase": "connected"
}
```

### Check Firebase Status:
```bash
curl http://localhost:5000/firebase-status
```

## Step 5: Network Configuration for Mobile

### Find Your Computer's IP Address:

**Windows:**
```bash
ipconfig
```
Look for "IPv4 Address" under your active network adapter.

**macOS/Linux:**
```bash
ifconfig
# or
ip addr show
```

### Update Frontend Configuration:

In `lib/utils/network_config.dart`, update the IP address:
```dart
static const String _devLocalIP = 'http://YOUR_ACTUAL_IP:5000';
```

## Step 6: Test Connectivity

### From Mobile Device:
1. Ensure mobile device is on the same WiFi network
2. Test the health endpoint: `http://YOUR_IP:5000/health`
3. Should return the same JSON response as localhost

### From Flutter App:
1. Launch the app
2. Check console logs for network requests
3. Verify no connection errors

## Troubleshooting

### Common Issues:

1. **Port Already in Use:**
   ```bash
   # Find process using port 5000
   lsof -i :5000
   # Kill the process
   kill -9 <PID>
   ```

2. **Firebase Connection Failed:**
   - Verify `serviceAccountKey.json` exists
   - Check Firebase project ID in `.env`
   - Ensure Firebase project is active

3. **CORS Errors:**
   - Backend CORS is configured to allow all origins in development
   - Check if `NODE_ENV=development` in `.env`

4. **Mobile Can't Connect:**
   - Verify IP address is correct
   - Check firewall settings
   - Ensure devices are on same network

### Debug Commands:

```bash
# Check if backend is listening
netstat -an | grep 5000

# Test local connectivity
curl -v http://localhost:5000/health

# Check environment variables
node -e "require('dotenv').config(); console.log(process.env)"
```

## API Endpoints

### Public Endpoints:
- `GET /health` - Health check
- `GET /firebase-status` - Firebase connection status

### Protected Endpoints (require Firebase token):
- `POST /api/auth/register` - User registration
- `GET /api/referral/stats/:userId` - Referral statistics
- `GET /api/referral/hierarchy/:userId` - Referral network
- `POST /api/referral/validate-code` - Validate referral code
- `GET /api/points/transactions/:userId` - Points history
- `POST /api/referral/generate-code` - Generate new invite code

## Security Notes

- **Development Mode**: CORS allows all origins, rate limiting is relaxed
- **Production Mode**: Restrict CORS origins, enable strict rate limiting
- **Firebase Admin**: Uses service account for authentication
- **Rate Limiting**: Configured for API protection

## Next Steps

1. [SUCCESS] Backend server running on port 5000
2. [SUCCESS] Environment variables configured
3. [SUCCESS] Firebase connection established
4. [SUCCESS] Frontend configured with correct IP
5. [SUCCESS] Test connectivity from mobile device
6. [SUCCESS] Verify all API endpoints work

Your backend should now be accessible from both localhost and mobile devices! 🎉
