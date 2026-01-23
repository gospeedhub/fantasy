const admin = require('firebase-admin');

/**
 * PresenceSyncService
 * 
 * Listens to Realtime Database "status/{uid}" events and syncs the online/offline
 * status to Firestore. This is the backend component of the "reliable presence" system.
 * 
 * It uses event listeners (child_added, child_changed) rather than periodic scanning
 * to be extremely efficient and cost-effective.
 */
class PresenceSyncService {
    constructor() {
        this.db = admin.database();
        this.firestore = admin.firestore();
        this.statusRef = this.db.ref('status');
        this.isInitialized = false;
    }

    /**
     * Initialize the Realtime Database listeners
     */
    initialize() {
        if (this.isInitialized) {
            console.log('[PresenceSync] Service already initialized');
            return;
        }

        console.log('[PresenceSync] Initializing presence synchronization service...');

        try {
            // Listen for new connections (users coming online)
            this.statusRef.on('child_added', this._handleStatusChange.bind(this));

            // Listen for status changes (e.g. online -> offline triggers)
            this.statusRef.on('child_changed', this._handleStatusChange.bind(this));

            // Listen for removals (explicit offline or cleanup)
            // Note: In some patterns, "offline" is just a state change, in others it's a removal.
            // Our client sets { state: 'offline' } on disconnect, which is a 'child_changed'.
            // But if we ever delete the node, we should treat it as offline too.
            this.statusRef.on('child_removed', this._handleStatusRemoval.bind(this));

            this.isInitialized = true;
            console.log('[PresenceSync] Listeners attached to "status/" node');
        } catch (error) {
            console.error('[PresenceSync] Failed to initialize listeners:', error);
        }
    }

    /**
     * Handle status updates (Added or Changed)
     */
    async _handleStatusChange(snapshot) {
        const userId = snapshot.key;
        const statusData = snapshot.val();

        if (!userId || !statusData) return;

        // We only care about the 'state' field ('online' or 'offline')
        const state = statusData.state;
        // const lastChanged = statusData.last_changed; // We use server timestamp for Firestore

        if (state === 'online') {
            await this._markUserOnline(userId);
        } else if (state === 'offline') {
            await this._markUserOffline(userId);
        }
    }

    /**
     * Handle status node removal (User deleted or cleanup)
     * Treat as offline.
     */
    async _handleStatusRemoval(snapshot) {
        const userId = snapshot.key;
        if (userId) {
            console.log(`[PresenceSync] Status removed for ${userId} -> Marking offline`);
            await this._markUserOffline(userId);
        }
    }

    /**
     * Update Firestore to Online
     */
    async _markUserOnline(userId) {
        try {
            const userRef = this.firestore.collection('users').doc(userId);

            // Check existence first to prevent ghost users
            // This is a small read cost but safer. We could skip it if we trust the flow.
            // For backend efficiency, maybe we trust update() to fail if not exists?
            // update() fails if doc missing. set({merge:true}) creates it.
            // We want to avoid creating ghost users, so use update().

            await userRef.update({
                isOnline: true,
                lastSeen: admin.firestore.FieldValue.serverTimestamp()
            });
            console.log(`[PresenceSync] Synced ONLINE: ${userId}`);
        } catch (error) {
            // If error is code 5 (NOT_FOUND), it means user doc doesn't exist. Ignore.
            if (error.code === 5) return;
            console.error(`[PresenceSync] Error marking online ${userId}:`, error.message);
        }
    }

    /**
     * Update Firestore to Offline
     */
    async _markUserOffline(userId) {
        try {
            const userRef = this.firestore.collection('users').doc(userId);

            await userRef.update({
                isOnline: false,
                lastSeen: admin.firestore.FieldValue.serverTimestamp(),
                currentSessionId: admin.firestore.FieldValue.delete() // Clear session
            });
            console.log(`[PresenceSync] Synced OFFLINE: ${userId}`);
        } catch (error) {
            if (error.code === 5) return; // Doc not found
            console.error(`[PresenceSync] Error marking offline ${userId}:`, error.message);
        }
    }
}

module.exports = new PresenceSyncService();
