const {onSchedule} = require("firebase-functions/v2/scheduler");
const {onDocumentCreated, onDocumentUpdated} = require("firebase-functions/v2/firestore");
const {onCall, HttpsError} = require("firebase-functions/v2/https");
const logger = require("firebase-functions/logger");
const admin = require("firebase-admin");
const fs = require("fs");
const path = require("path");
const {
    handleInvitationRsvpChange,
    extractUserPhone,
    buildPersonNotificationPayload,
    fetchDocsByRefs,
} = require("./rsvp_handlers");
const {
    createRateLimiter,
    createChunkedBatch,
    validatePlacesQuery,
    isValidLatLng,
    handleCheckPhoneExists,
    handleLookupUserByPhone,
    handleMatchContactPhones,
    handleDeleteMyAccount,
} = require("./security_handlers");

/**
 * Zero-RAM on-disk binary search over geoip-lite's data file.
 * Avoids `require("geoip-lite")`, which loads 153 MB of `.dat` files into RAM on startup.
 * Uses ~24 bytes of buffer memory and completes in ~2ms.
 */
function lookupIpLowMem(ipStr) {
    if (!ipStr || typeof ipStr !== "string") return null;
    const cleanIp = ipStr.replace(/^::ffff:/i, "").trim();
    const parts = cleanIp.split(".");
    if (parts.length !== 4) return null;

    let ipNum = 0;
    for (let i = 0; i < 4; i++) {
        const octet = parseInt(parts[i], 10);
        if (isNaN(octet) || octet < 0 || octet > 255) return null;
        ipNum = (ipNum * 256) + octet;
    }

    // Ignore private/loopback IPv4 ranges
    if (
        (ipNum >= 0x0A000000 && ipNum <= 0x0AFFFFFF) || // 10.0.0.0/8
        (ipNum >= 0xAC100000 && ipNum <= 0xAC1FFFFF) || // 172.16.0.0/12
        (ipNum >= 0xC0A80000 && ipNum <= 0xC0A8FFFF) || // 192.168.0.0/16
        (ipNum >= 0x7F000000 && ipNum <= 0x7FFFFFFF)    // 127.0.0.0/8
    ) {
        return null;
    }

    const dataDir = path.resolve(__dirname, "node_modules/geoip-lite/data");
    const cityFile = path.join(dataDir, "geoip-city.dat");
    const locFile = path.join(dataDir, "geoip-city-names.dat");
    if (!fs.existsSync(cityFile)) return null;

    const recordSize = 24;
    const locRecordSize = 88;
    const stat = fs.statSync(cityFile);
    const totalLines = Math.floor(stat.size / recordSize);
    if (totalLines <= 0) return null;

    const fd = fs.openSync(cityFile, "r");
    const buf = Buffer.alloc(recordSize);
    try {
        let fline = 0;
        let cline = totalLines - 1;

        fs.readSync(fd, buf, 0, recordSize, 0);
        const firstIP = buf.readUInt32BE(0);
        fs.readSync(fd, buf, 0, recordSize, cline * recordSize);
        const lastIP = buf.readUInt32BE(4);
        if (ipNum < firstIP || ipNum > lastIP) return null;

        while (fline <= cline) {
            const line = Math.floor((fline + cline) / 2);
            fs.readSync(fd, buf, 0, recordSize, line * recordSize);
            const floor = buf.readUInt32BE(0);
            const ceil = buf.readUInt32BE(4);

            if (ipNum >= floor && ipNum <= ceil) {
                const locId = buf.readUInt32BE(8);
                const lat = buf.readInt32BE(12) / 10000;
                const lng = buf.readInt32BE(16) / 10000;
                let country = null;

                if (locId !== (-1 >>> 0) && fs.existsSync(locFile)) {
                    const locFd = fs.openSync(locFile, "r");
                    const locBuf = Buffer.alloc(2);
                    try {
                        fs.readSync(locFd, locBuf, 0, 2, locId * locRecordSize);
                        country = locBuf.toString("utf8", 0, 2).replace(/\u0000.*/, "");
                    } finally {
                        fs.closeSync(locFd);
                    }
                }
                return {ll: [lat, lng], country};
            } else if (ipNum < floor) {
                cline = line - 1;
            } else {
                fline = line + 1;
            }
        }
        return null;
    } finally {
        fs.closeSync(fd);
    }
}

admin.initializeApp();
const db = admin.firestore();

const MAX_FCM_MULTICAST_TOKENS = 500;

// In-memory rate limiters (per IP for unauthenticated phone check; per UID for authenticated callables)
const phoneCheckLimiter = createRateLimiter({maxRequests: 15, windowMs: 60 * 1000});
const phoneLookupLimiter = createRateLimiter({maxRequests: 25, windowMs: 60 * 1000});
const contactMatchLimiter = createRateLimiter({maxRequests: 10, windowMs: 60 * 1000});
const placesAutocompleteLimiter = createRateLimiter({maxRequests: 60, windowMs: 60 * 1000});
const placesTextSearchLimiter = createRateLimiter({maxRequests: 30, windowMs: 60 * 1000});
const placeDetailsLimiter = createRateLimiter({maxRequests: 30, windowMs: 60 * 1000});

function extractClientIp(request) {
    const rawForwarded = request.rawRequest?.headers?.["x-forwarded-for"];
    if (typeof rawForwarded === "string" && rawForwarded.trim().length > 0) {
        return rawForwarded.split(",")[0].trim();
    }
    return request.rawRequest?.ip || "unknown";
}

// --- NOTIFICATION HELPERS (Multi-Device & Web Push) ---
function getUserTokens(userData) {
    if (!userData) return [];
    const tokens = new Set();
    if (Array.isArray(userData.fcmTokens)) {
        for (const t of userData.fcmTokens) {
            if (typeof t === "string" && t.trim().length > 0) {
                tokens.add(t.trim());
            }
        }
    }
    if (typeof userData.fcmToken === "string" && userData.fcmToken.trim().length > 0) {
        tokens.add(userData.fcmToken.trim());
    }
    return Array.from(tokens);
}

function createWebPushConfig(title, body, eventId, type) {
    const link = eventId
        ? `https://tfti-app.web.app/?eventId=${encodeURIComponent(eventId)}&type=${encodeURIComponent(type || 'event')}`
        : "https://tfti-app.web.app/";
    return {
        notification: {
            title: title,
            body: body,
            icon: "/icons/Icon-192.png",
            badge: "/icons/Icon-192.png"
        },
        fcmOptions: {
            link: link
        }
    };
}

async function sendMulticastToTokens(tokens, basePayload) {
    if (!tokens || tokens.length === 0) return;
    const uniqueTokens = Array.from(new Set(tokens.filter(t => typeof t === "string" && t.length > 0)));
    if (uniqueTokens.length === 0) return;

    const deadTokens = [];

    for (let i = 0; i < uniqueTokens.length; i += MAX_FCM_MULTICAST_TOKENS) {
        const tokenChunk = uniqueTokens.slice(i, i + MAX_FCM_MULTICAST_TOKENS);
        const message = {
            ...basePayload,
            tokens: tokenChunk,
        };

        try {
            const response = await admin.messaging().sendEachForMulticast(message);
            logger.log(`Multicast sent to ${tokenChunk.length} devices: ${response.successCount} succeeded, ${response.failureCount} failed.`);

            if (response.failureCount > 0) {
                response.responses.forEach((resp, idx) => {
                    if (!resp.success) {
                        const errCode = resp.error?.code;
                        if (
                            errCode === "messaging/registration-token-not-registered" ||
                            errCode === "messaging/invalid-registration-token"
                        ) {
                            deadTokens.push(tokenChunk[idx]);
                        }
                    }
                });
            }
        } catch (error) {
            logger.error("Error executing sendMulticastToTokens chunk:", error);
        }
    }

    if (deadTokens.length > 0) {
        const deadTokenSet = new Set(deadTokens);
        for (let i = 0; i < deadTokens.length; i += 10) {
            const chunk = deadTokens.slice(i, i + 10);
            try {
                const [arrayUsers, legacyUsers] = await Promise.all([
                    db.collection("users")
                        .where("fcmTokens", "array-contains-any", chunk)
                        .get(),
                    db.collection("users")
                        .where("fcmToken", "in", chunk)
                        .get(),
                ]);

                const userMap = new Map();
                arrayUsers.docs.forEach(doc => userMap.set(doc.id, doc));
                legacyUsers.docs.forEach(doc => userMap.set(doc.id, doc));

                if (userMap.size > 0) {
                    const pruneBatch = createChunkedBatch(db);
                    for (const doc of userMap.values()) {
                        const updatePayload = {
                            fcmTokens: admin.firestore.FieldValue.arrayRemove(...chunk),
                        };
                        if (deadTokenSet.has(doc.data()?.fcmToken)) {
                            updatePayload.fcmToken = admin.firestore.FieldValue.delete();
                        }
                        await pruneBatch.update(doc.ref, updatePayload);
                    }
                    await pruneBatch.commit();
                    logger.log(`Pruned ${chunk.length} stale FCM token(s) from ${userMap.size} user profile(s).`);
                }
            } catch (pruneErr) {
                logger.error("Failed to prune stale tokens:", pruneErr);
            }
        }
    }
}

// --- 1. THE JANITOR: Delete events that have expired past their keepAlive limit ---
exports.dailyCleanup = onSchedule({
    schedule: "0 0,12 * * *", // Runs exactly at Midnight and Noon
    timeZone: "America/New_York",
}, async (event) => {
    const now = new Date();
    
    // The absolute minimum lifespan is 24 hours. 
    // We use this as our base query to avoid fetching active, brand new events.
    const baseCutoff = new Date(now.getTime());
    baseCutoff.setHours(baseCutoff.getHours() - 24); 

    const snapshot = await db.collection("events")
        .where("time", "<", admin.firestore.Timestamp.fromDate(baseCutoff))
        .get();

    if (snapshot.empty) {
        logger.log("No potentially old events to clean up.");
        return;
    } 

    const batch = createChunkedBatch(db);
    const bucket = admin.storage().bucket(); // Instantiates the storage bucket
    let deleteCount = 0;

    for (const doc of snapshot.docs) {
        const data = doc.data();
        const keepAliveDays = data.keepAliveDays || 0;
        const eventTime = data.time.toDate();
        
        // Calculate the true expiration date based on the host's keepAlive setting.
        // Default is 1 day (24 hours). Otherwise, use the keepAliveDays setting.
        const lifespanDays = keepAliveDays > 0 ? keepAliveDays : 1;
        const expirationTime = new Date(eventTime.getTime() + (lifespanDays * 24 * 60 * 60 * 1000));
        
        // If the event hasn't reached its true expiration time yet, spare it!
        if (now < expirationTime) {
            continue;
        }

        const eventId = doc.id;

        // --- Wipe associated images in Firebase Storage ---
        // Array of all storage folder prefixes associated with this event
        const storagePaths = [
            `chat_images/${eventId}/`,
            `event_banners/${eventId}/`
        ];

        for (const path of storagePaths) {
            try {
                await bucket.deleteFiles({ prefix: path });
                logger.log(`Wiped storage path: ${path}`);
            } catch (error) {
                // Logs the error but doesn't stop the rest of the cleanup
                logger.error(`Storage deletion failed for path ${path}:`, error);
            }
        }

        // Wipe Messages, Invitations, Roles, and RSVP Notification State in parallel
        const [messages, invitations, roles, rsvpNotifState] = await Promise.all([
            doc.ref.collection("messages").get(),
            doc.ref.collection("invitations").get(),
            doc.ref.collection("roles").get(),
            doc.ref.collection("rsvpNotifState").get(),
        ]);
        for (const msg of messages.docs) await batch.delete(msg.ref);
        for (const invite of invitations.docs) await batch.delete(invite.ref);
        for (const role of roles.docs) await batch.delete(role.ref);
        for (const stateDoc of rsvpNotifState.docs) await batch.delete(stateDoc.ref);

        // Delete the Parent Event
        await batch.delete(doc.ref);
        deleteCount++;
    }

    if (deleteCount > 0) {
        await batch.commit();
        logger.log(`Cleanup complete: Deleted ${deleteCount} expired events.`);
    } else {
        logger.log("Cleanup complete: Checked events, but none have reached their extended keepAlive expiration yet.");
    }
});

// --- 2. THE BOUNCER: Reactive Ban Check ---
exports.enforceBan = onDocumentCreated("events/{eventId}/messages/{messageId}", async (event) => {
    const snapshot = event.data;
    if (!snapshot) return;

    const data = snapshot.data();
    const senderId = data.senderId;

    if (!senderId) return;

    const userDoc = await db.collection("users").doc(senderId).get();
    
    if (userDoc.exists && userDoc.data().isBanned === true) {
        await snapshot.ref.delete();
        logger.log(`BANNED USER DETECTED: Deleted message from ${senderId}`);
    }
});

// --- 3. SMART POSTMAN: New Invite Notification ---
exports.sendInviteNotification = onDocumentCreated("events/{eventId}/invitations/{userId}", async (event) => {
    const userId = event.params.userId;
    const eventId = event.params.eventId;

    const visibleToUpdatePromise = db.collection("events").doc(eventId).update({
        visibleTo: admin.firestore.FieldValue.arrayUnion(userId)
    }).then(() => {
        logger.log(`Added ${userId} to visibleTo for event ${eventId}`);
    }).catch((e) => {
        logger.error(`Failed to update visibleTo: ${e}`);
    });

    const createdData = event.data?.data();
    if (createdData && createdData.respondedAt && (createdData.status === "going" || createdData.status === "declined")) {
        await Promise.all([
            visibleToUpdatePromise,
            handleInvitationRsvpChange({
                db,
                FieldValue: admin.firestore.FieldValue,
                eventId,
                userId,
                beforeData: null,
                afterData: createdData,
                getUserTokens,
                createWebPushConfig,
                sendMulticastToTokens,
                logger,
            }),
        ]);
        return;
    }

    const [, eventDoc, userDoc] = await Promise.all([
        visibleToUpdatePromise,
        db.collection("events").doc(eventId).get(),
        db.collection("users").doc(userId).get(),
    ]);
    const eventData = eventDoc.data() || {};
    const hostId = eventData.hostId;
    const eventTitle = eventData.title || "New Event";

    if (userId === hostId) {
        logger.log(`Skipping invite notification for host ${userId}`);
        return;
    }

    const userData = userDoc.data();
    const tokens = getUserTokens(userData);

    // --- NEW: SHADOW BAN CHECK ---
    const blockedUids = userData?.blockedUids || [];
    if (hostId && blockedUids.includes(hostId)) {
        logger.log(`Shadow Ban Active: User ${userId} blocked Host ${hostId}. Silencing invite notification.`);
        return; // Silently kill the notification!
    }

    const wantsInvites = userData?.notificationSettings?.invites ?? true;
    if (tokens.length === 0 || !wantsInvites) return;

    const payload = {
        notification: {
            title: "You're Invited! 📨",
            body: `You have been invited to ${eventTitle}`
        },
        data: { type: "invite", eventId: eventId },
        android: {
            priority: "high", 
            notification: { 
                channelId: "high_importance_channel",
                notificationCount: 1
            }
        },
        apns: {
            payload: {
                aps: {
                    badge: 1, 
                    sound: "default"
                }
            }
        },
        webpush: createWebPushConfig("You're Invited! 📨", `You have been invited to ${eventTitle}`, eventId, "invite")
    };

    await sendMulticastToTokens(tokens, payload);
});

// --- 3B. SMART POSTMAN: Host & Co-Host RSVP Notification + Squad Needs Auto-Release ---
exports.notifyHostOnRsvpChange = onDocumentUpdated("events/{eventId}/invitations/{userId}", async (event) => {
    const beforeData = event.data?.before?.data();
    const afterData = event.data?.after?.data();
    if (!beforeData || !afterData) return;

    await handleInvitationRsvpChange({
        db,
        FieldValue: admin.firestore.FieldValue,
        eventId: event.params.eventId,
        userId: event.params.userId,
        beforeData,
        afterData,
        getUserTokens,
        createWebPushConfig,
        sendMulticastToTokens,
        logger,
    });
});

// --- 4. SMART POSTMAN: Event Update Notification ---
exports.notifyEventUpdate = onDocumentUpdated("events/{eventId}", async (event) => {
    const newData = event.data.after.data();
    const oldData = event.data.before.data();
    const eventId = event.params.eventId;
    
    // --- Detect Vibe Check Conversion ---
    const isVibeCheckConversion = oldData.type === 'vibe_check' && newData.type === 'event';

    const oldTime = oldData.time ? oldData.time.toDate().toString() : "";
    const newTime = newData.time ? newData.time.toDate().toString() : "";
    
    const timeChanged = oldTime !== newTime;
    const locationChanged = newData.location !== oldData.location;

    // If nothing important changed AND it's not a conversion, kill the function
    if (!timeChanged && !locationChanged && !isVibeCheckConversion) {
        return; 
    }

    const invitationsSnap = await db.collection(`events/${eventId}/invitations`).get();
    if (invitationsSnap.empty) return;

    const candidateUserIds = [];
    for (const invite of invitationsSnap.docs) {
        const userId = invite.id;
        if (userId === newData.hostId) continue; // Don't notify the host of their own action
        if (invite.data()?.status === "declined") continue; // Don't disturb declined guests
        candidateUserIds.push(userId);
    }

    if (candidateUserIds.length === 0) return;

    const userRefs = candidateUserIds.map(uid => db.collection("users").doc(uid));
    const userDocs = await fetchDocsByRefs(db, userRefs);

    const tokens = [];
    for (const userDoc of userDocs) {
        if (!userDoc?.exists) continue;
        const userData = userDoc.data();

        // --- SHADOW BAN CHECK ---
        const blockedUids = userData?.blockedUids || [];
        if (blockedUids.includes(newData.hostId)) {
            continue; // Silently skip notifying this user about the host's updates
        }

        const wantsUpdates = userData?.notificationSettings?.updates ?? true;
        const userTokens = getUserTokens(userData);
        if (userTokens.length > 0 && wantsUpdates) {
            tokens.push(...userTokens);
        }
    }

    if (tokens.length === 0) return;

    let notifTitle = `Update: ${newData.title}`;
    let bodyText = "Details have changed.";

    // --- Route the notification text based on what actually happened ---
    if (isVibeCheckConversion) {
        notifTitle = "Vibe Check Locked In! 🔒";
        bodyText = `The squad has spoken. We're doing ${newData.title} at ${newData.location}!`;
    } else if (timeChanged) {
        bodyText = "⏳ New Time: Plans have been rescheduled!";
    } else if (locationChanged) {
        bodyText = "📍 New Location: The venue has changed!";
    }

    const payload = {
        notification: {
            title: notifTitle,
            body: bodyText
        },
        data: {
            type: "event_update",
            eventId: eventId
        },
        android: {
            priority: "high",
            notification: { 
                channelId: "high_importance_channel",
                notificationCount: 1
            }
        },
        apns: {
            payload: {
                aps: {
                    badge: 1,
                    sound: "default"
                }
            }
        },
        webpush: createWebPushConfig(notifTitle, bodyText, eventId, "event_update")
    };

    await sendMulticastToTokens(tokens, payload);
});

// --- 5. SMART POSTMAN: New Chat Message & Mentions ---
exports.notifyNewChatMessage = onDocumentCreated("events/{eventId}/messages/{messageId}", async (event) => {
    const snapshot = event.data;
    if (!snapshot) return;

    const messageData = snapshot.data();
    const senderId = messageData.senderId;
    const rawSenderName = messageData.senderName || "Someone";
    const text = typeof messageData.text === "string" ? messageData.text : "";
    const eventId = event.params.eventId;
    const messageId = event.params.messageId;
    const visibleTo = Array.isArray(messageData.visibleTo) ? messageData.visibleTo : null;
    const isWhisper = messageData.isWhisper === true || visibleTo !== null;
    let whisperRecipientId = messageData.whisperRecipientId;
    if (!whisperRecipientId && visibleTo) {
        whisperRecipientId = visibleTo.find(uid => uid !== senderId);
    }

    const eventRef = db.collection("events").doc(eventId);

    // --- WHISPER NOTIFICATION HANDLING ---
    if (isWhisper) {
        if (!whisperRecipientId || whisperRecipientId === senderId) return;

        // Fetch event, recipient user, recipient invite, and optional sender user in one batched RPC.
        const whisperRefs = [
            eventRef,
            db.collection("users").doc(whisperRecipientId),
            eventRef.collection("invitations").doc(whisperRecipientId),
        ];
        if (senderId) {
            whisperRefs.push(db.collection("users").doc(senderId));
        }

        const [eventDoc, userDoc, inviteDoc, senderDoc] = await fetchDocsByRefs(db, whisperRefs);

        const senderData = senderDoc?.exists ? (senderDoc.data() || {}) : {};
        if (senderData.isBanned === true) {
            logger.log(`Suppressing whisper notification from banned user ${senderId}`);
            return;
        }

        const userData = userDoc?.exists ? userDoc.data() : null;
        const userTokens = getUserTokens(userData);
        if (userTokens.length === 0) return;

        // Shadow ban check
        const blockedUids = userData?.blockedUids || [];
        if (blockedUids.includes(senderId)) return;

        // Global chat preference
        const wantsChat = userData?.notificationSettings?.chat ?? true;
        if (!wantsChat) return;

        // Local invitation check (chat mute & sender mute)
        const inviteData = inviteDoc?.exists ? inviteDoc.data() : null;
        const isChatMuted = inviteData?.isMuted ?? false;
        if (isChatMuted) return;

        const mutedSenderUids = inviteData?.mutedSenderUids || [];
        if (mutedSenderUids.includes(senderId)) return;

        const eventTitle = eventDoc?.data()?.title || "Event Chat";
        const senderName = rawSenderName !== "Someone" ? rawSenderName : (senderData.displayName || "Someone");
        const senderPhone = extractUserPhone(senderData);

        const whisperPayload = buildPersonNotificationPayload({
            type: "chat",
            eventId,
            eventTitle,
            title: eventTitle,
            body: `🤫 ${senderName} sent you a whisper`,
            actorUid: senderId,
            actorName: senderName,
            actorPhone: senderPhone,
            channelId: "chat_channel",
            androidPriority: "normal",
            extraData: {
                messageId: messageId || "",
                senderId: senderId || "",
                isWhisper: "true",
                whisperRecipientId: whisperRecipientId || "",
                visibleTo: visibleTo ? JSON.stringify(visibleTo) : JSON.stringify([senderId, whisperRecipientId]),
            },
            createWebPushConfig,
        });

        await sendMulticastToTokens(userTokens, whisperPayload);
        return;
    }

    const mentionedUids = Array.isArray(messageData.mentionedUids) ? messageData.mentionedUids : [];
    const mentionedSet = new Set(mentionedUids);
    const visibleToSet = visibleTo ? new Set(visibleTo) : null;

    // Fetch event doc and invitations in parallel.
    const [eventDoc, invitationsSnap] = await Promise.all([
        eventRef.get(),
        eventRef.collection("invitations").get(),
    ]);

    // Filter out ineligible recipients using inviteData BEFORE reading any user docs.
    const candidates = [];
    for (const invite of invitationsSnap.docs) {
        const userId = invite.id;
        if (userId === senderId) continue;

        if (visibleToSet && !visibleToSet.has(userId)) {
            continue;
        }

        const inviteData = invite.data() || {};
        const mutedSenderUids = inviteData.mutedSenderUids || [];
        if (mutedSenderUids.includes(senderId)) {
            continue;
        }

        const isMentioned = mentionedSet.has(userId);
        const isChatMuted = inviteData.isMuted ?? false;
        if (!isMentioned && isChatMuted) {
            continue;
        }

        candidates.push({userId, isMentioned, isChatMuted});
    }

    if (candidates.length === 0) return;

    // Batch-fetch all candidate recipients (+ sender for phone lookup) in one RPC.
    const userRefs = candidates.map(c => db.collection("users").doc(c.userId));
    if (senderId) {
        userRefs.push(db.collection("users").doc(senderId));
    }
    const userDocs = await fetchDocsByRefs(db, userRefs);
    const senderDoc = senderId ? userDocs[candidates.length] : null;
    const senderData = senderDoc?.exists ? (senderDoc.data() || {}) : {};
    if (senderData.isBanned === true) {
        logger.log(`Suppressing chat notification from banned user ${senderId}`);
        return;
    }

    const standardTokens = [];
    const mentionedTokens = [];

    for (let i = 0; i < candidates.length; i++) {
        const {isMentioned, isChatMuted} = candidates[i];
        const userDoc = userDocs[i];
        if (!userDoc?.exists) continue;

        const userData = userDoc.data();
        const userTokens = getUserTokens(userData);
        if (userTokens.length === 0) continue;

        // Shadow Ban Check
        const blockedUids = userData?.blockedUids || [];
        if (blockedUids.includes(senderId)) {
            continue;
        }

        // Global User Preferences
        const wantsChat = userData?.notificationSettings?.chat ?? true;
        const wantsMentions = userData?.notificationSettings?.mentions ?? true;

        if (isMentioned && wantsMentions) {
            mentionedTokens.push(...userTokens);
        } else if (wantsChat && !isChatMuted && !isMentioned) {
            standardTokens.push(...userTokens);
        }
    }

    if (mentionedTokens.length === 0 && standardTokens.length === 0) return;

    const eventTitle = eventDoc.data()?.title || "Event Chat";
    const senderName = rawSenderName !== "Someone" ? rawSenderName : (senderData.displayName || "Someone");
    const senderPhone = extractUserPhone(senderData);

    const sendTasks = [];

    // 1. Send High-Priority Mention Notifications
    if (mentionedTokens.length > 0) {
        const mentionPayload = buildPersonNotificationPayload({
            type: "chat_mention",
            eventId,
            eventTitle,
            title: `${senderName} mentioned you in ${eventTitle}`,
            body: text,
            actorUid: senderId,
            actorName: senderName,
            actorPhone: senderPhone,
            channelId: "high_importance_channel",
            androidPriority: "high",
            extraData: {
                messageId: messageId || "",
                senderId: senderId || "",
                isWhisper: "false",
                messageText: text,
            },
            createWebPushConfig,
        });

        sendTasks.push(sendMulticastToTokens(mentionedTokens, mentionPayload));
    }

    // 2. Send Standard Chat Notifications
    if (standardTokens.length > 0) {
        const standardPayload = buildPersonNotificationPayload({
            type: "chat",
            eventId,
            eventTitle,
            title: eventTitle,
            body: `${senderName}: ${text}`,
            actorUid: senderId,
            actorName: senderName,
            actorPhone: senderPhone,
            channelId: "chat_channel",
            androidPriority: "normal",
            extraData: {
                messageId: messageId || "",
                senderId: senderId || "",
                isWhisper: "false",
                messageText: text,
            },
            createWebPushConfig,
        });

        sendTasks.push(sendMulticastToTokens(standardTokens, standardPayload));
    }

    await Promise.all(sendTasks);
});

// --- 6. THE REMINDER: Better Get Going Notification ---
exports.notifyBetterGetGoing = onSchedule({
    schedule: "every 5 minutes",
    timeZone: "America/New_York",
    }, async (event) => {
    const now = new Date();
    const inOneHour = new Date(now.getTime() + 60 * 60 * 1000);

    // Find events happening within the next 60 minutes
    const snapshot = await db.collection("events")
        .where("time", "<=", admin.firestore.Timestamp.fromDate(inOneHour))
        .where("time", ">", admin.firestore.Timestamp.fromDate(now))
        .get();

    if (snapshot.empty) return;

    for (const doc of snapshot.docs) {
        const eventId = doc.id;
        const eventData = doc.data();

        // Skip if already notified, past, or still an unresolved Vibe Check poll
        if (eventData.notifiedBetterGetGoing || eventData.isPast === true || eventData.type === "vibe_check") continue;

        // Mark as notified immediately to prevent duplicate sends
        await doc.ref.update({ notifiedBetterGetGoing: true });

        // Get everyone who is officially "going" (this includes the host)
        const invitationsSnap = await db.collection(`events/${eventId}/invitations`)
            .where("status", "==", "going")
            .get();

        if (invitationsSnap.empty) continue;

        const userRefs = invitationsSnap.docs.map(invite => db.collection("users").doc(invite.id));
        const userDocs = await fetchDocsByRefs(db, userRefs);

        const tokens = [];
        for (const userDoc of userDocs) {
            if (!userDoc?.exists) continue;
            const userData = userDoc.data();

            // Shadow ban check
            const blockedUids = userData?.blockedUids || [];
            if (eventData.hostId && blockedUids.includes(eventData.hostId)) continue;

            // Respect notification settings (defaulting to true if undefined)
            const wantsReminders = userData?.notificationSettings?.reminder_hour ?? true;
            const userTokens = getUserTokens(userData);
            if (userTokens.length > 0 && wantsReminders) {
                tokens.push(...userTokens);
            }
        }

        if (tokens.length === 0) continue;

        const payload = {
            notification: {
                title: "Better get going! 🏃",
                body: `${eventData.title} starts in less than an hour.`
            },
            data: { type: "event_reminder", eventId: eventId },
            android: {
                priority: "high",
                notification: { channelId: "high_importance_channel" }
            },
            apns: {
                payload: { aps: { sound: "default" } }
            },
            webpush: createWebPushConfig("Better get going! 🏃", `${eventData.title} starts in less than an hour.`, eventId, "event_reminder")
        };

        await sendMulticastToTokens(tokens, payload);
    }
});

// --- 7. THE KICKOFF: Happening Now Notification ---
exports.notifyHappeningNow = onSchedule({
    schedule: "every 5 minutes",
    timeZone: "America/New_York",
}, async (event) => {
    const now = new Date();
    // Look back up to 1 hour to catch events that just started
    const oneHourAgo = new Date(now.getTime() - 60 * 60 * 1000); 

    const snapshot = await db.collection("events")
        .where("time", "<=", admin.firestore.Timestamp.fromDate(now))
        .where("time", ">", admin.firestore.Timestamp.fromDate(oneHourAgo))
        .get();

    if (snapshot.empty) return;

    for (const doc of snapshot.docs) {
        const eventId = doc.id;
        const eventData = doc.data();

        // Skip if already notified, past, or still an unresolved Vibe Check poll
        if (eventData.notifiedHappeningNow || eventData.isPast === true || eventData.type === "vibe_check") continue;

        // Mark as notified immediately
        await doc.ref.update({ notifiedHappeningNow: true });

        // Get everyone who is officially "going"
        const invitationsSnap = await db.collection(`events/${eventId}/invitations`)
            .where("status", "==", "going")
            .get();

        if (invitationsSnap.empty) continue;

        const userRefs = invitationsSnap.docs.map(invite => db.collection("users").doc(invite.id));
        const userDocs = await fetchDocsByRefs(db, userRefs);

        const tokens = [];
        for (const userDoc of userDocs) {
            if (!userDoc?.exists) continue;
            const userData = userDoc.data();

            // Shadow ban check
            const blockedUids = userData?.blockedUids || [];
            if (eventData.hostId && blockedUids.includes(eventData.hostId)) continue;

            const wantsReminders = userData?.notificationSettings?.reminder_start ?? true;
            const userTokens = getUserTokens(userData);
            if (userTokens.length > 0 && wantsReminders) {
                tokens.push(...userTokens);
            }
        }

        if (tokens.length === 0) continue;

        const payload = {
            notification: {
                title: "Happening Now! 🔥",
                body: `${eventData.title} is officially starting!`
            },
            data: { type: "event_start", eventId: eventId },
            android: {
                priority: "high",
                notification: { channelId: "high_importance_channel" }
            },
            apns: {
                payload: { aps: { sound: "default" } }
            },
            webpush: createWebPushConfig("Happening Now! 🔥", `${eventData.title} is officially starting!`, eventId, "event_start")
        };

        await sendMulticastToTokens(tokens, payload);
    }
});

// --- 8. THE DECIDER: Auto-Resolve Expired Vibe Checks ---
exports.resolveExpiredVibeChecks = onSchedule({
    schedule: "every 1 minutes", // Wakes up every 60 seconds to check for expired polls
    timeZone: "America/New_York",
}, async (event) => {
    const now = new Date();
    
    // Find all active vibe checks that haven't been resolved or tied yet
    const snapshot = await db.collection("events")
        .where("type", "==", "vibe_check")
        .where("lockedOptionId", "==", null)
        .where("isTieBreakerNeeded", "==", false)
        .get();

    if (snapshot.empty) return;

    const batch = createChunkedBatch(db);
    let resolveCount = 0;
    const notificationsToSend = []; // NEW: Array to hold our captain notifications

    for (const doc of snapshot.docs) {
        const eventData = doc.data();
        const eventId = doc.id;
        
        if (!eventData.time) continue;
        
        const eventTime = eventData.time.toDate();
        const rsvpDeadlineOffset = eventData.rsvpDeadline || 0; 
        const deadlineTime = new Date(eventTime.getTime() + (rsvpDeadlineOffset * 60 * 1000));

        // If the deadline hasn't passed yet, leave it alone!
        if (now <= deadlineTime) continue;

        // --- It's past the deadline. Time to resolve! ---
        const invitesSnap = await doc.ref.collection("invitations").get();
        
        let voteCounts = {};
        invitesSnap.docs.forEach(inviteDoc => {
            const invite = inviteDoc.data();
            if (invite.status === 'declined') return; 
            
            const votes = invite.votes || [];
            votes.forEach(v => {
                voteCounts[v] = (voteCounts[v] || 0) + 1;
            });
        });

        const pollOptions = eventData.pollOptions || [];
        if (pollOptions.length === 0) continue;

        let maxVotes = -1;
        let winningIds = [];

        for (const opt of pollOptions) {
            const optId = opt.id;
            const count = voteCounts[optId] || 0;
            if (count > maxVotes) {
                maxVotes = count;
                winningIds = [optId];
            } else if (count === maxVotes) {
                winningIds.push(optId);
            }
        }

        if (winningIds.length === 1) {
            // Clear Winner!
            const winnerId = winningIds[0];
            const winnerOpt = pollOptions.find(o => o.id === winnerId);

            await batch.update(doc.ref, {
                type: 'event', 
                lockedOptionId: winnerId,
                title: winnerOpt.title,
                location: winnerOpt.location,
                isTieBreakerNeeded: false,
                lastUpdatedAt: admin.firestore.FieldValue.serverTimestamp()
            });

            for (const inviteDoc of invitesSnap.docs) {
                const invite = inviteDoc.data();
                if (invite.status === 'declined') continue;

                const votes = invite.votes || [];
                let newStatus = votes.includes(winnerId) ? 'going' : 'pending';
                
                if (invite.role === 'host' || invite.role === 'co-host') {
                    newStatus = 'going';
                }

                await batch.update(inviteDoc.ref, { status: newStatus });
            }
            
            logger.log(`Vibe Check ${eventId} resolved with winner: ${winnerOpt.title}`);
            resolveCount++;

        } else if (winningIds.length > 1) {
            // It's a Tie! 
            await batch.update(doc.ref, {
                isTieBreakerNeeded: true,
                lastUpdatedAt: admin.firestore.FieldValue.serverTimestamp()
            });
            
            logger.log(`Vibe Check ${eventId} ended in a tie.`);
            resolveCount++;

            // NEW: Queue up a notification for the Captain
            if (eventData.hostId) {
                notificationsToSend.push({
                    hostId: eventData.hostId,
                    eventId: eventId,
                    eventTitle: eventData.title || "your hangout"
                });
            }
        }
    }

    if (resolveCount > 0) {
        await batch.commit();
        logger.log(`Auto-resolved ${resolveCount} expired vibe checks.`);

        // Dispatch the tie-breaker push notifications
        for (const notif of notificationsToSend) {
            try {
                const hostDoc = await db.collection("users").doc(notif.hostId).get();
                const hostData = hostDoc.data();
                const hostTokens = getUserTokens(hostData);
                
                if (hostTokens.length > 0) {
                    const payload = {
                        notification: {
                            title: "Tie Breaker Needed! ⚖️",
                            body: `The squad is split! Open '${notif.eventTitle}' to lock in the final plan.`
                        },
                        data: {
                            type: "event_update", // Triggers your app to open the Event Details Page
                            eventId: notif.eventId
                        },
                        android: {
                            priority: "high",
                            notification: { channelId: "high_importance_channel" }
                        },
                        apns: {
                            payload: {
                                aps: { badge: 1, sound: "default" }
                            }
                        },
                        webpush: createWebPushConfig("Tie Breaker Needed! ⚖️", `The squad is split! Open '${notif.eventTitle}' to lock in the final plan.`, notif.eventId, "event_update")
                    };
                    await sendMulticastToTokens(hostTokens, payload);
                    logger.log(`Tie-breaker notification sent to host ${notif.hostId} for event ${notif.eventId}`);
                }
            } catch (err) {
                logger.error(`Failed to send tie-breaker notification to ${notif.hostId}:`, err);
            }
        }
    }
});

// --- 9. THE GAME MASTER: Award Points & Send Notification ---
exports.awardLootDrops = onSchedule("every 15 minutes", async (event) => {
    const now = admin.firestore.Timestamp.now();

    try {
        // 1. THE SWEEP
        // Query events that have passed their endTime AND have not yet rewarded the host
        const eventsSnapshot = await db.collection("events")
            .where("pointsAwarded", "==", false)
            .where("endTime", "<=", now)
            .get();

        if (eventsSnapshot.empty) {
            logger.log("No completed events waiting for loot drops.");
            return;
        }

        logger.log(`Processing ${eventsSnapshot.size} ended events...`);

        // Process each event with per-event error isolation and atomic transaction
        for (const eventDoc of eventsSnapshot.docs) {
            const eventId = eventDoc.id;
            const eventData = eventDoc.data();
            const hostId = eventData.hostId;
            const coHostId = eventData.coHostId;

            if (!hostId) continue;

            try {
                // 2. THE CALCULATION
                const invitesSnapshot = await db.collection("events").doc(eventId)
                    .collection("invitations")
                    .where("status", "==", "going")
                    .get();

                const manaEarned = invitesSnapshot.size; // 1 Mana per attendee
                const hpEarned = 1; // 1 HP per successful hangout
                const coHostHpEarned = 1; // 1 HP for helping, 0 Mana

                const eventRef = db.collection("events").doc(eventId);
                const hostRef = db.collection("users").doc(hostId);
                const coHostRef = coHostId ? db.collection("users").doc(coHostId) : null;

                // 3. THE PAYOUT & THE SEAL (Idempotent Transaction)
                const txResult = await db.runTransaction(async (tx) => {
                    const freshEvent = await tx.get(eventRef);
                    if (!freshEvent.exists || freshEvent.data()?.pointsAwarded === true) {
                        return { awarded: false, hostData: null, coHostData: null };
                    }

                    const hostSnap = await tx.get(hostRef);
                    const coHostSnap = coHostRef ? await tx.get(coHostRef) : null;

                    if (hostSnap.exists) {
                        tx.update(hostRef, {
                            hp: admin.firestore.FieldValue.increment(hpEarned),
                            mana: admin.firestore.FieldValue.increment(manaEarned),
                        });
                    }

                    if (coHostRef && coHostSnap && coHostSnap.exists) {
                        tx.update(coHostRef, {
                            hp: admin.firestore.FieldValue.increment(coHostHpEarned),
                        });
                    }

                    tx.update(eventRef, {
                        pointsAwarded: true, // THE SEAL
                        isPast: true,        // DATABASE INTEGRITY
                    });

                    return {
                        awarded: true,
                        hostData: hostSnap.exists ? hostSnap.data() : null,
                        coHostData: coHostSnap && coHostSnap.exists ? coHostSnap.data() : null,
                    };
                });

                if (!txResult.awarded) continue;

                logger.log(`Awarded ${hpEarned} HP and ${manaEarned} Mana to Host ${hostId} for ${eventId}.`);
                if (coHostId && txResult.coHostData) {
                    logger.log(`Awarded ${coHostHpEarned} HP to Co-Captain ${coHostId} for ${eventId}.`);
                }

                // 4. THE NOTIFICATIONS
                if (txResult.hostData) {
                    const hostInfo = txResult.hostData;
                    const notificationSettings = hostInfo.notificationSettings || {};
                    const hostTokens = getUserTokens(hostInfo);

                    if (notificationSettings.points !== false && hostTokens.length > 0) {
                        const hostPayload = {
                            notification: {
                                title: "Loot Drop! 📦",
                                body: `Congratulations! "${eventData.title}" earned you ${hpEarned} HP and ${manaEarned} Mana!`,
                            },
                            data: {
                                type: "points",
                                eventId: eventId,
                            },
                            android: {
                                priority: "high",
                                notification: { channelId: "high_importance_channel" },
                            },
                            apns: {
                                payload: { aps: { sound: "default" } },
                            },
                            webpush: createWebPushConfig("Loot Drop! 📦", `Congratulations! "${eventData.title}" earned you ${hpEarned} HP and ${manaEarned} Mana!`, eventId, "points"),
                        };

                        await sendMulticastToTokens(hostTokens, hostPayload);
                        logger.log(`Push sent to host of ${eventId}.`);
                    }
                }

                if (coHostId && txResult.coHostData) {
                    const coHostInfo = txResult.coHostData;
                    const notificationSettings = coHostInfo.notificationSettings || {};
                    const coHostTokens = getUserTokens(coHostInfo);

                    if (notificationSettings.points !== false && coHostTokens.length > 0) {
                        const coHostPayload = {
                            notification: {
                                title: "Loot Drop! 📦",
                                body: `Thanks for the assist! "${eventData.title}" earned you ${coHostHpEarned} HP!`,
                            },
                            data: {
                                type: "points",
                                eventId: eventId,
                            },
                            android: {
                                priority: "high",
                                notification: { channelId: "high_importance_channel" },
                            },
                            apns: {
                                payload: { aps: { sound: "default" } },
                            },
                            webpush: createWebPushConfig("Loot Drop! 📦", `Thanks for the assist! "${eventData.title}" earned you ${coHostHpEarned} HP!`, eventId, "points"),
                        };

                        await sendMulticastToTokens(coHostTokens, coHostPayload);
                        logger.log(`Push sent to co-host of ${eventId}.`);
                    }
                }
            } catch (eventErr) {
                logger.error(`Failed processing loot drop for event ${eventId}:`, eventErr);
            }
        }
    } catch (error) {
        logger.error("Critical error in awardLootDrops:", error);
    }
});

/**
 * Resolves the user's location anchor for Google Places biasing.
 * Priority:
 * 1. Client-provided saved/VIP place coordinates (fallbackLocation)
 * 2. App Engine / Cloud Load Balancer city lat/long header
 * 3. Server-side IP lookup via geoip-lite
 */
function resolveLocationAnchor(request) {
    let lat = null;
    let lng = null;
    let countryCode = null;

    // 1. Prioritize client-provided saved VIP place coordinates
    const fallback = request.data?.fallbackLocation;
    if (fallback && typeof fallback === "object") {
        const fLat = parseFloat(fallback.lat ?? fallback.latitude);
        const fLng = parseFloat(fallback.lng ?? fallback.longitude);
        if (isValidLatLng(fLat, fLng)) {
            lat = fLat;
            lng = fLng;
        }
        if (typeof fallback.country === "string" && fallback.country.trim().length > 0) {
            countryCode = fallback.country.trim().slice(0, 4);
        }
    }

    // 2. Check App Engine / Cloud Load Balancer geo headers
    if (lat === null || lng === null) {
        const gcpLatLong = request.rawRequest?.headers?.["x-appengine-citylatlong"];
        if (typeof gcpLatLong === "string" && gcpLatLong.includes(",")) {
            const parts = gcpLatLong.split(",");
            const parsedLat = parseFloat(parts[0]);
            const parsedLng = parseFloat(parts[1]);
            if (!isNaN(parsedLat) && !isNaN(parsedLng)) {
                lat = parsedLat;
                lng = parsedLng;
            }
        }
    }
    if (!countryCode && request.rawRequest?.headers?.["x-appengine-country"]) {
        countryCode = request.rawRequest.headers["x-appengine-country"];
    }

    // 3. Fallback to zero-RAM on-disk IP lookup only when coordinates are still unknown
    if (lat === null || lng === null) {
        try {
            const rawForwarded = request.rawRequest?.headers?.["x-forwarded-for"];
            const clientIp = (typeof rawForwarded === "string" ? rawForwarded.split(",")[0].trim() : null)
                || request.rawRequest?.ip
                || (typeof request.data?.clientIp === "string" ? request.data.clientIp : null);

            if (clientIp) {
                const geo = lookupIpLowMem(clientIp);
                if (geo) {
                    if (Array.isArray(geo.ll) && geo.ll.length >= 2) {
                        lat = geo.ll[0];
                        lng = geo.ll[1];
                    }
                    if (!countryCode && geo.country) {
                        countryCode = geo.country;
                    }
                }
            }
        } catch (geoErr) {
            logger.warn("Non-fatal error in geoip lookup:", geoErr);
        }
    }

    return {lat, lng, countryCode};
}

/**
 * Haversine distance in meters between two lat/lng coordinates.
 */
function calculateDistanceMeters(lat1, lng1, lat2, lng2) {
    if (
        lat1 === null || lng1 === null || lat2 === null || lng2 === null ||
        isNaN(lat1) || isNaN(lng1) || isNaN(lat2) || isNaN(lng2)
    ) {
        return null;
    }
    const R = 6371000; // Earth radius in meters
    const toRad = (deg) => (deg * Math.PI) / 180;
    const dLat = toRad(lat2 - lat1);
    const dLng = toRad(lng2 - lng1);
    const a =
        Math.sin(dLat / 2) * Math.sin(dLat / 2) +
        Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) *
        Math.sin(dLng / 2) * Math.sin(dLng / 2);
    const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
    return Math.round(R * c);
}

/**
 * Helper to fetch an image URL and encode it as a base64 data URL so the API key
 * stays server-side and Flutter Web / Mobile never hits CORS restrictions.
 */
async function fetchImageAsDataUrl(url, defaultMime = "image/jpeg") {
    try {
        const controller = new AbortController();
        const timeoutId = setTimeout(() => controller.abort(), 4500);
        const res = await fetch(url, {signal: controller.signal});
        clearTimeout(timeoutId);
        if (!res.ok) return null;
        const contentType = res.headers.get("content-type") || defaultMime;
        const arrayBuffer = await res.arrayBuffer();
        const base64 = Buffer.from(arrayBuffer).toString("base64");
        return `data:${contentType};base64,${base64}`;
    } catch (_) {
        return null;
    }
}

/**
 * Callable Cloud Function: placesAutocomplete
 * Proxies Google Places Autocomplete API server-to-server to eradicate browser CORS limitations
 * and avoid exposing the Google Maps API key on the client.
 */
exports.placesAutocomplete = onCall(
    {
        cors: true,
        enforceAppCheck: false,
    },
    async (request) => {
        if (!request.auth) {
            throw new HttpsError(
                "unauthenticated",
                "Authentication is required to search locations."
            );
        }

        const rate = placesAutocompleteLimiter.check(request.auth.uid);
        if (!rate.allowed) {
            throw new HttpsError(
                "resource-exhausted",
                "Too many location searches. Please wait a moment."
            );
        }

        const input = validatePlacesQuery(request.data?.input);
        const sessionToken = typeof request.data?.sessionToken === "string"
            ? request.data.sessionToken.trim().slice(0, 128)
            : "";

        if (!input) {
            return {
                status: "OK",
                predictions: [],
            };
        }

        const apiKey = process.env.PLACES_API_KEY;
        if (!apiKey) {
            logger.error("PLACES_API_KEY is not configured on Cloud Functions.");
            throw new HttpsError(
                "failed-precondition",
                "Places service is temporarily unavailable."
            );
        }

        try {
            const {lat, lng, countryCode} = resolveLocationAnchor(request);

            let biasParams = "";
            if (lat !== null && lng !== null) {
                // Local priority bias (~20 km / ~12.5 miles) + origin for distance_meters
                biasParams += `&locationbias=circle:20000@${lat},${lng}&origin=${lat},${lng}`;
            }
            if (countryCode) {
                biasParams += `&components=country:${encodeURIComponent(countryCode.toLowerCase())}`;
            }

            const encodedInput = encodeURIComponent(input.trim());
            const sessionParam = sessionToken ? `&sessiontoken=${encodeURIComponent(sessionToken)}` : "";
            const url = `https://maps.googleapis.com/maps/api/place/autocomplete/json?input=${encodedInput}&key=${apiKey}${sessionParam}${biasParams}`;

            const response = await fetch(url);
            if (!response.ok) {
                logger.error(`Google Places API HTTP error: ${response.status} ${response.statusText}`);
                throw new HttpsError("internal", "Failed to contact Google Places service.");
            }

            const data = await response.json();
            return {
                status: data.status || "OK",
                predictions: data.predictions || [],
                errorMessage: data.error_message || null,
                anchor: (lat !== null && lng !== null) ? {lat, lng} : null,
            };
        } catch (error) {
            if (error instanceof HttpsError) throw error;
            logger.error("Exception in placesAutocomplete proxy:", error);
            throw new HttpsError("internal", "Network error communicating with Google Places.");
        }
    }
);

/**
 * Callable Cloud Function: placesTextSearch
 * Proxies Google Places Text Search API for Vibe Discovery (e.g. "Date Night", "Coffee & Tea")
 * and full search submissions, returning ratings, price levels, open status, and distances.
 */
exports.placesTextSearch = onCall(
    {
        cors: true,
        enforceAppCheck: false,
    },
    async (request) => {
        if (!request.auth) {
            throw new HttpsError(
                "unauthenticated",
                "Authentication is required to search locations."
            );
        }

        const rate = placesTextSearchLimiter.check(request.auth.uid);
        if (!rate.allowed) {
            throw new HttpsError(
                "resource-exhausted",
                "Too many place searches. Please wait a moment."
            );
        }

        const query = validatePlacesQuery(request.data?.query || request.data?.input);
        if (!query) {
            return {
                status: "OK",
                results: [],
            };
        }

        const apiKey = process.env.PLACES_API_KEY;
        if (!apiKey) {
            logger.error("PLACES_API_KEY is not configured on Cloud Functions.");
            throw new HttpsError(
                "failed-precondition",
                "Places service is temporarily unavailable."
            );
        }

        try {
            const {lat, lng, countryCode} = resolveLocationAnchor(request);

            let locationParams = "";
            if (lat !== null && lng !== null) {
                locationParams += `&location=${lat},${lng}&radius=20000`;
            }
            if (countryCode) {
                locationParams += `&region=${encodeURIComponent(countryCode.toLowerCase())}`;
            }

            const encodedQuery = encodeURIComponent(query.trim());
            const url = `https://maps.googleapis.com/maps/api/place/textsearch/json?query=${encodedQuery}&key=${apiKey}${locationParams}`;

            const response = await fetch(url);
            if (!response.ok) {
                logger.error(`Google Places TextSearch HTTP error: ${response.status} ${response.statusText}`);
                throw new HttpsError("internal", "Failed to contact Google Places service.");
            }

            const data = await response.json();
            const rawResults = Array.isArray(data.results) ? data.results.slice(0, 15) : [];

            const results = rawResults.map((item) => {
                const itemLat = item.geometry?.location?.lat ?? null;
                const itemLng = item.geometry?.location?.lng ?? null;
                const distanceMeters = calculateDistanceMeters(lat, lng, itemLat, itemLng);

                return {
                    place_id: item.place_id || "",
                    name: item.name || "",
                    formatted_address: item.formatted_address || "",
                    rating: typeof item.rating === "number" ? item.rating : null,
                    user_ratings_total: typeof item.user_ratings_total === "number" ? item.user_ratings_total : null,
                    price_level: typeof item.price_level === "number" ? item.price_level : null,
                    open_now: typeof item.opening_hours?.open_now === "boolean" ? item.opening_hours.open_now : null,
                    types: Array.isArray(item.types) ? item.types : [],
                    lat: itemLat,
                    lng: itemLng,
                    distance_meters: distanceMeters,
                    structured_formatting: {
                        main_text: item.name || "",
                        secondary_text: item.formatted_address || "",
                    },
                };
            });

            return {
                status: data.status || "OK",
                results,
                errorMessage: data.error_message || null,
                anchor: (lat !== null && lng !== null) ? {lat, lng} : null,
            };
        } catch (error) {
            if (error instanceof HttpsError) throw error;
            logger.error("Exception in placesTextSearch proxy:", error);
            throw new HttpsError("internal", "Network error communicating with Google Places.");
        }
    }
);

/**
 * Callable Cloud Function: placeDetails
 * Fetches Google Place Details (summary info, rating, hours, editorial summary, website, phone)
 * and proxies the top Place Photo + Static Map Pin Thumbnail as data URLs.
 */
exports.placeDetails = onCall(
    {
        cors: true,
        enforceAppCheck: false,
    },
    async (request) => {
        if (!request.auth) {
            throw new HttpsError(
                "unauthenticated",
                "Authentication is required to view place details."
            );
        }

        const rate = placeDetailsLimiter.check(request.auth.uid);
        if (!rate.allowed) {
            throw new HttpsError(
                "resource-exhausted",
                "Too many place detail requests. Please wait a moment."
            );
        }

        const apiKey = process.env.PLACES_API_KEY;
        if (!apiKey) {
            logger.error("PLACES_API_KEY is not configured on Cloud Functions.");
            throw new HttpsError(
                "failed-precondition",
                "Places service is temporarily unavailable."
            );
        }

        let placeId = typeof request.data?.placeId === "string"
            ? request.data.placeId.trim().slice(0, 200)
            : "";
        const queryFallback = validatePlacesQuery(request.data?.query);
        const sessionToken = typeof request.data?.sessionToken === "string"
            ? request.data.sessionToken.trim().slice(0, 128)
            : "";
        const isDark = Boolean(request.data?.isDark);

        try {
            // If a legacy saved place doesn't have a placeId yet, resolve it via Find Place From Text
            if (!placeId && queryFallback) {
                const findUrl = `https://maps.googleapis.com/maps/api/place/findplacefromtext/json?input=${encodeURIComponent(queryFallback)}&inputtype=textquery&fields=place_id&key=${apiKey}`;
                const findRes = await fetch(findUrl);
                if (findRes.ok) {
                    const findData = await findRes.json();
                    if (Array.isArray(findData.candidates) && findData.candidates.length > 0) {
                        placeId = findData.candidates[0].place_id || "";
                    }
                }
            }

            if (!placeId) {
                return {
                    status: "NOT_FOUND",
                    details: null,
                };
            }

            const fields = [
                "place_id",
                "name",
                "formatted_address",
                "geometry",
                "types",
                "rating",
                "user_ratings_total",
                "price_level",
                "opening_hours",
                "editorial_summary",
                "website",
                "formatted_phone_number",
                "url",
                "photos",
            ].join(",");

            const sessionParam = sessionToken ? `&sessiontoken=${encodeURIComponent(sessionToken)}` : "";
            const detailsUrl = `https://maps.googleapis.com/maps/api/place/details/json?place_id=${encodeURIComponent(placeId)}&fields=${fields}${sessionParam}&key=${apiKey}`;

            const response = await fetch(detailsUrl);
            if (!response.ok) {
                logger.error(`Google Place Details HTTP error: ${response.status} ${response.statusText}`);
                throw new HttpsError("internal", "Failed to contact Google Places service.");
            }

            const data = await response.json();
            if (data.status !== "OK" || !data.result) {
                return {
                    status: data.status || "NOT_FOUND",
                    details: null,
                    errorMessage: data.error_message || null,
                };
            }

            const r = data.result;
            const lat = r.geometry?.location?.lat ?? null;
            const lng = r.geometry?.location?.lng ?? null;

            // Prepare parallel image fetches:
            // 1. Primary Place Photo (if available)
            let photoPromise = Promise.resolve(null);
            if (Array.isArray(r.photos) && r.photos.length > 0 && r.photos[0].photo_reference) {
                const photoRef = encodeURIComponent(r.photos[0].photo_reference);
                const photoUrl = `https://maps.googleapis.com/maps/api/place/photo?maxwidth=640&photo_reference=${photoRef}&key=${apiKey}`;
                photoPromise = fetchImageAsDataUrl(photoUrl, "image/jpeg");
            }

            // 2. Static Map Pin Thumbnail (if coordinates available and Static Maps API enabled)
            let staticMapPromise = Promise.resolve(null);
            if (lat !== null && lng !== null) {
                const darkStyles = isDark
                    ? "&style=element:geometry%7Ccolor:0x1d2c4d&style=element:labels.text.fill%7Ccolor:0x8ec3b9&style=element:labels.text.stroke%7Ccolor:0x1a3646&style=feature:road%7Celement:geometry%7Ccolor:0x304a7d&style=feature:water%7Celement:geometry%7Ccolor:0x0e1626"
                    : "";
                const staticMapUrl = `https://maps.googleapis.com/maps/api/staticmap?center=${lat},${lng}&zoom=15&size=480x280&scale=2&maptype=roadmap&markers=color:red%7C${lat},${lng}${darkStyles}&key=${apiKey}`;
                staticMapPromise = fetchImageAsDataUrl(staticMapUrl, "image/png");
            }

            const [photoDataUrl, staticMapDataUrl] = await Promise.all([
                photoPromise,
                staticMapPromise,
            ]);

            return {
                status: "OK",
                details: {
                    placeId: r.place_id || placeId,
                    name: r.name || "",
                    formattedAddress: r.formatted_address || "",
                    lat,
                    lng,
                    types: Array.isArray(r.types) ? r.types : [],
                    rating: typeof r.rating === "number" ? r.rating : null,
                    userRatingsTotal: typeof r.user_ratings_total === "number" ? r.user_ratings_total : null,
                    priceLevel: typeof r.price_level === "number" ? r.price_level : null,
                    openNow: typeof r.opening_hours?.open_now === "boolean" ? r.opening_hours.open_now : null,
                    weekdayText: Array.isArray(r.opening_hours?.weekday_text) ? r.opening_hours.weekday_text : [],
                    editorialSummary: r.editorial_summary?.overview || null,
                    website: r.website || null,
                    phoneNumber: r.formatted_phone_number || null,
                    googleMapsUrl: r.url || null,
                    photoDataUrl,
                    staticMapDataUrl,
                },
            };
        } catch (error) {
            if (error instanceof HttpsError) throw error;
            logger.error("Exception in placeDetails proxy:", error);
            throw new HttpsError("internal", "Network error communicating with Google Places.");
        }
    }
);


/**
 * Callable Cloud Function: checkPhoneExists
 * Unauthenticated pre-flight check during login/signup so clients no longer need
 * unauthenticated `list` access on `/users`. Rate-limited per client IP and
 * returns only `{ exists: boolean }` (never UID or profile fields).
 */
exports.checkPhoneExists = onCall(
    {
        cors: true,
        enforceAppCheck: false,
    },
    async (request) => {
        try {
            return await handleCheckPhoneExists({
                db,
                phoneNumber: request.data?.phoneNumber,
                clientKey: extractClientIp(request),
                rateLimiter: phoneCheckLimiter,
            });
        } catch (error) {
            if (error?.code === "resource-exhausted") {
                throw new HttpsError("resource-exhausted", error.message);
            }
            logger.error("Error in checkPhoneExists:", error);
            throw new HttpsError("internal", "Could not verify phone number.");
        }
    }
);

/**
 * Callable Cloud Function: lookupUserByPhone
 * Authenticated phone lookup for manual Squad Requests, enforcing server-side
 * `isSearchableByPhone` and `blockedUids` privacy controls.
 */
exports.lookupUserByPhone = onCall(
    {
        cors: true,
        enforceAppCheck: false,
    },
    async (request) => {
        if (!request.auth) {
            throw new HttpsError(
                "unauthenticated",
                "Authentication is required to search by phone."
            );
        }

        try {
            return await handleLookupUserByPhone({
                db,
                callerUid: request.auth.uid,
                phoneNumber: request.data?.phoneNumber,
                rateLimiter: phoneLookupLimiter,
            });
        } catch (error) {
            if (error?.code === "resource-exhausted") {
                throw new HttpsError("resource-exhausted", error.message);
            }
            logger.error("Error in lookupUserByPhone:", error);
            throw new HttpsError("internal", "Could not search phone number.");
        }
    }
);

/**
 * Callable Cloud Function: matchContactPhones
 * Matches device address book phone numbers against registered TFTI users
 * server-side, returning only safe public profile fields.
 */
exports.matchContactPhones = onCall(
    {
        cors: true,
        enforceAppCheck: false,
    },
    async (request) => {
        if (!request.auth) {
            throw new HttpsError(
                "unauthenticated",
                "Authentication is required to match contacts."
            );
        }

        try {
            return await handleMatchContactPhones({
                db,
                callerUid: request.auth.uid,
                phoneNumbers: request.data?.phoneNumbers,
                excludeUids: request.data?.excludeUids,
                limit: request.data?.limit,
                rateLimiter: contactMatchLimiter,
            });
        } catch (error) {
            if (error?.code === "resource-exhausted") {
                throw new HttpsError("resource-exhausted", error.message);
            }
            logger.error("Error in matchContactPhones:", error);
            throw new HttpsError("internal", "Could not match contacts.");
        }
    }
);

/**
 * Callable Cloud Function: deleteMyAccount
 * Performs full Admin SDK cleanup of user data, subcollections, hosted events,
 * seasons, invitations, visibleTo membership, roles, Storage files, and Firebase Auth.
 */
exports.deleteMyAccount = onCall(
    {
        cors: true,
        enforceAppCheck: false,
    },
    async (request) => {
        if (!request.auth) {
            throw new HttpsError(
                "unauthenticated",
                "Authentication is required to delete your account."
            );
        }

        try {
            return await handleDeleteMyAccount({
                db,
                auth: admin.auth(),
                bucket: admin.storage().bucket(),
                FieldValue: admin.firestore.FieldValue,
                uid: request.auth.uid,
                logger,
            });
        } catch (error) {
            logger.error(`Error in deleteMyAccount for ${request.auth.uid}:`, error);
            throw new HttpsError(
                "internal",
                "Could not complete account deletion. Please try again."
            );
        }
    }
);
