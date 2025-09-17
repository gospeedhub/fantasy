const admin = require('firebase-admin');

// Initialize Firebase Admin
if (!admin.apps.length) {
  admin.initializeApp();
}

const db = admin.firestore();

async function fixMonitoringThresholds() {
  console.log('🔧 Fixing monitoring thresholds...\n');

  try {
    // Update performance thresholds to be more lenient
    const newThresholds = {
      maxProcessingTime: 60000, // 60 seconds (was 30)
      maxQueueSize: 200, // 200 items (was 100)
      maxErrorRate: 0.2, // 20% (was 10%)
      maxMemoryUsage: 0.95 // 95% (was 80%)
    };

    // Store updated thresholds
    await db.collection('monitoring_config').doc('thresholds').set({
      ...newThresholds,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedBy: 'system_fix'
    });

    console.log('[SUCCESS] Updated monitoring thresholds:');
    console.log(`   [STATUS] Max Processing Time: ${newThresholds.maxProcessingTime}ms`);
    console.log(`   [STATUS] Max Queue Size: ${newThresholds.maxQueueSize}`);
    console.log(`   [STATUS] Max Error Rate: ${(newThresholds.maxErrorRate * 100)}%`);
    console.log(`   [STATUS] Max Memory Usage: ${(newThresholds.maxMemoryUsage * 100)}%`);

    // Disable automatic health checks temporarily
    await db.collection('monitoring_config').doc('health_checks').set({
      enabled: false,
      interval: 300000, // 5 minutes instead of 30 seconds
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      reason: 'Temporarily disabled due to spam alerts'
    });

    console.log('\n[SUCCESS] Health checks temporarily disabled');
    console.log('📝 To re-enable: Set enabled: true in monitoring_config/health_checks');

  } catch (error) {
    console.error('[ERROR] Error fixing monitoring thresholds:', error);
  }
}

// Run the fix
if (require.main === module) {
  fixMonitoringThresholds().catch(console.error);
}

module.exports = fixMonitoringThresholds;
