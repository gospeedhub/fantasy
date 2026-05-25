import Flutter
import UIKit
import FirebaseCore
import FirebaseFirestore
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var currentUid: String?
  private var currentCollection: String?
  private var channelIdentifier = "com.ifemwireless.gospeedhub/presence"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    FirebaseApp.configure()
    GeneratedPluginRegistrant.register(with: self)
    
    // Set notification center delegate
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    }
    
    // Register for remote notifications
    application.registerForRemoteNotifications()
    
    let controller : FlutterViewController = window?.rootViewController as! FlutterViewController
    let presenceChannel = FlutterMethodChannel(name: "com.ifemwireless.gospeedhub/presence",
                                              binaryMessenger: controller.binaryMessenger)
    
    presenceChannel.setMethodCallHandler({
      [weak self] (call: FlutterMethodCall, result: @escaping FlutterResult) -> Void in
      if call.method == "updateUid" {
        if let args = call.arguments as? [String: Any],
           let uid = args["uid"] as? String {
          let collection = args["collection"] as? String ?? "users"
          self?.currentUid = uid
          self?.currentCollection = collection
          UserDefaults.standard.set(uid, forKey: "presence_uid")
          UserDefaults.standard.set(collection, forKey: "presence_collection")
        } else {
          self?.currentUid = nil
          self?.currentCollection = nil
          UserDefaults.standard.removeObject(forKey: "presence_uid")
          UserDefaults.standard.removeObject(forKey: "presence_collection")
        }
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    })

    let badgeChannel = FlutterMethodChannel(name: "com.ifemwireless.gospeedhub/badge",
                                            binaryMessenger: controller.binaryMessenger)
    
    badgeChannel.setMethodCallHandler({
      (call: FlutterMethodCall, result: @escaping FlutterResult) -> Void in
      if call.method == "clearBadge" {
        if #available(iOS 16.0, *) {
          UNUserNotificationCenter.current().setBadgeCount(0) { error in
            if let error = error {
              print("Error resetting badge: \(error)")
            }
          }
        } else {
          UIApplication.shared.applicationIconBadgeNumber = 0
        }
        result(nil)
      } else if call.method == "setBadge" {
        if let args = call.arguments as? [String: Any],
           let count = args["count"] as? Int {
          if #available(iOS 16.0, *) {
            UNUserNotificationCenter.current().setBadgeCount(count) { error in
              if let error = error {
                print("Error setting badge: \(error)")
              }
            }
          } else {
            UIApplication.shared.applicationIconBadgeNumber = count
          }
        }
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    })
    
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func applicationWillTerminate(_ application: UIApplication) {
    let uid = currentUid ?? UserDefaults.standard.string(forKey: "presence_uid")
    let collection = currentCollection ?? UserDefaults.standard.string(forKey: "presence_collection") ?? "users"
    if let uid = uid {
      markOffline(uid: uid, collection: collection)
    }
    super.applicationWillTerminate(application)
  }

  override func applicationDidEnterBackground(_ application: UIApplication) {
    let controller : FlutterViewController = window?.rootViewController as! FlutterViewController
    let presenceChannel = FlutterMethodChannel(name: channelIdentifier, binaryMessenger: controller.binaryMessenger)
    presenceChannel.invokeMethod("onBackground", arguments: nil)
    super.applicationDidEnterBackground(application)
  }

  override func applicationWillEnterForeground(_ application: UIApplication) {
    let controller : FlutterViewController = window?.rootViewController as! FlutterViewController
    let presenceChannel = FlutterMethodChannel(name: channelIdentifier, binaryMessenger: controller.binaryMessenger)
    presenceChannel.invokeMethod("onForeground", arguments: nil)
    super.applicationWillEnterForeground(application)
  }

  private func markOffline(uid: String, collection: String) {
    let db = Firestore.firestore()
    let userRef = db.collection(collection).document(uid)
    
    // We use a background task to ensure the write has time to complete
    var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    backgroundTask = UIApplication.shared.beginBackgroundTask {
      UIApplication.shared.endBackgroundTask(backgroundTask)
      backgroundTask = .invalid
    }
    
    userRef.updateData([
      "isOnline": false,
      "lastSeen": FieldValue.serverTimestamp()
    ]) { error in
      if let error = error {
        print("Error marking offline on termination: \(error.localizedDescription)")
      } else {
        print("Successfully marked offline on termination")
      }
      UIApplication.shared.endBackgroundTask(backgroundTask)
      backgroundTask = .invalid
    }
    
    // Wait briefly for the fire-and-forget write
    Thread.sleep(forTimeInterval: 0.5)
  }
}
