const admin = require('firebase-admin');

class UserSessionService {
  constructor() {
    this.db = admin.firestore();
  }

  _timestampFrom(date) {
    return admin.firestore.Timestamp.fromDate(date);
  }

  _now() {
    return new Date();
  }

  _dayKey(date) {
    const year = date.getUTCFullYear();
    const month = String(date.getUTCMonth() + 1).padStart(2, '0');
    const day = String(date.getUTCDate()).padStart(2, '0');
    return `${year}-${month}-${day}`;
  }

  _monthKey(date) {
    const year = date.getUTCFullYear();
    const month = String(date.getUTCMonth() + 1).padStart(2, '0');
    return `${year}-${month}`;
  }

  async getSessionOverview({
    startDate,
    endDate,
    groupBy = 'day',
  }) {
    const sessions = await this._fetchSessionsInRange(startDate, endDate);
    const buckets = new Map();
    const userAggregates = new Map();
    let totalDuration = 0;
    let longestSession = 0;
    let activeNow = 0;

    const now = this._now();

    sessions.forEach((session) => {
      const startedAt = session.startedAt?.toDate
        ? session.startedAt.toDate()
        : now;
      const endedAt = session.endedAt?.toDate
        ? session.endedAt.toDate()
        : null;
      const durationSeconds =
        session.durationSeconds ??
        Math.max(
          0,
          Math.round(
            ((session.isActive ? now : endedAt || now).getTime() -
              startedAt.getTime()) /
              1000,
          ),
        );

      totalDuration += durationSeconds;
      longestSession = Math.max(longestSession, durationSeconds);
      if (session.isActive) {
        activeNow += 1;
      }

      const bucketKey =
        groupBy === 'month' ? this._monthKey(startedAt) : this._dayKey(startedAt);

      if (!buckets.has(bucketKey)) {
        buckets.set(bucketKey, {
          key: bucketKey,
          periodStart: startedAt,
          sessionCount: 0,
          loginCount: 0,
          totalDurationSeconds: 0,
          uniqueUsers: new Set(),
        });
      }

      const bucket = buckets.get(bucketKey);
      bucket.sessionCount += 1;
      bucket.loginCount += 1;
      bucket.totalDurationSeconds += durationSeconds;
      bucket.uniqueUsers.add(session.userId);

      if (!userAggregates.has(session.userId)) {
        userAggregates.set(session.userId, {
          userId: session.userId,
          sessionCount: 0,
          totalDurationSeconds: 0,
          longestSessionSeconds: 0,
        });
      }

      const aggregate = userAggregates.get(session.userId);
      aggregate.sessionCount += 1;
      aggregate.totalDurationSeconds += durationSeconds;
      aggregate.longestSessionSeconds = Math.max(
        aggregate.longestSessionSeconds,
        durationSeconds,
      );
    });

    const bucketArray = Array.from(buckets.values())
      .map((bucket) => ({
        key: bucket.key,
        periodStart: bucket.periodStart.toISOString(),
        sessionCount: bucket.sessionCount,
        loginCount: bucket.loginCount,
        totalDurationSeconds: bucket.totalDurationSeconds,
        uniqueUsers: bucket.uniqueUsers.size,
        avgDurationSeconds:
          bucket.sessionCount > 0
            ? Math.round(bucket.totalDurationSeconds / bucket.sessionCount)
            : 0,
      }))
      .sort((a, b) => new Date(a.periodStart) - new Date(b.periodStart));

    const totalSessions = sessions.length;
    const uniqueUsers = userAggregates.size;
    const multiLoginUsers = Array.from(userAggregates.values()).filter(
      (aggregate) => aggregate.sessionCount > 1,
    ).length;

    return {
      range: {
        start: startDate.toISOString(),
        end: endDate.toISOString(),
        groupBy,
      },
      summary: {
        totalSessions,
        uniqueUsers,
        totalDurationSeconds: totalDuration, // Fixed: use totalDuration variable
        avgSessionSeconds:
          totalSessions > 0 ? Math.round(totalDuration / totalSessions) : 0,
        longestSessionSeconds: longestSession, // Fixed: use longestSession variable
        multiLoginUsers,
        activeNow,
      },
      buckets: bucketArray,
    };
  }

  async getHeavyUsers({
    startDate,
    endDate,
    limit = 10,
    metric = 'duration',
  }) {
    const sessions = await this._fetchSessionsInRange(startDate, endDate);
    const userAggregates = new Map();
    const now = this._now();

    sessions.forEach((session) => {
      const startedAt = session.startedAt?.toDate
        ? session.startedAt.toDate()
        : now;
      const endedAt = session.endedAt?.toDate
        ? session.endedAt.toDate()
        : null;
      const durationSeconds =
        session.durationSeconds ??
        Math.max(
          0,
          Math.round(
            ((session.isActive ? now : endedAt || now).getTime() -
              startedAt.getTime()) /
              1000,
          ),
        );

      if (!userAggregates.has(session.userId)) {
        userAggregates.set(session.userId, {
          userId: session.userId,
          sessionCount: 0,
          totalDurationSeconds: 0,
          longestSessionSeconds: 0,
          totalActions: 0,
          lastActiveAt: session.lastActivityAt?.toDate
            ? session.lastActivityAt.toDate()
            : startedAt,
        });
      }

      const aggregate = userAggregates.get(session.userId);
      aggregate.sessionCount += 1;
      aggregate.totalDurationSeconds += durationSeconds;
      aggregate.longestSessionSeconds = Math.max(
        aggregate.longestSessionSeconds,
        durationSeconds,
      );
      aggregate.totalActions += session.totalActions || 0;
      if (session.lastActivityAt?.toDate) {
        aggregate.lastActiveAt = session.lastActivityAt.toDate();
      }
    });

    const sorted = Array.from(userAggregates.values()).sort((a, b) => {
      switch (metric) {
        case 'logins':
          return b.sessionCount - a.sessionCount;
        case 'avg':
          return b.avgSessionSeconds - a.avgSessionSeconds;
        case 'duration':
        default:
          return b.totalDurationSeconds - a.totalDurationSeconds;
      }
    });

    const topUsers = sorted.slice(0, limit);
    const profiles = await this._getUserProfiles(topUsers.map((u) => u.userId));

    return topUsers.map((user) => ({
      ...user,
      displayName: profiles[user.userId]?.displayName || 'Unknown User',
      email: profiles[user.userId]?.email || '',
      photoURL: profiles[user.userId]?.photoURL || null,
      avgSessionSeconds:
        user.sessionCount > 0
          ? Math.round(user.totalDurationSeconds / user.sessionCount)
          : 0,
      lastActiveAt: user.lastActiveAt.toISOString(),
    }));
  }

  async listSessions({
    startDate,
    endDate,
    limit = 50,
  }) {
    const snapshot = await this.db
      .collection('userSessions')
      .where('startedAt', '>=', this._timestampFrom(startDate))
      .where('startedAt', '<=', this._timestampFrom(endDate))
      .orderBy('startedAt', 'desc')
      .limit(limit)
      .get();

    const sessions = snapshot.docs.map((doc) => ({
      id: doc.id,
      ...doc.data(),
    }));

    const profiles = await this._getUserProfiles(
      sessions.map((session) => session.userId),
    );

    return sessions.map((session) => ({
      sessionId: session.sessionId,
      userId: session.userId,
      displayName: profiles[session.userId]?.displayName || 'Unknown User',
      email: profiles[session.userId]?.email || '',
      startedAt: session.startedAt?.toDate
        ? session.startedAt.toDate().toISOString()
        : null,
      endedAt: session.endedAt?.toDate
        ? session.endedAt.toDate().toISOString()
        : null,
      isActive: session.isActive ?? false,
      durationSeconds: session.durationSeconds ?? 0,
      totalActions: session.totalActions ?? 0,
      loginMethod: session.loginMethod || 'unknown',
      platform: session.platform || 'unknown',
      appVersion: session.appVersion || 'unknown',
    }));
  }

  async _fetchSessionsInRange(startDate, endDate) {
    const snapshot = await this.db
      .collection('userSessions')
      .where('startedAt', '>=', this._timestampFrom(startDate))
      .where('startedAt', '<=', this._timestampFrom(endDate))
      .orderBy('startedAt', 'asc')
      .get();

    return snapshot.docs.map((doc) => doc.data());
  }

  async _getUserProfiles(userIds) {
    const uniqueIds = Array.from(new Set(userIds)).filter(Boolean);
    if (!uniqueIds.length) {
      return {};
    }

    const batches = [];
    for (let i = 0; i < uniqueIds.length; i += 10) {
      batches.push(uniqueIds.slice(i, i + 10));
    }

    const profileMap = {};
    for (const batch of batches) {
      const promises = batch.map((userId) =>
        this.db.collection('users').doc(userId).get(),
      );
      const results = await Promise.all(promises);
      results.forEach((doc) => {
        if (doc.exists) {
          profileMap[doc.id] = doc.data();
        }
      });
    }

    return profileMap;
  }

  /**
   * Extract device information from deviceInfo map
   * @param {Object} deviceInfo - The deviceInfo map from session
   * @param {String} platform - The platform (android, ios, web)
   * @returns {Object} - Object with deviceName, deviceModel, osVersion
   */
  _extractDeviceInfoFromMap(deviceInfo, platform) {
    if (!deviceInfo || typeof deviceInfo !== 'object') {
      return { deviceName: null, deviceModel: null, osVersion: null };
    }

    const platformLower = (platform || '').toLowerCase();

    if (platformLower === 'android') {
      const model = deviceInfo.model || deviceInfo.device || null;
      const manufacturer = deviceInfo.manufacturer || deviceInfo.brand || '';
      
      let deviceName = null;
      if (manufacturer && model) {
        deviceName = `${manufacturer} ${model}`.trim();
      } else if (model) {
        deviceName = model;
      }

      let osVersion = null;
      if (deviceInfo.version) {
        if (typeof deviceInfo.version === 'object' && deviceInfo.version.release) {
          const release = deviceInfo.version.release;
          if (release && release !== 'Unknown') {
            osVersion = `Android ${release}`;
          }
        } else if (typeof deviceInfo.version === 'string') {
          osVersion = `Android ${deviceInfo.version}`;
        }
      }

      return { deviceName, deviceModel: model, osVersion };
    } else if (platformLower === 'ios') {
      const name = deviceInfo.name || null;
      const model = deviceInfo.model || null;
      let osVersion = null;
      if (deviceInfo.systemVersion) {
        osVersion = `iOS ${deviceInfo.systemVersion}`;
      }
      return { deviceName: name, deviceModel: model, osVersion };
    } else if (platformLower === 'web') {
      const browserName = deviceInfo.browserName || deviceInfo.appName || null;
      const platformName = deviceInfo.platform || 'Web';
      const appVersion = deviceInfo.appVersion || null;
      return { deviceName: browserName, deviceModel: platformName, osVersion: appVersion };
    }

    return { deviceName: null, deviceModel: null, osVersion: null };
  }

  /**
   * Get device analytics grouped by platform
   * Returns platform counts and detailed device information
   */
  async getDeviceAnalytics({ startDate, endDate, platform = null }) {
    const sessions = await this._fetchSessionsInRange(startDate, endDate);
    
    // Group by platform
    const platformStats = {};
    const deviceDetails = {}; // platform -> Set of unique device identifiers
    
    sessions.forEach((session) => {
      const platformName = (session.platform || 'unknown').toLowerCase();
      
      // Try to get device info from session fields first, fallback to deviceInfo map
      let deviceName = session.deviceName;
      let deviceModel = session.deviceModel;
      let osVersion = session.osVersion;
      
      // If missing, extract from deviceInfo map
      if (!deviceName || !deviceModel || !osVersion || 
          deviceName === 'Unknown Device' || deviceModel === 'Unknown' || osVersion === 'Unknown') {
        const extracted = this._extractDeviceInfoFromMap(session.deviceInfo, platformName);
        deviceName = deviceName && deviceName !== 'Unknown Device' ? deviceName : (extracted.deviceName || 'Unknown Device');
        deviceModel = deviceModel && deviceModel !== 'Unknown' ? deviceModel : (extracted.deviceModel || 'Unknown');
        osVersion = osVersion && osVersion !== 'Unknown' ? osVersion : (extracted.osVersion || 'Unknown');
      }
      
      // Initialize platform stats
      if (!platformStats[platformName]) {
        platformStats[platformName] = {
          platform: platformName,
          userCount: new Set(),
          sessionCount: 0,
          deviceCount: new Set(),
          osVersions: {},
          deviceModels: {},
        };
      }
      
      const stats = platformStats[platformName];
      stats.userCount.add(session.userId);
      stats.sessionCount += 1;
      
      // Track unique devices by device name + model + os version
      const deviceKey = `${deviceName}|${deviceModel}|${osVersion}`;
      stats.deviceCount.add(deviceKey);
      
      // Track OS versions
      if (osVersion !== 'Unknown') {
        stats.osVersions[osVersion] = (stats.osVersions[osVersion] || 0) + 1;
      }
      
      // Track device models
      if (deviceModel !== 'Unknown') {
        stats.deviceModels[deviceModel] = (stats.deviceModels[deviceModel] || 0) + 1;
      }
      
      // Store detailed device information
      if (!deviceDetails[platformName]) {
        deviceDetails[platformName] = new Map();
      }
      
      if (!deviceDetails[platformName].has(deviceKey)) {
        deviceDetails[platformName].set(deviceKey, {
          deviceName,
          deviceModel,
          osVersion,
          userCount: new Set(),
          sessionCount: 0,
        });
      }
      
      const deviceInfo = deviceDetails[platformName].get(deviceKey);
      deviceInfo.userCount.add(session.userId);
      deviceInfo.sessionCount += 1;
    });
    
    // Convert Sets to counts and format response
    const platformArray = Object.values(platformStats).map((stats) => ({
      platform: stats.platform,
      userCount: stats.userCount.size,
      sessionCount: stats.sessionCount,
      deviceCount: stats.deviceCount.size,
      osVersions: stats.osVersions,
      deviceModels: stats.deviceModels,
    }));
    
    // Convert device details to array format
    const deviceDetailsArray = {};
    Object.keys(deviceDetails).forEach((platformName) => {
      const devices = Array.from(deviceDetails[platformName].values()).map((device) => ({
        deviceName: device.deviceName,
        deviceModel: device.deviceModel,
        osVersion: device.osVersion,
        userCount: device.userCount.size,
        sessionCount: device.sessionCount,
      }));
      
      // Sort by session count descending
      devices.sort((a, b) => b.sessionCount - a.sessionCount);
      deviceDetailsArray[platformName] = devices;
    });
    
    // Filter by platform if specified
    if (platform) {
      const filteredPlatform = platformArray.find((p) => 
        p.platform.toLowerCase() === platform.toLowerCase()
      );
      
      return {
        platforms: filteredPlatform ? [filteredPlatform] : [],
        deviceDetails: filteredPlatform 
          ? { [platform.toLowerCase()]: deviceDetailsArray[platform.toLowerCase()] || [] }
          : {},
      };
    }
    
    return {
      platforms: platformArray.sort((a, b) => b.userCount - a.userCount),
      deviceDetails: deviceDetailsArray,
    };
  }
}

module.exports = UserSessionService;

