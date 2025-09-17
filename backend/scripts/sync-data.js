#!/usr/bin/env node

/**
 * Data Synchronization Script
 * 
 * This script syncs data from API-Football to PostgreSQL database
 * Usage: node scripts/sync-data.js [dataType]
 * 
 * Examples:
 * - node scripts/sync-data.js                    # Sync all data
 * - node scripts/sync-data.js teams              # Sync teams only
 * - node scripts/sync-data.js players            # Sync players only
 * - node scripts/sync-data.js standings          # Sync standings only
 * - node scripts/sync-data.js fixtures           # Sync fixtures only
 */

require('dotenv').config();
const DataSyncService = require('../services/DataSyncService');

async function main() {
  const dataType = process.argv[2];
  const dataSyncService = new DataSyncService();

  try {
    console.log('🚀 Starting data synchronization...');
    console.log(`[STATUS] API Usage: ${JSON.stringify(dataSyncService.getApiUsageStats(), null, 2)}`);

    if (dataType) {
      // Sync specific data type
      console.log(`[REFRESHING] Syncing ${dataType}...`);
      const result = await dataSyncService.syncDataType(dataType);
      console.log(`[SUCCESS] Successfully synced ${dataType}:`, result);
    } else {
      // Sync all data
      console.log('[REFRESHING] Syncing all data...');
      const result = await dataSyncService.syncAllData();
      console.log('[SUCCESS] Full synchronization completed:', result);
    }

    // Show final API usage
    console.log(`[STATUS] Final API Usage: ${JSON.stringify(dataSyncService.getApiUsageStats(), null, 2)}`);

    // Show sync status
    const syncStatus = await dataSyncService.getSyncStatus();
    console.log('📋 Sync Status:', syncStatus);

  } catch (error) {
    console.error('[ERROR] Synchronization failed:', error.message);
    process.exit(1);
  }
}

// Handle graceful shutdown
process.on('SIGINT', () => {
  console.log('\n🛑 Synchronization interrupted by user');
  process.exit(0);
});

process.on('unhandledRejection', (reason, promise) => {
  console.error('[ERROR] Unhandled Rejection at:', promise, 'reason:', reason);
  process.exit(1);
});

// Run the script
main().catch(error => {
  console.error('[ERROR] Script failed:', error);
  process.exit(1);
});
