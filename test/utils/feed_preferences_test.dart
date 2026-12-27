import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tftiapp/components/feed/feed_filter_bar.dart';
import 'package:tftiapp/utils/feed_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('FeedPreferences Tests', () {
    test('Defaults to FeedFilter.thisWeek when nothing is persisted', () async {
      final prefsController = FeedPreferences();
      await prefsController.load(force: true);

      expect(prefsController.defaultFilter, FeedFilter.thisWeek);
    });

    test('setDefaultFilter updates value, notifies listeners, and persists all 6 filters', () async {
      final prefsController = FeedPreferences();
      await prefsController.load(force: true);

      final observed = <FeedFilter>[];
      prefsController.addListener(() {
        observed.add(prefsController.defaultFilter);
      });

      final targetOrder = [
        FeedFilter.all,
        FeedFilter.vip,
        FeedFilter.nextWeek,
        FeedFilter.thisMonth,
        FeedFilter.nextMonth,
        FeedFilter.thisWeek,
      ];

      for (final filter in targetOrder) {
        await prefsController.setDefaultFilter(filter);
        expect(prefsController.defaultFilter, filter);

        final prefs = await SharedPreferences.getInstance();
        expect(
          prefs.getString(FeedPreferences.defaultFilterPrefKey),
          filter.name,
        );
      }

      expect(observed, targetOrder);
    });

    test('load restores saved preference from SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({
        FeedPreferences.defaultFilterPrefKey: FeedFilter.thisMonth.name,
      });

      final prefsController = FeedPreferences();
      await prefsController.load(force: true);

      expect(prefsController.defaultFilter, FeedFilter.thisMonth);
    });

    test('load falls back to thisWeek on invalid persisted key and supports legacy goated alias', () async {
      SharedPreferences.setMockInitialValues({
        FeedPreferences.defaultFilterPrefKey: 'invalid_view_key',
      });

      final prefsController = FeedPreferences();
      await prefsController.load(force: true);
      expect(prefsController.defaultFilter, FeedFilter.thisWeek);

      expect(FeedFilter.fromStorageKey('goated'), FeedFilter.vip);
      expect(FeedFilter.fromStorageKey(null), FeedFilter.thisWeek);
    });

    test('in-flight load does not overwrite an explicit user selection', () async {
      SharedPreferences.setMockInitialValues({
        FeedPreferences.defaultFilterPrefKey: FeedFilter.nextMonth.name,
      });

      final prefsController = FeedPreferences();
      final loadFuture = prefsController.load();
      await prefsController.setDefaultFilter(FeedFilter.all);
      await loadFuture;

      expect(prefsController.defaultFilter, FeedFilter.all);
    });
  });
}
