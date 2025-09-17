const admin = require('firebase-admin');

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
    console.log('🔐 Auth Middleware: Checking authentication for:', req.path);
    const authHeader = req.headers.authorization;
    
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      console.log('[ERROR] Auth Middleware: No authorization token provided');
      return res.status(401).json({
        success: false,
        error: 'No authorization token provided'
      });
    }

    const idToken = authHeader.split('Bearer ')[1];
    console.log('🔐 Auth Middleware: Token received, verifying...');
    
    // Verify the ID token
    const decodedToken = await admin.auth().verifyIdToken(idToken);
    console.log('[SUCCESS] Auth Middleware: Token verified for user:', decodedToken.uid);
    
    // Add user info to request object
    req.user = {
      uid: decodedToken.uid,
      email: decodedToken.email,
      name: decodedToken.name,
      role: decodedToken.role || 'user' // Default role is 'user'
    };
    
    next();
  } catch (error) {
    console.error('[ERROR] Auth Middleware: Authentication error:', error);
    return res.status(401).json({
      success: false,
      error: 'Invalid or expired token'
    });
  }
};

/**
 * Middleware to check if user is admin
 */
const requireAdmin = (req, res, next) => {
  if (req.user && req.user.role === 'admin') {
    next();
  } else {
    return res.status(403).json({
      success: false,
      error: 'Admin access required'
    });
  }
};

/**
 * Middleware to check if user owns the resource or is admin
 */
const requireOwnershipOrAdmin = (req, res, next) => {
  const resourceUserId = req.params.userId || req.body.userId;
  
  if (req.user && (req.user.uid === resourceUserId || req.user.role === 'admin')) {
    next();
  } else {
    return res.status(403).json({
      success: false,
      error: 'Access denied'
    });
  }
};

module.exports = {
  authenticateUser,
  requireAdmin,
  requireOwnershipOrAdmin
};