const fs = require('fs');
const path = require('path');

/**
 * Simple script to set intelligent features via environment variables
 * Usage:
 *   node set-intelligent-features.js disable-all
 *   node set-intelligent-features.js enable-all
 *   node set-intelligent-features.js disable caching processingQueues
 *   node set-intelligent-features.js enable startupValidation
 */

// Environment variable mappings
const ENV_MAPPINGS = {
  caching: 'ENABLE_CACHING',
  processingQueues: 'ENABLE_PROCESSING_QUEUES',
  dataHealthMonitoring: 'ENABLE_DATA_HEALTH_MONITORING',
  cacheCleanup: 'ENABLE_CACHE_CLEANUP',
  startupValidation: 'ENABLE_STARTUP_VALIDATION',
  batchProcessing: 'ENABLE_BATCH_PROCESSING'
};

function main() {
  const args = process.argv.slice(2);
  
  if (args.length === 0) {
    console.log('Usage:');
    console.log('  node set-intelligent-features.js disable-all');
    console.log('  node set-intelligent-features.js enable-all');
    console.log('  node set-intelligent-features.js disable caching processingQueues');
    console.log('  node set-intelligent-features.js enable startupValidation');
    console.log('\nAvailable features:');
    console.log('  caching, processingQueues, dataHealthMonitoring, cacheCleanup, startupValidation, batchProcessing');
    return;
  }

  const command = args[0];
  const features = args.slice(1);

  if (command === 'disable-all') {
    console.log('[BLOCK] Setting ENABLE_INTELLIGENT_FEATURES=false');
    console.log('💡 Add this to your environment or .env file:');
    console.log('ENABLE_INTELLIGENT_FEATURES=false');
    
    // Also show individual feature variables
    console.log('\n🔧 Individual feature variables (all disabled):');
    Object.entries(ENV_MAPPINGS).forEach(([feature, envVar]) => {
      console.log(`${envVar}=false`);
    });
    
  } else if (command === 'enable-all') {
    console.log('[SUCCESS] Setting ENABLE_INTELLIGENT_FEATURES=true');
    console.log('💡 Add this to your environment or .env file:');
    console.log('ENABLE_INTELLIGENT_FEATURES=true');
    
    // Also show individual feature variables
    console.log('\n🔧 Individual feature variables (all enabled):');
    Object.entries(ENV_MAPPINGS).forEach(([feature, envVar]) => {
      console.log(`${envVar}=true`);
    });
    
  } else if (command === 'disable') {
    if (features.length === 0) {
      console.log('[ERROR] Please specify which features to disable');
      return;
    }
    
    console.log('[BLOCK] Disabling features:');
    features.forEach(feature => {
      if (ENV_MAPPINGS[feature]) {
        console.log(`${ENV_MAPPINGS[feature]}=false`);
      } else {
        console.log(`[WARNING] Unknown feature: ${feature}`);
      }
    });
    
  } else if (command === 'enable') {
    if (features.length === 0) {
      console.log('[ERROR] Please specify which features to enable');
      return;
    }
    
    console.log('[SUCCESS] Enabling features:');
    features.forEach(feature => {
      if (ENV_MAPPINGS[feature]) {
        console.log(`${ENV_MAPPINGS[feature]}=true`);
      } else {
        console.log(`[WARNING] Unknown feature: ${feature}`);
      }
    });
    
  } else {
    console.error('[ERROR] Unknown command. Use: disable-all, enable-all, disable, or enable');
  }
  
  console.log('\n💡 To apply these changes:');
  console.log('1. Add the variables to your .env file');
  console.log('2. Restart your server');
  console.log('3. Run: node control-intelligent-features.js status');
}

// Run the script
if (require.main === module) {
  main();
}

module.exports = { main };
