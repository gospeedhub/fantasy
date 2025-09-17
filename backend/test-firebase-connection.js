const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');

// Initialize Firebase Admin SDK
let db = null;
try {
  // Check if service account key exists
  const serviceAccountPath = path.join(__dirname, 'serviceAccountKey.json');
  
  if (fs.existsSync(serviceAccountPath)) {
    const serviceAccount = require('./serviceAccountKey.json');
    admin.initializeApp({
      credential: admin.credential.cert(serviceAccount),
      projectId: process.env.FIREBASE_PROJECT_ID || serviceAccount.project_id
    });
    console.log('[SUCCESS] Firebase Admin initialized successfully');
    console.log('📋 Project ID:', serviceAccount.project_id);
    db = admin.firestore();
    
    // Test connection
    db.collection('test').limit(1).get()
      .then(() => {
        console.log('[SUCCESS] Firestore connection successful');
        process.exit(0);
      })
      .catch((error) => {
        console.error('[ERROR] Firestore connection failed:', error);
        process.exit(1);
      });
  } else {
    console.error('[ERROR] serviceAccountKey.json not found');
    process.exit(1);
  }
} catch (error) {
  console.error('[ERROR] Firebase initialization failed:', error);
  process.exit(1);
}
