const admin = require("firebase-admin");

// Initialize Firebase Admin SDK if not already initialized
if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.applicationDefault(),
    // Add your Firebase project configuration here if needed
  });
}

/**
 * Middleware to authenticate Firebase ID tokens
 */
const authenticateUser = async (req, res, next) => {
  try {
    console.log("🔐 Auth Middleware: Checking authentication for:", req.path);
    const authHeader = req.headers.authorization;
    let idToken;

    if (authHeader && authHeader.startsWith("Bearer ")) {
      idToken = authHeader.split("Bearer ")[1];
    } else if (req.query.token) {
      idToken = req.query.token;
      console.log("🔐 Auth Middleware: Using token from query parameter");
    }

    if (!idToken) {
      console.log("[ERROR] Auth Middleware: No authorization token provided");
      return res.status(401).json({
        success: false,
        error: "No authorization token provided",
      });
    }
    console.log("🔐 Auth Middleware: Token received, verifying...");

    // Verify the ID token
    const decodedToken = await admin.auth().verifyIdToken(idToken);
    console.log("[SUCCESS] Auth Middleware: Token verified for user:", decodedToken.uid);

    // Add user info to request object
    req.user = {
      uid: decodedToken.uid,
      email: decodedToken.email,
      name: decodedToken.name,
      role: decodedToken.role || "user", // Default role is 'user'
    };

    next();
  } catch (error) {
    console.error("[ERROR] Auth Middleware: Authentication error:", error);
    return res.status(401).json({
      success: false,
      error: "Invalid or expired token",
    });
  }
};

/**
 * Middleware to check if user is admin
 * Checks both Firebase Auth custom claims and adminUsers collection
 */
const requireAdmin = async (req, res, next) => {
  try {
    // First check if role is set in token custom claims
    if (req.user && req.user.role === "admin") {
      return next();
    }

    // If not in custom claims, check adminUsers collection
    const db = admin.firestore();
    const userId = req.user?.uid;

    if (!userId) {
      return res.status(401).json({
        success: false,
        error: "User not authenticated",
      });
    }

    // Check adminUsers collection
    let adminDoc = await db.collection("adminUsers").doc(userId).get();

    // If not found by UID, try searching by userId field
    if (!adminDoc.exists) {
      const querySnapshot = await db
        .collection("adminUsers")
        .where("userId", "==", userId)
        .limit(1)
        .get();

      if (querySnapshot.docs.length > 0) {
        adminDoc = querySnapshot.docs[0];
      }
    }

    // If still not found, try by email
    if (!adminDoc.exists && req.user?.email) {
      const emailQuery = await db
        .collection("adminUsers")
        .where("email", "==", req.user.email)
        .limit(1)
        .get();

      if (emailQuery.docs.length > 0) {
        const foundDoc = emailQuery.docs[0];
        const adminData = foundDoc.data();
        // Verify the userId matches
        if (adminData.userId === userId) {
          adminDoc = foundDoc;
        }
      }
    }

    if (adminDoc.exists) {
      const adminData = adminDoc.data();
      const isActive = adminData.isActive === true || adminData.isActive === "true";
      const role = adminData.role || "admin";

      // All admin roles (support, moderator, admin, super_admin) can access admin routes
      const validRoles = ["support", "moderator", "admin", "super_admin"];
      if (isActive && validRoles.includes(role)) {
        // Update req.user with admin role and permissions for downstream use
        req.user.role = role;
        req.user.permissions = adminData.permissions || [];
        req.user.adminData = adminData;
        return next();
      }
    }

    // Not an admin
    return res.status(403).json({
      success: false,
      error: "Admin access required. Please ensure your account has admin role set in Firebase Auth custom claims or adminUsers collection.",
    });
  } catch (error) {
    console.error("[ERROR] requireAdmin middleware error:", error);
    return res.status(500).json({
      success: false,
      error: "Error checking admin status",
    });
  }
};

/**
 * Role hierarchy for permission checking
 */
const ROLE_HIERARCHY = {
  "support": 1,
  "moderator": 2,
  "admin": 3,
  "super_admin": 4,
};

/**
 * Helper function to get admin data from req.user (set by requireAdmin)
 */
const getAdminData = (req) => {
  if (!req.user || !req.user.adminData) {
    return null;
  }
  return {
    role: req.user.role || req.user.adminData.role || "admin",
    permissions: req.user.permissions || req.user.adminData.permissions || [],
    isActive: req.user.adminData.isActive !== false,
  };
};

/**
 * Middleware to require super_admin role
 */
const requireSuperAdmin = async (req, res, next) => {
  try {
    // Ensure requireAdmin was called first to populate req.user.role and req.user.permissions
    const adminData = getAdminData(req);
    if (!adminData) {
      return res.status(403).json({
        success: false,
        error: "Admin access required",
      });
    }

    if (adminData.role !== "super_admin") {
      return res.status(403).json({
        success: false,
        error: "Super admin privileges required",
      });
    }

    next();
  } catch (error) {
    console.error("[ERROR] requireSuperAdmin middleware error:", error);
    return res.status(500).json({
      success: false,
      error: "Error checking super admin status",
    });
  }
};

/**
 * Middleware to require a specific role or higher
 * @param {string} minimumRole - The minimum role required (support, moderator, admin, super_admin)
 */
const requireRole = (minimumRole) => {
  return async (req, res, next) => {
    try {
      const adminData = getAdminData(req);
      if (!adminData) {
        return res.status(403).json({
          success: false,
          error: "Admin access required",
        });
      }

      const currentRoleLevel = ROLE_HIERARCHY[adminData.role] || 0;
      const requiredRoleLevel = ROLE_HIERARCHY[minimumRole] || 0;

      if (currentRoleLevel < requiredRoleLevel) {
        return res.status(403).json({
          success: false,
          error: `${minimumRole} role or higher required. Current role: ${adminData.role}`,
        });
      }

      next();
    } catch (error) {
      console.error("[ERROR] requireRole middleware error:", error);
      return res.status(500).json({
        success: false,
        error: "Error checking role permissions",
      });
    }
  };
};

/**
 * Middleware to require a specific permission
 * @param {string|string[]} requiredPermission - Single permission or array of permissions (user needs at least one)
 */
const requirePermission = (requiredPermission) => {
  return async (req, res, next) => {
    try {
      const adminData = getAdminData(req);
      if (!adminData) {
        return res.status(403).json({
          success: false,
          error: "Admin access required",
        });
      }

      // Super admin has all permissions
      if (adminData.role === "super_admin") {
        return next();
      }

      const permissions = Array.isArray(requiredPermission) ? requiredPermission : [requiredPermission];
      const userPermissions = adminData.permissions || [];

      // Check if user has any of the required permissions
      const hasPermission = permissions.some((perm) =>
        userPermissions.includes(perm) || userPermissions.includes("*"),
      );

      if (!hasPermission) {
        return res.status(403).json({
          success: false,
          error: `Permission required: ${permissions.join(" or ")}`,
        });
      }

      next();
    } catch (error) {
      console.error("[ERROR] requirePermission middleware error:", error);
      return res.status(500).json({
        success: false,
        error: "Error checking permissions",
      });
    }
  };
};

/**
 * Middleware to check if user owns the resource or has admin role
 */
const requireOwnershipOrAdmin = (req, res, next) => {
  const resourceUserId = req.params.userId || req.body.userId;
  const adminData = getAdminData(req);

  // Allow if user owns the resource
  if (req.user && req.user.uid === resourceUserId) {
    return next();
  }

  // Allow if user has admin role or higher
  if (adminData) {
    const currentRoleLevel = ROLE_HIERARCHY[adminData.role] || 0;
    const adminRoleLevel = ROLE_HIERARCHY["admin"] || 0;
    if (currentRoleLevel >= adminRoleLevel) {
      return next();
    }
  }

  return res.status(403).json({
    success: false,
    error: "Access denied",
  });
};

module.exports = {
  authenticateUser,
  requireAdmin,
  requireSuperAdmin,
  requireRole,
  requirePermission,
  requireOwnershipOrAdmin,
  ROLE_HIERARCHY,
};
