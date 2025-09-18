/**
 * Simple API Test for Draft Reminder Service
 * This script tests the draft reminder functionality through API endpoints
 * No Firebase service account key required - uses the running backend server
 */

const axios = require('axios');

// Configuration
const BASE_URL = 'http://localhost:5000';
const TEST_TOKEN = 'your-test-token-here'; // Replace with a valid auth token

async function testDraftReminderAPI() {
  console.log('[INFO] Starting Draft Reminder API Test...\n');
  console.log('📡 Testing against:', BASE_URL);
  console.log('');

  try {
    // Test 1: Get reminder statistics
    console.log('[INFO] Test 1: Getting reminder statistics...');
    try {
      const statsResponse = await axios.get(`${BASE_URL}/api/draft-reminders/stats`, {
        headers: {
          'Authorization': `Bearer ${TEST_TOKEN}`,
          'Content-Type': 'application/json'
        }
      });
      
      console.log('[SUCCESS] Stats retrieved successfully:');
      console.log('   Response:', JSON.stringify(statsResponse.data, null, 2));
    } catch (error) {
      console.log('[WARNING] Stats test failed (expected if no auth token):');
      console.log('   Error:', error.response?.data?.error || error.message);
    }
    console.log('');

    // Test 2: Manual reminder check
    console.log('[DEBUG] Test 2: Triggering manual reminder check...');
    try {
      const testResponse = await axios.post(`${BASE_URL}/api/draft-reminders/test`, {}, {
        headers: {
          'Authorization': `Bearer ${TEST_TOKEN}`,
          'Content-Type': 'application/json'
        }
      });
      
      console.log('[SUCCESS] Manual reminder test completed:');
      console.log('   Response:', JSON.stringify(testResponse.data, null, 2));
    } catch (error) {
      console.log('[WARNING] Manual test failed (expected if no auth token):');
      console.log('   Error:', error.response?.data?.error || error.message);
    }
    console.log('');

    // Test 3: Manual cleanup
    console.log('[INFO] Test 3: Triggering manual cleanup...');
    try {
      const cleanupResponse = await axios.post(`${BASE_URL}/api/draft-reminders/cleanup`, {}, {
        headers: {
          'Authorization': `Bearer ${TEST_TOKEN}`,
          'Content-Type': 'application/json'
        }
      });
      
      console.log('[SUCCESS] Manual cleanup completed:');
      console.log('   Response:', JSON.stringify(cleanupResponse.data, null, 2));
    } catch (error) {
      console.log('[WARNING] Cleanup test failed (expected if no auth token):');
      console.log('   Error:', error.response?.data?.error || error.message);
    }
    console.log('');

    console.log('[SUCCESS] API tests completed!');
    console.log('');
    console.log('[INFO] Notes:');
    console.log('   - If you see "expected if no auth token" messages, that\'s normal');
    console.log('   - To test with real data, replace TEST_TOKEN with a valid auth token');
    console.log('   - Make sure your backend server is running on port 5000');
    console.log('   - The cron jobs will run automatically every 15 minutes');

  } catch (error) {
    console.error('[ERROR] Test failed:', error.message);
    console.log('');
    console.log('🔧 Troubleshooting:');
    console.log('   1. Make sure your backend server is running: npm start');
    console.log('   2. Check if the server is running on port 5000');
    console.log('   3. Verify the API endpoints are accessible');
  }
}

// Check if server is running
async function checkServerStatus() {
  try {
    const response = await axios.get(`${BASE_URL}/api/health`);
    console.log('[SUCCESS] Backend server is running');
    return true;
  } catch (error) {
    console.log('[ERROR] Backend server is not running or not accessible');
    console.log('   Please start the server with: npm start');
    return false;
  }
}

// Run the test
async function runTest() {
  console.log('[DEBUG] Checking server status...');
  const serverRunning = await checkServerStatus();
  
  if (serverRunning) {
    console.log('');
    await testDraftReminderAPI();
  } else {
    console.log('');
    console.log('💡 To test the draft reminder system:');
    console.log('   1. Start the backend server: npm start');
    console.log('   2. Run this test again: node test_draft_reminder_api.js');
    console.log('   3. Or test manually using curl commands (see documentation)');
  }
}

runTest().catch(console.error);
