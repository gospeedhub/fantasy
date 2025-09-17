const admin = require('firebase-admin');

// Initialize Firebase Admin
if (!admin.apps.length) {
  admin.initializeApp();
}

const db = admin.firestore();

async function disableMonitoring() {
  console.log('🚫 Disabling monitoring service...\n');

  try {
    // Disable all monitoring components
    await db.collection('monitoring_config').doc('service_status').set({
      monitoringEnabled: false,
      healthChecksEnabled: false,
      metricsCollectionEnabled: false,
      alertMonitoringEnabled: false,
      disabledAt: admin.firestore.FieldValue.serverTimestamp(),
      reason: 'Disabled due to alert spam',
      disabledBy: 'system_admin'
    });

    // Clear existing alerts
    const alertsSnapshot = await db.collection('alerts').get();
    const batch = db.batch();
    
    alertsSnapshot.docs.forEach(doc => {
      batch.delete(doc.ref);
    });
    
    await batch.commit();
    console.log(`🗑️ Cleared ${alertsSnapshot.docs.length} existing alerts`);

    // Clear health status records
    const healthSnapshot = await db.collection('health_status').get();
    const healthBatch = db.batch();
    
    healthSnapshot.docs.forEach(doc => {
      healthBatch.delete(doc.ref);
    });
    
    await healthBatch.commit();
    console.log(`🗑️ Cleared ${healthSnapshot.docs.length} health status records`);

    console.log('\n[SUCCESS] Monitoring service disabled');
    console.log('📝 To re-enable: Set monitoringEnabled: true in monitoring_config/service_status');
    console.log('⚠️  You may need to restart the backend for changes to take effect');

  } catch (error) {
    console.error('[ERROR] Error disabling monitoring:', error);
  }
}

// Run the disable
if (require.main === module) {
  disableMonitoring().catch(console.error);
}

module.exports = disableMonitoring;
