require("dotenv").config();
const express = require("express");
const cors = require("cors");
const admin = require("firebase-admin");
const crypto = require("crypto");
const Joi = require("joi");
const rateLimit = require("express-rate-limit");
const helmet = require("helmet");
const path = require("path");
const fs = require("fs");
const appConfig = require("./config/app_config");

const app = express();

// Import utilities
const { serializeFirestoreData } = require("./utils/serialization");

// Initialize Firebase Admin SDK
let _db = null;
const getDb = () => {
  if (!_db) {
    try {
      if (admin.apps.length === 0) {
        admin.initializeApp();
      }
      _db = admin.firestore();
      console.log("Firebase Admin Firestore initialized lazily");
    } catch (error) {
      console.error("Firebase Admin Firestore lazy initialization failed:", error);
      throw error;
    }
  }
  return _db;
};

// db object proxy
const db = new Proxy({}, {
  get: (target, prop) => {
    const firestore = getDb();
    const value = firestore[prop];
    return typeof value === "function" ? value.bind(firestore) : value;
  },
});

// Security middleware
app.use(helmet());
app.use(cors(appConfig.getCorsConfig()));
app.use(express.json({ limit: "10mb" }));

// API Request Logging Middleware
app.use((req, res, next) => {
  const timestamp = new Date().toISOString();
  const method = req.method;
  const url = req.url;
  const userAgent = req.get("User-Agent") || "Unknown";
  const ip = req.ip || req.connection.remoteAddress || "Unknown";
  const origin = req.get("Origin") || "Unknown";

  // Log API request
  console.log(`\n [${timestamp}] API Request:`);
  console.log(`   Method: ${method}`);
  console.log(`   URL: ${url}`);
  console.log(`   IP: ${ip}`);
  console.log(`   Origin: ${origin}`);
  console.log(`   User-Agent: ${userAgent}`);

  // Log query parameters if present
  if (Object.keys(req.query).length > 0) {
    console.log(`   Query Params: ${JSON.stringify(req.query)}`);
  }

  // Log request body for POST/PUT requests (excluding sensitive data)
  if ((method === "POST" || method === "PUT") && req.body) {
    const sanitizedBody = { ...req.body };
    // Remove sensitive fields from logging
    delete sanitizedBody.password;
    delete sanitizedBody.token;
    delete sanitizedBody.secret;
    console.log(`   Request Body: ${JSON.stringify(sanitizedBody)}`);
  }

  // Log response
  const originalSend = res.send;
  res.send = function (data) {
    const responseTime = new Date().toISOString();
    const statusCode = res.statusCode;

    console.log(` [${responseTime}] API Response:`);
    console.log(`   Status: ${statusCode}`);
    console.log(`   URL: ${url}`);

    // Log response data for debugging (truncated for large responses)
    if (data && typeof data === "string") {
      try {
        const parsedData = JSON.parse(data);
        if (parsedData.data && Array.isArray(parsedData.data)) {
          console.log(`   Response: ${parsedData.data.length} items returned`);
        } else {
          console.log(`   Response: ${JSON.stringify(parsedData).substring(0, 200)}${JSON.stringify(parsedData).length > 200 ? "..." : ""}`);
        }
      } catch (e) {
        console.log(`   Response: ${data.substring(0, 200)}${data.length > 200 ? "..." : ""}`);
      }
    }

    console.log(`   Duration: ${Date.now() - new Date(timestamp).getTime()}ms`);
    console.log(`   ${"=".repeat(50)}\n`);

    originalSend.call(this, data);
  };

  next();
});

// Rate limiting
const limiter = rateLimit({
  windowMs: 1 * 60 * 1000, // 1 minute
  max: 100000, // limit each IP to 100 requests per windowMs
  message: "Too many requests from this IP, please try again later.",
  standardHeaders: true,
  legacyHeaders: false,
});
app.use(limiter);

// Static files server
const imagesPath = path.join(__dirname, "epl_mock_api/images");
console.log(` [STATIC] Images path: ${imagesPath}`);

// Check if images directory exists
if (fs.existsSync(imagesPath)) {
  console.log("[STATIC] Images directory exists");
  console.log(" [STATIC] Available files:", fs.readdirSync(imagesPath));
} else {
  console.log(` [STATIC] Images directory does not exist: ${imagesPath}`);
}

app.use("/static", express.static(imagesPath));
app.use("/api/mock/static", express.static(imagesPath, {
  setHeaders: (res, path) => {
    res.set("Access-Control-Allow-Origin", "*");
    res.set("Access-Control-Allow-Methods", "GET");
    res.set("Access-Control-Allow-Headers", "Content-Type");
  },
}));

// Add a test endpoint for static files
app.get("/test-static/:filename(*)", (req, res) => {
  const filename = req.params.filename;
  const filePath = path.join(imagesPath, filename);
  console.log(` [STATIC] Testing file: ${filePath}`);

  if (fs.existsSync(filePath)) {
    console.log(`[STATIC] File exists: ${filePath}`);
    res.sendFile(filePath);
  } else {
    console.log(` [STATIC] File not found: ${filePath}`);
    res.status(404).json({ error: "File not found", path: filePath });
  }
});

// Dedicated endpoint for serving images from mock data
app.get("/api/mock/images/:type/:filename", (req, res) => {
  const { type, filename } = req.params;
  const filePath = path.join(imagesPath, type, filename);
  console.log(`[IMAGES] Serving image: ${filePath}`);

  if (fs.existsSync(filePath)) {
    console.log(`[IMAGES] Image found: ${filePath}`);
    res.sendFile(filePath);
  } else {
    console.log(` [IMAGES] Image not found: ${filePath}`);
    res.status(404).json({ error: "Image not found", path: filePath });
  }
});

// Fallback endpoint for any static file requests
app.get("/static/*", (req, res) => {
  const requestedPath = req.params[0];
  const filePath = path.join(imagesPath, requestedPath);
  console.log(` [STATIC] Fallback request: ${filePath}`);

  if (fs.existsSync(filePath)) {
    console.log(`[STATIC] File found via fallback: ${filePath}`);
    res.sendFile(filePath);
  } else {
    console.log(` [STATIC] File not found via fallback: ${filePath}`);
    res.status(404).json({ error: "File not found", path: filePath });
  }
});

// Registration rate limiting
const registrationLimiter = rateLimit({
  windowMs: 5 * 60 * 1000, // 5 minutes (reduced from 1 hour)
  max: 20, // limit each IP to 20 registration attempts per 5 minutes (increased from 5 per hour)
  message: "Too many registration attempts, please try again in 5 minutes.",
  skipSuccessfulRequests: true,
});

// Stricter rate limiting for code validation
const validationLimiter = rateLimit({
  windowMs: 5 * 60 * 1000, // 5 minutes
  max: 20, // limit each IP to 20 validation attempts per 5 minutes
  message: "Too many validation attempts, please try again later.",
});

// Health check endpoint (no authentication required)
app.get("/health", (req, res) => {
  console.log(" [HEALTH] Health check requested");
  res.json({
    status: "OK",
    timestamp: new Date().toISOString(),
    environment: process.env.NODE_ENV || "development",
    firebase: db ? "connected" : "disconnected",
  });
});

// Public configuration endpoint
app.get("/config", (req, res) => {
  console.log(" [CONFIG] Public configuration requested");
  res.json({
    success: true,
    data: {
      season: {
        year: appConfig.getCurrentSeasonYear(),
        string: appConfig.getCurrentSeasonString(),
      },
      urls: {
        base: appConfig.getBaseUrl(),
        api: appConfig.getApiBaseUrl(),
        mock: appConfig.getMockApiBaseUrl(),
        images: appConfig.getMockImagesApiUrl(),
        static: appConfig.getStaticFilesUrl(),
      },
      environment: appConfig.nodeEnv,
      timestamp: new Date().toISOString(),
    },
  });
});

// Firebase status endpoint
app.get("/firebase-status", (req, res) => {
  res.json({
    firebase: db ? "connected" : "disconnected",
    timestamp: new Date().toISOString(),
  });
});

// Authentication middleware
const authenticateUser = async (req, res, next) => {
  try {
    const authHeader = req.headers.authorization;
    if (!authHeader || !authHeader.startsWith("Bearer ")) {
      return res.status(401).json({ error: "Unauthorized: No token provided" });
    }

    const token = authHeader.split("Bearer ")[1];
    const decodedToken = await admin.auth().verifyIdToken(token);
    req.user = decodedToken;
    next();
  } catch (error) {
    console.error("Authentication error:", error);
    res.status(401).json({ error: "Unauthorized: Invalid token" });
  }
};

// Test authentication middleware (for testing purposes)
const authenticateUserForTesting = async (req, res, next) => {
  try {
    const authHeader = req.headers.authorization;
    const userIdHeader = req.headers["user-id"];

    // If Bearer token is provided, use Firebase authentication
    if (authHeader && authHeader.startsWith("Bearer ")) {
      const token = authHeader.split("Bearer ")[1];
      const decodedToken = await admin.auth().verifyIdToken(token);
      req.user = decodedToken;
      next();
      return;
    }

    // If user-id header is provided, use it for testing
    if (userIdHeader) {
      req.user = { uid: userIdHeader };
      next();
      return;
    }

    // No authentication provided
    return res.status(401).json({ error: "Unauthorized: No token or user-id provided" });
  } catch (error) {
    console.error("Authentication error:", error);
    res.status(401).json({ error: "Unauthorized: Invalid token" });
  }
};

// Utility functions
const generateInviteCode = () => {
  return crypto.randomBytes(4).toString("hex").toUpperCase();
};

const generateUniqueInviteCode = async () => {
  if (!db) {
    throw new Error("Firebase not initialized");
  }

  let code;
  let isUnique = false;
  let attempts = 0;

  console.log("[INVITE CODE] generateUniqueInviteCode: Starting to generate unique code");

  while (!isUnique && attempts < 10) {
    code = generateInviteCode();
    console.log(`[INVITE CODE] generateUniqueInviteCode: Generated code: ${code} (attempt ${attempts + 1})`);

    const existingCode = await db.collection("inviteCodes").doc(code).get();
    isUnique = !existingCode.exists;

    console.log(`[INVITE CODE] generateUniqueInviteCode: Code ${code} is unique: ${isUnique}`);
    attempts++;
  }

  if (!isUnique) {
    throw new Error("Failed to generate unique invite code");
  }

  console.log(`generateUniqueInviteCode: Successfully generated unique code: ${code}`);
  return code;
};


// Basic route
app.get("/", (req, res) => {
  res.json({ message: "GoSpeed Hub backend System is running " });
});

// REFERRAL SYSTEM ENDPOINTS

// Register user with optional referral code
app.post("/api/auth/register", registrationLimiter, authenticateUser, async (req, res) => {
  try {
    // Check if Firebase is available
    if (!db) {
      return res.status(503).json({
        error: "Service temporarily unavailable. Firebase not initialized.",
      });
    }

    const schema = Joi.object({
      displayName: Joi.string().required().min(2).max(50).trim(),
      referralCode: Joi.string().optional().length(8).uppercase(),
    });

    const { error, value } = schema.validate(req.body);
    if (error) {
      return res.status(400).json({ error: error.details[0].message });
    }

    const { displayName, referralCode } = value;
    const userId = req.user.uid;
    const userEmail = req.user.email;

    // Check if user already exists
    const userDoc = await db.collection("users").doc(userId).get();
    const userExists = userDoc.exists;

    if (userExists) {
      // User exists, check if they have complete referral system data
      const userData = userDoc.data();
      const hasCompleteData = userData.inviteCode &&
        userData.totalPoints !== undefined &&
        userData.totalReferrals !== undefined &&
        userData.referralLevel !== undefined;

      if (hasCompleteData) {
        // User has complete data, no need to re-register
        return res.status(200).json({
          message: "User already registered with complete referral data",
          user: userData,
          inviteCode: userData.inviteCode,
          inviteLink: userData.inviteLink,
        });
      } else {
        // User exists but has incomplete data, update them
        console.log(`Updating existing user ${userId} with complete referral data`);
        if (!userData.inviteCode) {
          userData.inviteCode = await generateUniqueInviteCode();
          userData.inviteLink = `https://gospeed-hub.web.app/invite.html/${userData.inviteCode}`;
        }
        if (userData.totalPoints === undefined) userData.totalPoints = 0;
        if (userData.totalReferrals === undefined) userData.totalReferrals = 0;
        if (userData.referralLevel === undefined) userData.referralLevel = 0;
      }
    } else {
      // User doesn't exist in Firestore, create them
      console.log(`Creating new user ${userId} in referral system`);
    }

    let referredBy = null;
    let referralLevel = 0;

    // Validate referral code if provided
    if (referralCode) {
      const inviteCodeDoc = await db.collection("inviteCodes").doc(referralCode).get();

      if (!inviteCodeDoc.exists || !inviteCodeDoc.data().isActive) {
        return res.status(400).json({ error: "Invalid or inactive referral code" });
      }

      const referrerUserId = inviteCodeDoc.data().userId;

      // Prevent self-referral
      if (referrerUserId === userId) {
        return res.status(400).json({ error: "Cannot refer yourself" });
      }

      // Check if user was already referred by someone else
      const existingReferralQuery = await db.collection("referrals")
        .where("referredUserId", "==", userId)
        .limit(1)
        .get();

      if (!existingReferralQuery.empty) {
        return res.status(400).json({ error: "You have already been referred by someone else" });
      }

      // Check if referrer exists and is active
      const referrerDoc = await db.collection("users").doc(referrerUserId).get();
      if (!referrerDoc.exists) {
        return res.status(400).json({ error: "Referrer account not found" });
      }

      referredBy = referrerUserId;

      // Get referrer's level to determine new user's level
      const referrerLevel = referrerDoc.data().referralLevel || 0;
      referralLevel = Math.min(referrerLevel + 1, 3); // Cap at level 3
    }

    // Generate unique invite code for new user
    let inviteCode; let inviteLink;
    console.log(` DEBUG: referralCode from request: ${referralCode}`);
    console.log(` DEBUG: userExists: ${userExists}`);

    if (userExists) {
      // Check if user already has an invite code
      const existingUserData = userDoc.data();
      console.log(` DEBUG: existingUserData.inviteCode: ${existingUserData.inviteCode}`);

      if (existingUserData.inviteCode) {
        // User already has an invite code, use it
        inviteCode = existingUserData.inviteCode;
        inviteLink = existingUserData.inviteLink;
        console.log(`Using existing invite code: ${inviteCode} for user ${userId}`);
      } else {
        // User doesn't have an invite code, generate a new one
        inviteCode = await generateUniqueInviteCode();
        inviteLink = `https://gospeed-hub.web.app/invite.html/${inviteCode}`;
        console.log(`Generated new invite code: ${inviteCode} for existing user ${userId}`);
      }
    } else {
      // Generate new invite code for new user
      inviteCode = await generateUniqueInviteCode();
      inviteLink = `https://gospeed-hub.web.app/invite.html/${inviteCode}`;
      console.log(`Generated new invite code: ${inviteCode} for new user ${userId}`);
    }

    console.log(` DEBUG: Final inviteCode assigned: ${inviteCode}`);
    console.log(` DEBUG: referralCode used for signup: ${referralCode}`);
    console.log(` DEBUG: Are they the same? ${inviteCode === referralCode}`);

    // Check if user has already received signup bonus
    const hasReceivedSignupBonus = userExists ? (userDoc.data().hasReceivedSignupBonus || false) : false;

    // Calculate points to award
    let pointsToAward = 0;
    let signupBonusAwarded = false;

    // Award 30 points for signup bonus if user hasn't received them yet
    if (!hasReceivedSignupBonus) {
      pointsToAward += 30;
      signupBonusAwarded = true;
    }

    // Create or update user document
    const userData = {
      uid: userId,
      email: userEmail,
      displayName,
      photoURL: req.user.picture || null,
      inviteCode,
      inviteLink,
      // Total points (includes signup bonus)
      totalPoints: userExists ? (userDoc.data().totalPoints || 0) + pointsToAward : pointsToAward,
      totalReferrals: userExists ? (userDoc.data().totalReferrals || 0) : 0,
      referredBy: userExists ? (userDoc.data().referredBy || referredBy) : referredBy,
      referralLevel: userExists ? (userDoc.data().referralLevel || referralLevel) : referralLevel,
      hasReceivedSignupBonus: userExists ? (userDoc.data().hasReceivedSignupBonus || signupBonusAwarded) : signupBonusAwarded,
      signupBonus: userExists ? (userDoc.data().signupBonus || 0) + (signupBonusAwarded ? 30 : 0) : (signupBonusAwarded ? 30 : 0),
      draftBonus: userExists ? (userDoc.data().draftBonus || 0) : 0,
      hasReceivedDraftBonus: userExists ? (userDoc.data().hasReceivedDraftBonus || false) : false,
      // Legacy drafting points fields (deprecated - keeping for compatibility)
      draftingPoints: userExists ? (userDoc.data().draftingPoints || 0) : 0,
      usedDraftingPoints: userExists ? (userDoc.data().usedDraftingPoints || 0) : 0,
      hasReceivedTeamDraftingPoints: userExists ? (userDoc.data().hasReceivedTeamDraftingPoints || false) : false,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    };

    // Add createdAt only for new users
    if (!userExists) {
      userData.createdAt = admin.firestore.FieldValue.serverTimestamp();
    }

    console.log(`Prepared user data for ${userId}:`, {
      uid: userData.uid,
      email: userData.email,
      displayName: userData.displayName,
      inviteCode: userData.inviteCode,
      totalPoints: userData.totalPoints,
      totalReferrals: userData.totalReferrals,
      referredBy: userData.referredBy,
      referralLevel: userData.referralLevel,
    });

    // Use batch write for atomicity
    const batch = db.batch();

    try {
      if (userExists) {
        // Update existing user
        console.log(`Updating user ${userId} with data:`, userData);
        batch.update(db.collection("users").doc(userId), userData);
      } else {
        // Create new user
        console.log(`Creating new user ${userId} with data:`, userData);
        batch.set(db.collection("users").doc(userId), userData);
      }

      // Create or update invite code document
      const inviteCodeDoc = await db.collection("inviteCodes").doc(inviteCode).get();
      if (!inviteCodeDoc.exists) {
        console.log(`Creating invite code document for ${inviteCode}`);
        batch.set(db.collection("inviteCodes").doc(inviteCode), {
          code: inviteCode,
          userId,
          isActive: true,
          usageCount: 0,
          maxUsage: null,
          createdAt: admin.firestore.FieldValue.serverTimestamp(),
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      }

      // Initialize or update referral hierarchy
      const hierarchyDoc = await db.collection("referralHierarchy").doc(userId).get();
      if (!hierarchyDoc.exists) {
        console.log(`Creating referral hierarchy for user ${userId}`);
        batch.set(db.collection("referralHierarchy").doc(userId), {
          userId,
          level1: [],
          level2: [],
          level3: [],
          totalNetwork: 0,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      }

      // If there's a referral, process it and capture unified points updates
      let referralPointsUpdates = [];
      if (referredBy && referralCode) {
        console.log(`Processing referral for user ${userId} with code ${referralCode}`);
        const result = await processReferral(batch, userId, displayName, referredBy, referralCode);
        if (result && result.unifiedUpdates) {
          referralPointsUpdates = result.unifiedUpdates;
        }
      }

      // UserPointsService handle transaction recording internally

      console.log(`Committing batch for user ${userId}`);
      await batch.commit();
      console.log(`Successfully committed batch for user ${userId}`);

      // Phase 2: Unified Points System Updates (Must happen AFTER commit to ensure database consistency)
      const UserPointsService = require("./services/UserPointsService");
      const userPointsService = new UserPointsService();
      const GameweekService = require("./services/GameweekService");
      const gameweekService = new GameweekService();

      // Initialize unified points system for new users
      if (!userExists) {
        try {
          // Initialize user in unified points system
          await userPointsService.initializeUserPoints(userId);

          // Award signup bonus through unified system with gameweek tracking
          if (signupBonusAwarded) {
            // Get current gameweek to track when signup bonus was awarded
            const currentGameweek = await gameweekService.getCurrentGameweek();
            const season = "2025/26";

            // Add the 30 points to gameweek breakdown, but skip adding to the main total points
            // array because it was already captured in the initialization above.
            await userPointsService.updateUserPoints(userId, "signup_bonus", 30, {
              source: "registration",
              referralCode: referralCode || null,
              timestamp: Date.now(),
              gameweek: currentGameweek,
              season: season,
              skipMainTotals: true // Prevent double counting new signups
            });

            // Fast-insert into gameweek and seasonal rankings directly so the UI updates instantly
            const userDisplayName = displayName || `User ${userId.substring(0, 8)}`;
            const teamName = "No Team";

            await userPointsService.insertUserIntoGameweekRanking(userId, 30, userDisplayName, teamName, currentGameweek, season);
            await userPointsService.insertUserIntoSeasonalRanking(userId, 30, userDisplayName, teamName, season);

            console.log(`[UNIFIED] Signup bonus (30 points) captured for ${userId}`);
          }
        } catch (initError) {
          console.error("[ERROR] Failed to initialize unified points for new user:", initError);
        }
      }

      // Apply captured referral points updates for ALL participants (Primary, Secondary, Tertiary)
      if (referralPointsUpdates.length > 0) {
        try {
          const currentGameweek = await gameweekService.getCurrentGameweek();
          const season = "2025/26";

          for (const update of referralPointsUpdates) {
            console.log(`[UNIFIED] Syncing referral points for ${update.userId}: ${update.points} points (${update.source})`);
            await userPointsService.updateUserPoints(update.userId, "referral_points", update.points, {
              ...update.metadata,
              gameweek: currentGameweek,
              season: season,
              skipMainTotals: update.userId === userId // Prevent double counting for the user who was just initialized
            });
          }
        } catch (syncError) {
          console.error("[ERROR] Failed to sync referral points to unified system:", syncError);
        }
      }

      // Skip immediate notification - will be sent by frontend after FCM token registration
      if (signupBonusAwarded) {
        console.log(`📱 Signup bonus awarded to user ${userId} - notification will be sent after FCM token registration`);
      }
    } catch (batchError) {
      console.error(`Batch operation failed for user ${userId}:`, batchError);
      throw new Error(`Failed to save user data: ${batchError.message}`);
    }

    res.status(userExists ? 200 : 201).json({
      message: userExists ? "User updated successfully" : "User registered successfully",
      user: serializeFirestoreData(userData),
      inviteCode,
      inviteLink,
    });
  } catch (error) {
    console.error("Registration error:", error);
    console.error("Error details:", {
      message: error.message,
      stack: error.stack,
      userId: req.user?.uid,
      userEmail: req.user?.email,
    });
    res.status(500).json({ error: "Internal server error during registration" });
  }
});

// Update user display name
app.put("/api/auth/update-display-name", authenticateUser, async (req, res) => {
  try {
    // Check if Firebase is available
    if (!db) {
      return res.status(503).json({
        error: "Service temporarily unavailable. Firebase not initialized.",
      });
    }

    const schema = Joi.object({
      displayName: Joi.string().required().min(2).max(50).trim(),
    });

    const { error, value } = schema.validate(req.body);
    if (error) {
      return res.status(400).json({ error: error.details[0].message });
    }

    const { displayName } = value;
    const userId = req.user.uid;

    // Update user document in Firestore
    await db.collection("users").doc(userId).update({
      displayName: displayName,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    console.log(`[SUCCESS] Updated display name for user ${userId}: ${displayName}`);

    res.json({
      success: true,
      message: "Display name updated successfully",
      displayName: displayName,
    });
  } catch (error) {
    console.error("Error updating display name:", error);
    res.status(500).json({ error: "Failed to update display name" });
  }
});

// Delete user account and all associated data
app.delete("/api/auth/delete-account", authenticateUser, async (req, res) => {
  try {
    // Check if Firebase is available
    if (!db) {
      return res.status(503).json({
        error: "Service temporarily unavailable. Firebase not initialized.",
      });
    }

    const userId = req.user.uid;
    console.log(`[DELETE] Delete account request for user: ${userId}`);

    // Import UserAccountService
    const UserAccountService = require("./services/UserAccountService");
    const userAccountService = new UserAccountService();

    // Delete all user data
    const result = await userAccountService.deleteUserAccount(userId);

    console.log(`Account deletion completed for user: ${userId}`);
    res.status(200).json({
      success: true,
      message: "Account and all associated data deleted successfully",
      deletedCollections: result.deletedCollections,
    });
  } catch (error) {
    console.error("Account deletion error:", error);
    console.error("Error details:", {
      message: error.message,
      stack: error.stack,
      userId: req.user?.uid,
      userEmail: req.user?.email,
    });
    res.status(500).json({
      error: "Failed to delete account. Please try again or contact support.",
      details: error.message,
    });
  }
});

// ==================== WELCOME NOTIFICATION API ENDPOINTS ====================

// Session-level flag to prevent duplicate welcome notifications
const welcomeNotificationInProgress = new Set();

// Send welcome notification (triggered by frontend after FCM token registration)
app.post("/api/notifications/send-welcome", authenticateUser, async (req, res) => {
  try {
    const userId = req.user.uid;
    console.log(`[WELCOME NOTIFICATION] Welcome notification request for user: ${userId}`);

    // Check if welcome notification is already in progress for this user
    if (welcomeNotificationInProgress.has(userId)) {
      console.log(`[WELCOME NOTIFICATION] Welcome notification already in progress for user: ${userId}`);
      return res.status(200).json({
        success: true,
        message: "Welcome notification already in progress",
        inProgress: true,
        userId: userId,
      });
    }

    // Add user to in-progress set
    welcomeNotificationInProgress.add(userId);

    try {
      // Check if user has received signup bonus
      const userDoc = await db.collection("users").doc(userId).get();
      if (!userDoc.exists) {
        welcomeNotificationInProgress.delete(userId);
        return res.status(404).json({ error: "User not found" });
      }

      const userData = userDoc.data();
      const hasReceivedSignupBonus = userData.hasReceivedSignupBonus || false;
      const welcomeNotificationSent = userData.welcomeNotificationSent || false;

      if (!hasReceivedSignupBonus) {
        welcomeNotificationInProgress.delete(userId);
        return res.status(400).json({
          error: "User has not received signup bonus",
          message: "Welcome notification can only be sent for users with signup bonus",
        });
      }

      // Check if welcome notification was already sent
      if (welcomeNotificationSent) {
        console.log(`[WELCOME NOTIFICATION] Welcome notification already sent to user: ${userId}`);
        welcomeNotificationInProgress.delete(userId);
        return res.status(200).json({
          success: true,
          message: "Welcome notification already sent",
          userId: userId,
          alreadySent: true,
        });
      }

      // Send welcome notification
      const FCMService = require("./services/FCMService");
      const fcmService = new FCMService();

      await fcmService.sendNotificationToUserId(
        userId,
        "🎉 Welcome Bonus Earned!",
        "🎁Congratulations! You've earned 30 points for joining GoSpeed Hub!",
        {
          type: "signup_bonus",
          points: "30",
          timestamp: Date.now().toString(),
        },
        3, // maxRetries: 3 attempts
        1000, // retryDelay: 1 second between retries
      );

      // Mark welcome notification as sent to prevent duplicates
      await db.collection("users").doc(userId).update({
        welcomeNotificationSent: true,
        welcomeNotificationSentAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      console.log(`Welcome notification sent to user ${userId} and marked as sent`);

      res.json({
        success: true,
        message: "Welcome notification sent successfully",
        userId: userId,
      });
    } catch (error) {
      console.error("Failed to send welcome notification:", error);
      res.status(500).json({
        error: "Failed to send welcome notification",
        message: error.message,
      });
    } finally {
      // Always remove user from in-progress set
      welcomeNotificationInProgress.delete(userId);
    }
  } catch (error) {
    console.error("Failed to send welcome notification:", error);
    // Remove user from in-progress set on outer catch as well
    welcomeNotificationInProgress.delete(userId);
    res.status(500).json({
      error: "Failed to send welcome notification",
      message: error.message,
    });
  }
});

// Process referral logic
async function processReferral(batch, newUserId, referredUserName, referrerId, referralCode) {
  try {
    if (!db) {
      throw new Error("Firebase not initialized");
    }

    console.log(`Starting referral processing for user ${newUserId} referred by ${referrerId}`);

    const referralId = db.collection("referrals").doc().id;

    // Create referral record
    batch.set(db.collection("referrals").doc(referralId), {
      id: referralId,
      referrerId,
      referredUserId: newUserId,
      inviteCode: referralCode,
      pointsAwarded: 5, // Both users get 5 points
      level: 1,
      status: "completed",
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      completedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    // Update invite code usage
    batch.update(db.collection("inviteCodes").doc(referralCode), {
      usageCount: admin.firestore.FieldValue.increment(1),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    // Award 5 points to the new user for signing up with referral code
    batch.update(db.collection("users").doc(newUserId), {
      totalPoints: admin.firestore.FieldValue.increment(5),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    // Award points and update referral chain for referrers, and return unified updates
    const unifiedUpdates = await awardReferralPoints(batch, newUserId, referredUserName, referrerId, referralId);

    // Add the new user's signup bonus to the unified updates list
    unifiedUpdates.push({
      userId: newUserId,
      points: 5,
      source: "referral_signup",
      metadata: {
        source: "referral_signup",
        referralId,
        referrerId,
        description: "Referral signup bonus",
      },
    });

    console.log(`Successfully processed referral batch entries for user ${newUserId}`);
    return { referralId, unifiedUpdates };
  } catch (error) {
    console.error(`Error processing referral for user ${newUserId}:`, error);
    throw error;
  }
}

// Award referral points to referrer and upstream levels
async function awardReferralPoints(batch, newUserId, referredUserName, referrerId, referralId) {
  if (!db) {
    throw new Error("Firebase not initialized");
  }

  const unifiedUpdates = [];

  try {
    // Get referrer's current level
    const referrerDoc = await db.collection("users").doc(referrerId).get();
    if (!referrerDoc.exists) return unifiedUpdates;

    const referrerData = referrerDoc.data();
    const referrerLevel = referrerData.referralLevel || 0;

    // Award points based on referrer's level
    let pointsToAward = 0;
    switch (referrerLevel) {
      case 0: // Direct referral
        pointsToAward = 5;
        break;
      case 1: // Level 1 referral
        pointsToAward = 3;
        break;
      case 2: // Level 2 referral
        pointsToAward = 1;
        break;
      default:
        pointsToAward = 0;
    }

    if (pointsToAward > 0) {
      // Update referrer's points
      batch.update(db.collection("users").doc(referrerId), {
        totalPoints: admin.firestore.FieldValue.increment(pointsToAward),
        totalReferrals: admin.firestore.FieldValue.increment(1),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      // Create points transaction for referrer
      const referrerTransactionId = db.collection("pointsTransactions").doc().id;
      batch.set(db.collection("pointsTransactions").doc(referrerTransactionId), {
        id: referrerTransactionId,
        userId: referrerId,
        type: `level${referrerLevel + 1}_bonus`,
        points: pointsToAward,
        referralId,
        description: `Level ${referrerLevel + 1} referral bonus`,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      // Capture update for unified system
      unifiedUpdates.push({
        userId: referrerId,
        points: pointsToAward,
        source: "referral_bonus",
        metadata: {
          source: "referral_bonus",
          referralId,
          referredUserId: newUserId,
          description: `Referral bonus (Level ${referrerLevel + 1})`,
        },
      });

      // Update referral hierarchy
      const hierarchyRef = db.collection("referralHierarchy").doc(referrerId);
      const hierarchyDoc = await hierarchyRef.get();

      if (hierarchyDoc.exists) {
        batch.update(hierarchyRef, {
          [`level${referrerLevel + 1}`]: admin.firestore.FieldValue.arrayUnion(newUserId),
          [`userNames.${newUserId}`]: referredUserName,
          totalNetwork: admin.firestore.FieldValue.increment(1),
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      }
    }

    // If referrer was referred by someone else, award points to their referrer (up to level 3)
    if (referrerData.referredBy && referrerLevel < 2) {
      const upstreamReferrerId = referrerData.referredBy;
      const upstreamReferrerDoc = await db.collection("users").doc(upstreamReferrerId).get();

      if (upstreamReferrerDoc.exists) {
        const upstreamReferrerData = upstreamReferrerDoc.data();
        const upstreamLevel = upstreamReferrerData.referralLevel || 0;

        if (upstreamLevel < 2) {
          let upstreamPoints = 0;
          switch (upstreamLevel) {
            case 0: // Level 2 referral
              upstreamPoints = 3;
              break;
            case 1: // Level 3 referral
              upstreamPoints = 1;
              break;
          }

          if (upstreamPoints > 0) {
            // Update upstream referrer's points
            batch.update(db.collection("users").doc(upstreamReferrerId), {
              totalPoints: admin.firestore.FieldValue.increment(upstreamPoints),
              updatedAt: admin.firestore.FieldValue.serverTimestamp(),
            });

            // Create points transaction for upstream referrer
            const upstreamTransactionId = db.collection("pointsTransactions").doc().id;
            batch.set(db.collection("pointsTransactions").doc(upstreamTransactionId), {
              id: upstreamTransactionId,
              userId: upstreamReferrerId,
              type: `level${upstreamLevel + 2}_bonus`,
              points: upstreamPoints,
              referralId,
              description: `Level ${upstreamLevel + 2} referral bonus`,
              createdAt: admin.firestore.FieldValue.serverTimestamp(),
            });

            // Capture update for unified system (Multi-level sync)
            unifiedUpdates.push({
              userId: upstreamReferrerId,
              points: upstreamPoints,
              source: "referral_bonus",
              metadata: {
                source: "referral_bonus",
                referralId,
                referredUserId: newUserId,
                description: `Referral bonus (Level ${upstreamLevel + 2})`,
              },
            });

            // Update upstream referrer's hierarchy
            const upstreamHierarchyRef = db.collection("referralHierarchy").doc(upstreamReferrerId);
            const upstreamHierarchyDoc = await upstreamHierarchyRef.get();

            if (upstreamHierarchyDoc.exists) {
              const upstreamLevelKey = `level${upstreamLevel + 2}`;
              batch.update(upstreamHierarchyRef, {
                [upstreamLevelKey]: admin.firestore.FieldValue.arrayUnion(newUserId),
                [`userNames.${newUserId}`]: referredUserName,
                totalNetwork: admin.firestore.FieldValue.increment(1),
                updatedAt: admin.firestore.FieldValue.serverTimestamp(),
              });
            }
          }
        }
      }
    }
    return unifiedUpdates;
  } catch (error) {
    console.error("Error awarding referral points:", error);
    throw error;
  }
}

// Get user's referral statistics
app.get("/api/referral/stats/:userId", authenticateUser, async (req, res) => {
  try {
    // Check if Firebase is available
    if (!db) {
      return res.status(503).json({
        error: "Service temporarily unavailable. Firebase not initialized.",
      });
    }

    const { userId } = req.params;

    // Verify user can access this data (themselves only)
    if (req.user.uid !== userId) {
      return res.status(403).json({ error: "Access denied" });
    }

    let [userDoc, hierarchyDoc, referralsSnapshot, transactionsSnapshot] = await Promise.all([
      db.collection("users").doc(userId).get(),
      db.collection("referralHierarchy").doc(userId).get(),
      db.collection("referrals").where("referrerId", "==", userId).get(),
      db.collection("pointsTransactions").where("userId", "==", userId).orderBy("createdAt", "desc").limit(10).get(),
    ]);

    // Auto-register if user not found or missing invite code
    let userData = userDoc.exists ? userDoc.data() : null;
    if (!userDoc.exists || !userData?.inviteCode) {
      console.log(`[REFERRAL STATS] User ${userId} not in referral system, triggering registration...`);

      // Make internal request to register endpoint
      const http = require("http");
      const registerResult = await new Promise((resolve, reject) => {
        const postData = JSON.stringify({
          displayName: req.user.name || req.user.email?.split("@")[0] || "User",
        });

        const options = {
          hostname: "localhost",
          port: process.env.PORT || 5001,
          path: "/api/auth/register",
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "Authorization": req.headers.authorization,
            "Content-Length": Buffer.byteLength(postData),
          },
        };

        const registerReq = http.request(options, (registerRes) => {
          let data = "";
          registerRes.on("data", (chunk) => data += chunk);
          registerRes.on("end", () => {
            try {
              resolve({ status: registerRes.statusCode, data: JSON.parse(data) });
            } catch (e) {
              resolve({ status: registerRes.statusCode, data: {} });
            }
          });
        });

        registerReq.on("error", reject);
        registerReq.write(postData);
        registerReq.end();
      });

      if (registerResult.status >= 400 && registerResult.status !== 200) {
        console.error("[REFERRAL STATS] Registration failed:", registerResult.data);
        return res.status(500).json({ error: "Failed to auto-register user" });
      }

      console.log(`[REFERRAL STATS] User ${userId} registered successfully`);

      // Refresh data after registration
      const [newUserDoc, newHierarchyDoc] = await Promise.all([
        db.collection("users").doc(userId).get(),
        db.collection("referralHierarchy").doc(userId).get(),
      ]);
      userDoc = newUserDoc;
      hierarchyDoc = newHierarchyDoc;
      userData = userDoc.data();
    }

    const hierarchyData = hierarchyDoc.exists ? hierarchyDoc.data() : null;

    const referrals = referralsSnapshot.docs.map((doc) => doc.data());
    const transactions = transactionsSnapshot.docs.map((doc) => doc.data());

    const stats = {
      totalPoints: userData.totalPoints || 0,
      totalReferrals: userData.totalReferrals || 0,
      inviteCode: userData.inviteCode,
      inviteLink: userData.inviteLink,
      referralLevel: userData.referralLevel || 0,
      hasReceivedSignupBonus: userData.hasReceivedSignupBonus || false,
      signupBonus: userData.signupBonus || 0,
      draftBonus: userData.draftBonus || 0,
      hasReceivedDraftBonus: userData.hasReceivedDraftBonus || false,
      // Legacy field for compatibility
      hasReceivedTeamDraftingPoints: userData.hasReceivedTeamDraftingPoints || false,
      network: {
        level1: hierarchyData?.level1 || [],
        level2: hierarchyData?.level2 || [],
        level3: hierarchyData?.level3 || [],
        total: hierarchyData?.totalNetwork || 0,
      },
      recentReferrals: serializeFirestoreData(referrals.slice(0, 5)),
      recentTransactions: serializeFirestoreData(transactions),
      // Serialize user data to handle timestamp fields
      userData: serializeFirestoreData(userData),
    };

    res.json(stats);
  } catch (error) {
    console.error("Get referral stats error:", error);
    res.status(500).json({ error: "Internal server error" });
  }
});

// Get user's referral network/hierarchy
app.get("/api/referral/hierarchy/:userId", authenticateUser, async (req, res) => {
  try {
    // Check if Firebase is available
    if (!db) {
      return res.status(503).json({
        error: "Service temporarily unavailable. Firebase not initialized.",
      });
    }

    const { userId } = req.params;

    // Verify user can access this data
    if (req.user.uid !== userId) {
      return res.status(403).json({ error: "Access denied" });
    }

    const hierarchyDoc = await db.collection("referralHierarchy").doc(userId).get();

    if (!hierarchyDoc.exists) {
      return res.status(404).json({ error: "Hierarchy not found" });
    }

    const hierarchy = hierarchyDoc.data();

    // Get user details for each level
    const getUserDetails = async (userIds) => {
      if (!userIds || userIds.length === 0) return [];

      const userPromises = userIds.map((id) => db.collection("users").doc(id).get());
      const userDocs = await Promise.all(userPromises);

      return userDocs
        .filter((doc) => doc.exists)
        .map((doc) => {
          const data = doc.data();
          return {
            uid: data.uid,
            displayName: data.displayName,
            email: data.email,
            photoURL: data.photoURL,
            joinedAt: data.createdAt,
          };
        });
    };

    const [level1Users, level2Users, level3Users] = await Promise.all([
      getUserDetails(hierarchy.level1),
      getUserDetails(hierarchy.level2),
      getUserDetails(hierarchy.level3),
    ]);

    res.json({
      totalNetwork: hierarchy.totalNetwork,
      levels: {
        level1: serializeFirestoreData(level1Users),
        level2: serializeFirestoreData(level2Users),
        level3: serializeFirestoreData(level3Users),
      },
      updatedAt: hierarchy.updatedAt ? serializeFirestoreData(hierarchy.updatedAt) : null,
    });
  } catch (error) {
    console.error("Get referral hierarchy error:", error);
    res.status(500).json({ error: "Internal server error" });
  }
});

// Validate invite code (PUBLIC - no authentication required)
app.post("/api/referral/validate-code-public", validationLimiter, async (req, res) => {
  try {
    // Check if Firebase is available
    if (!db) {
      return res.status(503).json({
        error: "Service temporarily unavailable. Firebase not initialized.",
      });
    }

    const schema = Joi.object({
      code: Joi.string().required().length(8),
    });

    const { error, value } = schema.validate(req.body);
    if (error) {
      return res.status(400).json({ error: error.details[0].message });
    }

    const { code } = value;
    const inviteCodeDoc = await db.collection("inviteCodes").doc(code).get();

    if (!inviteCodeDoc.exists) {
      return res.status(404).json({
        valid: false,
        error: "Invite code not found",
      });
    }

    const codeData = inviteCodeDoc.data();

    if (!codeData.isActive) {
      return res.status(400).json({
        valid: false,
        error: "Invite code is inactive",
      });
    }

    // Get referrer details
    const referrerDoc = await db.collection("users").doc(codeData.userId).get();
    const referrerData = referrerDoc.exists ? referrerDoc.data() : null;

    res.json({
      valid: true,
      code: codeData.code,
      referrer: referrerData ? serializeFirestoreData({
        displayName: referrerData.displayName,
        photoURL: referrerData.photoURL,
      }) : null,
      usageCount: codeData.usageCount,
    });
  } catch (error) {
    console.error("Validate invite code error:", error);
    res.status(500).json({ error: "Internal server error" });
  }
});

// Validate invite code (AUTHENTICATED - for additional security)
app.post("/api/referral/validate-code", validationLimiter, authenticateUser, async (req, res) => {
  try {
    // Check if Firebase is available
    if (!db) {
      return res.status(503).json({
        error: "Service temporarily unavailable. Firebase not initialized.",
      });
    }

    const schema = Joi.object({
      code: Joi.string().required().length(8),
    });

    const { error, value } = schema.validate(req.body);
    if (error) {
      return res.status(400).json({ error: error.details[0].message });
    }

    const { code } = value;
    const inviteCodeDoc = await db.collection("inviteCodes").doc(code).get();

    if (!inviteCodeDoc.exists) {
      return res.status(404).json({
        valid: false,
        error: "Invite code not found",
      });
    }

    const codeData = inviteCodeDoc.data();

    if (!codeData.isActive) {
      return res.status(400).json({
        valid: false,
        error: "Invite code is inactive",
      });
    }

    // Prevent self-referral (only possible with authenticated endpoint)
    if (codeData.userId === req.user.uid) {
      return res.status(400).json({
        valid: false,
        error: "Cannot use your own invite code",
      });
    }

    // Get referrer details
    const referrerDoc = await db.collection("users").doc(codeData.userId).get();
    const referrerData = referrerDoc.exists ? referrerDoc.data() : null;

    res.json({
      valid: true,
      code: codeData.code,
      referrer: referrerData ? serializeFirestoreData({
        displayName: referrerData.displayName,
        photoURL: referrerData.photoURL,
      }) : null,
      usageCount: codeData.usageCount,
    });
  } catch (error) {
    console.error("Validate invite code error:", error);
    res.status(500).json({ error: "Internal server error" });
  }
});

// Recalculate user points from sources (Data recovery)
app.post("/api/points/recalculate/:userId", authenticateUser, async (req, res) => {
  try {
    if (!db) {
      return res.status(503).json({
        error: "Service temporarily unavailable. Firebase not initialized.",
      });
    }

    const { userId } = req.params;

    // Verify user can access this data (Self)
    if (req.user.uid !== userId) {
      return res.status(403).json({ error: "Access denied" });
    }

    const UserPointsService = require("./services/UserPointsService");
    const userPointsService = new UserPointsService();

    // Force re-initialization from sources (this uses the improved getReferralPoints)
    console.log(`[DATA RECOVERY] Recalculating all points sources for user ${userId}`);
    await userPointsService.initializeUserPoints(userId);

    res.status(200).json({
      message: "User points recalculated successfully",
      timestamp: Date.now()
    });
  } catch (error) {
    console.error("Recalculate points error:", error);
    res.status(500).json({ error: "Internal server error during points recalculation" });
  }
});

// Get user's points transaction history
app.get("/api/points/transactions/:userId", authenticateUser, async (req, res) => {
  try {
    // Check if Firebase is available
    if (!db) {
      return res.status(503).json({
        error: "Service temporarily unavailable. Firebase not initialized.",
      });
    }

    const { userId } = req.params;
    const { limit = 20, offset = 0 } = req.query;

    // Verify user can access this data
    if (req.user.uid !== userId) {
      return res.status(403).json({ error: "Access denied" });
    }

    const transactionsSnapshot = await db.collection("pointsTransactions")
      .where("userId", "==", userId)
      .orderBy("createdAt", "desc")
      .limit(parseInt(limit))
      .offset(parseInt(offset))
      .get();

    const transactions = transactionsSnapshot.docs.map((doc) => doc.data());

    res.json({
      transactions: serializeFirestoreData(transactions),
      hasMore: transactions.length === parseInt(limit),
    });
  } catch (error) {
    console.error("Get points transactions error:", error);
    res.status(500).json({ error: "Internal server error" });
  }
});

// Helper for lazy-loading route modules to prevent side effects during deployment analysis
const lazyRoute = (modulePath) => (req, res, next) => {
  const router = require(modulePath);
  return router(req, res, next);
};

// League API endpoints removed

// Scoring API endpoints
app.use("/api/scoring", lazyRoute("./routes/scoring"));

// Prediction API endpoints

// Optional auth middleware - allows requests with or without auth
const optionalAuth = async (req, res, next) => {
  try {
    const authHeader = req.headers.authorization;
    const userIdHeader = req.headers["user-id"];

    // If Bearer token is provided, verify it
    if (authHeader && authHeader.startsWith("Bearer ")) {
      try {
        const token = authHeader.split("Bearer ")[1];
        const decodedToken = await admin.auth().verifyIdToken(token);
        req.user = decodedToken;
      } catch (error) {
        // Token invalid, but continue without auth
        console.log("[INFO] Optional auth: Invalid token, continuing without auth");
      }
    }

    // If user-id header is provided, use it
    if (userIdHeader) {
      req.user = { uid: userIdHeader };
    }

    // Always continue, even without auth
    next();
  } catch (error) {
    // Continue without auth on any error
    console.log("[INFO] Optional auth: Error, continuing without auth:", error.message);
    next();
  }
};

app.use("/api/predictions", optionalAuth, lazyRoute("./routes/predictions"));

// Weekly Performance API endpoints
app.use("/api/weekly", lazyRoute("./routes/weekly"));

// User Points API endpoints
app.use("/api/user-points", lazyRoute("./routes/user-points"));

// Team Scores API endpoints
app.use("/api/team-scores", lazyRoute("./routes/teamScores"));

// Automation API endpoints
app.use("/api/automation", lazyRoute("./routes/automation"));

// Automation Test API endpoints (NO AUTH REQUIRED)
app.use("/api/automation-test", lazyRoute("./routes/automation-test"));

// API-Football integration endpoints (NO AUTH REQUIRED)
app.use("/api/api-football", lazyRoute("./routes/api-football"));

// Admin UserPoints API endpoints (ADMIN AUTH REQUIRED)
app.use("/api/admin/user-points", lazyRoute("./routes/admin-user-points"));

app.use("/api/admin/analytics", lazyRoute("./routes/admin-analytics"));

app.use("/api/admin/awards", lazyRoute("./routes/admin-awards"));
app.use("/api/awards", lazyRoute("./routes/admin-awards")); // Public endpoint for user-facing screen

// Admin Logs API endpoints (ADMIN AUTH REQUIRED)
app.use("/api/admin/logs", lazyRoute("./routes/admin-logs"));

// Admin Server API endpoints (ADMIN AUTH REQUIRED)
app.use("/api/admin/server", lazyRoute("./routes/admin-server"));

// Admin Cron Jobs API endpoints (ADMIN AUTH REQUIRED)
app.use("/api/admin/cron-jobs", lazyRoute("./routes/admin-cron-jobs"));

// Admin API Football API endpoints (ADMIN AUTH REQUIRED)
app.use("/api/admin/api-football", lazyRoute("./routes/admin-api-football"));

// Admin Users Routes
app.use("/api/admin/users", lazyRoute("./routes/admin-users"));

// Admin Winners Routes
app.use("/api/admin/winners", lazyRoute("./routes/admin-winners"));

// Intelligent automation features are now integrated into the existing automation routes

// Services - Lazy Initialization to prevent side effects during deployment analysis
let automationService = null;
let premierLeagueService = null;

const getAutomationService = () => {
  if (!automationService) {
    const AutomationService = require("./services/AutomationService");
    automationService = new AutomationService();
  }
  return automationService;
};

const getPremierLeagueService = () => {
  if (!premierLeagueService) {
    const PremierLeagueService = require("./services/PremierLeagueService");
    premierLeagueService = new PremierLeagueService();
  }
  return premierLeagueService;
};

// Start automation services
// CRITICAL: We only start background services (listeners/schedulers) if NOT in a Cloud Functions environment.
// During 'firebase deploy', the CLI loads this file to analyze functions, which can trigger side effects.
// We check for common Cloud Functions environment variables to detect this.
const isCloudFunction = process.env.FUNCTIONS_EMULATOR ||
  process.env.K_SERVICE ||
  process.env.FUNCTION_NAME ||
  process.env.GOOGLE_CLOUD_PROJECT ||
  process.env.FIREBASE_CONFIG;

if (!isCloudFunction && process.env.NODE_ENV !== "test") {
  try {
    // Force initialization of Firebase app before creating services
    getDb();

    const automationSvc = getAutomationService();
    automationSvc.start();
    console.log("[AUTOMATION SERVICE] Automation services started");
  } catch (error) {
    console.error("[AUTOMATION SERVICE ERROR] Failed to start automation services:", error.message);
  }
} else {
  console.log("[AUTOMATION SERVICE] Skipping automation service start in Cloud Functions environment or analysis mode");
}

// CRITICAL FIX: UserPoints synchronization is now handled by DataChangeListenerService
// The existing DataChangeListenerService has been enhanced with UserPoints triggers

// Premier League API endpoints initialization happens lazily in request handlers

// Get all Premier League teams
app.get("/api/premier-league/teams", async (req, res) => {
  try {
    console.log("[PREMIER LEAGUE] Fetching all teams...");
    const premierLeagueSvc = getPremierLeagueService();
    const teams = await premierLeagueSvc.getAllTeams();
    console.log(`[PREMIER LEAGUE] Successfully fetched ${teams.length} teams`);
    res.json({ success: true, data: teams });
  } catch (error) {
    console.error(" [PREMIER LEAGUE] Error fetching teams:", error);
    res.status(500).json({ error: "Failed to fetch teams" });
  }
});

// Get team by ID
app.get("/api/premier-league/teams/:teamId", async (req, res) => {
  try {
    const { teamId } = req.params;
    console.log(`[PREMIER LEAGUE] Fetching team with ID: ${teamId}`);
    const premierLeagueSvc = getPremierLeagueService();
    const team = await premierLeagueSvc.getTeamById(teamId);
    console.log(`[PREMIER LEAGUE] Successfully fetched team: ${team?.name || "Unknown"}`);
    res.json({ success: true, data: team });
  } catch (error) {
    console.error(` [PREMIER LEAGUE] Error fetching team ${teamId}:`, error);
    res.status(404).json({ error: "Team not found" });
  }
});

// Get team players
app.get("/api/premier-league/teams/:teamId/players", async (req, res) => {
  try {
    const { teamId } = req.params;
    console.log(`[PREMIER LEAGUE] Fetching players for team ID: ${teamId}`);
    const premierLeagueSvc = getPremierLeagueService();
    const players = await premierLeagueSvc.getTeamPlayers(teamId);
    console.log(`[PREMIER LEAGUE] Successfully fetched ${players.length} players for team ${teamId}`);
    res.json({ success: true, data: players });
  } catch (error) {
    console.error(` [PREMIER LEAGUE] Error fetching players for team ${teamId}:`, error);
    res.status(500).json({ error: "Failed to fetch team players" });
  }
});

// Alias for players with query params (backward compatibility with some Flutter versions)
app.get("/api/premier-league/players", async (req, res) => {
  try {
    const { teamId } = req.query;
    const premierLeagueSvc = getPremierLeagueService();

    let players;
    if (teamId) {
      console.log(`[PREMIER LEAGUE] Fetching players for team ID (query): ${teamId}`);
      players = await premierLeagueSvc.getTeamPlayers(teamId);
    } else {
      console.log("[PREMIER LEAGUE] Fetching all players via query endpoint");
      players = await premierLeagueSvc.getAllPlayers(req.query);
    }

    res.json({ success: true, data: players, response: players });
  } catch (error) {
    console.error(" [PREMIER LEAGUE] Error fetching players:", error);
    res.status(500).json({ error: "Failed to fetch players" });
  }
});

// Get team statistics
app.get("/api/premier-league/teams/:teamId/stats", async (req, res) => {
  try {
    const { teamId } = req.params;
    console.log(`[PREMIER LEAGUE] Fetching stats for team ID: ${teamId}`);
    const premierLeagueSvc = getPremierLeagueService();
    const stats = await premierLeagueSvc.getTeamStats(teamId);
    console.log(`[PREMIER LEAGUE] Successfully fetched stats for team ${teamId}`);
    res.json({ success: true, data: stats });
  } catch (error) {
    console.error(` [PREMIER LEAGUE] Error fetching stats for team ${teamId}:`, error);
    res.status(500).json({ error: "Failed to fetch team stats" });
  }
});

// Get league table
app.get("/api/premier-league/table", async (req, res) => {
  try {
    const premierLeagueSvc = getPremierLeagueService();
    const table = await premierLeagueSvc.getLeagueTable();
    res.json({ success: true, data: table });
  } catch (error) {
    console.error("Error fetching league table:", error);
    res.status(500).json({ error: "Failed to fetch league table" });
  }
});

// Get fixtures
app.get("/api/premier-league/fixtures", async (req, res) => {
  try {
    const fixtures = await premierLeagueService.getFixtures();
    res.json({ success: true, data: fixtures });
  } catch (error) {
    console.error("Error fetching fixtures:", error);
    res.status(500).json({ error: "Failed to fetch fixtures" });
  }
});

// Get formations
app.get("/api/premier-league/formations", async (req, res) => {
  try {
    const formations = await premierLeagueService.getFormations();
    res.json({ success: true, data: formations });
  } catch (error) {
    console.error("Error fetching formations:", error);
    res.status(500).json({ error: "Failed to fetch formations" });
  }
});

// NEW: Batch fetch players with statistics
app.get("/api/premier-league/players-batch", async (req, res) => {
  try {
    const idsString = req.query.ids;
    if (!idsString) {
      return res.status(400).json({ success: false, error: "Ids query parameter is required" });
    }

    const playerIds = idsString.split(",").filter((id) => id.trim() !== "");
    console.log(`[BATCH] Batch fetching details and stats for ${playerIds.length} players...`);

    const premierLeagueSvc = getPremierLeagueService();

    // Use the optimized batch methods in PremierLeagueService
    const players = await premierLeagueSvc.getPlayersBatch(playerIds);
    const statsMap = await premierLeagueSvc.getPlayersStatisticsBatch(playerIds);

    // Combine basic info and stats
    const enrichedPlayers = players.map((player) => ({
      ...player,
      stats: statsMap.get(player.id.toString()) || {},
    }));

    console.log(`[SUCCESS] Batch fetch completed for ${enrichedPlayers.length} players`);
    res.json({ success: true, data: enrichedPlayers });
  } catch (error) {
    console.error("[ERROR] Error in players-batch endpoint:", error);
    res.status(500).json({ success: false, error: "Internal server error" });
  }
});

// Get player details with statistics
app.get("/api/premier-league/players/:playerId/stats", async (req, res) => {
  try {
    const { playerId } = req.params;
    const stats = await premierLeagueService.getPlayerStats(playerId);
    res.json({ success: true, data: stats });
  } catch (error) {
    console.error("Error fetching player stats:", error);
    res.status(500).json({ error: "Failed to fetch player stats" });
  }
});

// Get player details with statistics (with API-Football fallback)
app.get("/api/premier-league/players/:playerId", async (req, res) => {
  const { playerId } = req.params;
  const { teamName } = req.query; // Get team name from query parameters
  try {
    console.log(`[PREMIER LEAGUE] Fetching player details for ID: ${playerId}${teamName ? ` (Team: ${teamName})` : ""}`);
    const playerDetails = await premierLeagueService.getPlayerDetails(playerId, teamName);

    // Check if the response contains an error
    if (playerDetails.error) {
      console.log(`[PREMIER LEAGUE] Player ${playerId} not found: ${playerDetails.error}`);
      res.status(404).json({
        success: false,
        error: playerDetails.error,
        data: playerDetails, // Still return the structured data for debugging
      });
    } else {
      console.log(`[PREMIER LEAGUE] Successfully fetched player details for ${playerId}: ${playerDetails.name}`);
      res.json({ success: true, data: playerDetails });
    }
  } catch (error) {
    console.error(`[PREMIER LEAGUE] Error fetching player details for ${playerId}:`, error);
    res.status(500).json({
      success: false,
      error: `Server error while fetching player ${playerId}: ${error.message}`,
    });
  }
});

// Get team players with API-Football fallback (bulk operation)
app.get("/api/premier-league/teams/:teamId/players-bulk", async (req, res) => {
  try {
    const { teamId } = req.params;
    console.log(`[PREMIER LEAGUE] Fetching bulk players for team ID: ${teamId}`);
    const players = await premierLeagueService.fetchTeamPlayersFromApiFootball(teamId);
    console.log(`[PREMIER LEAGUE] Successfully fetched ${players.length} players for team ${teamId}`);
    res.json({
      success: true,
      data: players,
      source: "api-football",
      cached: true,
    });
  } catch (error) {
    console.error(`[PREMIER LEAGUE] Error fetching bulk players for team ${req.params.teamId}:`, error);
    res.status(500).json({ error: "Failed to fetch team players from API-Football" });
  }
});

// Get API-Football usage statistics
app.get("/api/premier-league/api-usage", async (req, res) => {
  try {
    const usageStats = premierLeagueService.apiFootballService.getUsageStats();
    res.json({
      success: true,
      data: usageStats,
    });
  } catch (error) {
    console.error("[PREMIER LEAGUE] Error fetching API usage stats:", error);
    res.status(500).json({ error: "Failed to fetch API usage statistics" });
  }
});

// Generate new invite code (if user lost theirs)
app.post("/api/referral/generate-code", authenticateUser, async (req, res) => {
  try {
    // Check if Firebase is available
    if (!db) {
      return res.status(503).json({
        error: "Service temporarily unavailable. Firebase not initialized.",
      });
    }

    const userId = req.user.uid;

    // Check if user already has an active code
    const userDoc = await db.collection("users").doc(userId).get();
    if (!userDoc.exists) {
      return res.status(404).json({ error: "User not found" });
    }

    const userData = userDoc.data();
    const currentCode = userData.inviteCode;

    // Deactivate old code if it exists
    if (currentCode) {
      await db.collection("inviteCodes").doc(currentCode).update({
        isActive: false,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
    }

    // Generate new code
    const newInviteCode = await generateUniqueInviteCode();
    const newInviteLink = `https://gospeed-hub.web.app/invite.html/${newInviteCode}`;

    const batch = db.batch();

    // Update user with new code
    batch.update(db.collection("users").doc(userId), {
      inviteCode: newInviteCode,
      inviteLink: newInviteLink,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    // Create new invite code document
    batch.set(db.collection("inviteCodes").doc(newInviteCode), {
      code: newInviteCode,
      userId,
      isActive: true,
      usageCount: 0,
      maxUsage: null,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    await batch.commit();

    res.json({
      message: "New invite code generated successfully",
      inviteCode: newInviteCode,
      inviteLink: newInviteLink,
    });
  } catch (error) {
    console.error("Generate invite code error:", error);
    res.status(500).json({ error: "Internal server error" });
  }
});

// Services - Lazy Initialization
let mockDataService = null;
let userTeamService = null;
let fcmService = null;

const getMockDataService = () => {
  if (!mockDataService) {
    const MockDataService = require("./services/MockDataService");
    mockDataService = new MockDataService();
  }
  return mockDataService;
};

const getUserTeamService = () => {
  if (!userTeamService) {
    const UserTeamService = require("./services/UserTeamService");
    userTeamService = new UserTeamService();
  }
  return userTeamService;
};

const getFcmService = () => {
  if (!fcmService) {
    const FCMService = require("./services/FCMService");
    fcmService = new FCMService();
  }
  return fcmService;
};

// MOCK DATA ENDPOINTS (using real backend with mock data)

// Mock data health check
app.get("/api/mock/health", async (req, res) => {
  try {
    const health = await mockDataService.healthCheck();
    res.json(health);
  } catch (error) {
    res.status(500).json({ error: "Mock data service health check failed" });
  }
});

// Players endpoints
app.get("/api/mock/players", async (req, res) => {
  try {
    const { teamId, position, q } = req.query;
    console.log("[MOCK DATA] Fetching players with filters:", { teamId, position, q });

    const filters = {};
    if (teamId) filters.teamId = teamId;
    if (position) filters.position = position;
    if (q) filters.q = q;

    const mockDataSvc = getMockDataService();
    const players = await mockDataSvc.getPlayers(filters);
    console.log(`[MOCK DATA] Successfully fetched ${players.length} players`);
    res.json(players);
  } catch (error) {
    console.error(" [MOCK DATA] Error fetching players:", error);
    res.status(500).json({ error: "Failed to fetch players" });
  }
});

app.get("/api/mock/players/:id", async (req, res) => {
  try {
    const mockDataSvc = getMockDataService();
    const player = await mockDataSvc.getPlayer(req.params.id);
    if (!player) {
      return res.status(404).json({ error: "Player not found" });
    }
    res.json(player);
  } catch (error) {
    res.status(500).json({ error: "Failed to fetch player" });
  }
});

app.get("/api/mock/players/:id/statistics", async (req, res) => {
  try {
    const stats = await mockDataService.getPlayerStatistics(req.params.id);
    if (!stats) {
      return res.status(404).json({ error: "Player statistics not found" });
    }
    res.json(stats);
  } catch (error) {
    res.status(500).json({ error: "Failed to fetch player statistics" });
  }
});

// Teams endpoints
app.get("/api/mock/teams", async (req, res) => {
  try {
    console.log("[MOCK DATA] Fetching all teams...");
    const teams = await mockDataService.getTeams();
    console.log(`[MOCK DATA] Successfully fetched ${teams.length} teams`);
    res.json(teams);
  } catch (error) {
    console.error(" [MOCK DATA] Error fetching teams:", error);
    res.status(500).json({ error: "Failed to fetch teams" });
  }
});

app.get("/api/mock/teams/:id", async (req, res) => {
  try {
    const teamId = req.params.id;
    console.log(`[MOCK DATA] Fetching team with ID: ${teamId}`);
    const team = await mockDataService.getTeam(teamId);
    if (!team) {
      console.log(` [MOCK DATA] Team not found with ID: ${teamId}`);
      return res.status(404).json({ error: "Team not found" });
    }
    console.log(`[MOCK DATA] Successfully fetched team: ${team.name || "Unknown"}`);
    res.json(team);
  } catch (error) {
    console.error(` [MOCK DATA] Error fetching team ${req.params.id}:`, error);
    res.status(500).json({ error: "Failed to fetch team" });
  }
});

app.post("/api/mock/teams", async (req, res) => {
  try {
    const newTeam = await mockDataService.createTeam(req.body);
    res.json(newTeam);
  } catch (error) {
    res.status(500).json({ error: "Failed to create team" });
  }
});

app.put("/api/mock/teams", async (req, res) => {
  try {
    const updatedTeam = await mockDataService.updateTeam(req.body);
    res.json(updatedTeam);
  } catch (error) {
    res.status(500).json({ error: "Failed to update team" });
  }
});

// Formations endpoints
app.get("/api/mock/formations", async (req, res) => {
  try {
    console.log("[MOCK DATA] Fetching all formations...");
    const formations = await mockDataService.getFormations();
    console.log(`[MOCK DATA] Successfully fetched ${formations.length} formations`);
    res.json(formations);
  } catch (error) {
    console.error(" [MOCK DATA] Error fetching formations:", error);
    res.status(500).json({ error: "Failed to fetch formations" });
  }
});

// Coaches endpoints
app.get("/api/mock/coaches", async (req, res) => {
  try {
    console.log("[MOCK DATA] Fetching all coaches...");
    const coaches = await mockDataService.getCoaches();
    console.log(`[MOCK DATA] Successfully fetched ${coaches.length} coaches`);
    res.json(coaches);
  } catch (error) {
    console.error(" [MOCK DATA] Error fetching coaches:", error);
    res.status(500).json({ error: "Failed to fetch coaches" });
  }
});

// Fixtures endpoints
app.get("/api/mock/fixtures", async (req, res) => {
  try {
    const fixtures = await mockDataService.getFixtures();
    res.json(fixtures);
  } catch (error) {
    res.status(500).json({ error: "Failed to fetch fixtures" });
  }
});

app.get("/api/mock/fixtures/:id", async (req, res) => {
  try {
    const fixture = await mockDataService.getFixture(req.params.id);
    if (!fixture) {
      return res.status(404).json({ error: "Fixture not found" });
    }
    res.json(fixture);
  } catch (error) {
    res.status(500).json({ error: "Failed to fetch fixture" });
  }
});

// Matches endpoints
app.get("/api/mock/matches/completed", async (req, res) => {
  try {
    const matches = await mockDataService.getCompletedMatches();
    res.json(matches);
  } catch (error) {
    res.status(500).json({ error: "Failed to fetch completed matches" });
  }
});

app.get("/api/mock/matches/upcoming", async (req, res) => {
  try {
    const matches = await mockDataService.getUpcomingMatches();
    res.json(matches);
  } catch (error) {
    res.status(500).json({ error: "Failed to fetch upcoming matches" });
  }
});

// Standings endpoint
app.get("/api/mock/standings", async (req, res) => {
  try {
    const standings = await mockDataService.getStandings();
    res.json(standings);
  } catch (error) {
    res.status(500).json({ error: "Failed to fetch standings" });
  }
});

// League table endpoint (enhanced standings with team info)
app.get("/api/mock/league-table", async (req, res) => {
  try {
    console.log("[MOCK DATA] Fetching league table...");

    // Get standings and teams data
    const [standings, teams] = await Promise.all([
      mockDataService.getStandings(),
      mockDataService.getTeams(),
    ]);

    // Create a map of team data for quick lookup
    const teamMap = new Map();
    teams.forEach((team) => {
      teamMap.set(team.id, team);
    });

    // Sort standings by points in descending order (highest points first)
    const sortedStandings = standings.sort((a, b) => {
      // Primary sort: Points (descending)
      if (b.points !== a.points) {
        return b.points - a.points;
      }

      // Secondary sort: Goal difference (descending)
      if (b.gd !== a.gd) {
        return b.gd - a.gd;
      }

      // Tertiary sort: Goals for (descending)
      if (b.gf !== a.gf) {
        return b.gf - a.gf;
      }

      // Final sort: Team ID (ascending) for consistency
      return a.teamId - b.teamId;
    });

    // Combine sorted standings with team information
    const leagueTable = sortedStandings.map((standing, index) => {
      const team = teamMap.get(standing.teamId);
      const position = index + 1;

      // Generate form string (last 5 matches)
      const form = generateFormString(standing.points, standing.won, standing.drawn, standing.lost);

      // Construct proper badge URL like Premier League teams screen
      let teamLogoUrl = "";
      if (team?.badge) {
        if (team.badge.startsWith("http")) {
          teamLogoUrl = team.badge;
        } else if (team.badge.startsWith("images/")) {
          const parts = team.badge.split("/");
          if (parts.length >= 3) {
            const type = parts[1]; // 'badges'
            const filename = parts[2]; // filename
            teamLogoUrl = `/api/mock/images/${type}/${filename}`;
          } else {
            teamLogoUrl = `/static/${team.badge}`;
          }
        } else if (team.badge.startsWith("/static/")) {
          teamLogoUrl = team.badge;
        } else {
          teamLogoUrl = `/static/${team.badge}`;
        }
      }

      return {
        position: position,
        teamId: standing.teamId,
        teamName: team?.name || "Unknown Team",
        teamShortName: team?.shortName || "UNK",
        teamLogoUrl: teamLogoUrl,
        played: standing.played,
        won: standing.won,
        drawn: standing.drawn,
        lost: standing.lost,
        goalsFor: standing.gf,
        goalsAgainst: standing.ga,
        goalDifference: standing.gd,
        points: standing.points,
        form: form,
        badgeUrl: teamLogoUrl,
        // Additional team info
        city: team?.stadium?.city || "",
        manager: team?.manager || "",
        founded: team?.founded || 0,
      };
    });

    const response = {
      entries: leagueTable,
      lastUpdated: new Date().toISOString(),
      season: "2025/26",
      gameweek: 4,
      totalTeams: leagueTable.length,
    };

    console.log(`[MOCK DATA] Successfully fetched league table with ${leagueTable.length} teams`);
    console.log("[MOCK DATA] Top 3 teams by points:", leagueTable.slice(0, 3).map((t) => `${t.position}. ${t.teamName} (${t.points} pts)`));
    res.json(response);
  } catch (error) {
    console.error("[MOCK DATA] Error fetching league table:", error);
    res.status(500).json({ error: "Failed to fetch league table" });
  }
});

// Firebase Standings endpoints
// Initialize standings in Firebase
app.post("/api/standings/initialize", async (req, res) => {
  try {
    console.log("[FIREBASE] Initializing standings in Firebase...");
    const result = await mockDataService.initializeFirebaseStandings();

    res.json({
      success: true,
      message: result.message,
      teams: result.teams,
    });
  } catch (error) {
    console.error("[FIREBASE] Error initializing standings:", error);
    res.status(500).json({
      success: false,
      error: "Failed to initialize standings in Firebase",
    });
  }
});

// Get standings from Firebase
app.get("/api/standings/firebase", async (req, res) => {
  try {
    const standings = await mockDataService.getFirebaseStandings();

    res.json({
      success: true,
      data: standings,
      totalTeams: standings.length,
    });
  } catch (error) {
    console.error("[FIREBASE] Error fetching Firebase standings:", error);
    res.status(500).json({
      success: false,
      error: "Failed to fetch standings from Firebase",
    });
  }
});

// Update standings in Firebase
app.post("/api/standings/update", async (req, res) => {
  try {
    const { updates } = req.body;

    if (!updates || !Array.isArray(updates)) {
      return res.status(400).json({
        success: false,
        error: "Updates array is required",
      });
    }

    console.log("[FIREBASE] Updating standings with", updates.length, "changes...");
    const result = await mockDataService.updateFirebaseStandings(updates);

    res.json({
      success: true,
      message: result.message,
      changes: result.changes,
    });
  } catch (error) {
    console.error("[FIREBASE] Error updating standings:", error);
    res.status(500).json({
      success: false,
      error: "Failed to update standings in Firebase",
    });
  }
});

// Simulate standings changes (for testing)
app.post("/api/standings/simulate", async (req, res) => {
  try {
    const { numChanges = 3 } = req.body;

    // Team strength ratings (based on current Premier League standings and squad quality)
    const teamStrengths = {
      13: 95, // Manchester City - Champions
      1: 88, // Arsenal - Title challengers
      12: 87, // Liverpool - Title challengers
      18: 82, // Tottenham - Top 4 contenders
      2: 78, // Aston Villa - European contenders
      6: 76, // Chelsea - European contenders
      5: 74, // Brighton - Mid-table quality
      15: 72, // Newcastle - Mid-table quality
      7: 70, // Crystal Palace - Mid-table
      9: 68, // Fulham - Mid-table
      8: 66, // Everton - Lower mid-table
      11: 64, // Leicester - Lower mid-table
      3: 62, // Bournemouth - Lower mid-table
      4: 60, // Brentford - Lower mid-table
      19: 58, // West Ham - Relegation battlers
      16: 56, // Nottingham Forest - Relegation battlers
      14: 54, // Manchester United - Struggling
      17: 52, // Southampton - Relegation battlers
      20: 50, // Wolves - Relegation battlers
    };

    // Generate realistic changes based on team strength and current form
    const updates = [];
    const teamIds = Array.from({ length: 20 }, (_, i) => i + 1);

    for (let i = 0; i < numChanges; i++) {
      // Weight team selection based on strength (stronger teams more likely to be involved)
      const weightedTeamIds = [];
      teamIds.forEach((id) => {
        const strength = teamStrengths[id] || 50;
        const weight = Math.max(1, Math.floor(strength / 10)); // Weight 1-10
        for (let j = 0; j < weight; j++) {
          weightedTeamIds.push(id);
        }
      });

      const teamId = weightedTeamIds[Math.floor(Math.random() * weightedTeamIds.length)];
      const teamStrength = teamStrengths[teamId] || 50;

      // Determine change type based on realistic scenarios
      const changeTypes = ["goal_scored", "goal_conceded", "match_completed"];
      const changeType = changeTypes[Math.floor(Math.random() * changeTypes.length)];

      const update = {
        teamId: teamId,
        type: changeType,
      };

      if (changeType === "match_completed") {
        // More realistic match outcomes based on team strength
        let winChance; let drawChance; let lossChance;

        if (teamStrength >= 85) {
          // Top teams: 60% win, 25% draw, 15% loss
          winChance = 0.6; drawChance = 0.25; lossChance = 0.15;
        } else if (teamStrength >= 75) {
          // Good teams: 45% win, 30% draw, 25% loss
          winChance = 0.45; drawChance = 0.30; lossChance = 0.25;
        } else if (teamStrength >= 65) {
          // Mid-table: 35% win, 35% draw, 30% loss
          winChance = 0.35; drawChance = 0.35; lossChance = 0.30;
        } else {
          // Lower teams: 25% win, 30% draw, 45% loss
          winChance = 0.25; drawChance = 0.30; lossChance = 0.45;
        }

        const random = Math.random();
        if (random < winChance) {
          update.result = "win";
        } else if (random < winChance + drawChance) {
          update.result = "draw";
        } else {
          update.result = "loss";
        }
      } else if (changeType === "goal_scored") {
        // Stronger teams more likely to score
        if (teamStrength >= 80 && Math.random() < 0.3) {
          update.goals = 2; // Strong teams sometimes score multiple goals
        }
      }

      updates.push(update);
    }

    const result = await mockDataService.updateFirebaseStandings(updates);

    res.json({
      success: true,
      message: `Simulated ${updates.length} realistic changes`,
      updates: updates,
      result: result,
    });
  } catch (error) {
    console.error("[FIREBASE] Error simulating standings changes:", error);
    res.status(500).json({
      success: false,
      error: "Failed to simulate standings changes",
    });
  }
});

// Helper function to generate form string
function generateFormString(points, won, drawn, lost) {
  const totalMatches = won + drawn + lost;
  if (totalMatches === 0) return "";

  const form = [];
  const recentWins = Math.min(won, 5);
  const recentDraws = Math.min(drawn, 5 - recentWins);
  const recentLosses = Math.min(lost, 5 - recentWins - recentDraws);

  // Add wins
  for (let i = 0; i < recentWins; i++) {
    form.push("W");
  }

  // Add draws
  for (let i = 0; i < recentDraws; i++) {
    form.push("D");
  }

  // Add losses
  for (let i = 0; i < recentLosses; i++) {
    form.push("L");
  }

  // Pad with empty strings if needed
  while (form.length < 5) {
    form.push("");
  }

  return form.slice(0, 5).join("");
}

// Points endpoints
app.get("/api/mock/points", async (req, res) => {
  try {
    const { playerId } = req.query;
    const points = await mockDataService.getPoints(playerId);
    res.json(points);
  } catch (error) {
    res.status(500).json({ error: "Failed to fetch points" });
  }
});

app.put("/api/mock/points", async (req, res) => {
  try {
    const result = await mockDataService.updatePoints(req.body);
    res.json(result);
  } catch (error) {
    res.status(500).json({ error: "Failed to update points" });
  }
});

// Users endpoints
app.post("/api/mock/users", async (req, res) => {
  try {
    const newUser = await mockDataService.createUser(req.body);
    res.json(newUser);
  } catch (error) {
    res.status(500).json({ error: "Failed to create user" });
  }
});

app.post("/api/mock/users/login", async (req, res) => {
  try {
    const result = await mockDataService.mockLogin(req.body);
    res.json(result);
  } catch (error) {
    res.status(500).json({ error: "Failed to login user" });
  }
});

app.get("/api/mock/users/:id/teams", async (req, res) => {
  try {
    const userTeams = await mockDataService.getUserTeams(req.params.id);
    res.json(userTeams);
  } catch (error) {
    res.status(500).json({ error: "Failed to fetch user teams" });
  }
});

// Fantasy team endpoints
app.post("/api/leagues/fantasy-team", authenticateUser, async (req, res) => {
  try {
    console.log("[FANTASY TEAM] Fantasy team save request received");

    // STRICT SECURITY: Use authenticated user ID only (matching legacy backend)
    const userId = req.user.uid;
    const teamData = req.body;

    // Validate request body structure
    if (!teamData || typeof teamData !== "object") {
      return res.status(400).json({
        success: false,
        error: "Invalid request body - must be a JSON object",
      });
    }

    // Basic required field validation (detailed validation is done in UserTeamService)
    if (!teamData.teamName || typeof teamData.teamName !== "string" || teamData.teamName.trim() === "") {
      return res.status(400).json({
        success: false,
        error: "Team name is required and must be a non-empty string",
      });
    }

    if (!teamData.selectedPlayers || !Array.isArray(teamData.selectedPlayers)) {
      return res.status(400).json({
        success: false,
        error: "Selected players array is required",
      });
    }

    if (teamData.selectedPlayers.length !== 11) {
      return res.status(400).json({
        success: false,
        error: `Exactly 11 players must be selected (currently: ${teamData.selectedPlayers.length})`,
      });
    }

    // Ensure userId is in the teamData for UserTeamService
    teamData.userId = userId;

    console.log("Basic validation passed, calling UserTeamService...");

    // Save the fantasy team using UserTeamService (with comprehensive validation)
    const userTeamSvc = getUserTeamService();
    const savedTeam = await userTeamSvc.saveGeneralFantasyTeam(userId, teamData);

    console.log("Fantasy team saved successfully for user:", userId);
    console.log("[DATA] Saved team data:", JSON.stringify(savedTeam, null, 2));

    // Serialize Firestore data for API response
    const serializedTeam = serializeFirestoreData(savedTeam);

    res.json({
      success: true,
      data: serializedTeam,
      message: `Fantasy team saved successfully for user: ${userId}`,
      userId: userId,
    });
  } catch (error) {
    console.error(" Error saving fantasy team:", error);
    console.error(" Error stack:", error.stack);

    // Return more specific error messages
    if (error.message.includes("validation failed")) {
      return res.status(400).json({
        success: false,
        error: error.message,
        type: "validation_error",
      });
    }

    if (error.message.includes("already has a team")) {
      return res.status(409).json({
        success: false,
        error: error.message,
        type: "conflict_error",
      });
    }

    res.status(500).json({
      success: false,
      error: "Failed to save fantasy team: " + error.message,
      type: "server_error",
    });
  }
});

app.get("/api/leagues/fantasy-team", async (req, res) => {
  try {
    console.log("[REQUEST] Fantasy team fetch request received");
    console.log("🔐 Headers:", JSON.stringify(req.headers, null, 2));
    console.log("📋 Query params:", JSON.stringify(req.query, null, 2));

    // Enhanced user ID validation - check multiple sources
    let userId = req.query.userId || req.headers["user-id"] || req.headers["userid"] || "current_user_id";

    // Sanitize user ID
    if (typeof userId !== "string" || userId.trim() === "") {
      userId = "current_user_id";
    }
    userId = userId.trim();

    console.log("👤 Fetching team for user ID:", userId);

    const fantasyTeam = await userTeamService.getGeneralFantasyTeam(userId);

    console.log("[RESULT] Team fetch result:", fantasyTeam ? "Team found" : "No team found");

    // Serialize Firestore data for API response
    const serializedTeam = fantasyTeam ? serializeFirestoreData(fantasyTeam) : null;

    res.json({
      success: true,
      data: serializedTeam,
      message: fantasyTeam ? `Fantasy team found for user: ${userId}` : `No fantasy team found for user: ${userId}`,
      userId: userId,
      found: !!fantasyTeam,
    });
  } catch (error) {
    console.error(" Error fetching fantasy team:", error);
    console.error(" Error stack:", error.stack);

    res.status(500).json({
      success: false,
      error: "Failed to fetch fantasy team: " + error.message,
      type: "server_error",
    });
  }
});

app.delete("/api/leagues/fantasy-team", async (req, res) => {
  try {
    console.log("[REQUEST] Fantasy team delete request received");

    // Get user ID from query params or headers
    const userId = req.query.userId || req.headers["user-id"] || "current_user_id";

    // Delete the fantasy team using UserTeamService
    await userTeamService.deleteGeneralFantasyTeam(userId);

    res.json({
      success: true,
      message: "Fantasy team deleted successfully",
    });
  } catch (error) {
    console.error(" Error deleting fantasy team:", error);
    res.status(500).json({
      success: false,
      error: "Failed to delete fantasy team",
    });
  }
});

// Draft team endpoints (using authenticated user ID for security parity)
app.post("/api/draft-team", authenticateUser, async (req, res) => {
  try {
    const userId = req.user.uid;
    const draftData = req.body;

    draftData.userId = userId;

    // Save the draft team using UserTeamService
    const savedDraft = await userTeamService.saveDraftTeam(userId, draftData);

    console.log("[DRAFT TEAM] Draft team saved successfully for user:", userId);

    // Serialize Firestore data for API response
    const serializedDraft = serializeFirestoreData(savedDraft);

    res.json({
      success: true,
      data: serializedDraft,
      message: `Draft team saved successfully for user: ${userId}`,
      userId: userId,
    });
  } catch (error) {
    console.error("[DRAFT TEAM] Error saving draft team:", error);

    res.status(500).json({
      success: false,
      error: "Failed to save draft team: " + error.message,
      type: "server_error",
    });
  }
});

app.get("/api/draft-team", async (req, res) => {
  try {
    console.log("[DRAFT TEAM] Draft team fetch request received");

    // Enhanced user ID validation
    let userId = req.query.userId || req.headers["user-id"] || req.headers["userid"] || "current_user_id";

    // Sanitize user ID
    if (typeof userId !== "string" || userId.trim() === "") {
      userId = "current_user_id";
    }

    console.log("[DRAFT TEAM] Fetching draft team for user:", userId);

    // Get the draft team using UserTeamService
    const draftTeam = await userTeamService.getDraftTeam(userId);

    console.log("[DRAFT TEAM] Draft team fetch result:", draftTeam ? "Found" : "Not found");

    // Serialize Firestore data for API response
    const serializedDraft = draftTeam ? serializeFirestoreData(draftTeam) : null;

    res.json({
      success: true,
      data: serializedDraft,
      message: draftTeam ? `Draft team found for user: ${userId}` : `No draft team found for user: ${userId}`,
      userId: userId,
      found: !!draftTeam,
    });
  } catch (error) {
    console.error("[DRAFT TEAM] Error fetching draft team:", error);

    res.status(500).json({
      success: false,
      error: "Failed to fetch draft team: " + error.message,
      type: "server_error",
    });
  }
});

app.delete("/api/draft-team", async (req, res) => {
  try {
    console.log("[DRAFT TEAM] Draft team delete request received");

    // Enhanced user ID validation
    let userId = req.query.userId || req.headers["user-id"] || req.headers["userid"] || "current_user_id";

    // Sanitize user ID
    if (typeof userId !== "string" || userId.trim() === "") {
      userId = "current_user_id";
    }

    console.log("[DRAFT TEAM] Deleting draft team for user:", userId);

    // Delete the draft team using UserTeamService
    await userTeamService.deleteDraftTeam(userId);

    res.json({
      success: true,
      message: "Draft team deleted successfully",
    });
  } catch (error) {
    console.error("[DRAFT TEAM] Error deleting draft team:", error);

    res.status(500).json({
      success: false,
      error: "Failed to delete draft team",
    });
  }
});

// Transfers endpoints
app.get("/api/mock/transfers", async (req, res) => {
  try {
    const transfers = await mockDataService.getTransfers();
    res.json(transfers);
  } catch (error) {
    res.status(500).json({ error: "Failed to fetch transfers" });
  }
});

app.post("/api/mock/transfers", async (req, res) => {
  try {
    const newTransfer = await mockDataService.createTransfer(req.body);
    res.json(newTransfer);
  } catch (error) {
    res.status(500).json({ error: "Failed to create transfer" });
  }
});

// Trades endpoints
app.get("/api/mock/trades", async (req, res) => {
  try {
    const trades = await mockDataService.getTrades();
    res.json(trades);
  } catch (error) {
    res.status(500).json({ error: "Failed to fetch trades" });
  }
});

app.post("/api/mock/trades", async (req, res) => {
  try {
    const newTrade = await mockDataService.createTrade(req.body);
    res.json(newTrade);
  } catch (error) {
    res.status(500).json({ error: "Failed to create trade" });
  }
});

// Additional data endpoints
app.get("/api/mock/historical-stats", async (req, res) => {
  try {
    const stats = await mockDataService.getHistoricalStats();
    res.json(stats);
  } catch (error) {
    res.status(500).json({ error: "Failed to fetch historical stats" });
  }
});

app.get("/api/mock/notifications", async (req, res) => {
  try {
    const notifications = await mockDataService.getNotifications();
    res.json(notifications);
  } catch (error) {
    res.status(500).json({ error: "Failed to fetch notifications" });
  }
});

app.get("/api/mock/how-to-play", async (req, res) => {
  try {
    const howToPlay = await mockDataService.getHowToPlay();
    res.json(howToPlay);
  } catch (error) {
    res.status(500).json({ error: "Failed to fetch how to play" });
  }
});

app.get("/api/mock/leaderboard", async (req, res) => {
  try {
    const leaderboard = await mockDataService.getLeaderboard();
    res.json(leaderboard);
  } catch (error) {
    res.status(500).json({ error: "Failed to fetch leaderboard" });
  }
});

// Cache management endpoints
app.get("/api/mock/cache/status", (req, res) => {
  try {
    const status = mockDataService.getCacheStatus();
    res.json(status);
  } catch (error) {
    res.status(500).json({ error: "Failed to get cache status" });
  }
});

app.delete("/api/mock/cache", (req, res) => {
  try {
    const result = mockDataService.clearCache();
    res.json(result);
  } catch (error) {
    res.status(500).json({ error: "Failed to clear cache" });
  }
});

// =============================================================================
// DRAFTING POINTS ENDPOINTS
// =============================================================================

// Import DraftingPointsService
const DraftingPointsService = require("./services/DraftingPointsService");

// Get user's drafting points status
app.get("/api/drafting-points/status/:userId", authenticateUser, async (req, res) => {
  try {
    const { userId } = req.params;
    const requestingUserId = req.user.uid;

    // Validate user can only access their own data
    if (userId !== requestingUserId) {
      return res.status(403).json({ error: "Unauthorized access" });
    }

    const draftingService = new DraftingPointsService();

    // First validate and fix any issues with drafting points
    await draftingService.validateAndFixDraftingPoints(userId);

    // Then get the status
    const result = await draftingService.getDraftingPointsStatus(userId);

    res.json(result);
  } catch (error) {
    console.error("Error getting drafting points status:", error);
    res.status(500).json({
      error: "Failed to get drafting points status",
      details: error.message,
    });
  }
});

// Use drafting points for team building
app.post("/api/drafting-points/use", authenticateUser, async (req, res) => {
  try {
    const { points, playerId, reason } = req.body;
    const userId = req.user.uid;

    // Validate input
    if (!points || typeof points !== "number" || points <= 0) {
      return res.status(400).json({ error: "Invalid points value" });
    }

    if (!playerId || typeof playerId !== "string") {
      return res.status(400).json({ error: "Invalid player ID" });
    }

    const draftingService = new DraftingPointsService();
    const result = await draftingService.useDraftingPoints(
      userId,
      points,
      playerId,
      reason || "Team Building",
    );

    res.json(result);
  } catch (error) {
    console.error("Error using drafting points:", error);

    if (error.message.includes("Insufficient drafting points")) {
      res.status(400).json({
        error: "Insufficient drafting points",
        details: error.message,
      });
    } else {
      res.status(500).json({
        error: "Failed to use drafting points",
        details: error.message,
      });
    }
  }
});

// Refund drafting points when removing players
app.post("/api/drafting-points/refund", authenticateUser, async (req, res) => {
  try {
    const { points, playerId, reason } = req.body;
    const userId = req.user.uid;

    // Validate input
    if (!points || typeof points !== "number" || points <= 0) {
      return res.status(400).json({ error: "Invalid points value" });
    }

    if (!playerId || typeof playerId !== "string") {
      return res.status(400).json({ error: "Invalid player ID" });
    }

    const draftingService = new DraftingPointsService();
    const result = await draftingService.refundDraftingPoints(
      userId,
      points,
      playerId,
      reason || "Player Removal",
    );

    res.json(result);
  } catch (error) {
    console.error("Error refunding drafting points:", error);
    res.status(500).json({
      error: "Failed to refund drafting points",
      details: error.message,
    });
  }
});

// Get drafting points transaction history
app.get("/api/drafting-points/transactions/:userId", authenticateUser, async (req, res) => {
  try {
    const { userId } = req.params;
    const requestingUserId = req.user.uid;

    // Validate user can only access their own data
    if (userId !== requestingUserId) {
      return res.status(403).json({ error: "Unauthorized access" });
    }

    const draftingService = new DraftingPointsService();
    const result = await draftingService.getDraftingTransactionHistory(userId);

    res.json(result);
  } catch (error) {
    console.error("Error getting drafting points transactions:", error);
    res.status(500).json({
      error: "Failed to get drafting points transactions",
      details: error.message,
    });
  }
});

// Award drafting points (for testing/admin purposes)
app.post("/api/drafting-points/award", authenticateUser, async (req, res) => {
  try {
    const { userId, points, reason } = req.body;
    const requestingUserId = req.user.uid;

    // For now, allow users to award points to themselves (for testing)
    // In production, you might want to restrict this to admin users
    if (userId !== requestingUserId) {
      return res.status(403).json({ error: "Can only award points to yourself" });
    }

    // Validate input
    if (!points || typeof points !== "number" || points <= 0) {
      return res.status(400).json({ error: "Invalid points value" });
    }

    if (!userId || typeof userId !== "string") {
      return res.status(400).json({ error: "Invalid user ID" });
    }

    const draftingService = new DraftingPointsService();
    const result = await draftingService.awardDraftingPoints(
      userId,
      points,
      reason || "Bonus Points",
    );

    res.json(result);
  } catch (error) {
    console.error("Error awarding drafting points:", error);
    res.status(500).json({
      error: "Failed to award drafting points",
      details: error.message,
    });
  }
});

// Refund all drafting points for multiple players (bulk refund)
app.post("/api/drafting-points/refund-all", authenticateUser, async (req, res) => {
  try {
    const { userId, players } = req.body;
    const requestingUserId = req.user.uid;

    // Validate user can only refund their own data
    if (userId !== requestingUserId) {
      return res.status(403).json({ error: "Unauthorized access" });
    }

    // Validate input
    if (!userId || typeof userId !== "string") {
      return res.status(400).json({ error: "Invalid user ID" });
    }

    if (!players || !Array.isArray(players) || players.length === 0) {
      return res.status(400).json({ error: "Invalid players array" });
    }

    // Validate each player object
    for (const player of players) {
      if (!player.playerId || !player.cost || typeof player.cost !== "number") {
        return res.status(400).json({ error: "Invalid player data structure" });
      }
    }

    const draftingService = new DraftingPointsService();
    const result = await draftingService.refundAllDraftingPoints(userId, players);

    res.json(result);
  } catch (error) {
    console.error("Error in bulk refund:", error);

    if (error.message.includes("Cannot refund more points than used")) {
      res.status(400).json({
        error: "Insufficient points to refund",
        details: error.message,
      });
    } else {
      res.status(500).json({
        error: "Failed to process bulk refund",
        details: error.message,
      });
    }
  }
});

// Validate and fix drafting points
app.post("/api/drafting-points/validate", authenticateUser, async (req, res) => {
  try {
    const { userId } = req.body;
    const requestingUserId = req.user.uid;

    // Validate user can only validate their own data
    if (userId !== requestingUserId) {
      return res.status(403).json({ error: "Unauthorized access" });
    }

    if (!userId || typeof userId !== "string") {
      return res.status(400).json({ error: "Invalid user ID" });
    }

    const draftingService = new DraftingPointsService();
    const result = await draftingService.validateAndFixDraftingPoints(userId);

    res.json(result);
  } catch (error) {
    console.error("Error validating drafting points:", error);
    res.status(500).json({
      error: "Failed to validate drafting points",
      details: error.message,
    });
  }
});

// 404 handler
app.use((req, res) => {
  res.status(404).json({ error: "Endpoint not found" });
});


// Error handling middleware
app.use((error, req, res, next) => {
  console.error("Unhandled error:", error);
  res.status(500).json({ error: "Internal server error" });
});

// FCM TEST ENDPOINTS

// Test FCM service health
app.get("/api/fcm/health", async (req, res) => {
  try {
    res.json({
      success: true,
      message: "FCM Service is running",
      timestamp: new Date().toISOString(),
      service: "FCMService",
    });
  } catch (error) {
    res.status(500).json({ error: "FCM Service health check failed" });
  }
});

// Test sending notification to specific FCM token
app.post("/api/fcm/test/send", async (req, res) => {
  try {
    const { fcmToken, title, body, data } = req.body;

    if (!fcmToken) {
      return res.status(400).json({ error: "FCM token is required" });
    }

    const result = await fcmService.sendNotificationToUser(
      fcmToken,
      title || "Test Notification",
      body || "This is a test notification from GoSpeed Hub",
      data || { type: "test" },
    );

    res.json(result);
  } catch (error) {
    console.error("FCM test send error:", error);
    res.status(500).json({ error: "Failed to send test notification" });
  }
});

// Test sending notification to user by ID
app.post("/api/fcm/test/send-to-user/:userId", async (req, res) => {
  try {
    const { userId } = req.params;
    const { title, body, data } = req.body;

    const result = await fcmService.sendNotificationToUserId(
      userId,
      title || "Test Notification",
      body || "This is a test notification from GoSpeed Hub",
      data || { type: "test" },
    );

    res.json(result);
  } catch (error) {
    console.error("FCM test send to user error:", error);
    res.status(500).json({ error: "Failed to send test notification to user" });
  }
});

// Get FCM notification statistics
app.get("/api/fcm/stats", async (req, res) => {
  try {
    const { days = 7 } = req.query;
    const result = await fcmService.getNotificationStats(parseInt(days));
    res.json(result);
  } catch (error) {
    console.error("FCM stats error:", error);
    res.status(500).json({ error: "Failed to get FCM statistics" });
  }
});

// Internal Scheduler Management endpoints
app.get("/api/scheduler/status", (req, res) => {
  try {
    if (!scheduler) {
      return res.status(503).json({
        error: "Scheduler service not available",
        scheduler: null,
      });
    }

    const status = scheduler.getStatus();
    const nextRuns = scheduler.getNextRunTimes();

    res.json({
      scheduler: status,
      nextRunTimes: nextRuns,
      message: "Scheduler status retrieved successfully",
    });
  } catch (error) {
    console.error("Scheduler status error:", error);
    res.status(500).json({ error: "Failed to get scheduler status" });
  }
});

// Manual trigger for testing
app.post("/api/scheduler/trigger/:taskName", async (req, res) => {
  try {
    if (!scheduler) {
      return res.status(503).json({
        error: "Scheduler service not available",
      });
    }

    const { taskName } = req.params;
    await scheduler.triggerTask(taskName);

    res.json({
      success: true,
      message: `Task '${taskName}' triggered successfully`,
      timestamp: new Date().toISOString(),
    });
  } catch (error) {
    console.error("Scheduler trigger error:", error);
    res.status(500).json({
      error: "Failed to trigger task",
      details: error.message,
    });
  }
});

// Services - More Lazy Initialization
let scheduler = null;
let cronJobRegistration = null;
let cronSchedulerManager = null;

const getScheduler = () => {
  if (!scheduler) {
    const InternalSchedulerService = require("./services/InternalSchedulerService");
    scheduler = new InternalSchedulerService();
  }
  return scheduler;
};

const getCronJobRegistration = () => {
  if (!cronJobRegistration) {
    const CronJobRegistrationService = require("./services/CronJobRegistrationService");
    cronJobRegistration = new CronJobRegistrationService();
  }
  return cronJobRegistration;
};

const getCronSchedulerManager = () => {
  if (!cronSchedulerManager) {
    const CronSchedulerManager = require("./services/CronSchedulerManager");
    cronSchedulerManager = new CronSchedulerManager();
  }
  return cronSchedulerManager;
};

// Start server
// Initialize Server Metrics Collector for real-time monitoring (in-memory only)
let metricsCollector = null;
try {
  const ServerMetricsCollector = require("./services/ServerMetricsCollector");
  metricsCollector = new ServerMetricsCollector();
  ServerMetricsCollector.setInstance(metricsCollector); // Set singleton instance
  // Start collecting metrics every 10 seconds (only if not a Cloud Function)
  if (!isCloudFunction && process.env.NODE_ENV !== "test") {
    metricsCollector.start(10000);
    console.log("[METRICS] Server metrics collector started (in-memory storage)");
  } else {
    console.log("[METRICS] Skipping metrics collection in Cloud Functions/analysis environment");
  }
} catch (error) {
  console.error("[METRICS] Failed to start metrics collector:", error);
}

// Server listener removed for Cloud Functions migration.
// Routes defined below will be registered to 'app'.
module.exports = app;

// ==================== DRAFT REMINDER API ENDPOINTS ====================

// Get draft reminder statistics
app.get("/api/draft-reminders/stats", authenticateUser, async (req, res) => {
  try {
    console.log("[DRAFT REMINDERS] Stats request received");

    const DraftReminderService = require("./services/DraftReminderService");
    const draftReminderService = new DraftReminderService();

    const stats = await draftReminderService.getReminderStats();

    res.json({
      success: true,
      data: stats,
      message: "Draft reminder statistics retrieved successfully",
    });
  } catch (error) {
    console.error("[DRAFT REMINDERS] Error getting stats:", error);

    res.status(500).json({
      success: false,
      error: "Failed to get draft reminder stats: " + error.message,
      type: "server_error",
    });
  }
});

// Manual cleanup of old drafts
app.post("/api/draft-reminders/cleanup", authenticateUser, async (req, res) => {
  try {
    console.log("[DRAFT REMINDERS] Manual cleanup requested");

    const DraftReminderService = require("./services/DraftReminderService");
    const draftReminderService = new DraftReminderService();

    await draftReminderService.cleanupOldDrafts();

    res.json({
      success: true,
      message: "Draft cleanup completed successfully",
      timestamp: new Date().toISOString(),
    });
  } catch (error) {
    console.error("[DRAFT REMINDERS] Error in cleanup endpoint:", error);

    res.status(500).json({
      success: false,
      error: "Failed to run draft cleanup: " + error.message,
      type: "server_error",
    });
  }
});

// ==================== INACTIVITY REMINDER API ENDPOINTS ====================

// Get inactivity reminder statistics
app.get("/api/inactivity-reminders/stats", authenticateUser, async (req, res) => {
  try {
    console.log("[INACTIVITY REMINDERS] Stats request received");

    const InactivityReminderService = require("./services/InactivityReminderService");
    const inactivityReminderService = new InactivityReminderService();

    const stats = await inactivityReminderService.getInactivityStats();

    res.json({
      success: true,
      data: stats,
      timestamp: new Date().toISOString(),
    });
  } catch (error) {
    console.error("[INACTIVITY REMINDERS] Error in stats endpoint:", error);

    res.status(500).json({
      success: false,
      error: "Failed to get inactivity stats: " + error.message,
      type: "server_error",
    });
  }
});

// Manual cleanup of inactivity data
app.post("/api/inactivity-reminders/cleanup", authenticateUser, async (req, res) => {
  try {
    console.log("[INACTIVITY REMINDERS] Manual cleanup trigger requested");

    const InactivityReminderService = require("./services/InactivityReminderService");
    const inactivityReminderService = new InactivityReminderService();

    const result = await inactivityReminderService.cleanupInactivityData();

    res.json({
      success: true,
      message: "Inactivity data cleanup completed successfully",
      data: result,
      timestamp: new Date().toISOString(),
    });
  } catch (error) {
    console.error("[INACTIVITY REMINDERS] Error in cleanup endpoint:", error);

    res.status(500).json({
      success: false,
      error: "Failed to run inactivity cleanup: " + error.message,
      type: "server_error",
    });
  }
});

// Update user activity (called from Flutter app)
app.post("/api/user/update-activity", authenticateUser, async (req, res) => {
  try {
    const userId = req.user.uid;
    console.log(`[USER ACTIVITY] Activity update request for user: ${userId}`);

    const InactivityReminderService = require("./services/InactivityReminderService");
    const inactivityReminderService = new InactivityReminderService();

    await inactivityReminderService.updateUserActivity(userId);

    res.json({
      success: true,
      message: "User activity updated successfully",
      timestamp: new Date().toISOString(),
    });
  } catch (error) {
    console.error("[USER ACTIVITY] Error updating user activity:", error);

    res.status(500).json({
      success: false,
      error: "Failed to update user activity: " + error.message,
      type: "server_error",
    });
  }
});

// ==================== TEST ENDPOINTS FOR PREDICTION FETCHING ====================

// Test endpoint to fetch all predictions
app.get("/api/test/fetch-all-predictions", async (req, res) => {
  try {
    console.log("🔍 Fetching all predictions from Firestore...\n");

    // Fetch weekly match predictions
    const weeklySnapshot = await db.collection("weeklyMatchPredictions").get();
    console.log("=== WEEKLY MATCH PREDICTIONS ===");
    console.log(`Total predictions found: ${weeklySnapshot.size}\n`);

    const weeklyPredictions = [];
    if (!weeklySnapshot.empty) {
      weeklySnapshot.forEach((doc) => {
        const data = doc.data();
        const prediction = {
          id: doc.id,
          userId: data.userId,
          matchId: data.matchId,
          homeTeamName: data.homeTeamName,
          awayTeamName: data.awayTeamName,
          predictedResult: data.predictedResult,
          predictedHomeScore: data.predictedHomeScore,
          predictedAwayScore: data.predictedAwayScore,
          reason: data.reason,
          createdAt: data.createdAt?.toDate ? data.createdAt.toDate() : data.createdAt,
          isCorrect: data.isCorrect,
          pointsAwarded: data.pointsAwarded || 0,
          actualResult: data.actualResult,
          actualHomeScore: data.actualHomeScore,
          actualAwayScore: data.actualAwayScore,
          confidence: data.confidence || 5,
        };
        weeklyPredictions.push(prediction);

        console.log(`Prediction ID: ${doc.id}`);
        console.log(`User ID: ${data.userId}`);
        console.log(`Match: ${data.homeTeamName} vs ${data.awayTeamName}`);
        console.log(`Predicted: ${data.predictedResult} ${data.predictedHomeScore}-${data.predictedAwayScore}`);
        console.log(`Created: ${data.createdAt?.toDate ? data.createdAt.toDate() : data.createdAt}`);
        console.log(`Processed: ${data.isCorrect !== undefined ? data.isCorrect : "Not processed"}`);
        console.log(`Points: ${data.pointsAwarded || 0}`);
        console.log(`Confidence: ${data.confidence || 5}`);
        console.log("---");
      });
    }

    // Fetch season winner predictions
    const seasonSnapshot = await db.collection("seasonWinnerPredictions").get();
    console.log("\n=== SEASON WINNER PREDICTIONS ===");
    console.log(`Total predictions found: ${seasonSnapshot.size}\n`);

    const seasonPredictions = [];
    if (!seasonSnapshot.empty) {
      seasonSnapshot.forEach((doc) => {
        const data = doc.data();
        const prediction = {
          id: doc.id,
          userId: data.userId,
          predictedTeamId: data.predictedTeamId,
          predictedTeamName: data.predictedTeamName,
          reason: data.reason,
          createdAt: data.createdAt?.toDate ? data.createdAt.toDate() : data.createdAt,
          isCorrect: data.isCorrect,
          pointsAwarded: data.pointsAwarded || 0,
        };
        seasonPredictions.push(prediction);

        console.log(`Prediction ID: ${doc.id}`);
        console.log(`User ID: ${data.userId}`);
        console.log(`Predicted Winner: ${data.predictedTeamName}`);
        console.log(`Created: ${data.createdAt?.toDate ? data.createdAt.toDate() : data.createdAt}`);
        console.log(`Processed: ${data.isCorrect !== undefined ? data.isCorrect : "Not processed"}`);
        console.log(`Points: ${data.pointsAwarded || 0}`);
        console.log("---");
      });
    }

    res.json({
      success: true,
      data: {
        weeklyPredictions,
        seasonPredictions,
        totalWeekly: weeklyPredictions.length,
        totalSeason: seasonPredictions.length,
      },
      message: "Predictions fetched successfully",
    });
  } catch (error) {
    console.error("Error fetching predictions:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Test endpoint to generate mock results for predictions
app.post("/api/test/generate-mock-results", async (req, res) => {
  try {
    const { predictions } = req.body;

    if (!predictions || !Array.isArray(predictions)) {
      return res.status(400).json({
        success: false,
        error: "Predictions array is required",
      });
    }

    console.log("🎯 Generating mock results for predictions...\n");

    const mockResults = predictions.map((prediction, index) => {
      console.log(`\n--- Mock Result ${index + 1} ---`);
      console.log(`Match: ${prediction.homeTeamName} vs ${prediction.awayTeamName}`);
      console.log(`User predicted: ${prediction.predictedResult} ${prediction.predictedHomeScore}-${prediction.predictedAwayScore}`);

      // Generate realistic mock results
      const mockResult = generateMockMatchResult(prediction);
      console.log(`Mock actual result: ${mockResult.actualResult} ${mockResult.actualHomeScore}-${mockResult.actualAwayScore}`);

      // Calculate expected points
      const expectedPoints = calculateExpectedPoints(prediction, mockResult);
      console.log(`Expected points: ${expectedPoints.points} (${expectedPoints.reason})`);

      return {
        predictionId: prediction.id,
        userId: prediction.userId,
        matchId: prediction.matchId,
        homeTeamName: prediction.homeTeamName,
        awayTeamName: prediction.awayTeamName,
        predictedResult: prediction.predictedResult,
        predictedHomeScore: prediction.predictedHomeScore,
        predictedAwayScore: prediction.predictedAwayScore,
        actualResult: mockResult.actualResult,
        actualHomeScore: mockResult.actualHomeScore,
        actualAwayScore: mockResult.actualAwayScore,
        expectedPoints: expectedPoints.points,
        expectedReason: expectedPoints.reason,
        isCorrect: expectedPoints.points > 0,
      };
    });

    res.json({
      success: true,
      data: {
        mockResults,
        totalPredictions: predictions.length,
        totalExpectedPoints: mockResults.reduce((sum, result) => sum + result.expectedPoints, 0),
      },
      message: "Mock results generated successfully",
    });
  } catch (error) {
    console.error("Error generating mock results:", error);
    res.status(500).json({
      success: false,
      error: error.message,
    });
  }
});

// Helper functions for mock result generation
function generateMockMatchResult(prediction) {
  // Generate realistic mock results
  const possibleResults = ["HOME_WIN", "AWAY_WIN", "DRAW"];
  const actualResult = possibleResults[Math.floor(Math.random() * possibleResults.length)];

  let actualHomeScore; let actualAwayScore;

  switch (actualResult) {
    case "HOME_WIN":
      actualHomeScore = Math.floor(Math.random() * 3) + 1; // 1-3
      actualAwayScore = Math.floor(Math.random() * actualHomeScore); // 0 to homeScore-1
      break;
    case "AWAY_WIN":
      actualAwayScore = Math.floor(Math.random() * 3) + 1; // 1-3
      actualHomeScore = Math.floor(Math.random() * actualAwayScore); // 0 to awayScore-1
      break;
    case "DRAW":
      actualHomeScore = Math.floor(Math.random() * 3); // 0-2
      actualAwayScore = actualHomeScore;
      break;
  }

  return {
    actualResult,
    actualHomeScore,
    actualAwayScore,
  };
}

function calculateExpectedPoints(prediction, mockResult) {
  const resultCorrect = prediction.predictedResult === mockResult.actualResult;
  const scoreCorrect = prediction.predictedHomeScore === mockResult.actualHomeScore &&
    prediction.predictedAwayScore === mockResult.actualAwayScore;

  let points = 0;
  let reason = "";

  if (scoreCorrect) {
    points = 5; // Exact score
    reason = "Exact score prediction";

    // Apply confidence multiplier if high confidence
    if (prediction.confidence >= 8) {
      points = Math.round(points * 1.5);
      reason += " + High confidence bonus (1.5x)";
    }

    // Apply early prediction bonus if made 24+ hours before
    if (prediction.createdAt && prediction.matchKickoff) {
      const hoursBefore = (new Date(prediction.matchKickoff) - new Date(prediction.createdAt)) / (1000 * 60 * 60);
      if (hoursBefore >= 24) {
        points = Math.round(points * 1.1);
        reason += " + Early prediction bonus (1.1x)";
      }
    }
  } else if (resultCorrect) {
    points = 3; // Correct result
    reason = "Correct result prediction";

    // Apply early prediction bonus if made 24+ hours before
    if (prediction.createdAt && prediction.matchKickoff) {
      const hoursBefore = (new Date(prediction.matchKickoff) - new Date(prediction.createdAt)) / (1000 * 60 * 60);
      if (hoursBefore >= 24) {
        points = Math.round(points * 1.1);
        reason += " + Early prediction bonus (1.1x)";
      }
    }
  } else {
    points = 0;
    reason = "Incorrect prediction";
  }

  return { points, reason };
}
