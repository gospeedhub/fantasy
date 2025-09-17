const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');
const AutomationService = require('./services/AutomationService');

/**
 * Initialize Firebase Admin SDK
 */
function initializeFirebase() {
  try {
    // Check if Firebase is already initialized
    if (admin.apps.length === 0) {
      // Check if service account key exists in backend root directory
      const serviceAccountPath = path.join(__dirname, 'serviceAccountKey.json');
      
      if (fs.existsSync(serviceAccountPath)) {
        const serviceAccount = require('./serviceAccountKey.json');
        
        admin.initializeApp({
          credential: admin.credential.cert(serviceAccount),
          projectId: process.env.FIREBASE_PROJECT_ID || serviceAccount.project_id
        });
        
        console.log('[SUCCESS] Firebase Admin SDK initialized successfully');
      } else {
        console.error('[ERROR] serviceAccountKey.json not found in backend directory');
        console.log('💡 Make sure serviceAccountKey.json exists in the backend folder');
        process.exit(1);
      }
    }
  } catch (error) {
    console.error('[ERROR] Error initializing Firebase:', error.message);
    console.log('💡 Make sure serviceAccountKey.json exists in the backend folder');
    process.exit(1);
  }
}

/**
 * Control script for intelligent features
 * Usage:
 *   node control-intelligent-features.js disable all
 *   node control-intelligent-features.js disable caching processingQueues
 *   node control-intelligent-features.js enable all
 *   node control-intelligent-features.js enable startupValidation
 *   node control-intelligent-features.js status
 */

async function main() {
  const args = process.argv.slice(2);
  
  if (args.length === 0) {
    console.log('Usage:');
    console.log('  node control-intelligent-features.js disable all');
    console.log('  node control-intelligent-features.js disable caching processingQueues');
    console.log('  node control-intelligent-features.js enable all');
    console.log('  node control-intelligent-features.js enable startupValidation');
    console.log('  node control-intelligent-features.js status');
    console.log('\nAvailable features:');
    console.log('  caching, processingQueues, dataHealthMonitoring, cacheCleanup, startupValidation, batchProcessing');
    return;
  }

  const command = args[0];
  const features = args.slice(1);

  // Initialize Firebase for all commands (including status)
  try {
    initializeFirebase();
  } catch (error) {
    console.error('[ERROR] Cannot access features without Firebase connection');
    console.log('💡 Firebase is required for all commands');
    console.log('💡 Make sure serviceAccountKey.json exists in the backend folder');
    return;
  }

  const automationService = new AutomationService();
  
  switch (command) {
    case 'disable':
      if (features.length === 0 || features.includes('all')) {
        automationService.disableIntelligentFeatures();
      } else {
        automationService.disableIntelligentFeatures(features);
      }
      break;
      
    case 'enable':
      if (features.length === 0 || features.includes('all')) {
        automationService.enableIntelligentFeatures();
      } else {
        automationService.enableIntelligentFeatures(features);
      }
      break;
      
    case 'status':
      const status = automationService.getFeatureFlagsStatus();
      console.log('\n[STATUS] Intelligent Features Status (Environment-based):');
      console.log('================================================');
      
      // Show feature status
      Object.entries(status).forEach(([key, value]) => {
        if (key !== 'environmentVariables') {
          const statusIcon = value ? '[SUCCESS]' : '[ERROR]';
          console.log(`${statusIcon} ${key}: ${value ? 'ENABLED' : 'DISABLED'}`);
        }
      });
      
      // Show environment variables
      console.log('\n🔧 Environment Variables:');
      console.log('========================');
      Object.entries(status.environmentVariables).forEach(([envVar, value]) => {
        console.log(`${envVar}=${value}`);
      });
      
      console.log('\n💡 To disable all features, set: ENABLE_INTELLIGENT_FEATURES=false');
      console.log('💡 To disable specific features, set individual variables to false');
      console.log('💡 Example: ENABLE_CACHING=false ENABLE_PROCESSING_QUEUES=false');
      break;
      
    default:
      console.error('[ERROR] Unknown command. Use: disable, enable, or status');
  }
}

// Run the script
if (require.main === module) {
  main().catch(console.error);
}

module.exports = { main };
