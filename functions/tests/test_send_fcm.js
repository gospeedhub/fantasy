require("dotenv").config();
const admin = require("firebase-admin");
const { execSync } = require("child_process");
const fs = require("fs");
const path = require("path");

const isProd = process.argv.includes("--prod");

// Set environment for local firestore emulator if not in production mode
if (!isProd) {
  process.env.FIRESTORE_EMULATOR_HOST = "localhost:8080";
  if (admin.apps.length === 0) {
    admin.initializeApp({
      projectId: "gospeed-hub",
    });
  }
} else {
  // Initialize firebase admin SDK for production mode
  if (admin.apps.length === 0) {
    const paths = [
      path.join(__dirname, "../config/service-account.json"),
      path.join(__dirname, "../../backend/serviceAccountKey.json"),
      path.join(__dirname, "../../serviceAccountKey.json")
    ];
    let serviceAccountPath = null;
    for (const p of paths) {
      if (fs.existsSync(p)) {
        serviceAccountPath = p;
        break;
      }
    }

    if (serviceAccountPath) {
      console.log(`[PROD] Initializing using service account key from: ${serviceAccountPath}`);
      admin.initializeApp({
        credential: admin.credential.cert(require(serviceAccountPath))
      });
    } else {
      console.log("[PROD] Initializing using default credentials...");
      admin.initializeApp();
    }
  }
}

const db = admin.firestore();
const FCMService = require("../services/FCMService");
const fcmService = new FCMService(db);

// Parse command line arguments
const args = process.argv.slice(2);
const userId = args.find(arg => !arg.startsWith("--"));

if (!userId) {
  console.log("Usage: node tests/test_send_fcm.js <userId> [--prod]");
  process.exit(1);
}

// Send notification to user by ID
async function runTest() {
  console.log(`[START] Sending test notification to user: ${userId}`);
  
  try {
    // 1. Execute production database logic and increment
    const userDoc = await db.collection("users").doc(userId).get();
    let unreadCount = 1;

    if (!userDoc.exists) {
      const dbEnv = isProd ? "production Firestore" : "local Firestore emulator";
      console.log(`[INFO] User ${userId} not found in ${dbEnv}. Creating document...`);
      await db.collection("users").doc(userId).set({ unreadNotificationCount: unreadCount });
    } else {
      const userData = userDoc.data();
      unreadCount = (userData.unreadNotificationCount || 0) + 1;
      await db.collection("users").doc(userId).update({ unreadNotificationCount: unreadCount });
    }
    console.log(`[SUCCESS] Firestore unread count is now: ${unreadCount}`);

    // 2. Construct dynamic simulator APNs payload
    const payload = {
      "Simulator Target Bundle": "com.ifemwireless.gospeedhub",
      "aps": {
        "alert": {
          "title": "Gameweek Finalized!",
          "body": `Your weekly stats are ready. (Badge: ${unreadCount})`
        },
        "badge": unreadCount,
        "sound": "default"
      }
    };

    const tempFilePath = path.join(__dirname, "temp_simulator_push.json");
    fs.writeFileSync(tempFilePath, JSON.stringify(payload, null, 2));

    // 3. Trigger visual notification on the running Simulator
    console.log("[SIMULATOR] Pushing visual notification to running simulator...");
    execSync(`xcrun simctl push booted com.ifemwireless.gospeedhub "${tempFilePath}"`);
    console.log("[SIMULATOR] Visual notification successfully delivered!");

    // 4. Clean up temporary payload file
    fs.unlinkSync(tempFilePath);

  } catch (error) {
    console.error("[ERROR] Failed to run FCM simulator test:", error);
  }
}

runTest();
