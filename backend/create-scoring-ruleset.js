const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');

// Initialize Firebase Admin SDK
let db = null;
try {
  const serviceAccountPath = path.join(__dirname, 'serviceAccountKey.json');
  if (fs.existsSync(serviceAccountPath)) {
    const serviceAccount = require('./serviceAccountKey.json');
    admin.initializeApp({
      credential: admin.credential.cert(serviceAccount),
      projectId: process.env.FIREBASE_PROJECT_ID || serviceAccount.project_id
    });
    console.log('[SUCCESS] Firebase Admin initialized successfully with service account');
    db = admin.firestore();
  } else {
    console.error('[ERROR] serviceAccountKey.json not found. Please ensure the file exists in the backend directory.');
    process.exit(1);
  }
} catch (error) {
  console.error('[ERROR] Firebase Admin initialization failed:', error);
  process.exit(1);
}

async function createDefaultScoringRuleset() {
  try {
    console.log('🔧 Creating default active scoring ruleset...');
    
    const ScoringRuleset = require('./models/ScoringRuleset');
    
    // Create default ruleset
    const ruleset = new ScoringRuleset({
      rulesetId: 'default_2025_26',
      season: '2025/26',
      isActive: true
    });
    
    // Save to Firestore
    await db
      .collection('scoring_rulesets')
      .doc('default_2025_26')
      .set(ruleset.toFirestore());
    
    console.log('[SUCCESS] Default scoring ruleset created successfully!');
    console.log('[STATUS] Ruleset ID: default_2025_26');
    console.log('[STATUS] Season: 2025/26');
    console.log('[STATUS] Active: true');
    console.log('[STATUS] Config:', JSON.stringify(ruleset.configJson, null, 2));
    
  } catch (error) {
    console.error('[ERROR] Error creating scoring ruleset:', error);
  }
}

if (require.main === module) {
  createDefaultScoringRuleset()
    .then(() => {
      console.log('🎉 Script completed successfully!');
      process.exit(0);
    })
    .catch(error => {
      console.error('💥 Script failed:', error);
      process.exit(1);
    });
}

module.exports = { createDefaultScoringRuleset };
