const test = require("node:test");
const assert = require("node:assert/strict");

const {
    createRateLimiter,
    normalizeE164Phone,
    validatePlacesQuery,
    isValidLatLng,
    handleCheckPhoneExists,
    handleLookupUserByPhone,
    handleMatchContactPhones,
    handleDeleteMyAccount,
} = require("../security_handlers");

const DELETE_SENTINEL = Symbol("FieldValue.delete");
const FieldValue = {
    delete: () => DELETE_SENTINEL,
    arrayRemove: (...vals) => ({__arrayRemove: vals}),
};

function createMockDb(seed = {}) {
    const store = new Map();

    for (const [path, data] of Object.entries(seed)) {
        store.set(path, structuredClone(data));
    }

    function makeDocRef(path) {
        const segments = path.split("/");
        const id = segments[segments.length - 1];
        const parentCollectionPath = segments.slice(0, -1).join("/");
        const grandParentDocPath = segments.length >= 3
            ? segments.slice(0, -2).join("/")
            : null;

        return {
            id,
            path,
            parent: {
                path: parentCollectionPath,
                parent: grandParentDocPath ? makeDocRef(grandParentDocPath) : null,
            },
            collection(sub) {
                return makeCollectionRef(`${path}/${sub}`);
            },
            async get() {
                const exists = store.has(path);
                return {
                    id,
                    exists,
                    ref: makeDocRef(path),
                    data: () => (exists ? structuredClone(store.get(path)) : undefined),
                };
            },
            async delete() {
                store.delete(path);
            },
            async update(updates) {
                const cur = store.get(path) || {};
                for (const [k, v] of Object.entries(updates)) {
                    if (v === DELETE_SENTINEL) {
                        delete cur[k];
                    } else if (v && Array.isArray(v.__arrayRemove)) {
                        cur[k] = (Array.isArray(cur[k]) ? cur[k] : []).filter(
                            (item) => !v.__arrayRemove.includes(item)
                        );
                    } else {
                        cur[k] = structuredClone(v);
                    }
                }
                store.set(path, cur);
            },
        };
    }

    function matchesFilter(docData, [field, op, value]) {
        const actual = docData?.[field];
        if (op === "==") return actual === value;
        if (op === "in") return Array.isArray(value) && value.includes(actual);
        return false;
    }

    function makeQuery(entries, filters = [], limitCount = null) {
        return {
            where(field, op, value) {
                return makeQuery(entries, [...filters, [field, op, value]], limitCount);
            },
            limit(n) {
                return makeQuery(entries, filters, n);
            },
            async get() {
                let matched = entries.filter(([, data]) =>
                    filters.every((f) => matchesFilter(data, f))
                );
                if (typeof limitCount === "number") {
                    matched = matched.slice(0, limitCount);
                }
                const docs = matched.map(([path, data]) => ({
                    id: path.split("/").pop(),
                    exists: true,
                    ref: makeDocRef(path),
                    data: () => structuredClone(data),
                }));
                return {docs, empty: docs.length === 0, size: docs.length};
            },
        };
    }

    function makeCollectionRef(colPath) {
        const prefix = `${colPath}/`;
        const directEntries = () =>
            Array.from(store.entries()).filter(([p]) => {
                if (!p.startsWith(prefix)) return false;
                const rest = p.slice(prefix.length);
                return !rest.includes("/");
            });

        return {
            doc(id) {
                return makeDocRef(`${colPath}/${id}`);
            },
            where(field, op, value) {
                return makeQuery(directEntries(), [[field, op, value]]);
            },
            async get() {
                return makeQuery(directEntries()).get();
            },
        };
    }

    return {
        store,
        collection(name) {
            return makeCollectionRef(name);
        },
        collectionGroup(name) {
            const entries = () =>
                Array.from(store.entries()).filter(([p]) => {
                    const segs = p.split("/");
                    return segs.length >= 2 && segs[segs.length - 2] === name;
                });
            return {
                where(field, op, value) {
                    return makeQuery(entries(), [[field, op, value]]);
                },
            };
        },
        batch() {
            const ops = [];
            return {
                set(ref, data) {
                    ops.push(() => store.set(ref.path, structuredClone(data)));
                },
                update(ref, updates) {
                    ops.push(() => ref.update(updates));
                },
                delete(ref) {
                    ops.push(() => store.delete(ref.path));
                },
                async commit() {
                    for (const op of ops) {
                        await op();
                    }
                },
            };
        },
    };
}

test("normalizeE164Phone validates and normalizes E.164 phone numbers", () => {
    assert.equal(normalizeE164Phone("+1 (555) 123-4567"), "+15551234567");
    assert.equal(normalizeE164Phone("+65 1234 5678"), "+6512345678");
    assert.equal(normalizeE164Phone("5551234567"), null);
    assert.equal(normalizeE164Phone("+123"), null);
    assert.equal(normalizeE164Phone(""), null);
});

test("createRateLimiter enforces sliding window quota and resets after window", () => {
    const limiter = createRateLimiter({maxRequests: 2, windowMs: 1000});
    assert.equal(limiter.check("u1", 100).allowed, true);
    assert.equal(limiter.check("u1", 200).allowed, true);
    assert.equal(limiter.check("u1", 300).allowed, false);
    assert.equal(limiter.check("u1", 1150).allowed, true);
});

test("handleCheckPhoneExists returns boolean only and enforces IP rate limiting", async () => {
    const db = createMockDb({
        "users/u1": {phoneNumber: "+15551112222", displayName: "Alex", fcmTokens: ["secret"]},
    });
    const limiter = createRateLimiter({maxRequests: 2, windowMs: 60000});

    const found = await handleCheckPhoneExists({
        db,
        phoneNumber: "+1 555-111-2222",
        clientKey: "1.2.3.4",
        rateLimiter: limiter,
    });
    assert.deepEqual(found, {exists: true});

    const missing = await handleCheckPhoneExists({
        db,
        phoneNumber: "+15559990000",
        clientKey: "1.2.3.4",
        rateLimiter: limiter,
    });
    assert.deepEqual(missing, {exists: false});

    await assert.rejects(
        () => handleCheckPhoneExists({
            db,
            phoneNumber: "+15551112222",
            clientKey: "1.2.3.4",
            rateLimiter: limiter,
        }),
        (err) => err.code === "resource-exhausted"
    );
});

test("handleLookupUserByPhone enforces isSearchableByPhone and blockedUids server-side", async () => {
    const db = createMockDb({
        "users/uPublic": {phoneNumber: "+15551112222", isSearchableByPhone: true, blockedUids: []},
        "users/uHidden": {phoneNumber: "+15553334444", isSearchableByPhone: false, blockedUids: []},
        "users/uBlocked": {phoneNumber: "+15556667777", isSearchableByPhone: true, blockedUids: ["caller"]},
    });

    assert.deepEqual(
        await handleLookupUserByPhone({db, callerUid: "caller", phoneNumber: "+15551112222"}),
        {uid: "uPublic"}
    );
    assert.deepEqual(
        await handleLookupUserByPhone({db, callerUid: "caller", phoneNumber: "+15553334444"}),
        {uid: null}
    );
    assert.deepEqual(
        await handleLookupUserByPhone({db, callerUid: "caller", phoneNumber: "+15556667777"}),
        {uid: null}
    );
    // Cannot look up self
    assert.deepEqual(
        await handleLookupUserByPhone({db, callerUid: "uPublic", phoneNumber: "+15551112222"}),
        {uid: null}
    );
});

test("handleMatchContactPhones strips private fields and excludes self, friends, and blockers", async () => {
    const db = createMockDb({
        "users/me": {phoneNumber: "+15550000000", displayName: "Me"},
        "users/friend1": {phoneNumber: "+15551111111", displayName: "Friend"},
        "users/blocker": {phoneNumber: "+15552222222", displayName: "Blocker", blockedUids: ["me"]},
        "users/newMatch": {
            phoneNumber: "+15553333333",
            displayName: "Taylor",
            username: "taylor",
            avatarUrl: "https://example.com/a.jpg",
            avatarColor: 123,
            hp: 10,
            mana: 20,
            fcmTokens: ["private-token"],
            blockedUids: ["someone-else"],
            notificationSettings: {chat: false},
        },
    });

    const result = await handleMatchContactPhones({
        db,
        callerUid: "me",
        phoneNumbers: ["+15550000000", "+15551111111", "+15552222222", "+15553333333", "+15559999999"],
        excludeUids: ["friend1"],
    });

    assert.equal(result.matches.length, 1);
    assert.equal(result.matches[0].uid, "newMatch");
    assert.equal(result.matches[0].displayName, "Taylor");
    assert.equal("fcmTokens" in result.matches[0], false);
    assert.equal("blockedUids" in result.matches[0], false);
    assert.equal("notificationSettings" in result.matches[0], false);
    assert.ok(result.matchedPhones.includes("+15551111111"));
    assert.ok(result.matchedPhones.includes("+15553333333"));
});

test("handleDeleteMyAccount removes user data, subcollections, hosted events, visibleTo, roles, and Auth", async () => {
    const db = createMockDb({
        "users/victim": {username: "victim_user", displayName: "Victim"},
        "users/victim/friends/f1": {uid: "f1"},
        "users/victim/circles/c1": {name: "Crew"},
        "users/victim/favorite_places/p1": {name: "Spot"},
        "users/victim/squad_requests/r1": {fromUid: "r1", toUid: "victim"},
        "users/other/friends/victim": {uid: "victim"},
        "usernames/victim_user": {uid: "victim"},
        "events/hostedEv": {hostId: "victim", visibleTo: ["victim", "f1"]},
        "events/hostedEv/invitations/f1": {uid: "f1"},
        "events/hostedEv/messages/m1": {senderId: "victim"},
        "seasons/s1": {hostId: "victim"},
        "events/otherEv": {hostId: "other", visibleTo: ["other", "victim"]},
        "events/otherEv/invitations/victim": {uid: "victim", status: "going"},
        "events/otherEv/roles/role1": {title: "Ice", claimedByUid: "victim", claimedByName: "Victim"},
    });

    const deletedPrefixes = [];
    const deletedAuthUids = [];
    const bucket = {
        async deleteFiles({prefix}) {
            deletedPrefixes.push(prefix);
        },
    };
    const auth = {
        async deleteUser(uid) {
            deletedAuthUids.push(uid);
        },
    };

    const res = await handleDeleteMyAccount({
        db,
        auth,
        bucket,
        FieldValue,
        uid: "victim",
        logger: {log: () => {}, warn: () => {}, error: () => {}},
    });

    assert.deepEqual(res, {deleted: true});
    assert.deepEqual(deletedAuthUids, ["victim"]);
    assert.ok(deletedPrefixes.includes("profile_images/victim/"));
    assert.ok(deletedPrefixes.includes("chat_images/hostedEv/"));
    assert.ok(deletedPrefixes.includes("event_banners/hostedEv/"));

    assert.equal(db.store.has("users/victim"), false);
    assert.equal(db.store.has("users/victim/friends/f1"), false);
    assert.equal(db.store.has("users/victim/squad_requests/r1"), false);
    assert.equal(db.store.has("users/other/friends/victim"), false);
    assert.equal(db.store.has("usernames/victim_user"), false);
    assert.equal(db.store.has("events/hostedEv"), false);
    assert.equal(db.store.has("events/hostedEv/messages/m1"), false);
    assert.equal(db.store.has("seasons/s1"), false);
    assert.equal(db.store.has("events/otherEv/invitations/victim"), false);
    assert.deepEqual(db.store.get("events/otherEv").visibleTo, ["other"]);
    assert.equal(db.store.get("events/otherEv/roles/role1").claimedByUid, null);
});

test("validatePlacesQuery clamps length and isValidLatLng checks bounds", () => {
    assert.equal(validatePlacesQuery("   coffee   "), "coffee");
    assert.equal(validatePlacesQuery("a".repeat(300)).length, 200);
    assert.equal(isValidLatLng(40.7128, -74.006), true);
    assert.equal(isValidLatLng(91, 0), false);
    assert.equal(isValidLatLng(0, -181), false);
    assert.equal(isValidLatLng(NaN, 0), false);
});

test("createChunkedBatch auto-commits across batch boundaries without exceeding maxOps", async () => {
    const {createChunkedBatch} = require("../security_handlers");
    let commitCount = 0;
    const opsPerCommit = [];

    const mockDb = {
        batch() {
            const ops = [];
            return {
                set(ref, data) {
                    ops.push({type: "set", ref, data});
                },
                update(ref, data) {
                    ops.push({type: "update", ref, data});
                },
                delete(ref) {
                    ops.push({type: "delete", ref});
                },
                async commit() {
                    commitCount++;
                    opsPerCommit.push(ops.length);
                },
            };
        },
    };

    const chunked = createChunkedBatch(mockDb, 4);
    for (let i = 0; i < 10; i++) {
        await chunked.delete({id: `doc-${i}`});
    }
    await chunked.commit();

    assert.equal(commitCount, 3);
    assert.deepEqual(opsPerCommit, [4, 4, 2]);
});
