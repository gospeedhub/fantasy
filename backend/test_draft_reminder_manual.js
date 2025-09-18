/**
 * Manual test script for Draft Reminder Service
 * This script manually triggers the draft reminder check
 */

const axios = require('axios');

// Configuration
const BASE_URL = 'http://localhost:5000';

async function testDraftReminderManual() {
  console.log('[INFO] Manual Draft Reminder Test');
  console.log('==============================\n');

  try {
    // Test 1: Manual trigger of draft reminder check
    console.log('[INFO] Test 1: Manually triggering draft reminder check...');
    
    const response = await axios.post(`${BASE_URL}/api/draft-reminders/test`, {}, {
      headers: {
        'Content-Type': 'application/json'
      }
    });

    console.log('[SUCCESS] Response:', response.data);
    console.log('');

    // Test 2: Get reminder statistics
    console.log('[INFO] Test 2: Getting reminder statistics...');
    
    const statsResponse = await axios.get(`${BASE_URL}/api/draft-reminders/stats`, {
      headers: {
        'Content-Type': 'application/json'
      }
    });

    console.log('[SUCCESS] Stats:', statsResponse.data);
    console.log('');

    console.log('[SUCCESS] Manual test completed successfully!');
    console.log('\n[INFO] Next steps:');
    console.log('1. Create a draft team in the app');
    console.log('2. Wait 1 minute');
    console.log('3. Check the backend logs for reminder notifications');
    console.log('4. Check your device for push notifications');

  } catch (error) {
    console.error('[ERROR] Test failed:', error.response?.data || error.message);
    
    if (error.code === 'ECONNREFUSED') {
      console.log('\n💡 Make sure the backend server is running:');
      console.log('   cd backend && npm start');
    }
  }
}

// Run the test
testDraftReminderManual();
