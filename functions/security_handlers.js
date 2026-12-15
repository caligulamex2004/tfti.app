const MAX_BATCH_OPS = 450;
const MAX_MATCH_PHONES = 500;
const MAX_PLACES_QUERY_LENGTH = 200;
const E164_REGEX = /^\+\d{7,15}$/;

/**
 * Lightweight in-memory sliding-window rate limiter keyed by UID or IP.
 * Protects callables from rapid burst abuse without incurring extra Firestore writes.
 *
 * @param {object} options
 * @param {number} options.maxRequests
 * @param {number} options.windowMs
 * @param {number} [options.maxKeys=5000]
 */
function createRateLimiter({maxRequests, windowMs, maxKeys = 5000}) {
    const buckets = new Map();

    return {
        check(key, nowMs = Date.now()) {
            const safeKey = String(key || "anonymous");
            const cutoff = nowMs - windowMs;
            let timestamps = buckets.get(safeKey);
            if (!timestamps) {
                if (buckets.size >= maxKeys) {
                    const oldestKey = buckets.keys().next().value;
                    if (oldestKey !== undefined) {
                        buckets.delete(oldestKey);
                    }
                }
                timestamps = [];
                buckets.set(safeKey, timestamps);
            }

            // Drop expired entries
            while (timestamps.length > 0 && timestamps[0] <= cutoff) {
                timestamps.shift();
            }

            if (timestamps.length >= maxRequests) {
                return {allowed: false, remaining: 0};
            }

            timestamps.push(nowMs);
            return {allowed: true, remaining: maxRequests - timestamps.length};
        },
        reset() {
            buckets.clear();
        },
    };
}

/**
 * Creates a chunked Firestore batch writer that commits automatically at `maxOps`.
 * @param {object} db
 * @param {number} [maxOps=450]
 */
function createChunkedBatch(db, maxOps = MAX_BATCH_OPS) {
    let batch = db.batch();
    let pending = 0;

    async function flushIfNeeded() {
        if (pending >= maxOps) {
            await batch.commit();
            batch = db.batch();
            pending = 0;
        }
    }

    return {
        async set(ref, data, options) {
            if (options) {
                batch.set(ref, data, options);
            } else {
                batch.set(ref, data);
            }
            pending++;
            await flushIfNeeded();
        },
        async update(ref, data) {
            batch.update(ref, data);
            pending++;
            await flushIfNeeded();
        },
        async delete(ref) {
            batch.delete(ref);
            pending++;
            await flushIfNeeded();
        },
        async commit() {
            if (pending === 0) return;
            await batch.commit();
            batch = db.batch();
            pending = 0;
        },
    };
}

/**
 * Normalizes and validates an E.164 phone number string.
 * Returns null if invalid.
 * @param {*} raw
 * @return {string|null}
 */
function normalizeE164Phone(raw) {
    if (typeof raw !== "string") return null;
    const trimmed = raw.trim();
    if (!trimmed) return null;
    const cleaned = trimmed.replace(/[\s\-().]/g, "");
    if (!E164_REGEX.test(cleaned)) return null;
    return cleaned;
}

/**
 * Checks whether a phone number is registered without exposing any UID or PII.
 */
async function handleCheckPhoneExists({
    db,
    phoneNumber,
    clientKey,
    rateLimiter,
    nowMs = Date.now(),
}) {
    if (rateLimiter) {
        const rate = rateLimiter.check(clientKey, nowMs);
        if (!rate.allowed) {
            const err = new Error("Too many phone lookup attempts. Please wait a moment.");
            err.code = "resource-exhausted";
            throw err;
        }
    }

    const normalized = normalizeE164Phone(phoneNumber);
    if (!normalized) {
        return {exists: false};
    }

    const snap = await db.collection("users")
        .where("phoneNumber", "==", normalized)
        .limit(1)
        .get();

    return {exists: !snap.empty};
}

/**
 * Looks up a user UID by phone number while enforcing server-side
 * `isSearchableByPhone` and `blockedUids` privacy rules.
 */
async function handleLookupUserByPhone({
    db,
    callerUid,
    phoneNumber,
    rateLimiter,
    nowMs = Date.now(),
}) {
    if (!callerUid) {
        const err = new Error("Authentication is required.");
        err.code = "unauthenticated";
        throw err;
    }

    if (rateLimiter) {
        const rate = rateLimiter.check(callerUid, nowMs);
        if (!rate.allowed) {
            const err = new Error("Too many searches. Please wait a moment.");
            err.code = "resource-exhausted";
            throw err;
        }
    }

    const normalized = normalizeE164Phone(phoneNumber);
    if (!normalized) {
        return {uid: null};
    }

    const snap = await db.collection("users")
        .where("phoneNumber", "==", normalized)
        .limit(1)
        .get();

    if (snap.empty) {
        return {uid: null};
    }

    const doc = snap.docs[0];
    if (doc.id === callerUid) {
        return {uid: null};
    }

    const data = doc.data() || {};
    if (data.isSearchableByPhone === false) {
        return {uid: null};
    }

    const blockedUids = Array.isArray(data.blockedUids) ? data.blockedUids : [];
    if (blockedUids.includes(callerUid)) {
        return {uid: null};
    }

    return {uid: doc.id};
}

/**
 * Matches device contact phone numbers against registered TFTI accounts
 * server-side, returning only safe public profile fields (never FCM tokens,
 * block lists, or notification settings).
 */
async function handleMatchContactPhones({
    db,
    callerUid,
    phoneNumbers,
    excludeUids = [],
    limit = 500,
    rateLimiter,
    nowMs = Date.now(),
}) {
    if (!callerUid) {
        const err = new Error("Authentication is required.");
        err.code = "unauthenticated";
        throw err;
    }

    if (rateLimiter) {
        const rate = rateLimiter.check(callerUid, nowMs);
        if (!rate.allowed) {
            const err = new Error("Too many contact sync requests. Please wait a moment.");
            err.code = "resource-exhausted";
            throw err;
        }
    }

    if (!Array.isArray(phoneNumbers) || phoneNumbers.length === 0) {
        return {matches: [], matchedPhones: []};
    }

    const uniquePhones = [];
    const seenPhones = new Set();
    for (const raw of phoneNumbers) {
        const norm = normalizeE164Phone(raw);
        if (norm && !seenPhones.has(norm)) {
            seenPhones.add(norm);
            uniquePhones.push(norm);
            if (uniquePhones.length >= MAX_MATCH_PHONES) break;
        }
    }

    if (uniquePhones.length === 0) {
        return {matches: [], matchedPhones: []};
    }

    const excludeSet = new Set(
        Array.isArray(excludeUids) ? excludeUids.filter((id) => typeof id === "string") : []
    );
    excludeSet.add(callerUid);

    const maxMatches = typeof limit === "number" && limit > 0
        ? Math.min(Math.floor(limit), MAX_MATCH_PHONES)
        : MAX_MATCH_PHONES;

    const matches = [];
    const matchedPhonesSet = new Set();
    const seenUids = new Set();

    for (let i = 0; i < uniquePhones.length; i += 30) {
        const chunk = uniquePhones.slice(i, i + 30);
        const snap = await db.collection("users")
            .where("phoneNumber", "in", chunk)
            .get();

        for (const doc of snap.docs) {
            const data = doc.data() || {};
            const phone = typeof data.phoneNumber === "string" ? data.phoneNumber : null;
            if (phone) {
                matchedPhonesSet.add(phone);
            }

            if (excludeSet.has(doc.id) || seenUids.has(doc.id)) {
                continue;
            }

            const blockedUids = Array.isArray(data.blockedUids) ? data.blockedUids : [];
            if (blockedUids.includes(callerUid)) {
                continue;
            }

            if (matches.length < maxMatches) {
                seenUids.add(doc.id);
                matches.push({
                    uid: doc.id,
                    displayName: typeof data.displayName === "string" ? data.displayName : "",
                    username: typeof data.username === "string" ? data.username : "",
                    phoneNumber: phone || "",
                    avatarUrl: typeof data.avatarUrl === "string" ? data.avatarUrl : null,
                    avatarColor: typeof data.avatarColor === "number" ? data.avatarColor : null,
                    hp: typeof data.hp === "number" ? data.hp : 0,
                    mana: typeof data.mana === "number" ? data.mana : 0,
                });
            }
        }
    }

    return {
        matches,
        matchedPhones: Array.from(matchedPhonesSet),
    };
}

/**
 * Validates and clamps coordinates / query string for Google Places proxy callables.
 */
function validatePlacesQuery(rawQuery) {
    if (typeof rawQuery !== "string") return "";
    return rawQuery.trim().slice(0, MAX_PLACES_QUERY_LENGTH);
}

function isValidLatLng(lat, lng) {
    return typeof lat === "number" &&
        typeof lng === "number" &&
        Number.isFinite(lat) &&
        Number.isFinite(lng) &&
        lat >= -90 && lat <= 90 &&
        lng >= -180 && lng <= 180;
}

/**
 * Performs a complete, Admin SDK account deletion covering Storage, subcollections,
 * username reservation, reciprocal friend records, invitations, events.visibleTo,
 * claimed roles, hosted events/seasons, user doc, and Firebase Auth user.
 */
async function handleDeleteMyAccount({
    db,
    auth,
    bucket,
    FieldValue,
    uid,
    logger = console,
}) {
    if (!uid) {
        const err = new Error("Authentication is required.");
        err.code = "unauthenticated";
        throw err;
    }

    // 1. Delete profile avatar storage files (non-fatal)
    if (bucket) {
        try {
            await bucket.deleteFiles({prefix: `profile_images/${uid}/`});
        } catch (err) {
            logger.warn?.(`Profile storage cleanup skipped for ${uid}:`, err);
        }
    }

    const userRef = db.collection("users").doc(uid);
    const userDoc = await userRef.get();
    const userData = userDoc.exists ? (userDoc.data() || {}) : {};
    const rawUsername = typeof userData.username === "string"
        ? userData.username.trim().toLowerCase().replace(/^@/, "")
        : "";

    const batch = createChunkedBatch(db);

    // 2. Delete user-owned subcollections
    for (const sub of ["friends", "circles", "favorite_places", "squad_requests"]) {
        const snap = await userRef.collection(sub).get();
        for (const doc of snap.docs) {
            await batch.delete(doc.ref);
        }
    }

    // 3. Release username reservation only if still owned by this uid
    if (rawUsername) {
        const usernameRef = db.collection("usernames").doc(rawUsername);
        const usernameDoc = await usernameRef.get();
        if (usernameDoc.exists && usernameDoc.data()?.uid === uid) {
            await batch.delete(usernameRef);
        }
    }

    // 4. Delete hosted events (and their subcollections & storage) + hosted seasons
    const hostedEventsSnap = await db.collection("events")
        .where("hostId", "==", uid)
        .get();
    const hostedEventIds = new Set();

    for (const eventDoc of hostedEventsSnap.docs) {
        const eventId = eventDoc.id;
        hostedEventIds.add(eventId);
        if (bucket) {
            for (const prefix of [`chat_images/${eventId}/`, `event_banners/${eventId}/`]) {
                try {
                    await bucket.deleteFiles({prefix});
                } catch (_) {}
            }
        }
        for (const sub of ["messages", "invitations", "roles", "rsvpNotifState"]) {
            const subSnap = await eventDoc.ref.collection(sub).get();
            for (const subDoc of subSnap.docs) {
                await batch.delete(subDoc.ref);
            }
        }
        await batch.delete(eventDoc.ref);
    }

    const hostedSeasonsSnap = await db.collection("seasons")
        .where("hostId", "==", uid)
        .get();
    for (const seasonDoc of hostedSeasonsSnap.docs) {
        await batch.delete(seasonDoc.ref);
    }

    // 5. Remove caller from other users' friend lists
    const globalFriendsSnap = await db.collectionGroup("friends")
        .where("uid", "==", uid)
        .get();
    for (const doc of globalFriendsSnap.docs) {
        await batch.delete(doc.ref);
    }

    // 6. Unclaim any Squad Needs roles held by caller on other events
    const claimedRolesSnap = await db.collectionGroup("roles")
        .where("claimedByUid", "==", uid)
        .get();
    for (const roleDoc of claimedRolesSnap.docs) {
        const parentEventId = roleDoc.ref.parent?.parent?.id;
        if (parentEventId && hostedEventIds.has(parentEventId)) continue;
        await batch.update(roleDoc.ref, {
            claimedByUid: null,
            claimedByName: null,
            claimedAt: FieldValue.delete(),
        });
    }

    // 7. Remove caller's invitations and visibleTo membership on other events
    const globalInvitesSnap = await db.collectionGroup("invitations")
        .where("uid", "==", uid)
        .get();
    for (const inviteDoc of globalInvitesSnap.docs) {
        const parentEventRef = inviteDoc.ref.parent?.parent;
        if (parentEventRef && hostedEventIds.has(parentEventRef.id)) continue;
        await batch.delete(inviteDoc.ref);
        if (parentEventRef) {
            await batch.update(parentEventRef, {
                visibleTo: FieldValue.arrayRemove(uid),
            });
        }
    }

    // 8. Delete the main user profile document
    if (userDoc.exists) {
        await batch.delete(userRef);
    }

    await batch.commit();

    // 9. Delete Firebase Auth record last
    if (auth) {
        try {
            await auth.deleteUser(uid);
        } catch (authErr) {
            if (authErr?.code !== "auth/user-not-found") {
                throw authErr;
            }
        }
    }

    return {deleted: true};
}

module.exports = {
    MAX_BATCH_OPS,
    MAX_MATCH_PHONES,
    MAX_PLACES_QUERY_LENGTH,
    createRateLimiter,
    createChunkedBatch,
    normalizeE164Phone,
    validatePlacesQuery,
    isValidLatLng,
    handleCheckPhoneExists,
    handleLookupUserByPhone,
    handleMatchContactPhones,
    handleDeleteMyAccount,
};
