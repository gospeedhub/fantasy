const axios = require('axios');

const BASE_URL = 'http://localhost:5000/api/automation-test';

class AutomationEndpointTester {
  constructor() {
    this.baseUrl = BASE_URL;
  }

  async testEndpoint(method, endpoint, data = null) {
    try {
      console.log(`\n[INFO] Testing ${method.toUpperCase()} ${endpoint}`);
      
      const config = {
        method: method.toLowerCase(),
        url: `${this.baseUrl}${endpoint}`,
        headers: {
          'Content-Type': 'application/json'
        }
      };

      if (data) {
        config.data = data;
      }

      const response = await axios(config);
      
      console.log('[SUCCESS] Success:', response.status);
      console.log('[STATUS] Response:', JSON.stringify(response.data, null, 2));
      
      return response.data;
    } catch (error) {
      console.log('[ERROR] Error:', error.response?.status || error.message);
      if (error.response?.data) {
        console.log('[STATUS] Error Response:', JSON.stringify(error.response.data, null, 2));
      }
      return null;
    }
  }

  async runAllTests() {
    console.log('[INFO] Starting Automation Endpoint Tests...\n');

    // Test 1: Get status
    await this.testEndpoint('GET', '/status');

    // Test 2: Start automation
    await this.testEndpoint('POST', '/start');

    // Test 3: Enable real-time processing
    await this.testEndpoint('POST', '/real-time/enable');

    // Test 4: Get queue status
    await this.testEndpoint('GET', '/queue/status');

    // Test 5: Get health status
    await this.testEndpoint('GET', '/health');

    // Test 6: Get metrics
    await this.testEndpoint('GET', '/metrics');

    // Test 7: Get logs
    await this.testEndpoint('GET', '/logs?limit=10');

    // Test 8: Clear queues
    await this.testEndpoint('POST', '/queue/clear');

    // Test 9: Disable real-time processing
    await this.testEndpoint('POST', '/real-time/disable');

    // Test 10: Stop automation
    await this.testEndpoint('POST', '/stop');

    console.log('\n[SUCCESS] All automation endpoint tests completed!');
  }
}

// Run tests if this file is executed directly
if (require.main === module) {
  const tester = new AutomationEndpointTester();
  tester.runAllTests().catch(console.error);
}

module.exports = AutomationEndpointTester;
