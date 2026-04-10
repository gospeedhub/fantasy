# Online Presence Documentation

This document explains how user/admin online status is implemented in this project, which data source is authoritative, and what improvements were added to solve termination and web-tab issues.

## Current Source of Truth

- **Primary live presence source:** Firebase Realtime Database (RTDB)
  - Path: `presence/{uid}`
- **Compatibility/fallback source:** Firestore
  - User collection: `users/{uid}` (`isOnline`, `lastSeen`, `platform`, `presence_source`)
  - Admin collection: `adminUsers/{uid}` (`isOnline`, `lastSeen`, `platform`, `presence_source`)

## Why RTDB Is Used

Firestore does not provide a true server-side disconnect hook.  
RTDB provides `onDisconnect()`, which is executed by Firebase servers when the client connection is lost (app kill/crash/network drop).

This is what makes termination handling reliable.

## Client App Presence Flow

File: `lib/services/presence_service.dart`

### Initialization

- Service starts at app bootstrap from `lib/main.dart`.
- On authenticated user:
  - validates user document existence in Firestore
  - starts RTDB presence tracking
  - syncs native channel UID (Android/iOS fallback hooks)

### RTDB Tracking

- Watches `.info/connected`.
- When connected:
  1. Registers `onDisconnect()` with offline payload.
  2. Sets presence based on app/web active state:
     - active foreground -> online
     - background/hidden -> offline

### Lifecycle Handling

- On `resumed`:
  - marks online in RTDB
  - mirrors online in Firestore
- On `paused/inactive/hidden`:
  - marks offline in RTDB
  - immediate Firestore offline update

### Sign-out Handling

- `manualDisconnect()` and tracking stop:
  - mark RTDB offline
  - mark Firestore offline
  - cleanup subscriptions and native sync

## Web-Specific Behavior

Files:
- `lib/services/web_presence_hooks.dart`
- `lib/services/web_presence_hooks_stub.dart`
- `lib/services/web_presence_hooks_web.dart`

Because web tab lifecycle can differ from mobile, browser events are used:

- `visibilitychange`
- `window blur`
- `window focus`

Presence is updated with strict active-tab logic:

- visible + focused + resumed -> online
- hidden/blur/background -> offline

To avoid flicker from rapid event bursts, a debounce is applied in `PresenceService`:

- `_debouncedApplyWebPresenceState(...)` with 350ms delay

## Platform Labeling

Platform values are normalized in both client and admin presence services:

- `web`
- `android`
- `ios`
- fallback: `unknown`

This replaced the earlier Android-vs-iOS-only logic that mis-labeled web as iOS.

## Admin Panel Presence Read Logic

Primary file: `gospeed_hub_admin_panel/lib/services/admin/users_admin_service.dart`

### Online Users List

`onlineUsersStream()` now:

- reads user/admin profile records from Firestore
- reads presence map from RTDB
- resolves online state as:
  1. RTDB presence when available
  2. Firestore fallback when RTDB entry is missing (with `lastSeen` freshness check)

### User Detail Online Badge

`gospeed_hub_admin_panel/lib/controllers/admin/user_detail_controller.dart`

- subscribes to `userOnlineStatusStream(userId)`
- uses live RTDB status first, Firestore fallback second

## Firebase Options Update

Both apps include RTDB `databaseURL` in Firebase options:

- `lib/firebase_options.dart`
- `gospeed_hub_admin_panel/lib/firebase_options.dart`

Configured URL:

- `https://gospeed-hub-default-rtdb.firebaseio.com`

## Security Rules (RTDB)

Rules should allow authenticated users to write only their own presence node:

- Write: `presence/{uid}` only when `auth.uid == uid`
- Read: according to product policy (currently authenticated read is acceptable for admin/live features)

## Improvements Implemented

1. Added RTDB presence with server-side `onDisconnect()`.
2. Kept Firestore presence writes for migration compatibility.
3. Switched admin online evaluation to RTDB-first + Firestore fallback.
4. Added correct platform detection (`web/android/ios`).
5. Added web visibility/focus listeners for accurate tab/minimize status.
6. Added debounce for web presence transitions to prevent rapid toggling.

## Remaining Recommendation

If multi-tab accuracy for the same user becomes important, move from single-node presence:

- current: `presence/{uid}`

to per-connection model:

- `presence/{uid}/connections/{connectionId}`

Then compute user online if at least one active connection exists.
