const axios = require('axios');

const BASE_URL = 'http://localhost:5000';

async function testBackend() {
  console.log('[INFO] Testing Fantasy League Backend...\n');

  try {
    // Test health endpoint
    console.log('1. Testing health endpoint...');
    const healthResponse = await axios.get(`${BASE_URL}/health`);
    console.log('[SUCCESS] Health check passed:', healthResponse.data);

    // Test Firebase status
    console.log('\n2. Testing Firebase status...');
    const firebaseResponse = await axios.get(`${BASE_URL}/firebase-status`);
    console.log('[SUCCESS] Firebase status:', firebaseResponse.data);

    // Test main endpoint
    console.log('\n3. Testing main endpoint...');
    const mainResponse = await axios.get(`${BASE_URL}/`);
    console.log('[SUCCESS] Main endpoint:', mainResponse.data);

    console.log('\n[SUCCESS] All basic endpoints are working!');
    console.log('\n📋 Available endpoints:');
    console.log('  GET  / - Main endpoint');
    console.log('  GET  /health - Health check');
    console.log('  GET  /firebase-status - Firebase connection status');
    console.log('  POST /api/auth/register - User registration with referral');
    console.log('  GET  /api/referral/stats/:userId - User referral statistics');
    console.log('  GET  /api/referral/hierarchy/:userId - User referral network');
    console.log('  POST /api/referral/validate-code-public - Validate invite code (public)');
    console.log('  POST /api/referral/validate-code - Validate invite code (authenticated)');
    console.log('  GET  /api/points/transactions/:userId - Points transaction history');
    console.log('  POST /api/referral/generate-code - Generate new invite code');

  } catch (error) {
    if (error.code === 'ECONNREFUSED') {
      console.log('[ERROR] Backend server is not running. Please start it with: npm start');
    } else {
      console.log('[ERROR] Test failed:', error.message);
    }
  }
}

// Run tests
testBackend();
