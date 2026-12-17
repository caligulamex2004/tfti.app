import 'package:flutter_test/flutter_test.dart';
import 'package:tftiapp/models/event_model.dart';
import 'package:tftiapp/models/user_profile.dart';
import 'package:tftiapp/services/user_cache_repository.dart';

void main() {
  group('UserCacheRepository Tests', () {
    late UserCacheRepository repo;

    final sampleUser = UserProfile(
      uid: 'cached-user-1',
      displayName: 'Cached Hero',
      username: 'cached_hero',
      avatarColor: 4280391411,
      blockedUids: const [],
    );

    setUp(() {
      repo = UserCacheRepository.instance;
      repo.clear();
      repo.userFetcherOverride = (_) async => null;
      repo.eventFetcherOverride = (_) async => null;
    });

    tearDown(() {
      repo.userFetcherOverride = null;
      repo.eventFetcherOverride = null;
      repo.clear();
    });

    test(
      'putUser stores user in cache and returns it via getUser without network',
      () async {
        int fetchCalls = 0;
        repo.userFetcherOverride = (_) async {
          fetchCalls++;
          return null;
        };

        repo.putUser(sampleUser);

        final user = await repo.getUser('cached-user-1');
        expect(user, isNotNull);
        expect(user?.uid, 'cached-user-1');
        expect(user?.displayName, 'Cached Hero');
        expect(user?.username, 'cached_hero');
        expect(fetchCalls, 0);
      },
    );

    test('invalidateUser evicts the specified user from cache', () async {
      repo.putUser(sampleUser);
      expect(await repo.getUser('cached-user-1'), isNotNull);

      repo.invalidateUser('cached-user-1');

      final evicted = await repo.getUser('cached-user-1');
      expect(evicted, isNull);
    });

    test('clear() empties all cached users and events', () async {
      final user2 = sampleUser.copyWith(uid: 'cached-user-2');
      repo.putUser(sampleUser);
      repo.putUser(user2);

      expect(await repo.getUser('cached-user-1'), isNotNull);
      expect(await repo.getUser('cached-user-2'), isNotNull);

      repo.clear();

      expect(await repo.getUser('cached-user-1'), isNull);
      expect(await repo.getUser('cached-user-2'), isNull);
    });

    test('getUser respects zero/negative TTL and falls back to stale entry on error', () async {
      repo.userFetcherOverride = (_) async => throw Exception('offline');
      repo.putUser(sampleUser);

      final expired = await repo.getUser(
        'cached-user-1',
        ttl: const Duration(milliseconds: -1),
      );

      expect(expired, isNotNull);
      expect(expired?.uid, 'cached-user-1');
    });

    test('getUsers deduplicates IDs and caches fetched profiles', () async {
      final fetchedIds = <String>[];
      repo.userFetcherOverride = (uid) async {
        fetchedIds.add(uid);
        return sampleUser.copyWith(uid: uid, displayName: 'User $uid');
      };

      repo.putUser(sampleUser);
      final map = await repo.getUsers([
        'cached-user-1',
        'u2',
        'u2',
        'u3',
        '',
      ]);

      expect(map.keys, containsAll(['cached-user-1', 'u2', 'u3']));
      expect(fetchedIds, equals(['u2', 'u3']));

      // Second call hits cache with zero extra fetches
      fetchedIds.clear();
      final map2 = await repo.getUsers(['u2', 'u3']);
      expect(map2.length, 2);
      expect(fetchedIds, isEmpty);
    });

    test('getEvents caches fetched events and invalidateEvent evicts them', () async {
      int fetches = 0;
      repo.eventFetcherOverride = (id) async {
        fetches++;
        return Event(
          id: id,
          title: 'Hangout $id',
          location: 'Park',
          hostId: 'host-1',
          time: DateTime(2026, 6, 1, 18, 0),
        );
      };

      final first = await repo.getEvents(['ev-1', 'ev-1']);
      expect(first['ev-1']?.title, 'Hangout ev-1');
      expect(fetches, 1);

      await repo.getEvents(['ev-1']);
      expect(fetches, 1);

      repo.invalidateEvent('ev-1');
      await repo.getEvents(['ev-1']);
      expect(fetches, 2);
    });
  });
}
