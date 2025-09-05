# 🚀 ngrok Setup for Fantasy League

## Quick Setup

### 1. Install ngrok
```bash
# Windows
winget install ngrok.ngrok

# Or download from https://ngrok.com
```

### 2. Authenticate ngrok
```bash
ngrok config add-authtoken YOUR_AUTHTOKEN_HERE
```

### 3. Start backend
```bash
cd backend
npm install
npm start
```

### 4. Expose with ngrok
```bash
ngrok http 5000
```

### 5. Configure environment files

#### Frontend (.env in project root)
```env
# Update with your ngrok URL
BACKEND_URL=https://your-ngrok-url.ngrok.io
USE_HOSTED_SERVER=true
LOCALHOST_URL=http://localhost:5000
LOCAL_IP_URL=http://192.168.1.186:5000
```

#### Backend (backend/.env)
```env
# Update with your ngrok URL
APP_BASE_URL=https://your-ngrok-url.ngrok.io
ALLOWED_ORIGINS=http://localhost:3000,http://localhost:5000,https://*.ngrok.io,https://*.ngrok-free.app
FIREBASE_PROJECT_ID=your-firebase-project-id
GOOGLE_APPLICATION_CREDENTIALS=./serviceAccountKey.json
```

### 6. Test connection
```bash
curl https://your-ngrok-url.ngrok.io/health
```

### 7. Restart Flutter app
```bash
flutter clean
flutter run
```

## Environment Files

- Copy `env.example` to `.env` (frontend)
- Copy `backend/env.example` to `backend/.env` (backend)
- Update the URLs with your actual ngrok URL

## Troubleshooting

- **CORS errors**: Check `ALLOWED_ORIGINS` includes your ngrok domain
- **Connection timeout**: Verify backend is running on port 5000
- **Firebase issues**: Ensure `serviceAccountKey.json` exists in backend folder

⚠️ **Note**: ngrok URLs are public - use proper authentication in production.
