require("dotenv").config(); // Load .env first

const { setGlobalOptions } = require("firebase-functions");
const { onCall } = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const logger = require("firebase-functions/logger");
const admin = require("firebase-admin");
const { randomInt } = require("crypto");
const EmailServiceManager = require("./email-service-manager");
const WeeklyEmailDataService = require("./services/WeeklyEmailDataService");
const WeeklyEmailTemplateService = require("./services/WeeklyEmailTemplateService");

admin.initializeApp();
setGlobalOptions({ maxInstances: 10 });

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
      throw new Error(`Please wait ${remainingTime} seconds before requesting another code`);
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
    ipAddress: request?.rawRequest?.ip || 'unknown',
    userAgent: request?.rawRequest?.headers?.['user-agent'] || 'unknown',
  });

  try {
    // Send email with OTP if email service is configured
    if (emailServiceManager.isAnyServiceConfigured()) {
      await emailServiceManager.sendOTP(email, code);
      logger.info(`OTP sent successfully to ${email} using ${emailServiceManager.getCurrentService()}`);
    } else {
      logger.warn(`Email service not configured. OTP for ${email}: ${code}`);
    }
    
    return { ok: true, message: 'OTP sent successfully' };
  } catch (error) {
    logger.error(`Failed to send OTP to ${email}:`, error);
    // Do not delete the stored OTP on email failure; allow user to still verify with the code
    return { ok: true, message: 'OTP generated; email delivery failed' };
  }
});

exports.verifyEmailOtp = onCall(async (request) => {
  const email = String(request.data?.email || "").trim().toLowerCase();
  const code = String(request.data?.code || "").trim();
  const displayName = String(request.data?.displayName || "").trim();
  const birthDate = request.data?.birthDate;
  const inviteCode = String(request.data?.inviteCode || "").trim();
  const isSignUp = request.data?.isSignUp || false; // New parameter to distinguish sign-up vs sign-in
  
  if (!isValidEmail(email) || !/^[0-9]{6}$/.test(code)) {
    throw new Error("Invalid request");
  }

  // Verify OTP
  const ref = admin.firestore().collection(OTP_COLLECTION).doc(email);
  const snap = await ref.get();
  if (!snap.exists) {
    throw new Error("Code not found. Request a new OTP.");
  }
  const data = snap.data();
  const now = Date.now();
  
  // Check if OTP has expired
  if (now > data.expiresAt) {
    await ref.delete();
    throw new Error("Code expired. Request a new OTP.");
  }
  
  // Check if too many attempts
  if (data.attempts >= 5) {
    await ref.delete();
    throw new Error("Too many incorrect attempts. Please request a new OTP.");
  }
  
  // Verify the code
  if (data.code !== code) {
    const attempts = (data.attempts || 0) + 1;
    await ref.update({ attempts });
    
    if (attempts >= 5) {
      await ref.delete();
      throw new Error("Too many incorrect attempts. Please request a new OTP.");
    }
    
    const remainingAttempts = 5 - attempts;
    throw new Error(`Incorrect code. ${remainingAttempts} attempt${remainingAttempts === 1 ? '' : 's'} remaining.`);
  }

  // OTP is verified - don't delete yet, wait for successful completion

  // Validate invite code if provided
  if (inviteCode) {
    const inviteRef = admin.firestore().collection('users').where('inviteCode', '==', inviteCode.toUpperCase());
    const inviteSnap = await inviteRef.get();
    if (inviteSnap.empty) {
      throw new Error("Invalid invite code. Please check and try again.");
    }
  }

  // Create or get user
  let userRecord;
  let isNewUser = false;
  try {
    userRecord = await admin.auth().getUserByEmail(email);
    // User exists, this is a sign-in
    if (isSignUp) {
      // If this is supposed to be a sign-up but user already exists, reject
      throw new Error("An account with this email already exists. Please sign in instead.");
    }
  } catch (e) {
    if (e.message === "An account with this email already exists. Please sign in instead.") {
      throw e; // Re-throw our custom error
    }
    // User doesn't exist, this is a sign-up
    if (!isSignUp) {
      // If this is supposed to be a sign-in but user doesn't exist, reject
      throw new Error("No account found with this email. Please sign up instead.");
    }
    isNewUser = true;
    userRecord = await admin.auth().createUser({ 
      email, 
      emailVerified: true,
      displayName: displayName || undefined
    });
  }

  // Store user data in Firestore
  const userData = {
    uid: userRecord.uid,
    email: email,
    ...(displayName && { displayName }),
    // ...(birthDate && { birthDate }),
    ...(inviteCode && { inviteCode }),
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    isAgeVerified: true, // Since we require age verification in the UI
    signupMethod: 'otp',
    lastSignIn: admin.firestore.FieldValue.serverTimestamp(),
  };

  await admin.firestore().collection('users').doc(userRecord.uid).set(userData, { merge: true });

  // Now that everything succeeded, clean up the OTP
  await ref.delete();

  const customToken = await admin.auth().createCustomToken(userRecord.uid);
  return { 
    customToken,
    user: userData,
    message: isNewUser ? 'Account created successfully' : 'Signed in successfully',
    isNewUser: isNewUser
  };
});

// New function to check if email exists for sign-up validation
exports.checkEmailExists = onCall(async (request) => {
  const email = String(request.data?.email || "").trim().toLowerCase();
  if (!isValidEmail(email)) {
    throw new Error("Invalid email");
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
    const inviteRef = admin.firestore().collection('users').where('inviteCode', '==', inviteCode);
    const inviteSnap = await inviteRef.get();
    
    if (inviteSnap.empty) {
      return { valid: false, message: "Invalid invite code" };
    }

    const userData = inviteSnap.docs[0].data();
    return { 
      valid: true, 
      message: "Valid invite code",
      referrerId: inviteSnap.docs[0].id,
      referrerName: userData.displayName || "Unknown User"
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
    throw new Error("Invalid email");
  }

  // Check if user exists
  try {
    await admin.auth().getUserByEmail(email);
  } catch (e) {
    throw new Error("No user found with this email address");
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
    
    return { ok: true, message: 'Password reset code sent successfully' };
  } catch (error) {
    logger.error(`Failed to send password reset OTP to ${email}:`, error);
    // Clean up stored OTP if email fails
    await admin.firestore().collection(PASSWORD_RESET_COLLECTION).doc(email).delete();
    throw new Error('Failed to send password reset code. Please try again.');
  }
});

// Email Service Management Functions
exports.getEmailServiceStatus = onCall(async (request) => {
  try {
    const status = emailServiceManager.getServiceStatus();
    logger.info("Email service status:", status);
    
    return {
      ok: true,
      status: status,
      message: `Current service: ${status.current}, Available services: ${emailServiceManager.getAvailableServices().join(', ')}`
    };
  } catch (error) {
    logger.error("Failed to get email service status:", error);
    return {
      ok: false,
      error: error.message
    };
  }
});

exports.switchEmailService = onCall(async (request) => {
  const serviceName = String(request.data?.service || "").toLowerCase();
  
  if (!serviceName || !['gmail', 'sendgrid'].includes(serviceName)) {
    throw new Error("Invalid service name. Use 'gmail' or 'sendgrid'");
  }

  try {
    const success = serviceName === 'sendgrid' 
      ? emailServiceManager.switchToSendGrid()
      : emailServiceManager.switchToGmail();
    
    if (success) {
      logger.info(`Email service switched to: ${serviceName}`);
      return {
        ok: true,
        message: `Email service switched to ${serviceName}`,
        currentService: emailServiceManager.getCurrentService()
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
      message: `Available services: ${availableServices.join(', ')}, Current: ${currentService}`
    };
  } catch (error) {
    logger.error("Failed to get available email services:", error);
    return {
      ok: false,
      error: error.message
    };
  }
});

exports.verifyPasswordResetOtp = onCall(async (request) => {
  const email = String(request.data?.email || "").trim().toLowerCase();
  const code = String(request.data?.code || "").trim();
  
  if (!isValidEmail(email) || !/^[0-9]{6}$/.test(code)) {
    throw new Error("Invalid request");
  }

  // Verify OTP
  const ref = admin.firestore().collection(PASSWORD_RESET_COLLECTION).doc(email);
  const snap = await ref.get();
  if (!snap.exists) {
    throw new Error("Code not found. Request a new password reset code.");
  }
  const data = snap.data();
  const now = Date.now();
  if (now > data.expiresAt) {
    await ref.delete();
    throw new Error("Code expired. Request a new password reset code.");
  }
  if (data.code !== code) {
    const attempts = (data.attempts || 0) + 1;
    await ref.update({ attempts });
    throw new Error("Incorrect code");
  }

  // OTP is verified - don't delete yet, wait for successful completion

  // Instead of custom token, return success and store verification in Firestore
  // This avoids the IAM permission issue
  await admin.firestore().collection('passwordResetVerifications').doc(email).set({
    verified: true,
    verifiedAt: now,
    expiresAt: now + (5 * 60 * 1000), // 5 minutes
  });

  // Now that verification is stored, clean up the OTP
  await ref.delete();

  return { 
    ok: true,
    message: 'Code verified successfully. You can now reset your password.',
    verificationId: email // Use email as verification ID
  };
});

exports.resetPassword = onCall(async (request) => {
  const email = String(request.data?.email || "").trim().toLowerCase();
  const newPassword = String(request.data?.newPassword || "").trim();
  
  if (!isValidEmail(email)) {
    throw new Error("Invalid email address");
  }
  
  if (newPassword.length < 6) {
    throw new Error("Password must be at least 6 characters long");
  }

  try {
    // Verify the password reset verification exists and is valid
    const verificationRef = admin.firestore().collection('passwordResetVerifications').doc(email);
    const verificationSnap = await verificationRef.get();
    
    if (!verificationSnap.exists) {
      throw new Error("Password reset verification not found. Please request a new code.");
    }
    
    const verificationData = verificationSnap.data();
    const now = Date.now();
    
    if (!verificationData.verified || now > verificationData.expiresAt) {
      await verificationRef.delete();
      throw new Error("Password reset verification expired. Please request a new code.");
    }

    // Get user by email and update password
    const userRecord = await admin.auth().getUserByEmail(email);
    await admin.auth().updateUser(userRecord.uid, {
      password: newPassword
    });

    // Clean up verification
    await verificationRef.delete();

    logger.info(`Password reset successfully for user ${userRecord.uid}`);
    return { ok: true, message: 'Password reset successfully' };
  } catch (error) {
    throw new Error("Failed to reset password. Please try again.");
  }
});

// User Email Preferences Functions
exports.updateEmailPreferences = onCall(async (request) => {
  const auth = request.auth;
  if (!auth?.uid) {
    throw new Error("Unauthenticated");
  }

  const { preferences } = request.data || {};
  
  if (!preferences || typeof preferences !== 'object') {
    throw new Error("Invalid preferences object");
  }

  try {
    // Validate preferences structure
    const validPreferences = {
      weeklySummary: Boolean(preferences.weeklySummary),
      gameweekReminders: Boolean(preferences.gameweekReminders),
      transferDeadlines: Boolean(preferences.transferDeadlines),
      leagueUpdates: Boolean(preferences.leagueUpdates)
    };

    // Update user document with email preferences
    await admin.firestore().collection('users').doc(auth.uid).update({
      emailNotifications: validPreferences,
      updatedAt: admin.firestore.FieldValue.serverTimestamp()
    });

    logger.info(`Email preferences updated for user ${auth.uid}:`, validPreferences);
    
    return {
      success: true,
      message: 'Email preferences updated successfully',
      preferences: validPreferences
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
    const userDoc = await admin.firestore().collection('users').doc(auth.uid).get();
    
    if (!userDoc.exists) {
      throw new Error("User not found");
    }

    const userData = userDoc.data();
    const preferences = userData.emailNotifications || {
      weeklySummary: true,
      gameweekReminders: true,
      transferDeadlines: true,
      leagueUpdates: true
    };

    return {
      success: true,
      preferences: preferences
    };

  } catch (error) {
    logger.error("Error getting email preferences:", error);
    throw new Error("Failed to get email preferences. Please try again.");
  }
});

// Weekly Summary Email Functions
exports.sendWeeklySummaryEmails = onSchedule({
  schedule: "0 9 * * 1", // Every Monday at 9 AM
  timeZone: "Europe/London",
  memory: "1GiB",
  timeoutSeconds: 540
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
      .collection('users')
      .where('emailNotifications.weeklySummary', '==', true)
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
            `Fantasy League - Gameweek ${currentGameweek} Summary`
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
        await new Promise(resolve => setTimeout(resolve, 1000));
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
  memory: "1GiB"
}, async (request) => {
  // Temporarily removed auth check for testing
  // const auth = request.auth;
  // if (!auth?.uid) {
  //   throw new Error("Unauthenticated");
  // }
  
  const { gameweek, userId } = request.data || {};
  
  try {
    const emailDataService = new WeeklyEmailDataService();
    const templateService = new WeeklyEmailTemplateService();
    
    const targetGameweek = gameweek || await emailDataService.getCurrentGameweek();
    
    // If userId is provided, send to specific user only
    if (userId) {
      const userDoc = await admin.firestore().collection('users').doc(userId).get();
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
        `Fantasy League - Gameweek ${targetGameweek} Summary`
      );
      
      return {
        success: true,
        message: `Weekly summary sent to ${userData.email}`,
        gameweek: targetGameweek
      };
    }
    
    // Get all users with weekly summary enabled
    const usersSnapshot = await admin.firestore()
      .collection('users')
      .where('emailNotifications.weeklySummary', '==', true)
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
          `Fantasy League - Gameweek ${targetGameweek} Summary`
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
      gameweek: targetGameweek
    };
    
  } catch (error) {
    logger.error("Error in manual weekly summary email:", error);
    throw error;
  }
});
