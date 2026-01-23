const express = require('express');
const router = express.Router();
const admin = require('firebase-admin');

// Middleware for admin authentication
const { authenticateUser, requireAdmin, requirePermission } = require('../middleware/auth');

/**
 * GET /api/admin/awards - Get all awards (Requires view_awards permission - all admin roles)
 */
router.get('/', authenticateUser, requireAdmin, requirePermission('view_awards'), async (req, res) => {
  try {
    const { category } = req.query;
    
    let query = admin.firestore().collection('awards');
    
    // Filter by category if provided
    if (category) {
      query = query.where('category', '==', category);
    }
    
    // Note: Sorting is handled by the frontend (Dart code)
    // No backend sorting to avoid conflicts
    
    const snapshot = await query.get();
    const awards = snapshot.docs.map(doc => {
      const data = doc.data();
      // Remove the stored 'id' field to avoid overwriting the document ID
      const { id: _, ...dataWithoutId } = data;
      // Convert Firestore Timestamps to ISO strings
      return {
        id: doc.id, // Use the actual Firestore document ID
        ...dataWithoutId,
        createdAt: data.createdAt?.toDate ? data.createdAt.toDate().toISOString() : data.createdAt,
        updatedAt: data.updatedAt?.toDate ? data.updatedAt.toDate().toISOString() : data.updatedAt,
      };
    });
    
    res.json({
      success: true,
      data: awards
    });
  } catch (error) {
    console.error('[ADMIN] Error fetching awards:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to fetch awards',
      message: error.message
    });
  }
});

/**
 * GET /api/admin/awards/:awardId - Get award by ID (Requires view_awards permission - all admin roles)
 */
router.get('/:awardId', authenticateUser, requireAdmin, requirePermission('view_awards'), async (req, res) => {
  try {
    const { awardId } = req.params;
    
    const doc = await admin.firestore()
      .collection('awards')
      .doc(awardId)
      .get();
    
    if (!doc.exists) {
      return res.status(404).json({
        success: false,
        error: 'Award not found'
      });
    }
    
    const data = doc.data();
    // Remove the stored 'id' field to avoid overwriting the document ID
    const { id: _, ...dataWithoutId } = data;
    // Convert Firestore Timestamps to ISO strings
    res.json({
      success: true,
      data: {
        id: doc.id, // Use the actual Firestore document ID
        ...dataWithoutId,
        createdAt: data.createdAt?.toDate ? data.createdAt.toDate().toISOString() : data.createdAt,
        updatedAt: data.updatedAt?.toDate ? data.updatedAt.toDate().toISOString() : data.updatedAt,
      }
    });
  } catch (error) {
    console.error('[ADMIN] Error fetching award:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to fetch award',
      message: error.message
    });
  }
});

/**
 * POST /api/admin/awards - Create new award (Requires manage_awards permission - admin+)
 */
router.post('/', authenticateUser, requireAdmin, requirePermission('manage_awards'), async (req, res) => {
  try {
    const {
      id,
      title,
      subtitle,
      iconCode,
      colorHex,
      prize,
      rules,
      notes,
      category,
      position,
      displayOrder = 0,
      isActive = true
    } = req.body;
    
    // Validation
    if (!title || !subtitle || !prize || !category) {
      return res.status(400).json({
        success: false,
        error: 'Missing required fields: title, subtitle, prize, category'
      });
    }
    
    if (!['weekly', 'season'].includes(category)) {
      return res.status(400).json({
        success: false,
        error: 'Category must be either "weekly" or "season"'
      });
    }
    
    const awardData = {
      id: id || `award_${Date.now()}`,
      title,
      subtitle,
      iconCode: iconCode || 'emoji_events',
      colorHex: colorHex || '#FFD700',
      prize,
      rules: Array.isArray(rules) ? rules : [],
      notes: notes || null,
      category,
      position: position !== undefined ? position : null, // Position (rank) - null means all positions
      displayOrder: displayOrder || 0,
      isActive: isActive !== undefined ? isActive : true,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedBy: req.user.uid
    };
    
    const docRef = await admin.firestore()
      .collection('awards')
      .add(awardData);
    
    // Fetch the created document to get server timestamps
    const createdDoc = await docRef.get();
    const createdData = createdDoc.data();
    // Remove the stored 'id' field to avoid overwriting the document ID
    const { id: _, ...createdDataWithoutId } = createdData;
    
    const createdAward = {
      id: docRef.id, // Use the actual Firestore document ID
      ...createdDataWithoutId,
      createdAt: createdData.createdAt?.toDate ? createdData.createdAt.toDate().toISOString() : new Date().toISOString(),
      updatedAt: createdData.updatedAt?.toDate ? createdData.updatedAt.toDate().toISOString() : new Date().toISOString(),
    };
    
    res.json({
      success: true,
      data: createdAward,
      message: 'Award created successfully'
    });
  } catch (error) {
    console.error('[ADMIN] Error creating award:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to create award',
      message: error.message
    });
  }
});

/**
 * PUT /api/admin/awards/:awardId - Update award (Requires manage_awards permission - admin+)
 */
router.put('/:awardId', authenticateUser, requireAdmin, requirePermission('manage_awards'), async (req, res) => {
  try {
    const { awardId } = req.params;
    const updateData = req.body;
    
    // Remove fields that shouldn't be updated directly
    delete updateData.id;
    delete updateData.createdAt;
    
    // Add update metadata
    updateData.updatedAt = admin.firestore.FieldValue.serverTimestamp();
    updateData.updatedBy = req.user.uid;
    
    // Validate category if provided
    if (updateData.category && !['weekly', 'season'].includes(updateData.category)) {
      return res.status(400).json({
        success: false,
        error: 'Category must be either "weekly" or "season"'
      });
    }
    
    const docRef = admin.firestore()
      .collection('awards')
      .doc(awardId);
    
    const doc = await docRef.get();
    
    if (!doc.exists) {
      return res.status(404).json({
        success: false,
        error: 'Award not found'
      });
    }
    
    await docRef.update(updateData);
    
    const updatedDoc = await docRef.get();
    const updatedData = updatedDoc.data();
    // Remove the stored 'id' field to avoid overwriting the document ID
    const { id: _, ...updatedDataWithoutId } = updatedData;
    
    // Convert Firestore Timestamps to ISO strings
    const updatedAward = {
      id: updatedDoc.id, // Use the actual Firestore document ID
      ...updatedDataWithoutId,
      createdAt: updatedData.createdAt?.toDate ? updatedData.createdAt.toDate().toISOString() : updatedData.createdAt,
      updatedAt: updatedData.updatedAt?.toDate ? updatedData.updatedAt.toDate().toISOString() : updatedData.updatedAt,
    };
    
    res.json({
      success: true,
      data: updatedAward,
      message: 'Award updated successfully'
    });
  } catch (error) {
    console.error('[ADMIN] Error updating award:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to update award',
      message: error.message
    });
  }
});

/**
 * DELETE /api/admin/awards/:awardId - Delete award (Requires manage_awards permission - admin+)
 */
router.delete('/:awardId', authenticateUser, requireAdmin, requirePermission('manage_awards'), async (req, res) => {
  try {
    const { awardId } = req.params;
    
    const docRef = admin.firestore()
      .collection('awards')
      .doc(awardId);
    
    const doc = await docRef.get();
    
    if (!doc.exists) {
      return res.status(404).json({
        success: false,
        error: 'Award not found'
      });
    }
    
    await docRef.delete();
    
    res.json({
      success: true,
      message: 'Award deleted successfully'
    });
  } catch (error) {
    console.error('[ADMIN] Error deleting award:', error);
    res.status(500).json({
      success: false,
      error: 'Failed to delete award',
      message: error.message
    });
  }
});

module.exports = router;


