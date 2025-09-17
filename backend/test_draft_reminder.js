/**
 * Test script for Draft Reminder Service
 * This script tests the Firebase-based draft reminder functionality
 */

const admin = require('firebase-admin');
const path = require('path');
const fs = require('fs');

// Initialize Firebase Admin SDK using the same configuration as the main backend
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
    console.log('✅ Firebase Admin initialized successfully with service account');
    db = admin.firestore();
  } else {
    console.error('❌ serviceAccountKey.json not found.');
    console.error('   Please ensure the Firebase service account key file exists in the backend directory.');
    console.error('   The file should be named: serviceAccountKey.json');
    process.exit(1);
  }
} catch (error) {
  console.error('❌ Firebase Admin initialization failed:', error);
  process.exit(1);
}

const DraftReminderService = require('./services/DraftReminderService');

async function testDraftReminderService() {
  console.log('🧪 Starting Draft Reminder Service Test...\n');

  const draftReminderService = new DraftReminderService();

  try {
    // Test 1: Get reminder statistics
    console.log('📊 Test 1: Getting reminder statistics...');
    const stats = await draftReminderService.getReminderStats();
    console.log('✅ Stats retrieved:', stats);
    console.log('');

    // Test 2: Check incomplete drafts (this will send actual notifications)
    console.log('🔍 Test 2: Checking incomplete drafts...');
    await draftReminderService.checkIncompleteDrafts();
    console.log('✅ Draft check completed');
    console.log('');

    // Test 3: Test reminder check (same as above but with explicit test method)
    console.log('🧪 Test 3: Running test reminder check...');
    await draftReminderService.testReminderCheck();
    console.log('✅ Test reminder check completed');
    console.log('');

    console.log('🎉 All tests completed successfully!');
    console.log('\n📝 Note: If you have incomplete draft teams older than 15 minutes,');
    console.log('   reminder notifications should have been sent to those users.');

  } catch (error) {
    console.error('❌ Test failed:', error);
  } finally {
    // Clean up Firebase connection
    if (admin.apps.length) {
      await admin.app().delete();
    }
  }
}

// Run the test
testDraftReminderService().catch(console.error);
