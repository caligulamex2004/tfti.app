import 'dart:collection';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:tftiapp/models/event_model.dart';
import 'package:tftiapp/models/user_profile.dart';

class _CachedEntry<T> {
  final T data;
  final DateTime cachedAt;

  _CachedEntry(this.data) : cachedAt = DateTime.now();

  bool isExpired(Duration ttl) =>
      DateTime.now().difference(cachedAt) > ttl;
}

/// In-memory LRU cache and batching repository for Firestore user and event reads.
/// Eradicates N+1 sequential query loops across teams, chats, and badges.
class UserCacheRepository {
  UserCacheRepository._internal();
  static final UserCacheRepository instance = UserCacheRepository._internal();

  static const int maxUserCacheEntries = 300;
  static const int maxEventCacheEntries = 150;

  final LinkedHashMap<String, _CachedEntry<UserProfile>> _userCache =
      LinkedHashMap();
  final LinkedHashMap<String, _CachedEntry<Event>> _eventCache =
      LinkedHashMap();
  final Map<String, Future<UserProfile?>> _inFlightUserFetches = {};

  final Duration defaultTtl = const Duration(minutes: 5);
  static const int _firestoreBatchLimit = 30; // Firestore whereIn limit

  void _touchUserCache(String uid, _CachedEntry<UserProfile> entry) {
    _userCache.remove(uid);
    _userCache[uid] = entry;
    while (_userCache.length > maxUserCacheEntries) {
      _userCache.remove(_userCache.keys.first);
    }
  }

  void _touchEventCache(String eventId, _CachedEntry<Event> entry) {
    _eventCache.remove(eventId);
    _eventCache[eventId] = entry;
    while (_eventCache.length > maxEventCacheEntries) {
      _eventCache.remove(_eventCache.keys.first);
    }
  }

  /// Look up a single user profile from cache or fetch from Firestore
  Future<UserProfile?> getUser(
    String uid, {
    bool forceRefresh = false,
    Duration? ttl,
  }) async {
    final entry = _userCache[uid];
    if (!forceRefresh && entry != null && !entry.isExpired(ttl ?? defaultTtl)) {
      _touchUserCache(uid, entry);
      return entry.data;
    }

    if (!forceRefresh && _inFlightUserFetches.containsKey(uid)) {
      return _inFlightUserFetches[uid]!;
    }

    final future = () async {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .get();
        if (!doc.exists) return null;

        final profile = UserProfile.fromFirestore(doc);
        _touchUserCache(uid, _CachedEntry(profile));
        return profile;
      } catch (e) {
        debugPrint("Error fetching user profile for $uid: $e");
        return entry?.data;
      } finally {
        _inFlightUserFetches.remove(uid);
      }
    }();

    _inFlightUserFetches[uid] = future;
    return future;
  }

  /// Batch fetches multiple users efficiently using Firestore whereIn queries,
  /// skipping any that are already valid in cache and deduplicating requested IDs.
  Future<Map<String, UserProfile>> getUsers(
    Iterable<String> uids, {
    bool forceRefresh = false,
    Duration? ttl,
  }) async {
    final Map<String, UserProfile> result = {};
    final LinkedHashSet<String> toFetchSet = LinkedHashSet<String>();
    final activeTtl = ttl ?? defaultTtl;

    for (final uid in uids) {
      if (uid.isEmpty) continue;
      final entry = _userCache[uid];
      if (!forceRefresh && entry != null && !entry.isExpired(activeTtl)) {
        _touchUserCache(uid, entry);
        result[uid] = entry.data;
      } else {
        toFetchSet.add(uid);
      }
    }

    if (toFetchSet.isEmpty) {
      return result;
    }

    final toFetch = toFetchSet.toList(growable: false);

    // Fetch in bounded parallel batches using direct document gets (uses `allow get`
    // rather than `allow list`, compatible with strict `/users` list lockdown).
    for (int i = 0; i < toFetch.length; i += _firestoreBatchLimit) {
      final end = (i + _firestoreBatchLimit < toFetch.length)
          ? i + _firestoreBatchLimit
          : toFetch.length;
      final chunk = toFetch.sublist(i, end);

      try {
        final docs = await Future.wait(
          chunk.map(
            (id) => FirebaseFirestore.instance.collection('users').doc(id).get(),
          ),
        );

        for (final doc in docs) {
          if (!doc.exists) continue;
          final profile = UserProfile.fromFirestore(doc);
          _touchUserCache(doc.id, _CachedEntry(profile));
          result[doc.id] = profile;
        }
      } catch (e) {
        debugPrint("Error batch fetching users: $e");
      }
    }

    return result;
  }

  /// Batch fetches multiple events efficiently using Firestore whereIn queries.
  Future<Map<String, Event>> getEvents(
    Iterable<String> eventIds, {
    bool forceRefresh = false,
    Duration? ttl,
  }) async {
    final Map<String, Event> result = {};
    final LinkedHashSet<String> toFetchSet = LinkedHashSet<String>();
    final activeTtl = ttl ?? defaultTtl;

    for (final eventId in eventIds) {
      if (eventId.isEmpty) continue;
      final entry = _eventCache[eventId];
      if (!forceRefresh && entry != null && !entry.isExpired(activeTtl)) {
        _touchEventCache(eventId, entry);
        result[eventId] = entry.data;
      } else {
        toFetchSet.add(eventId);
      }
    }

    if (toFetchSet.isEmpty) {
      return result;
    }

    final toFetch = toFetchSet.toList(growable: false);

    for (int i = 0; i < toFetch.length; i += _firestoreBatchLimit) {
      final end = (i + _firestoreBatchLimit < toFetch.length)
          ? i + _firestoreBatchLimit
          : toFetch.length;
      final chunk = toFetch.sublist(i, end);

      try {
        final docs = await Future.wait(
          chunk.map(
            (id) => FirebaseFirestore.instance
                .collection('events')
                .doc(id)
                .get()
                .then<DocumentSnapshot<Map<String, dynamic>>?>(
                  (snap) => snap,
                  onError: (_) => null,
                ),
          ),
        );

        for (final doc in docs) {
          if (doc == null || !doc.exists) continue;
          final event = Event.fromFirestore(doc);
          _touchEventCache(doc.id, _CachedEntry(event));
          result[doc.id] = event;
        }
      } catch (e) {
        debugPrint("Error batch fetching events: $e");
      }
    }

    return result;
  }

  /// Manually populate or update a user profile in cache
  void putUser(UserProfile profile) {
    _touchUserCache(profile.uid, _CachedEntry(profile));
  }

  /// Invalidate cache for a specific user
  void invalidateUser(String uid) {
    _userCache.remove(uid);
  }

  /// Invalidate cache for a specific event
  void invalidateEvent(String eventId) {
    _eventCache.remove(eventId);
  }

  /// Clear all cached data
  void clear() {
    _userCache.clear();
    _eventCache.clear();
    _inFlightUserFetches.clear();
  }
}
