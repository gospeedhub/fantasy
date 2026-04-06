require("dotenv").config();
const { setGlobalOptions } = require("firebase-functions");
const { onCall, HttpsError, onRequest } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { onDocumentUpdated, onDocumentCreated } = require("firebase-functions/v2/firestore");
const logger = require("firebase-functions/logger");
const admin = require("firebase-admin");


if (admin.apps.length === 0) {
  admin.initializeApp();
}

const { randomInt, randomBytes } = require("crypto");
const EmailServiceManager = require("./email-service-manager");
const WeeklyEmailDataService = require("./services/WeeklyEmailDataService");
const WeeklyEmailTemplateService = require("./services/WeeklyEmailTemplateService");
const app = require("./express_app");
const scheduler = require("./scheduler");

// Global configuration
setGlobalOptions({ 
  maxInstances: 5,
  region: "us-central1"
});

// 1. Export the Express API
exports.api = onRequest({
  memory: "1GiB",
  timeoutSeconds: 300,
}, app);

// 2. Export standalone onManualCronTrigger for Admin Panel compatibility
exports.onManualCronTrigger = onCall({
  memory: "512MiB",
}, async (request) => {
  const { jobId } = request.data;
  if (!jobId) {
    throw new HttpsError("invalid-argument", "The function must be called with a 'jobId'.");
  }

  const ExecutionBridgeService = require("./services/ExecutionBridgeService");
  const bridge = ExecutionBridgeService.getInstance();
  const result = await bridge.execute(jobId, { isManual: true });

  if (!result.success) {
    throw new HttpsError("internal", result.errorMessage || "Execution failed");
  }

  return result;
});

// 3. Map Scheduled Functions for discovery
exports.draftReminders = scheduler.draftReminders;
exports.draftCleanup = scheduler.draftCleanup;
exports.inactivityReminders = scheduler.inactivityReminders;
exports.inactivityCleanup = scheduler.inactivityCleanup;
exports.predictionOpenNotifications = scheduler.predictionOpenNotifications;
exports.dailyGameweekUpdate = scheduler.dailyGameweekUpdate;
exports.dataHealthMonitoring = scheduler.dataHealthMonitoring;
exports.realtimeScoringCheck = scheduler.realtimeScoringCheck;
exports.fixtureCompletionCheck = scheduler.fixtureCompletionCheck;
exports.gameweekAutoProcessing = scheduler.gameweekAutoProcessing;
exports.sendWeeklySummary = scheduler.sendWeeklySummary;
exports.aggregateApiUsage = scheduler.aggregateApiUsage;

const OTP_COLLECTION = "emailOtps";
const PASSWORD_RESET_COLLECTION = "passwordResetOtps";
const OTP_TTL_MS = 10 * 60 * 1000; // 10 minutes
const PASSWORD_RESET_TTL_MS = 15 * 60 * 1000; // 15 minutes
const emailServiceManager = new EmailServiceManager();

function isValidEmail(email) {
  return /.+@.+\..+/.test(email);
}

function generateOtp() {
  return String(randomInt(100000, 1000000)); // 6 digits
}

function isValidAge(birthDate) {
  const today = new Date();
  const birth = new Date(birthDate);
  const age = today.getFullYear() - birth.getFullYear();
  const monthDiff = today.getMonth() - birth.getMonth();

  if (monthDiff < 0 || (monthDiff === 0 && today.getDate() < birth.getDate())) {
    return age - 1 >= 18;
  }
  return age >= 18;
}

const ALLOWED_ADMIN_ROLES = ["support", "moderator", "admin", "super_admin"];

async function ensureSuperAdmin(uid) {
  if (!uid) throw new HttpsError("unauthenticated", "Unauthorized");
  const adminDoc = await admin.firestore().collection("adminUsers").doc(uid).get();
  if (!adminDoc.exists) throw new HttpsError("permission-denied", "Admin privileges required");
  const data = adminDoc.data() || {};
  if (data.isActive !== true || data.role !== "super_admin") {
    throw new HttpsError("permission-denied", "Super admin privileges required");
  }
  return data;
}

exports.requestEmailOtp = onCall(async (request) => {
  const email = String(request.data?.email || "").trim().toLowerCase();
  if (!isValidEmail(email)) {
    throw new Error("Invalid email");
  }

  // Rate limiting: Check if OTP was requested recently
  const existingOtp = await admin.firestore().collection(OTP_COLLECTION).doc(email).get();
  if (existingOtp.exists) {
    const data = existingOtp.data();
    const timeSinceLastRequest = Date.now() - data.createdAt;
    const minInterval = 30 * 1000; // 30 seconds minimum between requests

    if (timeSinceLastRequest < minInterval) {
      const remainingTime = Math.ceil((minInterval - timeSinceLastRequest) / 1000);
      throw new HttpsError("resource-exhausted", `Please wait ${remainingTime} seconds before requesting another code`);
    }
  }

  const code = generateOtp();
  const now = Date.now();

  // Store OTP in Firestore
  await admin.firestore().collection(OTP_COLLECTION).doc(email).set({
    code,
    createdAt: now,
    expiresAt: now + OTP_TTL_MS,
    attempts: 0,
    ipAddress: request?.rawRequest?.ip || "unknown",
    userAgent: request?.rawRequest?.headers?.["user-agent"] || "unknown",
  });

  try {
    // Send email with OTP if email service is configured
    if (emailServiceManager.isAnyServiceConfigured()) {
      await emailServiceManager.sendOTP(email, code);
      logger.info(`OTP sent successfully to ${email} using ${emailServiceManager.getCurrentService()}`);
    } else {
      logger.warn(`Email service not configured. OTP for ${email}: ${code}`);
    }

    return { ok: true, message: "OTP sent successfully" };
  } catch (error) {
    return { ok: true, message: "OTP generated; email delivery failed" };
  }
});

exports.verifyEmailOtp = onCall(async (request) => {
  const email = String(request.data?.email || "").trim().toLowerCase();
  const code = String(request.data?.code || "").trim();
  const displayName = String(request.data?.displayName || "").trim();
  const inviteCode = String(request.data?.inviteCode || "").trim();
  const isSignUp = request.data?.isSignUp || false;

  logger.info(`verifyEmailOtp: Start verification for ${email} (isSignUp: ${isSignUp})`);


  try {
    if (!isValidEmail(email) || !/^[0-9]{6}$/.test(code)) {
      logger.warn("verifyEmailOtp: Invalid request format", { email, code });
      throw new HttpsError("invalid-argument", "Invalid email or verification code format.");
    }

    // Verify OTP
    const ref = admin.firestore().collection(OTP_COLLECTION).doc(email);
    const snap = await ref.get();

    if (!snap.exists) {
      logger.warn(`verifyEmailOtp: OTP not found for ${email}`);
      throw new HttpsError("not-found", "Verification code not found. Please request a new OTP.");
    }

    const data = snap.data();
    const now = Date.now();

    // Check if OTP has expired
    if (now > data.expiresAt) {
      await ref.delete();
      logger.warn(`verifyEmailOtp: OTP expired for ${email}`);
      throw new HttpsError("deadline-exceeded", "Verification code expired. Please request a new OTP.");
    }

    // Check if too many attempts
    if (data.attempts >= 5) {
      await ref.delete();
      logger.warn(`verifyEmailOtp: Too many attempts for ${email}`);
      throw new HttpsError("resource-exhausted", "Too many incorrect attempts. Please request a new OTP.");
    }

    // Verify the code
    if (data.code !== code) {
      const attempts = (data.attempts || 0) + 1;
      await ref.update({ attempts });

      if (attempts >= 5) {
        await ref.delete();
        logger.warn(`verifyEmailOtp: Max attempts reached for ${email}`);
        throw new HttpsError("resource-exhausted", "Too many incorrect attempts. Please request a new OTP.");
      }

      const remainingAttempts = 5 - attempts;
      throw new HttpsError("invalid-argument", `Incorrect code. ${remainingAttempts} attempt${remainingAttempts === 1 ? "" : "s"} remaining.`);
    }

    // Validate invite code if provided
    if (inviteCode) {
      const inviteRef = admin.firestore().collection("users").where("inviteCode", "==", inviteCode.toUpperCase());
      const inviteSnap = await inviteRef.get();
      if (inviteSnap.empty) {
        logger.warn(`verifyEmailOtp: Invalid invite code ${inviteCode} used by ${email}`);
        throw new HttpsError("invalid-argument", "Invalid invite code. Please check and try again.");
      }
    }

    // Create or get user
    let userRecord;
    let isNewUser = false;

    try {
      userRecord = await admin.auth().getUserByEmail(email);
      // User exists - sign-in logic
      if (isSignUp) {
        logger.warn(`verifyEmailOtp: User ${email} already exists during sign-up`);
        throw new HttpsError("already-exists", "An account with this email already exists. Please sign in instead.");
      }
    } catch (authError) {
      // Re-throw our custom already-exists error if it was just thrown
      if (authError instanceof HttpsError) throw authError;

      // User doesn't exist - register logic
      if (!isSignUp) {
        logger.warn(`verifyEmailOtp: No account found for ${email} during sign-in`);
        throw new HttpsError("not-found", "No account found with this email. Please sign up instead.");
      }

      isNewUser = true;
      try {
        userRecord = await admin.auth().createUser({
          email,
          emailVerified: true,
          displayName: displayName || undefined,
        });
        logger.info(`verifyEmailOtp: Created new user ${userRecord.uid} for ${email}`);
      } catch (createError) {
        logger.error(`verifyEmailOtp: Failed to create user ${email}:`, createError);
        throw new HttpsError("internal", `Failed to create user account: ${createError.message}`);
      }
    }

    // Store/Update user data in Firestore
    const userData = {
      uid: userRecord.uid,
      email: email,
      ...(displayName && { displayName }),
      ...(inviteCode && { inviteCode }),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      lastSignIn: admin.firestore.FieldValue.serverTimestamp(),
    };

    if (isNewUser) {
      userData.createdAt = admin.firestore.FieldValue.serverTimestamp();
      userData.isAgeVerified = true;
      userData.signupMethod = "otp";
      userData.onboardingCompleted = false;
    }

    try {
      await admin.firestore().collection("users").doc(userRecord.uid).set(userData, { merge: true });
    } catch (firestoreError) {
      logger.error(`verifyEmailOtp: Firestore error for ${userRecord.uid}:`, firestoreError);
      throw new HttpsError("internal", "Failed to save user profile data.");
    }

    // Clean up successfully used OTP
    await ref.delete();

    // Generate custom token
    let customToken;
    try {
      customToken = await admin.auth().createCustomToken(userRecord.uid);
    } catch (tokenError) {
      if (tokenError.code === "auth/insufficient-permission") {
        logger.error(`verifyEmailOtp: IAM Permission error during custom token creation for ${email}. ` +
          "Ensure the service account has the 'Service Account Token Creator' role.", tokenError);
        throw new HttpsError("permission-denied", "Server configuration error: Missing IAM permissions for token creation.");
      }
      throw tokenError;
    }

    logger.info(`verifyEmailOtp: Success for ${email} (New: ${isNewUser})`);
    return {
      customToken,
      user: userData,
      message: isNewUser ? "Account created successfully" : "Signed in successfully",
      isNewUser: isNewUser,
    };

  } catch (error) {
    // If it's already an HttpsError, just re-throw it
    if (error instanceof HttpsError) {
      throw error;
    }

    // Otherwise, wrap it in a generic internal error
    logger.error(`verifyEmailOtp: Unhandled error for ${email}:`, error);
    throw new HttpsError("internal", error.message || "An unexpected error occurred during verification.");
  }
});

// New function to check if email exists for sign-up validation
exports.checkEmailExists = onCall(async (request) => {
  const email = String(request.data?.email || "").trim().toLowerCase();
  if (!isValidEmail(email)) {
    logger.warn(`checkEmailExists: Invalid email format ${email}`);
    throw new HttpsError("invalid-argument", "Invalid email format.");
  }

  try {
    await admin.auth().getUserByEmail(email);
    return { exists: true, message: "Email already registered" };
  } catch (e) {
    return { exists: false, message: "Email available for registration" };
  }
});

exports.generateInviteLink = onCall(async (request) => {
  const auth = request.auth;
  if (!auth?.uid) {
    throw new Error("Unauthenticated");
  }
  const domain = process.env.DYNAMIC_LINK_PREFIX || process.env.INVITE_LINK_PREFIX || "https://fantora.app.link";
  const url = `${domain}/invite?ref=${encodeURIComponent(auth.uid)}`;
  return { url };
});

exports.validateInviteCode = onCall(async (request) => {
  const inviteCode = String(request.data?.inviteCode || "").trim().toUpperCase();

  if (!inviteCode || inviteCode.length !== 8) {
    throw new Error("Invalid invite code format");
  }

  try {
    const inviteRef = admin.firestore().collection("users").where("inviteCode", "==", inviteCode);
    const inviteSnap = await inviteRef.get();

    if (inviteSnap.empty) {
      return { valid: false, message: "Invalid invite code" };
    }

    const userData = inviteSnap.docs[0].data();
    return {
      valid: true,
      message: "Valid invite code",
      referrerId: inviteSnap.docs[0].id,
      referrerName: userData.displayName || "Unknown User",
    };
  } catch (error) {
    logger.error("Error validating invite code:", error);
    throw new Error("Failed to validate invite code");
  }
});

// Password Reset Functions
exports.requestPasswordResetOtp = onCall(async (request) => {
  const email = String(request.data?.email || "").trim().toLowerCase();
  if (!isValidEmail(email)) {
    throw new HttpsError("invalid-argument", "Invalid email address");
  }

  // Check if user exists
  try {
    await admin.auth().getUserByEmail(email);
  } catch (e) {
    logger.warn(`Password reset OTP requested for non-existent email: ${email}`);
    throw new HttpsError("not-found", "No user found with this email address");
  }

  const code = generateOtp();
  const now = Date.now();

  // Store password reset OTP in Firestore
  await admin.firestore().collection(PASSWORD_RESET_COLLECTION).doc(email).set({
    code,
    createdAt: now,
    expiresAt: now + PASSWORD_RESET_TTL_MS,
    attempts: 0,
  });

  try {
    // Send email with OTP if email service is configured
    if (emailServiceManager.isAnyServiceConfigured()) {
      await emailServiceManager.sendPasswordResetOTP(email, code);
      logger.info(`Password reset OTP sent successfully to ${email} using ${emailServiceManager.getCurrentService()}`);
    } else {
      logger.warn(`Email service not configured. Password reset OTP for ${email}: ${code}`);
    }

    return { ok: true, message: "Password reset code sent successfully" };
  } catch (error) {
    logger.error(`Failed to send password reset OTP to ${email}:`, error);
    // Clean up stored OTP if email fails
    await admin.firestore().collection(PASSWORD_RESET_COLLECTION).doc(email).delete();
    throw new HttpsError("internal", "Failed to send password reset code. Please try again.");
  }
});

exports.requestPasswordResetLink = onCall(async (request) => {
  const email = String(request.data?.email || "").trim().toLowerCase();
  const baseUrl = String(request.data?.baseUrl || "").trim();

  if (!isValidEmail(email)) {
    throw new HttpsError("invalid-argument", "Invalid email address");
  }

  // Check if user exists
  let userRecord;
  try {
    userRecord = await admin.auth().getUserByEmail(email);
  } catch (e) {
    logger.warn(`Password reset requested for non-existent email: ${email}`);
    // For security, still return success or a generic message if desired,
    // but here we follow the existing pattern of being explicit.
    throw new HttpsError("not-found", "No user found with this email address");
  }

  const token = randomBytes(32).toString("hex");
  const now = Date.now();
  const expiresAt = now + (60 * 60 * 1000); // 1 hour

  await admin.firestore().collection("passwordResetTokens").doc(token).set({
    email,
    createdAt: now,
    expiresAt,
  });

  // Construct the reset link
  // Ensure baseUrl ends with the correct path for the admin panel to handle it
  const urlSeparator = baseUrl.includes("?") ? "&" : "?";
  const resetLink = `${baseUrl}${urlSeparator}resetToken=${token}&resetEmail=${email}`;

  try {
    const emailManager = new EmailServiceManager();
    if (emailManager.isAnyServiceConfigured()) {
      await emailManager.sendPasswordResetLink(email, resetLink, userRecord.displayName || email.split("@")[0]);
      logger.info(`Password reset link sent successfully to ${email}`);
    } else {
      logger.warn(`Email service not configured. Reset link for ${email}: ${resetLink}`);
    }

    return { ok: true, message: "Password reset link sent successfully" };
  } catch (error) {
    logger.error(`Failed to send password reset link to ${email}:`, error);
    throw new HttpsError("internal", "Failed to send reset email. Please try again later.");
  }
});

exports.verifyPasswordResetToken = onCall(async (request) => {
  const email = String(request.data?.email || "").trim().toLowerCase();
  const token = String(request.data?.token || "").trim();

  if (!email || !token) {
    throw new HttpsError("invalid-argument", "Missing email or token");
  }

  const ref = admin.firestore().collection("passwordResetTokens").doc(token);
  const snap = await ref.get();

  if (!snap.exists) {
    throw new HttpsError("not-found", "Invalid or expired reset link");
  }

  const data = snap.data();
  if (data.email !== email || Date.now() > data.expiresAt) {
    if (Date.now() > data.expiresAt) {
      await ref.delete();
    }
    throw new HttpsError("deadline-exceeded", "Reset link has expired or is invalid");
  }

  // Successful verification - set the verification doc
  // This allows the resetPassword function to proceed
  await admin.firestore().collection("passwordResetVerifications").doc(email).set({
    verified: true,
    verifiedAt: Date.now(),
    expiresAt: Date.now() + (15 * 60 * 1000), // 15 minutes to actually reset the password
  });

  // Delete the token so it can't be reused for verification
  await ref.delete();

  return { ok: true, message: "Token verified successfully" };
});

// Email Service Management Functions
exports.getEmailServiceStatus = onCall(async (request) => {
  try {
    const status = emailServiceManager.getServiceStatus();
    logger.info("Email service status:", status);

    return {
      ok: true,
      status: status,
      message: `Current service: ${status.current}, Available services: ${emailServiceManager.getAvailableServices().join(", ")}`,
    };
  } catch (error) {
    logger.error("Failed to get email service status:", error);
    return {
      ok: false,
      error: error.message,
    };
  }
});

exports.switchEmailService = onCall(async (request) => {
  const serviceName = String(request.data?.service || "").toLowerCase();

  if (!serviceName || !["gmail", "sendgrid"].includes(serviceName)) {
    throw new Error("Invalid service name. Use 'gmail' or 'sendgrid'");
  }

  try {
    const success = serviceName === "sendgrid" ?
      emailServiceManager.switchToSendGrid() :
      emailServiceManager.switchToGmail();

    if (success) {
      logger.info(`Email service switched to: ${serviceName}`);
      return {
        ok: true,
        message: `Email service switched to ${serviceName}`,
        currentService: emailServiceManager.getCurrentService(),
      };
    } else {
      throw new Error(`Failed to switch to ${serviceName}. Service not configured.`);
    }
  } catch (error) {
    logger.error(`Failed to switch email service to ${serviceName}:`, error);
    throw error;
  }
});

exports.getAvailableEmailServices = onCall(async (request) => {
  try {
    const availableServices = emailServiceManager.getAvailableServices();
    const currentService = emailServiceManager.getCurrentService();

    return {
      ok: true,
      availableServices: availableServices,
      currentService: currentService,
      message: `Available services: ${availableServices.join(", ")}, Current: ${currentService}`,
    };
  } catch (error) {
    logger.error("Failed to get available email services:", error);
    return {
      ok: false,
      error: error.message,
    };
  }
});

exports.verifyPasswordResetOtp = onCall(async (request) => {
  const email = String(request.data?.email || "").trim().toLowerCase();
  const code = String(request.data?.code || "").trim();

  if (!isValidEmail(email) || !/^[0-9]{6}$/.test(code)) {
    throw new HttpsError("invalid-argument", "Invalid email or verification code format.");
  }

  try {
    // Verify OTP
    const ref = admin.firestore().collection(PASSWORD_RESET_COLLECTION).doc(email);
    const snap = await ref.get();
    if (!snap.exists) {
      throw new HttpsError("not-found", "Code not found. Request a new password reset code.");
    }
    const data = snap.data();
    const now = Date.now();
    if (now > data.expiresAt) {
      await ref.delete();
      throw new HttpsError("deadline-exceeded", "Code expired. Request a new password reset code.");
    }
    if (data.code !== code) {
      const attempts = (data.attempts || 0) + 1;
      await ref.update({ attempts });
      throw new HttpsError("invalid-argument", "Incorrect code");
    }

    // OTP is verified - don't delete yet, wait for successful completion

    // Instead of custom token, return success and store verification in Firestore
    // This avoids the IAM permission issue
    await admin.firestore().collection("passwordResetVerifications").doc(email).set({
      verified: true,
      verifiedAt: now,
      expiresAt: now + (5 * 60 * 1000), // 5 minutes
    });

    // Now that verification is stored, clean up the OTP
    await ref.delete();

    return {
      ok: true,
      message: "Code verified successfully. You can now reset your password.",
      verificationId: email, // Use email as verification ID
    };
  } catch (error) {
    if (error instanceof HttpsError) {
      throw error;
    }
    logger.error(`verifyPasswordResetOtp: Unhandled error for ${email}:`, error);
    throw new HttpsError("internal", "Unable to verify reset code. Please try again.");
  }
});

exports.createAdminInvite = onCall(async (request) => {
  const auth = request.auth;
  if (!auth) {
    throw new HttpsError("unauthenticated", "Unauthorized");
  }

  await ensureSuperAdmin(auth.uid);

  const email = String(request.data?.email || "").trim().toLowerCase();
  const role = String(request.data?.role || "admin").trim();
  const expiresInDays = Number(request.data?.expiresInDays || 7);

  if (!isValidEmail(email)) {
    throw new HttpsError("invalid-argument", "Invalid email");
  }
  if (!ALLOWED_ADMIN_ROLES.includes(role)) {
    throw new HttpsError("invalid-argument", "Invalid role");
  }

  // Check if an invite already exists for this email
  const existingInvites = await admin.firestore().collection("adminInvites")
    .where("email", "==", email)
    .where("used", "==", false)
    .get();

  if (!existingInvites.empty) {
    // Delete existing unused invites to allow re-inviting
    const batch = admin.firestore().batch();
    existingInvites.docs.forEach((doc) => {
      batch.delete(doc.ref);
    });
    await batch.commit();
    logger.info(`Deleted ${existingInvites.size} existing unused invites for ${email}`);
  }

  // Check if user is already an admin
  const existingAdmin = await admin.firestore().collection("adminUsers")
    .where("email", "==", email)
    .limit(1)
    .get();

  if (!existingAdmin.empty) {
    throw new HttpsError("already-exists", `${email} is already an admin`);
  }

  const token = randomBytes(24).toString("hex");
  const overrideUrl = String(request.data?.baseUrl || "").trim();
  const expiresAt = admin.firestore.Timestamp.fromDate(
    new Date(Date.now() + expiresInDays * 24 * 60 * 60 * 1000),
  );

  await admin.firestore().collection("adminInvites").doc(token).set({
    email,
    role,
    used: false,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    expiresAt,
    createdBy: auth.uid,
  });

  const baseUrl = overrideUrl ||
    process.env.ADMIN_INVITE_URL ||
    "https://gospeed-hub.web.app/#/admin/register";
  const inviteLink = `${baseUrl}?token=${token}`;

  if (emailServiceManager.isAnyServiceConfigured()) {
    try {
      await emailServiceManager.sendAdminInvite(email, inviteLink, role);
      logger.info(`Admin invite email sent to ${email}`);
    } catch (error) {
      logger.error("Failed to send admin invite email:", error);
    }
  } else {
    logger.warn(`Email service not configured. Admin invite link: ${inviteLink}`);
  }

  return {
    ok: true,
    token,
    inviteLink,
  };
});

exports.createAdminUser = onCall(async (request) => {
  try {
    const auth = request.auth;
    if (!auth) {
      logger.error("createAdminUser: No authentication provided");
      throw new HttpsError("unauthenticated", "Unauthorized");
    }

    logger.info(`createAdminUser: Request from user ${auth.uid}`);

    // Verify super admin permissions
    await ensureSuperAdmin(auth.uid);
    logger.info(`createAdminUser: Super admin verification passed for ${auth.uid}`);

    const email = String(request.data?.email || "").trim().toLowerCase();
    const password = String(request.data?.password || "").trim();
    const displayName = String(request.data?.displayName || "").trim();
    const role = String(request.data?.role || "admin").trim();
    const baseUrl = String(request.data?.baseUrl || "").trim();

    logger.info(`createAdminUser: Creating admin user with email: ${email}, role: ${role}`);

    if (!isValidEmail(email)) {
      throw new HttpsError("invalid-argument", "Invalid email");
    }

    if (password.length < 6) {
      throw new HttpsError("invalid-argument", "Password must be at least 6 characters long");
    }

    if (!ALLOWED_ADMIN_ROLES.includes(role)) {
      throw new HttpsError("invalid-argument", "Invalid role");
    }

    const rolePermissions = {
      "support": ["view_users", "view_logs"],
      "moderator": ["view_users", "view_logs", "manage_users", "view_awards"],
      "admin": ["view_users", "view_logs", "manage_users", "view_awards", "manage_awards", "view_analytics", "manage_data"],
      "super_admin": ["*"], // All permissions
    };

    // Check if email already exists in adminUsers collection
    const db = admin.firestore();
    const existingAdminQuery = await db.collection("adminUsers")
      .where("email", "==", email)
      .limit(1)
      .get();

    if (!existingAdminQuery.empty) {
      const existingAdmin = existingAdminQuery.docs[0];
      const existingData = existingAdmin.data();
      logger.warn(`createAdminUser: Email ${email} already exists in adminUsers collection (doc ID: ${existingAdmin.id}, userId: ${existingData.userId || "N/A"})`);
      throw new HttpsError("already-exists", `An admin user with email ${email} already exists`);
    }

    let userRecord;
    let isNewUser = false;

    // Check if Firebase Auth user already exists
    try {
      userRecord = await admin.auth().getUserByEmail(email);
      // User exists in Firebase Auth - check if userId already has an adminUsers document
      const existingAdminDoc = await db.collection("adminUsers").doc(userRecord.uid).get();
      if (existingAdminDoc.exists) {
        const existingData = existingAdminDoc.data();
        const existingEmail = existingData?.email?.toLowerCase().trim();
        if (existingEmail === email) {
          // Same email, same user - this is a duplicate attempt
          logger.warn(`createAdminUser: Admin user with email ${email} and userId ${userRecord.uid} already exists`);
          throw new HttpsError("already-exists", `An admin user with email ${email} already exists`);
        } else {
          // Different email for same userId - this shouldn't happen, but handle it
          logger.warn(`createAdminUser: UserId ${userRecord.uid} already has adminUsers doc with different email: ${existingEmail}`);
          throw new HttpsError("already-exists", `This user account is already an admin with email ${existingEmail}. Cannot assign different email.`);
        }
      }
      // User exists in Firebase Auth but not in adminUsers - this is okay, we'll create the adminUsers doc
      // Update password and display name if needed
      const updateData = { password: password };
      if (displayName && displayName.length > 0) {
        updateData.displayName = displayName;
      }
      await admin.auth().updateUser(userRecord.uid, updateData);
      logger.info(`Updated existing Firebase Auth user ${userRecord.uid} with admin privileges`);
    } catch (e) {
      if (e.code === "auth/user-not-found") {
        // User doesn't exist in Firebase Auth, create new one
        const createData = {
          email: email,
          password: password,
          emailVerified: false,
        };
        if (displayName && displayName.length > 0) {
          createData.displayName = displayName;
        }
        userRecord = await admin.auth().createUser(createData);
        isNewUser = true;
        logger.info(`Created new Firebase Auth user: ${email} (${userRecord.uid})`);
      } else if (e instanceof HttpsError) {
        // Rethrow HttpsErrors
        throw e;
      } else if (e.message && (e.message.includes("already exists") || e.message.includes("already an admin"))) {
        throw new HttpsError("already-exists", e.message);
      } else {
        logger.error(`Error checking/creating Firebase Auth user: ${e.code} - ${e.message}`);
        throw new HttpsError("internal", e.message || "Failed to create user");
      }
    }

    // Create adminUsers document in Firestore (we've verified it doesn't exist above)
    const adminUserData = {
      userId: userRecord.uid,
      email: email,
      displayName: displayName || email.split("@")[0],
      role: role,
      permissions: rolePermissions[role] || [],
      isActive: true,
      mustChangePassword: true, // Force password change on first login
      createdBy: auth.uid,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    };

    await db.collection("adminUsers").doc(userRecord.uid).set(adminUserData);
    logger.info(`Admin user document created in Firestore: ${email} (${userRecord.uid})`);

    // Also create/update a basic document in the 'users' collection 
    // to ensure unified user counting and search works at scale.
    try {
      const userData = {
        uid: userRecord.uid,
        email: email,
        displayName: displayName || email.split("@")[0],
        userType: "admin",
        isAdmin: true,
        isSuspended: false,
        isBanned: false,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        lastLogin: admin.firestore.FieldValue.serverTimestamp(),
      };

      // Use set with merge: true to avoid overwriting existing non-admin data 
      // if the user already exists in the users collection.
      await db.collection("users").doc(userRecord.uid).set(userData, { merge: true });
      logger.info(`Unified user document created/updated in 'users' collection for ${userRecord.uid}`);
    } catch (userDocError) {
      logger.warn(`Failed to create unified user document for ${userRecord.uid}:`, userDocError);
      // Don't fail the whole process if this secondary write fails, but log it.
    }

    // Set custom claims for Firebase Auth (optional but helpful)
    try {
      await admin.auth().setCustomUserClaims(userRecord.uid, {
        role: role,
        admin: true,
      });
      logger.info(`Custom claims set for user ${userRecord.uid}`);
    } catch (claimsError) {
      logger.warn(`Failed to set custom claims for ${userRecord.uid}:`, claimsError);
      // Don't fail - custom claims are optional
    }

    logger.info(`createAdminUser: Successfully created admin user ${email} (${userRecord.uid})`);

    // Send account details email
    try {
      const emailManager = new EmailServiceManager();
      if (emailManager.isAnyServiceConfigured()) {
        await emailManager.sendAdminAccountDetails(
          email,
          password,
          role,
          displayName || email.split("@")[0],
          baseUrl,
        );
        logger.info(`Sent account details email to ${email}`);
      } else {
        logger.warn(`Email service not configured. Could not send account details to ${email}`);
      }
    } catch (emailError) {
      logger.error(`Error sending account details email to ${email}:`, emailError);
      // We don't fail the whole operation if email fails
    }

    return {
      ok: true,
      message: "Admin user created successfully",
      userId: userRecord.uid,
      email: email,
      role: role,
      isNewUser: isNewUser,
    };
  } catch (error) {
    // Log full error details for debugging
    logger.error("createAdminUser: Full error details:", {
      message: error.message,
      code: error.code,
      stack: error.stack,
      name: error.name,
    });
    logger.error("Error creating admin user:", error);

    // Extract meaningful error message
    let errorMessage = "Failed to create admin user";

    if (error instanceof Error) {
      errorMessage = error.message || errorMessage;
    } else if (typeof error === "string") {
      errorMessage = error;
    } else if (error && typeof error === "object") {
      errorMessage = error.message || error.code || errorMessage;
    }

    // Handle specific Firebase Auth errors
    if (error && error.code) {
      switch (error.code) {
        case "auth/email-already-exists":
          errorMessage = "An account with this email already exists";
          break;
        case "auth/invalid-email":
          errorMessage = "Invalid email address";
          break;
        case "auth/invalid-password":
          errorMessage = "Invalid password. Password must be at least 6 characters";
          break;
        case "auth/weak-password":
          errorMessage = "Password is too weak. Please use a stronger password";
          break;
        case "auth/operation-not-allowed":
          errorMessage = "Operation not allowed";
          break;
        default:
          if (error.code.startsWith("auth/")) {
            errorMessage = `Authentication error: ${error.message || error.code}`;
          }
      }
    }

    // Handle error message about existing admin user (from our check above)
    if (errorMessage && errorMessage.includes("already exists")) {
      // Error message is already user-friendly from our check
    }

    if (error instanceof HttpsError) {
      throw error;
    }
    throw new HttpsError("internal", errorMessage);
  }
});

/**
 * Cloud Function to update admin profile (display name and password)
 */
exports.updateAdminProfile = onCall(async (request) => {
  try {
    const auth = request.auth;
    if (!auth) {
      throw new Error("Unauthorized");
    }

    const { displayName, newPassword } = request.data;
    const uid = auth.uid;

    const db = admin.firestore();
    const adminDoc = await db.collection("adminUsers").doc(uid).get();

    if (!adminDoc.exists) {
      throw new Error("Admin user not found");
    }

    const updates = {};
    const authUpdates = {};

    if (displayName && displayName.trim().length > 0) {
      updates.displayName = displayName.trim();
      authUpdates.displayName = displayName.trim();
    }

    if (newPassword && newPassword.trim().length >= 6) {
      authUpdates.password = newPassword.trim();
      updates.mustChangePassword = false; // Clear the flag if password is changed
    }

    // Update Firebase Auth if needed
    if (Object.keys(authUpdates).length > 0) {
      await admin.auth().updateUser(uid, authUpdates);
    }

    // Update Firestore if needed
    if (Object.keys(updates).length > 0) {
      updates.updatedAt = admin.firestore.FieldValue.serverTimestamp();
      await db.collection("adminUsers").doc(uid).update(updates);
    }

    return {
      ok: true,
      message: "Profile updated successfully",
    };
  } catch (error) {
    logger.error("Error updating admin profile:", error);
    throw new Error(error.message || "Failed to update profile");
  }
});

exports.resetPassword = onCall(async (request) => {
  const email = String(request.data?.email || "").trim().toLowerCase();
  const newPassword = String(request.data?.newPassword || "").trim();

  if (!isValidEmail(email)) {
    throw new HttpsError("invalid-argument", "Invalid email address");
  }

  if (newPassword.length < 6) {
    throw new HttpsError("invalid-argument", "Password must be at least 6 characters long");
  }

  try {
    // Verify the password reset verification exists and is valid
    const verificationRef = admin.firestore().collection("passwordResetVerifications").doc(email);
    const verificationSnap = await verificationRef.get();

    if (!verificationSnap.exists) {
      throw new HttpsError("not-found", "Password reset verification not found. Please request a new link.");
    }

    const verificationData = verificationSnap.data();
    const now = Date.now();

    if (!verificationData.verified || now > verificationData.expiresAt) {
      await verificationRef.delete();
      throw new HttpsError("deadline-exceeded", "Password reset verification expired. Please request a new link.");
    }

    // Get user by email and update password
    const userRecord = await admin.auth().getUserByEmail(email);
    await admin.auth().updateUser(userRecord.uid, {
      password: newPassword,
    });

    // Clean up verification
    await verificationRef.delete();

    logger.info(`Password reset successfully for user ${userRecord.uid}`);
    return { ok: true, message: "Password reset successfully" };
  } catch (error) {
    if (error instanceof HttpsError) throw error;
    logger.error("Error resetting password:", error);
    throw new HttpsError("internal", error.message || "Failed to reset password. Please try again.");
  }
});

// User Email Preferences Functions
exports.updateEmailPreferences = onCall(async (request) => {
  const auth = request.auth;
  if (!auth?.uid) {
    throw new Error("Unauthenticated");
  }

  const { preferences } = request.data || {};

  if (!preferences || typeof preferences !== "object") {
    throw new Error("Invalid preferences object");
  }

  try {
    // Validate preferences structure
    const validPreferences = {
      weeklySummary: Boolean(preferences.weeklySummary),
      gameweekReminders: Boolean(preferences.gameweekReminders),
      transferDeadlines: Boolean(preferences.transferDeadlines),
      leagueUpdates: Boolean(preferences.leagueUpdates),
    };

    // Update user document with email preferences
    await admin.firestore().collection("users").doc(auth.uid).update({
      emailNotifications: validPreferences,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    logger.info(`Email preferences updated for user ${auth.uid}:`, validPreferences);

    return {
      success: true,
      message: "Email preferences updated successfully",
      preferences: validPreferences,
    };
  } catch (error) {
    logger.error("Error updating email preferences:", error);
    throw new Error("Failed to update email preferences. Please try again.");
  }
});

exports.getEmailPreferences = onCall(async (request) => {
  const auth = request.auth;
  if (!auth?.uid) {
    throw new Error("Unauthenticated");
  }

  try {
    const userDoc = await admin.firestore().collection("users").doc(auth.uid).get();

    if (!userDoc.exists) {
      throw new Error("User not found");
    }

    const userData = userDoc.data();
    const preferences = userData.emailNotifications || {
      weeklySummary: true,
      gameweekReminders: true,
      transferDeadlines: true,
      leagueUpdates: true,
    };

    return {
      success: true,
      preferences: preferences,
    };
  } catch (error) {
    logger.error("Failed to get email preferences:", error);
    throw new Error("Failed to get email preferences");
  }
});

// Analytics Functions
exports.trackUserDevice = onDocumentCreated("userSessions/{sessionId}", async (event) => {
  const snapshot = event.data;
  if (!snapshot) {
    return;
  }

  const sessionData = snapshot.data();
  const userId = sessionData.userId;
  const platform = sessionData.platform;

  if (!userId || !platform) {
    return;
  }

  try {
    const userDeviceRef = admin.firestore().collection("userDevices").doc(userId);
    const normalizedPlatform = platform.toLowerCase();

    // Prepare device info update
    // We store device info under a specific platform key to avoid overwriting info from other platforms
    const deviceUpdate = {};

    // Extract useful device details from session
    const deviceInfo = {
      lastSeen: admin.firestore.FieldValue.serverTimestamp(),
      deviceName: sessionData.deviceName || null,
      deviceModel: sessionData.deviceModel || null,
      osVersion: sessionData.osVersion || null,
      appVersion: sessionData.appVersion || null,
      deviceId: sessionData.deviceId || null, // If available
    };

    // Add to the specific platform in the devices map
    deviceUpdate[`devices.${normalizedPlatform}`] = deviceInfo;

    // Add platform to the array of platforms
    deviceUpdate.platforms = admin.firestore.FieldValue.arrayUnion(normalizedPlatform);

    // Update main timestamps
    deviceUpdate.lastUpdated = admin.firestore.FieldValue.serverTimestamp();
    deviceUpdate.userId = userId; // Ensure userId is set on new docs

    // Perform the update (merge: true is implied by dot notation for nested fields in update,
    // but we use set with merge for safety on new documents)
    await userDeviceRef.set(deviceUpdate, { merge: true });

    logger.info(`Tracked device for user ${userId}: ${normalizedPlatform}`);
  } catch (error) {
    logger.error(`Error tracking device for user ${userId}:`, error);
  }
});


// -----------------------------------------------------------------------------
// SCHEDULED AUTOMATION TASKS (Cron Jobs)
// -----------------------------------------------------------------------------

// 1. Daily Gameweek Update
// Updates gameweek data from FPL API
exports.scheduledGameweekUpdate = onSchedule({
  schedule: "0 6 * * *", // Daily at 6:00 AM
  timeZone: "UTC",
  memory: "256MiB",
  timeoutSeconds: 300,
}, async (event) => {
  try {
    logger.info("Executing scheduled task: Daily Gameweek Update (0 6 * * *)");
    const InternalSchedulerService = require("./services/InternalSchedulerService");
    const scheduler = new InternalSchedulerService();
    await scheduler.runDailyGameweekUpdate();
    logger.info("Completed scheduled task: Daily Gameweek Update");
  } catch (error) {
    logger.error("Error in scheduledGameweekUpdate:", error);
  }
});

// 2. Weekly Gameweek Scoring & Rankings
// Processes completed gameweeks
exports.scheduledGameweekAutoProcessing = onSchedule({
  schedule: "0 2 * * *", // Daily at 2:00 AM
  timeZone: "UTC",
  memory: "512MiB", // May process many users, so higher memory
  timeoutSeconds: 540, // Max processing time
}, async (event) => {
  try {
    logger.info("Executing scheduled task: Gameweek Auto Processing (0 2 * * *)");
    const AutomationService = require("./services/AutomationService");
    const automation = new AutomationService();
    await automation.runDailyPointsCalculation();
    logger.info("Completed scheduled task: Gameweek Auto Processing");
  } catch (error) {
    logger.error("Error in scheduledGameweekAutoProcessing:", error);
  }
});

// 3. Fixture Completion Check
// Checks and completes finished fixtures
exports.scheduledFixtureCompletionCheck = onSchedule({
  schedule: "0 16 * * *", // Daily at 4:00 PM
  timeZone: "UTC",
  memory: "256MiB",
  timeoutSeconds: 300,
}, async (event) => {
  try {
    logger.info("Executing scheduled task: Fixture Completion Check (0 16 * * *)");
    const AutomationService = require("./services/AutomationService");
    const automation = new AutomationService();
    await automation.runFixtureCompletionCheck();
    logger.info("Completed scheduled task: Fixture Completion Check");
  } catch (error) {
    logger.error("Error in scheduledFixtureCompletionCheck:", error);
  }
});

// 4. Draft Reminders & Cleanup
// Sends push notifications to users with incomplete drafts and cleans old ones
exports.scheduledDraftReminders = onSchedule({
  schedule: "0 10 * * *", // Daily at 10:00 AM
  timeZone: "UTC",
  memory: "256MiB",
  timeoutSeconds: 300,
}, async (event) => {
  try {
    logger.info("Executing scheduled task: Draft Reminders (0 10 * * *)");
    const DraftReminderService = require("./services/DraftReminderService");
    const draftService = new DraftReminderService();
    await draftService.checkIncompleteDrafts();
    logger.info("Completed scheduled task: Draft Reminders");
  } catch (error) {
    logger.error("Error in scheduledDraftReminders:", error);
  }
});

// Draft Cleanup runs separately
exports.scheduledDraftCleanup = onSchedule({
  schedule: "0 2 * * *", // Daily at 2:00 AM
  timeZone: "UTC",
  memory: "256MiB",
  timeoutSeconds: 300,
}, async (event) => {
  try {
    logger.info("Executing scheduled task: Draft Cleanup (0 2 * * *)");
    const DraftReminderService = require("./services/DraftReminderService");
    const draftService = new DraftReminderService();
    await draftService.cleanupOldDrafts();
    logger.info("Completed scheduled task: Draft Cleanup");
  } catch (error) {
    logger.error("Error in scheduledDraftCleanup:", error);
  }
});

// 5. Inactivity Reminders & Cleanup
// Sends reminders to inactive users
exports.scheduledInactivityReminders = onSchedule({
  schedule: "0 12 * * *", // Daily at 12:00 PM (noon)
  timeZone: "UTC",
  memory: "256MiB",
  timeoutSeconds: 300,
}, async (event) => {
  try {
    logger.info("Executing scheduled task: Inactivity Reminders (0 12 * * *)");
    const InactivityReminderService = require("./services/InactivityReminderService");
    const inactivityService = new InactivityReminderService();
    await inactivityService.checkInactiveUsers();
    logger.info("Completed scheduled task: Inactivity Reminders");
  } catch (error) {
    logger.error("Error in scheduledInactivityReminders:", error);
  }
});

exports.scheduledInactivityCleanup = onSchedule({
  schedule: "0 15 * * *", // Daily at 3:00 PM
  timeZone: "UTC",
  memory: "256MiB",
  timeoutSeconds: 300,
}, async (event) => {
  try {
    logger.info("Executing scheduled task: Inactivity Data Cleanup (0 15 * * *)");
    const InactivityReminderService = require("./services/InactivityReminderService");
    const inactivityService = new InactivityReminderService();
    await inactivityService.cleanupInactivityData();
    logger.info("Completed scheduled task: Inactivity Data Cleanup");
  } catch (error) {
    logger.error("Error in scheduledInactivityCleanup:", error);
  }
});

// 6. Prediction Open Notifications
// Sends push notifications when predictions window opens
exports.scheduledPredictionNotifications = onSchedule({
  schedule: "0 9 * * *", // Daily at 9:00 AM
  timeZone: "UTC",
  memory: "256MiB",
  timeoutSeconds: 300,
}, async (event) => {
  try {
    logger.info("Executing scheduled task: Prediction Open Notifications (0 9 * * *)");
    const PredictionNotificationService = require("./services/PredictionNotificationService");
    const predictionService = new PredictionNotificationService();
    await predictionService.checkAndNotifyPredictionsOpen();
    logger.info("Completed scheduled task: Prediction Open Notifications");
  } catch (error) {
    logger.error("Error in scheduledPredictionNotifications:", error);
  }
});

// 7. Data Health Monitoring
// Monitors data health and auto-fixes issues
exports.scheduledDataHealthMonitoring = onSchedule({
  schedule: "0 1 * * *", // Daily at 1:00 AM
  timeZone: "UTC",
  memory: "256MiB",
  timeoutSeconds: 300,
}, async (event) => {
  try {
    logger.info("Executing scheduled task: Data Health Monitoring (0 1 * * *)");
    const AutomationService = require("./services/AutomationService");
    const automation = new AutomationService();
    await automation.runDataHealthMonitoring();
    logger.info("Completed scheduled task: Data Health Monitoring");
  } catch (error) {
    logger.error("Error in scheduledDataHealthMonitoring:", error);
  }
});

// 8. Real-time Scoring Check
// Checks real-time scoring updates (fallback safety net)
exports.scheduledRealtimeScoringCheck = onSchedule({
  schedule: "0 14 * * *", // Daily at 2:00 PM
  timeZone: "UTC",
  memory: "256MiB",
  timeoutSeconds: 300,
}, async (event) => {
  try {
    logger.info("Executing scheduled task: Real-time Scoring Check (0 14 * * *)");
    const AutomationService = require("./services/AutomationService");
    const automation = new AutomationService();
    await automation.runRealtimeScoringCheck();
    logger.info("Completed scheduled task: Real-time Scoring Check");
  } catch (error) {
    logger.error("Error in scheduledRealtimeScoringCheck:", error);
  }
});

// 9. Weekly Summary Email Functions (Existing)
exports.sendWeeklySummaryEmails = onSchedule({
  schedule: "0 9 * * 1", // Every Monday at 9 AM
  timeZone: "Europe/London",
  memory: "256MiB", // Reduced from 1GiB - IO-bound job doesn't need high memory
  timeoutSeconds: 300, // Reduced from 540 - 5 minutes sufficient with batching
}, async (event) => {
  const emailDataService = new WeeklyEmailDataService();
  const templateService = new WeeklyEmailTemplateService();

  try {
    logger.info("Starting weekly summary email process...");

    // Get current gameweek
    const currentGameweek = await emailDataService.getCurrentGameweek();
    logger.info(`Processing emails for Gameweek ${currentGameweek}`);

    // Get all users with weekly summary enabled
    const usersSnapshot = await admin.firestore()
      .collection("users")
      .where("emailNotifications.weeklySummary", "==", true)
      .get();

    logger.info(`Found ${usersSnapshot.size} users to send emails to`);

    let successCount = 0;
    let errorCount = 0;

    // Process users in batches to avoid timeout
    const batchSize = 10;
    const users = usersSnapshot.docs;

    for (let i = 0; i < users.length; i += batchSize) {
      const batch = users.slice(i, i + batchSize);

      const promises = batch.map(async (userDoc) => {
        try {
          const userId = userDoc.id;
          const userData = userDoc.data();

          // Generate email data for this user
          const emailData = await emailDataService.generateEmailDataForUser(userId, currentGameweek);

          if (!emailData) {
            logger.warn(`No email data generated for user ${userId}`);
            return;
          }

          // Generate HTML and text versions
          const htmlContent = templateService.generateHTMLTemplate(emailData, emailData.displayName);
          const textContent = templateService.generateTextVersion(emailData, emailData.displayName);

          // Send email using existing email service
          await emailServiceManager.sendWeeklySummary(
            userData.email,
            emailData.displayName,
            htmlContent,
            textContent,
            `GoSpeed Hub - Gameweek ${currentGameweek} Summary`,
          );

          logger.info(`Weekly summary sent to ${userData.email}`);
          successCount++;
        } catch (error) {
          logger.error(`Failed to send email to user ${userDoc.id}:`, error);
          errorCount++;
        }
      });

      // Wait for batch to complete
      await Promise.allSettled(promises);

      // Small delay between batches to avoid rate limits
      if (i + batchSize < users.length) {
        await new Promise((resolve) => setTimeout(resolve, 1000));
      }
    }

    logger.info(`Weekly summary emails completed. Success: ${successCount}, Errors: ${errorCount}`);
  } catch (error) {
    logger.error("Error in weekly summary email process:", error);
    throw error;
  }
});

// Manual trigger for testing weekly summary emails
exports.sendWeeklySummaryEmailsManual = onCall({
  timeoutSeconds: 300, // 5 minutes timeout
  memory: "256MiB", // Reduced from 1GiB - IO-bound job doesn't need high memory
}, async (request) => {
  // SECURITY: Require super admin authentication to prevent billing attacks
  const auth = request.auth;
  if (!auth?.uid) {
    throw new Error("Unauthenticated");
  }

  // Require super admin privileges for this sensitive operation
  await ensureSuperAdmin(auth.uid);

  const { gameweek, userId } = request.data || {};

  try {
    const emailDataService = new WeeklyEmailDataService();
    const templateService = new WeeklyEmailTemplateService();

    const targetGameweek = gameweek || await emailDataService.getCurrentGameweek();

    // If userId is provided, send to specific user only
    if (userId) {
      const userDoc = await admin.firestore().collection("users").doc(userId).get();
      if (!userDoc.exists) {
        throw new Error("User not found");
      }

      const userData = userDoc.data();
      const emailData = await emailDataService.generateEmailDataForUser(userId, targetGameweek);

      if (!emailData) {
        throw new Error("No email data generated for user");
      }

      const htmlContent = templateService.generateHTMLTemplate(emailData, emailData.displayName);
      const textContent = templateService.generateTextVersion(emailData, emailData.displayName);

      await emailServiceManager.sendWeeklySummary(
        userData.email,
        emailData.displayName,
        htmlContent,
        textContent,
        `GoSpeed Hub - Gameweek ${targetGameweek} Summary`,
      );

      return {
        success: true,
        message: `Weekly summary sent to ${userData.email}`,
        gameweek: targetGameweek,
      };
    }

    // Get all users with weekly summary enabled
    const usersSnapshot = await admin.firestore()
      .collection("users")
      .where("emailNotifications.weeklySummary", "==", true)
      .get();

    let successCount = 0;
    let errorCount = 0;

    for (const userDoc of usersSnapshot.docs) {
      try {
        const userId = userDoc.id;
        const userData = userDoc.data();

        const emailData = await emailDataService.generateEmailDataForUser(userId, targetGameweek);

        if (!emailData) continue;

        const htmlContent = templateService.generateHTMLTemplate(emailData, emailData.displayName);
        const textContent = templateService.generateTextVersion(emailData, emailData.displayName);

        await emailServiceManager.sendWeeklySummary(
          userData.email,
          emailData.displayName,
          htmlContent,
          textContent,
          `GoSpeed Hub - Gameweek ${targetGameweek} Summary`,
        );

        successCount++;
      } catch (error) {
        logger.error(`Failed to send email to user ${userDoc.id}:`, error);
        errorCount++;
      }
    }

    return {
      success: true,
      message: `Weekly summary emails sent. Success: ${successCount}, Errors: ${errorCount}`,
      gameweek: targetGameweek,
    };
  } catch (error) {
    logger.error("Error in manual weekly summary email:", error);
    throw error;
  }
});


// 10. API Usage Aggregation
// Aggregates API logs into daily summaries and cleans up old logs
exports.scheduledApiUsageAggregation = onSchedule({
  schedule: "0 5 * * *", // Daily at 5:00 AM
  timeZone: "UTC",
  memory: "256MiB",
  timeoutSeconds: 300,
}, async (event) => {
  try {
    logger.info("Executing scheduled task: API Usage Aggregation (0 5 * * *)");
    const ApiUsageAggregationService = require("./services/ApiUsageAggregationService");
    const aggregationService = new ApiUsageAggregationService();
    await aggregationService.aggregateDailyUsage();
    logger.info("Completed scheduled task: API Usage Aggregation");
  } catch (error) {
    logger.error("Error in scheduledApiUsageAggregation:", error);
  }
});

// 11. Manual Cron Trigger Handler
// Listen for manual trigger updates in Firestore and execute jobs in the background
// This prevents HTTP timeouts in the Admin Panel for long-running jobs
exports.onManualCronTrigger = onDocumentUpdated({
  document: "cronJobs/{jobId}",
  memory: "512MiB",
  timeoutSeconds: 540, // Max timeout for long-running jobs
}, async (event) => {
  const newData = event.data.after.data();
  const oldData = event.data.before.data();
  const jobId = event.params.jobId;

  // Detect if isRunning was toggled from false to true manually
  // or if a manualTriggerToken was provided/updated
  const isManualTrigger = (newData.isRunning === true && oldData.isRunning !== true && newData.lastStatus === "pending");

  if (!isManualTrigger) {
    return;
  }

  logger.info(`[MANUAL TRIGGER] Background execution started for job: ${jobId}`);
  const startTime = Date.now();
  let success = false;
  let errorMessage = null;

  try {
    // Map jobId to execution logic (syncing with admin-cron-jobs.js fallback logic)
    switch (jobId) {
      case "daily-gameweek-update": {
        const InternalSchedulerService = require("./services/InternalSchedulerService");
        const scheduler = new InternalSchedulerService();
        await scheduler.runDailyGameweekUpdate();
        success = true;
        break;
      }
      case "weekly-gameweek-finalization": {
        const AutomationService = require("./services/AutomationService");
        const automationService = new AutomationService();
        await automationService.runWeeklyGameweekFinalization();
        success = true;
        break;
      }
      case "team-performance-updates": {
        const AutomationService = require("./services/AutomationService");
        const automationService = new AutomationService();
        await automationService.runTeamPerformanceUpdates();
        success = true;
        break;
      }
      case "fixture-completion-check": {
        const AutomationService = require("./services/AutomationService");
        const automationService = new AutomationService();
        await automationService.runFixtureCompletionCheck();
        success = true;
        break;
      }
      case "draft-reminders": {
        const DraftReminderService = require("./services/DraftReminderService");
        const draftReminderService = new DraftReminderService();
        await draftReminderService.checkIncompleteDrafts();
        success = true;
        break;
      }
      case "draft-cleanup": {
        const DraftReminderService = require("./services/DraftReminderService");
        const draftReminderService = new DraftReminderService();
        await draftReminderService.cleanupOldDrafts();
        success = true;
        break;
      }
      case "inactivity-reminders": {
        const InactivityReminderService = require("./services/InactivityReminderService");
        const inactivityReminderService = new InactivityReminderService();
        await inactivityReminderService.checkInactiveUsers();
        success = true;
        break;
      }
      case "inactivity-cleanup": {
        const InactivityReminderService = require("./services/InactivityReminderService");
        const inactivityReminderService = new InactivityReminderService();
        await inactivityReminderService.cleanupInactivityData();
        success = true;
        break;
      }
      case "prediction-open-notifications": {
        const PredictionNotificationService = require("./services/PredictionNotificationService");
        const predictionService = new PredictionNotificationService();
        await predictionService.checkAndNotifyPredictionsOpen();
        success = true;
        break;
      }
      case "data-health-monitoring": {
        const AutomationService = require("./services/AutomationService");
        const automation = new AutomationService();
        await automation.runDataHealthMonitoring();
        success = true;
        break;
      }
      case "realtime-scoring-check": {
        const AutomationService = require("./services/AutomationService");
        const automation = new AutomationService();
        await automation.runRealtimeScoringCheck();
        success = true;
        break;
      }
      case "gameweek-auto-processing": {
        const AutomationService = require("./services/AutomationService");
        const automation = new AutomationService();
        await automation.runDailyPointsCalculation();
        success = true;
        break;
      }
      case "send-weekly-summary": {
        const WeeklyEmailDataService = require("./services/WeeklyEmailDataService");
        const WeeklyEmailTemplateService = require("./services/WeeklyEmailTemplateService");
        const emailDataService = new WeeklyEmailDataService();
        const templateService = new WeeklyEmailTemplateService();
        const currentGameweek = await emailDataService.getCurrentGameweek();
        logger.info(`[MANUAL TRIGGER] Sending weekly summary emails for GW ${currentGameweek}`);
        // Re-using the manual logic defined earlier in index.js for scheduledWeeklySummary (GW is implied)
        // We'll just call the internal logic here
        const usersSnapshot = await admin.firestore().collection("users").where("receiveWeeklySummary", "==", true).get();
        let sCount = 0;
        let eCount = 0;
        for (const userDoc of usersSnapshot.docs) {
          try {
            const userData = userDoc.data();
            const emailData = await emailDataService.getGameweekSummaryData(currentGameweek, userDoc.id);
            const htmlContent = templateService.generateWeeklySummaryTemplate(emailData);
            const textContent = `GoSpeed Hub Gameweek ${currentGameweek} Summary is here!`;
            await EmailServiceManager.getInstance().sendWeeklySummary(
              userData.email,
              emailData.displayName,
              htmlContent,
              textContent,
              `GoSpeed Hub - Gameweek ${currentGameweek} Summary`,
            );
            sCount++;
          } catch (e) { eCount++; }
        }
        logger.info(`[MANUAL TRIGGER] Weekly summary completed. Success: ${sCount}, Errors: ${eCount}`);
        success = true;
        break;
      }
      case "aggregate-api-usage": {
        const ApiUsageAggregationService = require("./services/ApiUsageAggregationService");
        const aggregationService = new ApiUsageAggregationService();
        await aggregationService.aggregateDailyUsage();
        success = true;
        break;
      }
      default:
        logger.warn(`[MANUAL TRIGGER] Unknown jobId: ${jobId}`);
        success = true; // Still marked as finished
        break;
    }
  } catch (error) {
    logger.error(`[MANUAL TRIGGER ERROR] Job ${jobId} failed:`, error);
    errorMessage = error.message;
    success = false;
  } finally {
    const duration = Date.now() - startTime;
    // Update Firestore with final status (isRunning = false)
    await admin.firestore().collection("cronJobs").doc(jobId).update({
      isRunning: false,
      lastStatus: success ? "success" : "failed",
      lastErrorMessage: errorMessage,
      lastDuration: duration,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    // Log execution
    const CronJobRegistrationService = require("./services/CronJobRegistrationService");
    const cronJobRegistration = new CronJobRegistrationService();
    await cronJobRegistration.logJobExecution(jobId, success, duration, errorMessage);

    logger.info(`[MANUAL TRIGGER] Background execution completed for ${jobId} in ${duration}ms`);
  }
});

exports.api = onRequest({
  memory: "1GiB",
  timeoutSeconds: 300,
  minInstances: 0,
}, app);

// Temporary cleanup function - Visit /tempCleanup?key=cleanup123 to run
exports.tempCleanup = onRequest(async (req, res) => {
  const key = req.query.key;
  if (key !== "cleanup123") {
    return res.status(403).send("Unauthorized: Invalid or missing key (?key=cleanup123)");
  }

  logger.info("Starting manual cleanup via HTTPS trigger...");
  try {
    const db = admin.firestore();
    const snapshot = await db.collection("apiUsage").where("success", "==", false).get();

    if (snapshot.empty) {
      return res.send("No failed logs found. Already clean!");
    }

    const batchSize = 500;
    let deletedCount = 0;
    const docs = snapshot.docs;

    for (let i = 0; i < docs.length; i += batchSize) {
      const batch = db.batch();
      const chunk = docs.slice(i, i + batchSize);
      chunk.forEach((doc) => {
        batch.delete(doc.ref);
        deletedCount++;
      });
      await batch.commit();
    }

    logger.info(`Cleanup complete: Deleted ${deletedCount} logs.`);
    return res.send(`Successfully deleted ${deletedCount} failed logs.`);
  } catch (error) {
    logger.error("Cleanup failed:", error);
    return res.status(500).send(`Error: ${error.message}`);
  }
});
