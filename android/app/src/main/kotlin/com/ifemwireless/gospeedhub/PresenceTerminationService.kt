package com.ifemwireless.gospeedhub

import android.app.Service
import android.content.Intent
import android.os.IBinder
import android.util.Log
import com.google.firebase.firestore.FirebaseFirestore
import com.google.firebase.firestore.FieldValue

class PresenceTerminationService : Service() {
    private var currentUid: String? = null
    private var currentCollection: String? = "users"

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        currentUid = intent?.getStringExtra("uid")
        currentCollection = intent?.getStringExtra("collection") ?: "users"
        Log.d("PresenceService", "Service started with UID: $currentUid, Collection: $currentCollection")
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)
        Log.d("PresenceService", "App task removed (swiped away). Marking offline for: $currentUid")

        val uid = currentUid
        val collection = currentCollection
        if (uid != null && collection != null) {
            Log.d("PresenceService", "Marking offline now for $uid in $collection")
            markOffline(uid, collection)
        } else {
            Log.e("PresenceService", "Cannot mark offline: UID or Collection is null (UID: $uid, Coll: $collection)")
        }
        
        // Stop the service after attempting to mark offline
        stopSelf()
    }

    private fun markOffline(uid: String, collection: String) {
        try {
            val db = FirebaseFirestore.getInstance()
            val userRef = db.collection(collection).document(uid)
            
            val updates = mapOf(
                "isOnline" to false,
                "lastSeen" to FieldValue.serverTimestamp()
            )

            // Perform an immediate write
            // Note: Since the process is about to die, we don't have much time.
            // Firestore SDK handles offline persistence and will sync if it can,
            // but for a task removal, it usually has enough time for a tiny packet.
            userRef.update(updates)
                .addOnSuccessListener {
                    Log.d("PresenceService", "Successfully marked user offline on termination")
                }
                .addOnFailureListener { e: Exception ->
                    Log.e("PresenceService", "Failed to mark user offline on termination: ${e.message}")
                }
        } catch (e: Exception) {
            Log.e("PresenceService", "Error in markOffline: ${e.message}")
        }
    }
}
