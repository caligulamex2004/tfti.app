import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tftiapp/components/feed/feed_filter_bar.dart';
import 'package:tftiapp/models/feed_snapshot.dart';
import 'package:tftiapp/models/place_model.dart';
import 'package:tftiapp/models/user_profile.dart';
import 'package:tftiapp/utils/feed_filter_utils.dart';
import 'package:tftiapp/utils/theme_provider.dart';

void main() {
  group('Wave 1 Model & Utility Regression Tests', () {
    test(
      'PlaceSearchResult.formatPrimaryCategory resolves lowercase clothing_store and aquarium',
      () {
        expect(
          PlaceSearchResult.formatPrimaryCategory(const ['clothing_store']),
          'Shopping',
        );
        expect(
          PlaceSearchResult.formatPrimaryCategory(const ['aquarium']),
          'Aquarium',
        );
      },
    );

    test(
      'UserProfile.initials handles emoji-prefixed names without surrogate errors',
      () {
        const profile = UserProfile(
          uid: 'u1',
          displayName: '🔥 Alex',
          username: 'alex',
        );
        expect(profile.initials, '🔥A');

        const singleEmoji = UserProfile(
          uid: 'u2',
          displayName: '🎉Party',
          username: 'party',
        );
        expect(singleEmoji.initials, '🎉');
      },
    );

    test(
      'FeedFilterUtils nextWeek handles DST spring-forward boundary cleanly',
      () {
        // March 4, 2026 (Wed) -> next week (Sun-Sat) spans March 8-14 (DST spring forward on Sun Mar 8 in US)
        final now = DateTime(2026, 3, 4, 12, 0);
        final eventAtStartOfNextWeek = DateTime(2026, 3, 8, 0, 30);
        final eventAtEndOfNextWeek = DateTime(2026, 3, 14, 23, 30);

        final result = FeedFilterUtils.filterAndBucket(
          events: [
            RawFeedEvent(
              id: 'e0',
              data: {
                'hostId': 'u1',
                'time': Timestamp.fromDate(eventAtStartOfNextWeek),
                'endTime': Timestamp.fromDate(
                  eventAtStartOfNextWeek.add(const Duration(hours: 2)),
                ),
                'rsvpDeadline': 0,
                'type': 'event',
              },
            ),
            RawFeedEvent(
              id: 'e1',
              data: {
                'hostId': 'u1',
                'time': Timestamp.fromDate(eventAtEndOfNextWeek),
                'endTime': Timestamp.fromDate(
                  eventAtEndOfNextWeek.add(const Duration(hours: 2)),
                ),
                'rsvpDeadline': 0,
                'type': 'event',
              },
            ),
          ],
          myInvitesMap: {
            'e0': {'status': 'going', 'isHidden': false},
            'e1': {'status': 'going', 'isHidden': false},
          },
          blockedUids: const [],
          goatedUids: const [],
          currentUserId: 'u1',
          filter: FeedFilter.nextWeek,
          currentTime: now,
        );

        expect(result.agenda.map((e) => e['id']).toList(), ['e0', 'e1']);
      },
    );

    test(
      'ThemeProvider explicit setTheme is not overwritten by async _loadTheme',
      () async {
        SharedPreferences.setMockInitialValues({
          'selected_theme': AppTheme.original.index,
        });
        final provider = ThemeProvider();
        await provider.setTheme(AppTheme.cyberPunk);
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(provider.currentTheme, AppTheme.cyberPunk);
      },
    );
  });
}
