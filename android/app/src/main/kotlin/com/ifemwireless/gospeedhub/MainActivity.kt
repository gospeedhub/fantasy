package com.ifemwireless.gospeedhub

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.ifemwireless.gospeedhub/presence"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "updateUid") {
                val uid = call.argument<String?>("uid")
                val collection = call.argument<String?>("collection")
                handleUidUpdate(uid, collection)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onResume() {
        super.onResume()
        flutterEngine?.dartExecutor?.binaryMessenger?.let {
            MethodChannel(it, CHANNEL).invokeMethod("onForeground", null)
        }
    }

    override fun onPause() {
        super.onPause()
        flutterEngine?.dartExecutor?.binaryMessenger?.let {
            MethodChannel(it, CHANNEL).invokeMethod("onBackground", null)
        }
    }

    override fun onStop() {
        super.onStop()
        flutterEngine?.dartExecutor?.binaryMessenger?.let {
            MethodChannel(it, CHANNEL).invokeMethod("onBackground", null)
        }
    }

    private fun handleUidUpdate(uid: String?, collection: String?) {
        android.util.Log.d("PresenceService", "MainActivity: handleUidUpdate called with UID: $uid, collection: $collection")
        val intent = Intent(this, PresenceTerminationService::class.java)
        if (uid != null && collection != null) {
            intent.putExtra("uid", uid)
            intent.putExtra("collection", collection)
            android.util.Log.d("PresenceService", "MainActivity: Starting PresenceTerminationService for $uid in $collection")
            startService(intent)
        } else {
            android.util.Log.d("PresenceService", "MainActivity: Stopping PresenceTerminationService")
            stopService(intent)
        }
    }
}
