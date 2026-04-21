const express = require("express");
const router = express.Router();
const admin = require("firebase-admin");
const { authenticateUser, requireAdmin, requirePermission, requireRole } = require("../middleware/auth");

// All routes require admin authentication
router.use(authenticateUser, requireAdmin);

const UserExportService = require("../services/UserExportService");

/**
 * @route GET /api/admin/users/export
 * @desc Export users to Excel (Requires view_users permission)
 */
router.get("/export", requirePermission("view_users"), async (req, res) => {
  try {
    const filter = req.query.filter || "all";
    const checkOnly = req.query.checkOnly === "true";
    const timezoneOffset = req.query.timezoneOffset;

    if (checkOnly) {
      return res.json({ success: true, message: "Ready to export" });
    }

    await UserExportService.exportUsersToExcel(filter, res);
  } catch (error) {
    console.error("[ADMIN EXPORT] Error exporting users:", error);
    if (!res.headersSent) {
      res.status(500).json({
        success: false,
        error: "Failed to export users",
        details: error.message,
      });
    }
  }
});

/**
 * @route DELETE /api/admin/users/:userId
 * @desc Delete a user account and all associated data (Requires manage_users permission - admin+)
 */
router.delete("/:userId", requirePermission("manage_users"), async (req, res) => {
  try {
    const { userId } = req.params;
    const adminUserId = req.user.uid;

    console.log(`[ADMIN DELETE] Admin ${adminUserId} requested deletion of user ${userId}`);

    // Prevent admin from deleting themselves
    if (userId === adminUserId) {
      return res.status(400).json({
        success: false,
        error: "You cannot delete your own account",
      });
    }

    // Check if user exists in either users or adminUsers collection
    const [userDoc, adminUserDoc] = await Promise.all([
      admin.firestore().collection("users").doc(userId).get(),
      admin.firestore().collection("adminUsers").doc(userId).get(),
    ]);

    if (!userDoc.exists && !adminUserDoc.exists) {
      return res.status(404).json({
        success: false,
        error: "User not found in users or adminUsers collection",
      });
    }

    const db = admin.firestore();
    const deletionResults = {
      deletedCollections: [],
      deletedCounts: {},
      adminUserDeleted: false,
    };

    // If user exists in users collection, perform comprehensive deletion via UserAccountService
    if (userDoc.exists) {
      try {
        const UserAccountService = require("../services/UserAccountService");
        const userAccountService = new UserAccountService();

        // Delete all user data (Firebase Auth, all Firestore collections, storage, etc.)
        const result = await userAccountService.deleteUserAccount(userId);

        deletionResults.deletedCollections = result.deletedCollections || [];
        deletionResults.deletedCounts = result.deletedCounts || {};
        console.log(`[ADMIN DELETE] Comprehensive deletion completed for user ${userId} via UserAccountService`);
      } catch (error) {
        console.error(`[ADMIN DELETE] Error in UserAccountService.deleteUserAccount: ${error.message}`);
        // If UserAccountService fails, still try to clean up adminUsers
        // The error will be logged but we continue with cleanup
      }
    }

    // If user also exists in adminUsers collection, delete that document
    // (This handles both cases: users in both collections, and admin-only users)
    if (adminUserDoc.exists) {
      try {
        await db.collection("adminUsers").doc(userId).delete();
        if (!deletionResults.deletedCollections.includes("adminUsers")) {
          deletionResults.deletedCollections.push("adminUsers");
        }
        deletionResults.deletedCounts["adminUsers"] = (deletionResults.deletedCounts["adminUsers"] || 0) + 1;
        deletionResults.adminUserDeleted = true;
        console.log(`[ADMIN DELETE] Deleted adminUsers document for ${userId}`);
      } catch (error) {
        console.error(`[ADMIN DELETE] Error deleting adminUsers document: ${error.message}`);
      }
    }

    // If user only existed in adminUsers (not in users), also try to delete from Firebase Auth
    if (!userDoc.exists && adminUserDoc.exists) {
      try {
        await admin.auth().deleteUser(userId);
        console.log(`[ADMIN DELETE] Deleted Firebase Auth user ${userId} (admin-only account)`);
      } catch (authError) {
        // Auth user might not exist, log but don't fail
        console.log(`[ADMIN DELETE] Firebase Auth user ${userId} not found or already deleted: ${authError.message}`);
      }
    }

    console.log(`[ADMIN DELETE] Successfully deleted user ${userId} and all associated data`);
    console.log(`[ADMIN DELETE] Deleted from collections: ${deletionResults.deletedCollections.join(", ")}`);

    res.status(200).json({
      success: true,
      message: "User account and all associated data deleted successfully",
      deletedCollections: deletionResults.deletedCollections,
      deletedCounts: deletionResults.deletedCounts,
      deletedBy: adminUserId,
      isAdminUser: deletionResults.adminUserDeleted,
    });
  } catch (error) {
    console.error("[ADMIN DELETE] Error deleting user account:", error);
    console.error("Error details:", {
      message: error.message,
      stack: error.stack,
      userId: req.params.userId,
      adminUserId: req.user?.uid,
    });

    res.status(500).json({
      success: false,
      error: "Failed to delete user account",
      details: error.message,
    });
  }
});

/**
 * @route GET /api/admin/users/:userId/check-data
 * @desc Check what data exists for a user (Requires view_users permission - all admin roles)
 */
router.get("/:userId/check-data", requirePermission("view_users"), async (req, res) => {
  try {
    const { userId } = req.params;

    // Check if user exists
    const userDoc = await admin.firestore().collection("users").doc(userId).get();
    if (!userDoc.exists) {
      return res.status(404).json({
        success: false,
        error: "User not found",
      });
    }

    const UserAccountService = require("../services/UserAccountService");
    const USER_DATA_COLLECTIONS = require("../services/UserAccountService").USER_DATA_COLLECTIONS;

    // Check data in all collections
    const dataCheck = {};
    const db = admin.firestore();

    for (const config of USER_DATA_COLLECTIONS) {
      try {
        if (config.isNestedArray && config.arrayField) {
          // For nested arrays, check if user exists in any document
          const snapshot = await db.collection(config.collection).get();
          let count = 0;

          snapshot.forEach((doc) => {
            const data = doc.data();
            const arrayData = data[config.arrayField] || [];
            if (Array.isArray(arrayData)) {
              const userEntries = arrayData.filter((entry) => entry[config.userIdField] === userId);
              count += userEntries.length;
            }
          });

          dataCheck[config.collection] = {
            count,
            field: config.userIdField,
            type: "nested_array",
          };
        } else {
          // Regular collection
          const query = db.collection(config.collection).where(config.userIdField, "==", userId);
          const snapshot = await query.get();

          dataCheck[config.collection] = {
            count: snapshot.size,
            field: config.userIdField,
            type: "direct",
          };
        }
      } catch (error) {
        dataCheck[config.collection] = {
          error: error.message,
        };
      }
    }

    res.json({
      success: true,
      userId,
      dataCheck,
    });
  } catch (error) {
    console.error("[ADMIN] Error checking user data:", error);
    res.status(500).json({
      success: false,
      error: "Failed to check user data",
      details: error.message,
    });
  }
});

module.exports = router;

