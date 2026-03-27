const assert = require("assert");
const admin = require("firebase-admin");

const originalFieldValue = {
  serverTimestamp: admin.firestore.FieldValue.serverTimestamp,
  increment: admin.firestore.FieldValue.increment,
  arrayUnion: admin.firestore.FieldValue.arrayUnion,
};

admin.firestore.FieldValue.serverTimestamp = () => ({ __op: "serverTimestamp" });
admin.firestore.FieldValue.increment = (amount) => ({ __op: "increment", amount });
admin.firestore.FieldValue.arrayUnion = (...values) => ({ __op: "arrayUnion", values });

const RegistrationService = require("../services/RegistrationService");

function clone(value) {
  return value === undefined ? undefined : JSON.parse(JSON.stringify(value));
}

function getByPath(target, dottedPath) {
  const parts = dottedPath.split(".");
  let current = target;

  for (const part of parts) {
    if (current == null || !(part in current)) {
      return undefined;
    }
    current = current[part];
  }

  return current;
}

function setByPath(target, dottedPath, value) {
  const parts = dottedPath.split(".");
  let current = target;

  for (let i = 0; i < parts.length - 1; i++) {
    const part = parts[i];
    if (!current[part] || typeof current[part] !== "object" || Array.isArray(current[part])) {
      current[part] = {};
    }
    current = current[part];
  }

  current[parts[parts.length - 1]] = value;
}

function applyValue(existingValue, incomingValue) {
  if (incomingValue && typeof incomingValue === "object" && incomingValue.__op) {
    switch (incomingValue.__op) {
      case "serverTimestamp":
        return "SERVER_TIMESTAMP";
      case "increment":
        return (existingValue || 0) + incomingValue.amount;
      case "arrayUnion": {
        const current = Array.isArray(existingValue) ? [...existingValue] : [];
        for (const value of incomingValue.values) {
          if (!current.includes(value)) {
            current.push(value);
          }
        }
        return current;
      }
      default:
        throw new Error(`Unsupported FieldValue op: ${incomingValue.__op}`);
    }
  }

  if (incomingValue && typeof incomingValue === "object" && !Array.isArray(incomingValue)) {
    return resolveFieldValues(incomingValue, existingValue && typeof existingValue === "object" ? existingValue : {});
  }

  return incomingValue;
}

function resolveFieldValues(source, existing = {}) {
  const output = clone(existing) || {};

  for (const [key, value] of Object.entries(source)) {
    if (key.includes(".")) {
      const prior = getByPath(output, key);
      setByPath(output, key, applyValue(prior, value));
      continue;
    }

    output[key] = applyValue(output[key], value);
  }

  return output;
}

class FakeDocumentSnapshot {
  constructor(id, data) {
    this.id = id;
    this._data = data === undefined ? undefined : clone(data);
    this.exists = data !== undefined;
  }

  data() {
    return this._data === undefined ? undefined : clone(this._data);
  }
}

class FakeDocumentReference {
  constructor(db, collectionName, id) {
    this._db = db;
    this._collectionName = collectionName;
    this.id = id;
    this.path = `${collectionName}/${id}`;
  }

  async get() {
    return new FakeDocumentSnapshot(this.id, this._db._getData(this._collectionName, this.id));
  }
}

class FakeCollectionReference {
  constructor(db, name) {
    this._db = db;
    this._name = name;
  }

  doc(id) {
    const docId = id || `${this._name}_${++this._db._autoId}`;
    return new FakeDocumentReference(this._db, this._name, docId);
  }

  async get() {
    const docs = this._db._getCollectionEntries(this._name).map(([id, data]) => new FakeDocumentSnapshot(id, data));
    return {
      empty: docs.length === 0,
      size: docs.length,
      docs,
    };
  }
}

class FakeTransaction {
  constructor(db) {
    this._db = db;
    this._pending = new Map();
  }

  _pendingKey(ref) {
    return ref.path;
  }

  _resolveForWrite(ref) {
    const key = this._pendingKey(ref);
    if (this._pending.has(key)) {
      return clone(this._pending.get(key));
    }

    return clone(this._db._getData(ref._collectionName, ref.id));
  }

  async get(ref) {
    return new FakeDocumentSnapshot(ref.id, this._db._getData(ref._collectionName, ref.id));
  }

  async getAll(...refs) {
    return Promise.all(refs.map((ref) => this.get(ref)));
  }

  set(ref, data, options = {}) {
    const key = this._pendingKey(ref);
    const base = options.merge ? this._resolveForWrite(ref) || {} : {};
    const next = resolveFieldValues(data, base);
    this._pending.set(key, next);
    return this;
  }

  update(ref, data) {
    const key = this._pendingKey(ref);
    const current = this._resolveForWrite(ref);

    if (!current) {
      throw new Error(`Document does not exist for update: ${ref.path}`);
    }

    const next = resolveFieldValues(data, current);
    this._pending.set(key, next);
    return this;
  }

  commit() {
    for (const [path, data] of this._pending.entries()) {
      const [collectionName, id] = path.split("/");
      this._db._setData(collectionName, id, data);
    }
  }
}

class FakeFirestore {
  constructor(seed = {}) {
    this._store = clone(seed);
    this._autoId = 0;
    this.nextTransactionAttempts = 1;
  }

  collection(name) {
    return new FakeCollectionReference(this, name);
  }

  async runTransaction(callback) {
    const attempts = this.nextTransactionAttempts || 1;
    this.nextTransactionAttempts = 1;
    let result;

    for (let attempt = 0; attempt < attempts; attempt++) {
      const transaction = new FakeTransaction(this);
      result = await callback(transaction);
      if (attempt === attempts - 1) {
        transaction.commit();
      }
    }

    return result;
  }

  _getCollectionEntries(name) {
    const collection = this._store[name] || {};
    return Object.entries(collection).map(([id, data]) => [id, clone(data)]);
  }

  _getData(collectionName, id) {
    return clone(this._store[collectionName]?.[id]);
  }

  _setData(collectionName, id, data) {
    if (!this._store[collectionName]) {
      this._store[collectionName] = {};
    }
    this._store[collectionName][id] = clone(data);
  }
}

function createDeps(seed = {}) {
  const db = new FakeFirestore(seed);
  const calls = {
    initializeUserPoints: [],
    updateUserPoints: [],
    insertUserIntoGameweekRanking: [],
    insertUserIntoSeasonalRanking: [],
  };

  const ups = {
    initializeUserPoints: async (userId) => {
      calls.initializeUserPoints.push({ userId });
    },
    updateUserPoints: async (userId, source, points, metadata) => {
      calls.updateUserPoints.push({ userId, source, points, metadata: clone(metadata) });
      return { newTotal: points };
    },
    insertUserIntoGameweekRanking: async (...args) => {
      calls.insertUserIntoGameweekRanking.push(args);
    },
    insertUserIntoSeasonalRanking: async (...args) => {
      calls.insertUserIntoSeasonalRanking.push(args);
    },
  };

  const gws = {
    getCurrentGameweek: async () => 7,
  };

  const config = {
    getCurrentSeasonString: () => "2025/26",
  };

  return {
    db,
    calls,
    service: new RegistrationService(db, ups, gws, config),
  };
}

async function testNewUserRegistration() {
  const { db, calls, service } = createDeps();

  const result = await service.registerUser("user_new", {
    displayName: "Alice",
    email: "alice@example.com",
  });

  assert.equal(result.success, true);
  assert.equal(result.isNewUser, true);
  assert.equal(result.inviteCode.length, 8);

  const user = (await db.collection("users").doc("user_new").get()).data();
  assert.equal(user.displayName, "Alice");
  assert.equal(user.email, "alice@example.com");
  assert.equal(user.inviteCode, result.inviteCode);
  assert.equal(user.referralLevel, 0);
  assert.equal(user.totalReferrals, 0);
  assert.equal(user.referralProcessed, true);
  assert.equal(user.signupBonusAwardedAt, "SERVER_TIMESTAMP");

  const inviteCode = (await db.collection("inviteCodes").doc(result.inviteCode).get()).data();
  assert.equal(inviteCode.userId, "user_new");
  assert.equal(inviteCode.isActive, true);

  assert.deepEqual(calls.initializeUserPoints, [{ userId: "user_new" }]);
  assert.equal(calls.updateUserPoints.length, 1);
  assert.deepEqual(calls.updateUserPoints[0], {
    userId: "user_new",
    source: "signup_bonus",
    points: 30,
    metadata: {
      source: "registration",
      gameweek: 7,
      season: "2025/26",
      skipMainTotals: true,
    },
  });
  assert.equal(calls.insertUserIntoGameweekRanking.length, 1);
  assert.equal(calls.insertUserIntoSeasonalRanking.length, 1);
}

async function testLevelOneReferralAward() {
  const { db, calls, service } = createDeps({
    users: {
      referrer_1: {
        uid: "referrer_1",
        displayName: "Referrer",
        inviteCode: "ABCD1234",
        referralLevel: 0,
        referralPath: [],
        totalPoints: 0,
        totalReferrals: 0,
        signupBonusAwardedAt: "OLD_TS",
        referralProcessed: true,
      },
    },
    inviteCodes: {
      ABCD1234: {
        userId: "referrer_1",
        code: "ABCD1234",
        isActive: true,
        usageCount: 0,
      },
    },
  });

  const result = await service.registerUser("referred_1", {
    displayName: "Referred",
    email: "referred@example.com",
    referralCode: "ABCD1234",
  });

  assert.equal(result.referredBy, "referrer_1");

  const referred = (await db.collection("users").doc("referred_1").get()).data();
  assert.equal(referred.referredBy, "referrer_1");
  assert.deepEqual(referred.referralPath, ["referrer_1"]);

  const referrer = (await db.collection("users").doc("referrer_1").get()).data();
  assert.equal(referrer.totalPoints, 5);
  assert.equal(referrer.totalReferrals, 1);

  const hierarchy = (await db.collection("referralHierarchy").doc("referrer_1").get()).data();
  assert.equal(hierarchy.totalNetwork, 1);
  assert.equal(hierarchy.level1Count, 1);
  assert.deepEqual(hierarchy.level1, ["referred_1"]);

  const referrals = await db.collection("referrals").get();
  assert.equal(referrals.size, 1);
  assert.equal(referrals.docs[0].data().referrerId, "referrer_1");
  assert.equal(referrals.docs[0].data().referredUserId, "referred_1");

  assert.equal(calls.updateUserPoints.length, 2);
  assert.equal(calls.updateUserPoints[1].userId, "referrer_1");
  assert.equal(calls.updateUserPoints[1].source, "referral_points");
  assert.equal(calls.updateUserPoints[1].points, 5);
}

async function testThreeLevelReferralAward() {
  const { db, calls, service } = createDeps({
    users: {
      level1: {
        uid: "level1",
        displayName: "Level1",
        inviteCode: "L1CODE11",
        referralLevel: 0,
        referralPath: [],
        totalPoints: 0,
        totalReferrals: 0,
        signupBonusAwardedAt: "OLD_TS",
        referralProcessed: true,
      },
      level2: {
        uid: "level2",
        displayName: "Level2",
        inviteCode: "L2CODE22",
        referredBy: "level1",
        referralLevel: 1,
        referralPath: ["level1"],
        totalPoints: 0,
        totalReferrals: 0,
        signupBonusAwardedAt: "OLD_TS",
        referralProcessed: true,
      },
      level3: {
        uid: "level3",
        displayName: "Level3",
        inviteCode: "L3CODE33",
        referredBy: "level2",
        referralLevel: 2,
        referralPath: ["level2", "level1"],
        totalPoints: 0,
        totalReferrals: 0,
        signupBonusAwardedAt: "OLD_TS",
        referralProcessed: true,
      },
    },
    inviteCodes: {
      L3CODE33: {
        userId: "level3",
        code: "L3CODE33",
        isActive: true,
        usageCount: 0,
      },
    },
  });

  const result = await service.registerUser("level4", {
    displayName: "Level4",
    email: "level4@example.com",
    referralCode: "L3CODE33",
  });

  assert.equal(result.referredBy, "level3");

  const level4 = (await db.collection("users").doc("level4").get()).data();
  assert.deepEqual(level4.referralPath, ["level3", "level2", "level1"]);

  assert.equal((await db.collection("users").doc("level3").get()).data().totalPoints, 5);
  assert.equal((await db.collection("users").doc("level2").get()).data().totalPoints, 3);
  assert.equal((await db.collection("users").doc("level1").get()).data().totalPoints, 1);

  assert.equal(calls.updateUserPoints.length, 4);
  const referralCalls = calls.updateUserPoints.filter((call) => call.source === "referral_points");
  assert.deepEqual(
    referralCalls.map((call) => [call.userId, call.points]),
    [["level3", 5], ["level2", 3], ["level1", 1]],
  );
}

async function testIdempotentRetryAndRepeatRegistration() {
  const { db, calls, service } = createDeps({
    users: {
      referrer_retry: {
        uid: "referrer_retry",
        displayName: "Retry Referrer",
        inviteCode: "RETRY123",
        referralLevel: 0,
        referralPath: [],
        totalPoints: 0,
        totalReferrals: 0,
        signupBonusAwardedAt: "OLD_TS",
        referralProcessed: true,
      },
    },
    inviteCodes: {
      RETRY123: {
        userId: "referrer_retry",
        code: "RETRY123",
        isActive: true,
        usageCount: 0,
      },
    },
  });

  db.nextTransactionAttempts = 2;
  await service.registerUser("retry_user", {
    displayName: "Retry User",
    email: "retry@example.com",
    referralCode: "RETRY123",
  });

  const afterFirst = (await db.collection("users").doc("referrer_retry").get()).data();
  assert.equal(afterFirst.totalPoints, 5);
  assert.equal(afterFirst.totalReferrals, 1);

  const firstReferralCalls = calls.updateUserPoints.filter((call) => call.source === "referral_points");
  assert.equal(firstReferralCalls.length, 1);

  await service.registerUser("retry_user", {
    displayName: "Retry User Updated",
    email: "retry@example.com",
    referralCode: "RETRY123",
  });

  const afterSecond = (await db.collection("users").doc("referrer_retry").get()).data();
  assert.equal(afterSecond.totalPoints, 5);
  assert.equal(afterSecond.totalReferrals, 1);

  const retryUser = (await db.collection("users").doc("retry_user").get()).data();
  assert.equal(retryUser.displayName, "Retry User Updated");

  const referrals = await db.collection("referrals").get();
  assert.equal(referrals.size, 1);

  const secondReferralCalls = calls.updateUserPoints.filter((call) => call.source === "referral_points");
  assert.equal(secondReferralCalls.length, 1);
}

async function testSyncFailureReturnsPending() {
  const { db, service } = createDeps();
  const originalUpdateUserPoints = service.ups.updateUserPoints;

  service.ups.updateUserPoints = async (...args) => {
    const [, source] = args;
    if (source === "signup_bonus") {
      throw new Error("Synthetic sync failure");
    }
    return originalUpdateUserPoints(...args);
  };

  const result = await service.registerUser("sync_user", {
    displayName: "Sync User",
    email: "sync@example.com",
  });

  assert.equal(result.success, true);
  assert.equal(result.syncPending, true);

  const user = (await db.collection("users").doc("sync_user").get()).data();
  assert.equal(user.displayName, "Sync User");
  assert.equal(typeof user.inviteCode, "string");
  assert.equal(user.inviteCode.length, 8);
}

async function run() {
  const tests = [
    ["registers a new user and issues signup side effects", testNewUserRegistration],
    ["registers a level-1 referral and awards the referrer", testLevelOneReferralAward],
    ["awards 3-level ancestor chain correctly", testThreeLevelReferralAward],
    ["stays idempotent across retries and repeated registration", testIdempotentRetryAndRepeatRegistration],
    ["returns syncPending when post-commit side effects fail", testSyncFailureReturnsPending],
  ];

  let passed = 0;

  for (const [name, testFn] of tests) {
    try {
      await testFn();
      passed++;
      console.log(`PASS ${name}`);
    } catch (error) {
      console.error(`FAIL ${name}`);
      console.error(error.stack || error.message || error);
      process.exitCode = 1;
      break;
    }
  }

  if (passed === tests.length) {
    console.log(`All ${passed} RegistrationService tests passed.`);
  }
}

run()
  .catch((error) => {
    console.error(error.stack || error.message || error);
    process.exitCode = 1;
  })
  .finally(() => {
    admin.firestore.FieldValue.serverTimestamp = originalFieldValue.serverTimestamp;
    admin.firestore.FieldValue.increment = originalFieldValue.increment;
    admin.firestore.FieldValue.arrayUnion = originalFieldValue.arrayUnion;
  });
